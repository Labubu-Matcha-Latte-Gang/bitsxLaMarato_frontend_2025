import 'dart:async';
import 'dart:io' show File;

import 'package:flutter/foundation.dart' show ChangeNotifier, Uint8List, kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import '../../../../models/transcription_models.dart';
import '../../../../services/api_service.dart';
import '../../micro/web_audio_recorder.dart';

/// Lifecycle states shared by real and demo voice recorders.
enum RecorderState { idle, denied, recording, sending, done, failed }

/// Common interface listened to by patient voice recording views.
abstract class VoiceRecorder extends ChangeNotifier {
  RecorderState get state;
  Duration get elapsed;
  String? get transcript;
  String? get message;
  bool get isUploading;
  bool get hasReachedMinimumDuration;

  Future<void> start();
  Future<void> stop();
  Future<void> retry();
}

/// Thin seam over `package:record` so unit tests do not load platform channels.
abstract class NativeAudioRecorder {
  Future<bool> hasPermission();
  Future<void> start(RecordConfig config, {required String path});
  Future<String?> stop();
  Future<void> dispose();
}

class _PluginNativeAudioRecorder implements NativeAudioRecorder {
  final AudioRecorder _recorder = AudioRecorder();

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<void> start(RecordConfig config, {required String path}) =>
      _recorder.start(config, path: path);

  @override
  Future<String?> stop() => _recorder.stop();

  @override
  Future<void> dispose() => _recorder.dispose();
}

/// Thin seam over [WebAudioRecorder] so tests can feed synthetic byte chunks.
abstract class WebAudioRecorderClient {
  Future<bool> ensurePermission();
  Future<void> start(Future<void> Function(Uint8List bytes) onChunk);
  Future<void> stop();
  void dispose();
}

class _PluginWebAudioRecorderClient implements WebAudioRecorderClient {
  _PluginWebAudioRecorderClient(int chunkMillis)
      : _inner = WebAudioRecorder(chunkMillis: chunkMillis);

  final WebAudioRecorder _inner;

  @override
  Future<bool> ensurePermission() => _inner.ensurePermission();

  @override
  Future<void> start(Future<void> Function(Uint8List bytes) onChunk) =>
      _inner.start(onChunk);

  @override
  Future<void> stop() => _inner.stop();

  @override
  void dispose() => _inner.dispose();
}

typedef WebRecorderFactory = WebAudioRecorderClient Function(int chunkMillis);

/// Seam over transcription endpoints in [ApiService] for deterministic tests.
abstract class TranscriptionClient {
  Future<TranscriptionResponse> uploadChunk(TranscriptionChunkRequest request);
  Future<TranscriptionResponse> completeSession(
    TranscriptionCompleteRequest request,
  );
}

class _ApiServiceTranscriptionClient implements TranscriptionClient {
  const _ApiServiceTranscriptionClient();

  @override
  Future<TranscriptionResponse> uploadChunk(TranscriptionChunkRequest request) =>
      ApiService.uploadTranscriptionChunk(request);

  @override
  Future<TranscriptionResponse> completeSession(
    TranscriptionCompleteRequest request,
  ) =>
      ApiService.completeTranscriptionSession(request);
}

/// Seam over temporary audio file access so unit tests can run under `fakeAsync`.
abstract class AudioFileStore {
  Future<bool> exists(String path);
  Future<List<int>> readBytes(String path);
  Future<void> delete(String path);
}

class _IoAudioFileStore implements AudioFileStore {
  const _IoAudioFileStore();

  @override
  Future<bool> exists(String path) => File(path).exists();

  @override
  Future<List<int>> readBytes(String path) => File(path).readAsBytes();

  @override
  Future<void> delete(String path) async {
    await File(path).delete();
  }
}

