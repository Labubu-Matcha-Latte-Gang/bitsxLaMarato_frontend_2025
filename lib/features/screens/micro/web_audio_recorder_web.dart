// lib/features/screens/micro/web_audio_recorder_web.dart
import 'dart:async';
import 'dart:html';
import 'dart:js_util' as js_util;
import 'dart:typed_data';
import 'dart:web_audio' as web_audio;

class _SegmentHandle {
  _SegmentHandle(this.recorder, this.cleanup);

  final MediaRecorder recorder;
  final void Function() cleanup;
  final Completer<void> stopFired = Completer<void>();
  Future<void>? delivery;
  bool cleanedUp = false;

  void finishStop() {
    if (!cleanedUp) {
      cleanedUp = true;
      cleanup();
    }
    if (!stopFired.isCompleted) {
      stopFired.complete();
    }
  }
}

class WebAudioRecorder {
  final int chunkMillis;

  static const Duration _stopEventTimeout = Duration(seconds: 4);
  static const List<String> _preferredMimeTypes = [
    'audio/webm;codecs=opus',
    'audio/webm',
    'audio/ogg;codecs=opus',
    'audio/mpeg',
    'audio/mp4;codecs=mp4a.40.2',
    'audio/mp4',
    'audio/aac',
  ];

  MediaRecorder? _recorder;
  MediaStream? _stream;
  String? _selectedMimeType;
  bool _isRecording = false;
  bool _disposed = false;
  int _sessionToken = 0;
  web_audio.AudioContext? _audioContext;

  Timer? _segmentTimer;
  _SegmentHandle? _activeHandle;
  final List<_SegmentHandle> _inFlightSegments = [];
  final List<StreamSubscription<Event>> _subscriptions = [];
  Object? _pendingError;
  StackTrace? _pendingStackTrace;

  WebAudioRecorder({required this.chunkMillis});

