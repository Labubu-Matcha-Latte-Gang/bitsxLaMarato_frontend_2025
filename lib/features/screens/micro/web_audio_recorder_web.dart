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
  final clock = Stopwatch();
  bool isShortTail = false;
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
  // Chromium can write a header before its first decodable audio frame.
  static const Duration _shortTailLimit = Duration(milliseconds: 80);
  static const List<String> _preferredMimeTypes = [
    'audio/webm;codecs=opus',
    'audio/webm',
    'audio/ogg;codecs=opus',
    'audio/mpeg',
    'audio/mp4;codecs=mp4a.40.2',
    'audio/mp4',
    'audio/aac',
  ];

  MediaStream? _stream;
  String? _selectedMimeType;
  bool _isRecording = false;
  bool _stopping = false;
  bool _disposed = false;
  int _sessionToken = 0;
  web_audio.AudioContext? _audioContext;

  Timer? _segmentTimer;
  _SegmentHandle? _activeHandle;
  final List<_SegmentHandle> _inFlightSegments = [];
  Future<void> _decodeQueue = Future<void>.value();
  Object? _pendingError;
  StackTrace? _pendingStackTrace;

  /// Told of the first capture error of a recording, when it happens.
  void Function()? onError;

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
    if (_disposed || _isRecording || _stopping) return;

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
    try {
      _activeHandle = _startSegment(stream, token, onChunk);
    } catch (_) {
      _resetSessionState();
      rethrow;
    }
    _isRecording = true;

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

        final decoded = _decodeQueue.then<Uint8List?>((_) async {
          if (_disposed || token != _sessionToken) return null;
          try {
            return await _blobToValidWav(blob, token);
          } catch (error, stackTrace) {
            if (!handle.isShortTail) _recordError(token, error, stackTrace);
            return null;
          }
        });
        // Keep decode and callback invocation ordered without serializing uploads.
        _decodeQueue = decoded.then<void>((_) {});
        handle.delivery = decoded.then<void>((wavBytes) async {
          if (_disposed || token != _sessionToken || wavBytes == null) return;
          try {
            await onChunk(wavBytes);
          } catch (error, stackTrace) {
            _recordError(token, error, stackTrace);
          }
        });
      }),
    );

    void onRecorderEnded(Event _) {
      // Defer cleanup slightly to microtask so any queued dataavailable on the
      // same tick runs before finishStop marks stopFired.
      scheduleMicrotask(handle.finishStop);
    }

    localSubs.add(recorder.on['stop'].listen(onRecorderEnded));
    localSubs.add(recorder.on['error'].listen((_) {
      _recordError(token, StateError('MediaRecorder could not capture a piece'));
    }));

    try {
      recorder.start();
      handle.clock.start();
    } catch (_) {
      handle.finishStop();
      _inFlightSegments.remove(handle);
      rethrow;
    }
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
    try {
      if (previous != null) unawaited(_finishSegment(previous));
      _activeHandle = _startSegment(stream, token, onChunk);
    } catch (error, stackTrace) {
      _segmentTimer?.cancel();
      _recordError(token, error, stackTrace);
    }
  }

  Future<void> _finishSegment(_SegmentHandle segment) async {
    try {
      if (segment.recorder.state == 'recording') segment.recorder.stop();
      await segment.stopFired.future.timeout(
        _stopEventTimeout,
        onTimeout: segment.finishStop,
      );
      await segment.delivery;
    } catch (error, stackTrace) {
      _recordError(_sessionToken, error, stackTrace);
    } finally {
      segment.finishStop();
      _inFlightSegments.remove(segment);
    }
  }

  void _recordError(int token, Object error, [StackTrace? stackTrace]) {
    if (_disposed || token != _sessionToken || _pendingError != null) return;
    _pendingError = error;
    _pendingStackTrace = stackTrace ?? StackTrace.current;
    onError?.call();
  }

  /// Detiene la grabación, espera la entrega del último fragmento y libera recursos.
  Future<void> stop() async {
    if (_disposed || !_isRecording) return;

    final token = _sessionToken;
    _isRecording = false;
    _stopping = true;
    _segmentTimer?.cancel();
    _segmentTimer = null;

    final active = _activeHandle;
    _activeHandle = null;

    try {
      if (active != null) {
        active.isShortTail = active.clock.elapsed < _shortTailLimit;
      }
      final stopped = active == null ? null : _finishSegment(active);
      final segments = List<_SegmentHandle>.of(_inFlightSegments);
      for (final segment in segments) {
        if (segment == active) continue;
        await segment.stopFired.future.timeout(
          _stopEventTimeout,
          onTimeout: segment.finishStop,
        );
        await segment.delivery;
      }
      await stopped;
    } finally {
      _stopTracks(_stream);
      _stream = null;
      _stopping = false;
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
    _stopTracks(_stream);
    _stream = null;
    _pendingError = null;
    _pendingStackTrace = null;
    _decodeQueue = Future<void>.value();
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

    _stopTracks(_stream);
    _stream = null;


    _audioContext?.close();
    _audioContext = null;
  }

  bool get isRecording => _isRecording;

  Future<Uint8List?> _blobToValidWav(Blob blob, int token) async {
    final buffer = await _readBlobAsBuffer(blob);
    if (_disposed || token != _sessionToken) return null;
    if (buffer == null || buffer.lengthInBytes == 0) {
      throw StateError('Could not read the recorded piece');
    }

    final audioContext = await _ensureAudioContext();
    final audioBuffer = await audioContext.decodeAudioData(buffer);
    final wav = _encodeAudioBufferToWav(audioBuffer);
    if (wav.isEmpty) throw StateError('The recorded piece has no audio samples');
    return wav;
  }

  Future<ByteBuffer?> _readBlobAsBuffer(Blob blob) {
    final reader = FileReader();
    final completer = Completer<ByteBuffer?>();

    reader.onError.listen((_) {
      completer.completeError(reader.error ?? 'Unknown FileReader error');
    });

    reader.onLoad.listen((_) {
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