/// Capture and upload controller extracted from `mic.dart` without UI widgets.
class RecorderController extends ChangeNotifier implements VoiceRecorder {
  RecorderController({
    required this.questionId,
    this.oneSession = false,
    bool isWeb = kIsWeb,
    NativeAudioRecorder? nativeRecorder,
    WebRecorderFactory? webRecorderFactory,
    TranscriptionClient? apiClient,
    AudioFileStore? fileStore,
    Future<String> Function()? tempDirPath,
    String Function()? createSessionId,
    DateTime Function()? now,
  })  : _isWeb = isWeb,
        _nativeRecorder = nativeRecorder,
        _webRecorderFactory =
            webRecorderFactory ?? ((ms) => _PluginWebAudioRecorderClient(ms)),
        _apiClient = apiClient ?? const _ApiServiceTranscriptionClient(),
        _fileStore = fileStore ?? const _IoAudioFileStore(),
        _tempDirPath = tempDirPath ?? _defaultTempDirPath,
        _createSessionId = createSessionId ?? _defaultSessionId,
        _now = now ?? DateTime.now;

  static const int maxChunkSeconds = 5;
  static const int minRecordingSeconds = 10;
  static const int _maxMobileChunkSizeBytes = 10 * 1024 * 1024;
  static const int _minMobileMiddleChunkBytes = 1000;

  static Future<String> _defaultTempDirPath() async =>
      (await getTemporaryDirectory()).path;

  static String _defaultSessionId() => const Uuid().v4();

  final String questionId;

  /// False keeps daily `mic.dart` middle-chunk re-keying; true uses one session.
  final bool oneSession;
  final bool _isWeb;
  NativeAudioRecorder? _nativeRecorder;
  NativeAudioRecorder get _recorder =>
      _nativeRecorder ??= _PluginNativeAudioRecorder();
  final WebRecorderFactory _webRecorderFactory;
  final TranscriptionClient _apiClient;
  final AudioFileStore _fileStore;
  final Future<String> Function() _tempDirPath;
  final String Function() _createSessionId;
  final DateTime Function() _now;

  WebAudioRecorderClient? _webRecorder;
  Timer? _timer;
  Timer? _chunkTimer;
  String? _currentChunkPath;
  String? _currentSessionId;
  int _nextChunkIndex = 0;
  int _consecutiveErrors = 0;
  final List<Future<void>> _pendingChunkUploads = [];

  bool _disposed = false;
  bool _hasMicPermission = false;
  bool _isUploading = false;
  bool _hasUploadError = false;
  RecorderState _state = RecorderState.idle;
  Duration _elapsed = Duration.zero;
  String? _transcript;
  String? _message;

  // Saved on failure so retry() can re-upload failed pieces and/or complete.
  String? _retrySessionId;
  final List<TranscriptionChunkRequest> _failedChunks = [];
  String? _failedChunkFilePath;

  @override
  RecorderState get state => _state;

  @override
  Duration get elapsed => _elapsed;

  @override
  String? get transcript => _transcript;

  @override
  String? get message => _message;

  @override
  bool get isUploading => _isUploading;

  @override
  bool get hasReachedMinimumDuration =>
      _elapsed.inSeconds >= minRecordingSeconds;

  /// Silently checks microphone permission on non-web targets ahead of start.
  Future<void> prefetchPermission() async {
    if (_isWeb || _disposed) return;
    try {
      final granted = await _recorder.hasPermission();
      if (!_disposed) {
        _hasMicPermission = granted;
        _notify();
      }
    } catch (_) {
      // Ignore silent precheck errors just like mic.dart:126.
    }
  }

  Future<bool> _requestMicPermission({bool showToast = true}) async {
    if (_disposed) return false;

    bool granted = false;
    String? errorMsg;
    try {
      if (_isWeb) {
        _webRecorder ??= _webRecorderFactory((maxChunkSeconds + 1) * 1000);
        granted = await _webRecorder!.ensurePermission();
      } else {
        granted = await _recorder.hasPermission();
      }
    } catch (_) {
      if (showToast) {
        errorMsg =
            'No hem pogut demanar el micròfon. Revisa els permisos del sistema.';
      }
    } finally {
      if (!_disposed) {
        _hasMicPermission = granted;
      }
    }

    if (_disposed) return false;

    if (!granted) {
      _state = RecorderState.denied;
      if (errorMsg != null) {
        _message = errorMsg;
      } else if (showToast) {
        _message = 'Cal autoritzar el micròfon per continuar.';
      }
      _notify();
    } else {
      _notify();
    }

    return granted;
  }