  /// Demana permís d'accés al micròfon sense iniciar una sessió de gravació.
  Future<bool> ensurePermission() async {
    final mediaDevices = window.navigator.mediaDevices;
    if (mediaDevices == null) return false;

    try {
      final tempStream = await mediaDevices.getUserMedia({'audio': true});
      _stopTracks(tempStream);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Empieza a grabar y va llamando a [onChunk] con cada fragmento ya convertido a WAV.
  Future<void> start(Future<void> Function(Uint8List bytes) onChunk) async {
    if (_disposed || _isRecording) return;

    final mediaDevices = window.navigator.mediaDevices;
    if (mediaDevices == null) {
      throw Exception('MediaDevices API no soportada en este navegador');
    }

    _resetSessionState();
    final token = _sessionToken;

    // 1. Pedir acceso al micrófono
    final stream = await mediaDevices.getUserMedia({'audio': true});
    if (_disposed || token != _sessionToken) {
      _stopTracks(stream);
      return;
    }
    _stream = stream;

    // 2. Resolver el MIME soportado una vez por sesión
    _selectedMimeType = null;
    for (final mimeType in _preferredMimeTypes) {
      if (MediaRecorder.isTypeSupported(mimeType)) {
        _selectedMimeType = mimeType;
        print('WebAudioRecorder: Using MIME type: $mimeType');
        break;
      }
    }
    if (_selectedMimeType == null) {
      print(
        'WebAudioRecorder: No preferred format available, using browser default',
      );
    }

    // 3. Arrancar el primer segmento completo sin timeslice y rotar cada chunkMillis
    _isRecording = true;
    _activeHandle = _startSegment(stream, token, onChunk);
    _recorder = _activeHandle!.recorder;

    _segmentTimer = Timer.periodic(
      Duration(milliseconds: chunkMillis),
      (_) => _rotateSegment(stream, token, onChunk),
    );
  }

  _SegmentHandle _startSegment(
    MediaStream stream,
    int token,
    Future<void> Function(Uint8List bytes) onChunk,
  ) {
    final recorder = _createRecorder(stream);
    final localSubs = <StreamSubscription<Event>>[];

    late final _SegmentHandle handle;
    handle = _SegmentHandle(recorder, () {
      for (final sub in localSubs) {
        sub.cancel();
        _subscriptions.remove(sub);
      }
      localSubs.clear();
    });
    _inFlightSegments.add(handle);

    localSubs.add(
      recorder.on['dataavailable'].listen((event) {
        if (_disposed || token != _sessionToken) return;
        final blobEvent = event as BlobEvent;
        final blob = blobEvent.data;
        if (blob == null || blob.size == 0) return;

        final future = _deliverBlob(blob, token, onChunk);
        handle.delivery = future;
      }),
    );

    void onRecorderEnded(Event _) {
      // Defer cleanup slightly to microtask so any queued dataavailable on the
      // same tick runs before finishStop marks stopFired.
      scheduleMicrotask(handle.finishStop);
    }

    localSubs.add(recorder.on['stop'].listen(onRecorderEnded));
    localSubs.add(recorder.on['error'].listen(onRecorderEnded));
    _subscriptions.addAll(localSubs);

    recorder.start();
    return handle;
  }

  MediaRecorder _createRecorder(MediaStream stream) {
    final mime = _selectedMimeType;
    if (mime != null) {
      try {
        return MediaRecorder(stream, {'mimeType': mime});
      } catch (_) {}
    }
    return MediaRecorder(stream);
  }

  void _rotateSegment(
    MediaStream stream,
    int token,
    Future<void> Function(Uint8List bytes) onChunk,
  ) {
    if (_disposed || !_isRecording || token != _sessionToken) return;

    final previous = _activeHandle;
    if (previous != null && previous.recorder.state == 'recording') {
      previous.recorder.stop();
    } else {
      previous?.finishStop();
    }

    final next = _startSegment(stream, token, onChunk);
    _activeHandle = next;
    _recorder = next.recorder;
  }

  Future<void> _deliverBlob(
    Blob blob,
    int token,
    Future<void> Function(Uint8List bytes) onChunk,
  ) async {
    try {
      final wavBytes = await _blobToValidWav(blob);
      if (_disposed || token != _sessionToken || wavBytes.isEmpty) return;
      await onChunk(wavBytes);
    } catch (error, stackTrace) {
      print('WebAudioRecorder: Error converting chunk to WAV: $error');
      if (!_disposed && token == _sessionToken && _pendingError == null) {
        _pendingError = error;
        _pendingStackTrace = stackTrace;
      }
    }
  }

  /// Detiene la grabación, espera la entrega del último fragmento y libera recursos.
  Future<void> stop() async {
    if (_disposed || !_isRecording) return;

    final token = _sessionToken;
    _isRecording = false;
    _segmentTimer?.cancel();
    _segmentTimer = null;

    final active = _activeHandle;
    _activeHandle = null;
    _recorder = null;

    if (active != null && active.recorder.state == 'recording') {
      active.recorder.stop();
    } else {
      active?.finishStop();
    }

    try {
      // Wait for stop/dataavailable events up to a few seconds so the last piece
      // registers its delivery even if browser events arrive asynchronously.
      final segments = List<_SegmentHandle>.from(_inFlightSegments);
      if (segments.isNotEmpty) {
        await Future.wait(
          segments.map(
            (s) => s.stopFired.future.timeout(
              _stopEventTimeout,
              onTimeout: s.finishStop,
            ),
          ),
        );
        final deliveries =
            segments.map((s) => s.delivery).whereType<Future<void>>().toList();
        if (deliveries.isNotEmpty) {
          await Future.wait(deliveries);
        }
      }
      _inFlightSegments.clear();
    } finally {
      _stopTracks(_stream);
      _stream = null;
    }

    if (_disposed || token != _sessionToken) return;

    final err = _pendingError;
    final st = _pendingStackTrace;
    _pendingError = null;
    _pendingStackTrace = null;
    if (err != null) {
      Error.throwWithStackTrace(err, st ?? StackTrace.current);
    }
  }

  void _resetSessionState() {
    _sessionToken++;
    _segmentTimer?.cancel();
    _segmentTimer = null;
    for (final s in _inFlightSegments) {
      s.finishStop();
    }
    _inFlightSegments.clear();
    _activeHandle = null;
    _recorder = null;
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
    _stopTracks(_stream);
    _stream = null;
    _pendingError = null;
    _pendingStackTrace = null;
  }

  void _stopTracks(MediaStream? stream) {
    if (stream == null) return;
    final List<MediaStreamTrack> tracks = stream.getTracks();
    for (var i = 0; i < tracks.length; i++) {
      js_util.callMethod<void>(tracks[i], 'stop', const []);
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _isRecording = false;
    _sessionToken++;
    _segmentTimer?.cancel();
    _segmentTimer = null;

    for (final s in _inFlightSegments) {
      if (s.recorder.state == 'recording') {
        try {
          s.recorder.stop();
        } catch (_) {}
      }
      s.finishStop();
    }
    _inFlightSegments.clear();
    _activeHandle = null;
    _recorder = null;

    _stopTracks(_stream);
    _stream = null;

    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();

    _audioContext?.close();
    _audioContext = null;
  }

  bool get isRecording => _isRecording;

  Future<Uint8List> _blobToValidWav(Blob blob) async {
    final buffer = await _readBlobAsBuffer(blob);
    if (buffer == null || buffer.lengthInBytes == 0) {
      return Uint8List(0);
    }

    final audioContext = await _ensureAudioContext();
    final audioBuffer = await audioContext.decodeAudioData(buffer);
    return _encodeAudioBufferToWav(audioBuffer);
  }

  Future<ByteBuffer?> _readBlobAsBuffer(Blob blob) {
    final reader = FileReader();
    final completer = Completer<ByteBuffer?>();

    reader.onError.listen((_) {
      completer.completeError(reader.error ?? 'Unknown FileReader error');
    });

    reader.onLoadEnd.listen((_) {
      final result = reader.result;
      if (result is ByteBuffer) {
        completer.complete(result);
      } else if (result is Uint8List) {
        completer.complete(result.buffer);
      } else {
        completer.complete(null);
      }
    });

    reader.readAsArrayBuffer(blob);
    return completer.future;
  }

  Future<web_audio.AudioContext> _ensureAudioContext() async {
    _audioContext ??= web_audio.AudioContext();
    if (_audioContext!.state == 'suspended') {
      await _audioContext!.resume();
    }
    return _audioContext!;
  }

  Uint8List _encodeAudioBufferToWav(web_audio.AudioBuffer buffer) {
    final int numChannels = buffer.numberOfChannels ?? 1;
    final int sampleRate = (buffer.sampleRate ?? 44100).round();
    final int sampleCount = buffer.length ?? 0;
    if (sampleCount <= 0) {
      return Uint8List(0);
    }
    const bitsPerSample = 16;
    final bytesPerSample = bitsPerSample ~/ 8;
    final int blockAlign = numChannels * bytesPerSample;
    final int byteRate = sampleRate * blockAlign;
    final int dataSize = sampleCount * blockAlign;
    final int totalSize = 44 + dataSize;
    final byteData = ByteData(totalSize);

    void writeString(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        byteData.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    writeString(0, 'RIFF');
    byteData.setUint32(4, totalSize - 8, Endian.little);
    writeString(8, 'WAVE');
    writeString(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little);
    byteData.setUint16(20, 1, Endian.little);
    byteData.setUint16(22, numChannels, Endian.little);
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, byteRate, Endian.little);
    byteData.setUint16(32, blockAlign, Endian.little);
    byteData.setUint16(34, bitsPerSample, Endian.little);
    writeString(36, 'data');
    byteData.setUint32(40, dataSize, Endian.little);

    final channelData = List<Float32List>.generate(
      numChannels,
      (i) => buffer.getChannelData(i),
      growable: false,
    );

    var offset = 44;
    for (int i = 0; i < sampleCount; i++) {
      for (int channel = 0; channel < numChannels; channel++) {
        final sample = (channelData[channel][i] * 32767.0)
            .clamp(-32768.0, 32767.0)
            .round();
        byteData.setInt16(offset, sample, Endian.little);
        offset += bytesPerSample;
      }
    }

    return byteData.buffer.asUint8List();
  }
}