  Future<bool> _ensureMicPermission() async {
    if (_hasMicPermission) return true;
    return _requestMicPermission();
  }

  @override
  Future<void> start() async {
    if (_disposed ||
        _state == RecorderState.recording ||
        _state == RecorderState.sending) {
      return;
    }

    final permitted = await _ensureMicPermission();
    if (_disposed || !permitted) return;

    _message = null;
    _transcript = null;
    _hasUploadError = false;
    _consecutiveErrors = 0;
    _retrySessionId = null;
    _failedChunks.clear();
    _failedChunkFilePath = null;
    _currentSessionId = _createSessionId();
    _nextChunkIndex = 0;
    _pendingChunkUploads.clear();

    if (_isWeb) {
      throw UnimplementedError('Web recording path moves in T18b.');
    }

    final hasPermission = await _recorder.hasPermission();
    if (_disposed) return;
    if (!hasPermission) {
      _state = RecorderState.denied;
      _message = "No s'ha pogut accedir al micròfon.";
      _currentSessionId = null;
      _notify();
      return;
    }

    try {
      await _startNewMobileRecording();
    } catch (_) {
      if (_disposed) return;
      _state = RecorderState.idle;
      _message = "No s'ha pogut iniciar la gravació.";
      _currentSessionId = null;
      _notify();
      return;
    }

    if (_disposed) {
      try {
        await _recorder.stop();
      } catch (_) {}
      return;
    }

    _state = RecorderState.recording;
    _elapsed = Duration.zero;
    _notify();

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed || _state != RecorderState.recording) return;
      _elapsed += const Duration(seconds: 1);
      _notify();
    });

    _chunkTimer?.cancel();
    _chunkTimer = Timer.periodic(
      const Duration(seconds: maxChunkSeconds),
      (_) async {
        if (_disposed || _currentSessionId == null || _isUploading) return;
        final future = _sendCurrentMobileChunkSimple();
        _pendingChunkUploads.add(future);
        unawaited(future.whenComplete(() => _pendingChunkUploads.remove(future)));
      },
    );
  }

  @override
  Future<void> stop() async {
    if (_disposed || _state != RecorderState.recording) return;

    if (!hasReachedMinimumDuration) {
      _message =
          'Necessites gravar almenys $minRecordingSeconds segons abans de poder aturar-te.';
      _notify();
      return;
    }

    _timer?.cancel();
    _timer = null;
    _chunkTimer?.cancel();
    _chunkTimer = null;

    if (_isWeb) {
      throw UnimplementedError('Web recording path moves in T18b.');
    }

    _state = RecorderState.sending;
    _elapsed = Duration.zero;
    _message = null;
    _notify();

    try {
      final future = _sendCurrentMobileChunk(restart: false);
      _pendingChunkUploads.add(future);
      await future;
      _pendingChunkUploads.remove(future);
    } catch (_) {
      // Errors are recorded inside _sendCurrentMobileChunk.
    }

    if (_disposed) return;

    try {
      if (_pendingChunkUploads.isNotEmpty) {
        await Future.wait(List<Future<void>>.from(_pendingChunkUploads));
      }
    } catch (_) {}

    if (_disposed) return;

    await _completeTranscription();
  }

  @override
  Future<void> retry() async {
    if (_disposed ||
        _state == RecorderState.recording ||
        _state == RecorderState.sending) {
      return;
    }

    final sessionId = _retrySessionId;
    if (sessionId == null) {
      await start();
      return;
    }

    _state = RecorderState.sending;
    _message = null;
    _hasUploadError = false;
    _isUploading = true;
    _notify();

    try {
      final remaining = List<TranscriptionChunkRequest>.from(_failedChunks);
      _failedChunks.clear();
      for (var i = 0; i < remaining.length; i++) {
        try {
          await _apiClient.uploadChunk(remaining[i]);
        } catch (e) {
          _failedChunks.addAll(remaining.sublist(i));
          rethrow;
        }
      }

      if (_failedChunkFilePath != null) {
        try {
          await _fileStore.delete(_failedChunkFilePath!);
        } catch (_) {}
        _failedChunkFilePath = null;
      }

      if (questionId.isEmpty) {
        throw StateError('Pregunta diària no carregada');
      }

      final response = await _apiClient.completeSession(
        TranscriptionCompleteRequest(
          sessionId: sessionId,
          questionId: questionId,
        ),
      );
      if (_disposed) return;

      _transcript = response.transcription ?? response.partialText ?? '';
      _state = RecorderState.done;
      _message = 'Resposta enregistrada amb èxit.';
      _retrySessionId = null;
    } catch (_) {
      if (_disposed) return;
      _hasUploadError = true;
      _state = RecorderState.failed;
      _message ??=
          "No s'ha pogut completar la transcripció, però pots continuar.";
    } finally {
      _isUploading = false;
      if (!_disposed) {
        _notify();
      }
    }
  }

  Future<void> _startNewMobileRecording() async {
    final dirPath = await _tempDirPath();
    final filePath = '$dirPath/chunk_${_now().millisecondsSinceEpoch}.webm';
    _currentChunkPath = filePath;

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.opus,
        bitRate: 128000,
        sampleRate: 48000,
      ),
      path: filePath,
    );
  }

  Future<void> _sendCurrentMobileChunkSimple() async {
    if (_disposed || _currentSessionId == null || _isUploading) return;

    _isUploading = true;
    _notify();

    TranscriptionChunkRequest? attemptedRequest;
    try {
      final path = await _recorder.stop();
      if (_disposed) return;

      final filePath = path ?? _currentChunkPath;
      if (filePath != null) {
        if (await _fileStore.exists(filePath)) {
          final bytes = await _fileStore.readBytes(filePath);
          if (bytes.isNotEmpty && bytes.length > _minMobileMiddleChunkBytes) {
            final uploadSessionId = _nextChunkIndex == 0
                ? _currentSessionId!
                : (oneSession ? _currentSessionId! : _createSessionId());
            final chunkIndex = oneSession ? _nextChunkIndex : 0;

            final chunkRequest = TranscriptionChunkRequest(
              sessionId: uploadSessionId,
              chunkIndex: chunkIndex,
              audioBytes: bytes,
              filename: 'chunk_$_nextChunkIndex.webm',
              contentType: 'audio/webm',
            );
            attemptedRequest = chunkRequest;

            await _apiClient.uploadChunk(chunkRequest);
            attemptedRequest = null;
            if (_disposed) return;

            _consecutiveErrors = 0;
            _nextChunkIndex += 1;

            try {
              await _fileStore.delete(filePath);
            } catch (_) {}
          }
        }
      }

      if (!_disposed &&
          _state == RecorderState.recording &&
          _currentSessionId != null) {
        await _startNewMobileRecording();
      }
    } catch (_) {
      if (_disposed) return;
      _consecutiveErrors++;
      _hasUploadError = true;
      _message = "Error en enviar l'àudio. Torna-ho a provar.";
      if (attemptedRequest != null) {
        _failedChunks.add(attemptedRequest);
      }

      if (_consecutiveErrors >= 3) {
        _currentSessionId = _createSessionId();
        _nextChunkIndex = 0;
        _consecutiveErrors = 0;
        _failedChunks.clear();
      }

      if (_state == RecorderState.recording && _currentSessionId != null) {
        try {
          await _startNewMobileRecording();
        } catch (_) {}
      }
    } finally {
      if (!_disposed) {
        _isUploading = false;
        _notify();
      }
    }
  }

  Future<void> _sendCurrentMobileChunk({bool restart = false}) async {
    assert(!restart, 'The restart: true branch has no caller and is omitted.');
    if (_disposed || _currentSessionId == null) return;

    try {
      final path = await _recorder.stop();
      if (_disposed) return;

      final filePath = path ?? _currentChunkPath;
      if (filePath == null) return;

      if (await _fileStore.exists(filePath)) {
        final bytes = await _fileStore.readBytes(filePath);
        if (bytes.isNotEmpty) {
          _isUploading = true;
          _notify();
          try {
            await _sendAudioInChunks(bytes, filePath);
          } finally {
            _isUploading = false;
            if (!_disposed) _notify();
          }
        } else {
          try {
            await _fileStore.delete(filePath);
          } catch (_) {}
        }
      }
    } catch (_) {
      if (_disposed) return;
      _hasUploadError = true;
      _message = "Error en enviar l'àudio. Torna-ho a provar.";
    }
  }

  Future<void> _sendAudioInChunks(
    List<int> audioBytes,
    String filePath,
  ) async {
    if (audioBytes.length <= _maxMobileChunkSizeBytes) {
      final chunkRequest = TranscriptionChunkRequest(
        sessionId: _currentSessionId!,
        chunkIndex: _nextChunkIndex,
        audioBytes: audioBytes,
        filename: 'chunk_$_nextChunkIndex.webm',
        contentType: 'audio/webm',
      );
      _nextChunkIndex += 1;
      try {
        await _apiClient.uploadChunk(chunkRequest);
      } catch (e) {
        _failedChunks.add(chunkRequest);
        _failedChunkFilePath = filePath;
        rethrow;
      }
    } else {
      final pending = <TranscriptionChunkRequest>[];
      var offset = 0;
      while (offset < audioBytes.length) {
        final end = (offset + _maxMobileChunkSizeBytes) < audioBytes.length
            ? (offset + _maxMobileChunkSizeBytes)
            : audioBytes.length;
        pending.add(
          TranscriptionChunkRequest(
            sessionId: _currentSessionId!,
            chunkIndex: _nextChunkIndex,
            audioBytes: audioBytes.sublist(offset, end),
            filename: 'chunk_$_nextChunkIndex.webm',
            contentType: 'audio/webm',
          ),
        );
        _nextChunkIndex += 1;
        offset = end;
      }
      for (var i = 0; i < pending.length; i++) {
        try {
          await _apiClient.uploadChunk(pending[i]);
        } catch (e) {
          _failedChunks.addAll(pending.sublist(i));
          _failedChunkFilePath = filePath;
          rethrow;
        }
      }
    }

    try {
      await _fileStore.delete(filePath);
    } catch (_) {}
  }

  Future<void> _completeTranscription() async {
    final sessionId = _currentSessionId;
    if (_disposed || sessionId == null) return;

    var success = false;
    try {
      _isUploading = true;
      _notify();

      if (questionId.isEmpty) {
        throw StateError('Pregunta diària no carregada');
      }

      if (_hasUploadError) {
        _retrySessionId = sessionId;
        return;
      }

      final response = await _apiClient.completeSession(
        TranscriptionCompleteRequest(
          sessionId: sessionId,
          questionId: questionId,
        ),
      );
      if (_disposed) return;

      _transcript = response.transcription ?? response.partialText ?? '';
      success = true;
    } catch (_) {
      if (_disposed) return;
      _hasUploadError = true;
      _retrySessionId = sessionId;
      _message =
          "No s'ha pogut completar la transcripció, però pots continuar.";
    } finally {
      _isUploading = false;
      _currentSessionId = null;
      _nextChunkIndex = 0;
      if (!_disposed) {
        if (success && !_hasUploadError) {
          _state = RecorderState.done;
          _message = 'Resposta enregistrada amb èxit.';
        } else {
          _state = RecorderState.failed;
          _message ??= "Error en enviar l'àudio. Torna-ho a provar.";
        }
        _notify();
      }
    }
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _chunkTimer?.cancel();
    _chunkTimer = null;
    if (!_isWeb) {
      try {
        _nativeRecorder?.dispose();
      } catch (_) {}
    } else {
      try {
        _webRecorder?.dispose();
      } catch (_) {}
    }
    super.dispose();
  }
}
