import 'dart:async';
import 'dart:io' show File;

import 'package:flutter/foundation.dart' show ChangeNotifier, Uint8List, kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import '../../../../models/transcription_models.dart';
import '../../../../services/api_service.dart';
import '../../../../services/session_manager.dart';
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

  /// Told as soon as the browser can no longer capture the microphone.
  set onError(void Function()? listener);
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

  @override
  set onError(void Function()? listener) => _inner.onError = listener;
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
  static const int _minMobileChunkBytes = 1000;
  static const int _maxMp4BufferChunks = 5;
  static const Duration _mp4BufferFlushInterval = Duration(seconds: 3);
  static const int _minFirstMp4FlushBytes = 10 * 1024;

  static Future<String> _defaultTempDirPath() async =>
      (await getTemporaryDirectory()).path;

  static const String _recordAgain =
      'No s’ha pogut enregistrar la resposta. Torna-la a explicar.';
  static const String _maybeStored = 'No sabem si la resposta s’ha desat.';

  static String _defaultSessionId() => const Uuid().v4();


  final String questionId;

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
  // The cut under way on the phone, if any.
  Future<void>? _cut;
  final List<Uint8List> _mp4ChunkBuffer = [];
  String? _mp4Format;
  String? _mp4ContentType;
  Timer? _mp4BufferFlushTimer;
  bool _isNativeRecording = false;
  String? _currentChunkPath;
  String? _dirPath;
  String? _currentSessionId;
  int _nextChunkIndex = 0;
  // The id the answer is completed under, and the pieces stored under it.
  String? _answerId;
  int _arrived = 0;
  bool _partLost = false;
  int _activeUploads = 0;
  final List<Future<void>> _pendingChunkUploads = [];

  bool _disposed = false;
  // Stop was pressed: what is left is sent even if the page has gone.
  bool _finishing = false;
  bool get _dropped => _disposed && !_finishing;
  // Whose recording this is: nothing of it may be sent as anyone else.
  String? _account;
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
  final List<String> _failedFiles = [];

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

  /// A piece was refused for good, so the answer lacks that part.
  bool get partLost => _partLost;

  /// After a failure: whether [retry] has something to send again.
  bool get canResend => _retrySessionId != null;

  /// The pieces are gone from the server and no answer to the completion that
  /// took them arrived, so whether it was stored is not known.
  bool get unconfirmed =>
      _state == RecorderState.failed && _message == _maybeStored;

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
    _retrySessionId = null;
    _failedChunks.clear();
    _failedFiles.clear();
    _mp4BufferFlushTimer?.cancel();
    _mp4BufferFlushTimer = null;
    _mp4ChunkBuffer.clear();
    _mp4Format = null;
    _mp4ContentType = null;
    _isNativeRecording = false;
    _currentChunkPath = null;
    _activeUploads = 0;
    _currentSessionId = _createSessionId();
    _answerId = _currentSessionId;
    _account = SessionManager.account;
    _arrived = 0;
    _partLost = false;
    _nextChunkIndex = 0;
    _pendingChunkUploads.clear();

    if (_isWeb) {
      _webRecorder ??= _webRecorderFactory((maxChunkSeconds + 1) * 1000);

      _state = RecorderState.recording;
      _elapsed = Duration.zero;
      _notify();

      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_disposed || _state != RecorderState.recording) return;
        _elapsed += const Duration(seconds: 1);
        _notify();
      });

      _webRecorder!.onError = _onCaptureError;

      try {
        await _webRecorder!.start((Uint8List bytes) async {
          if (_dropped || _currentSessionId == null) return;

          final future = _sendWebChunk(bytes);
          _pendingChunkUploads.add(future);
          try {
            await future;
          } finally {
            _pendingChunkUploads.remove(future);
          }
        });
        // Stop was pressed while the permission question was open: the stop of
        // then found no microphone, so release the one just given.
        if (!_disposed && _state != RecorderState.recording) {
          await _webRecorder!.stop();
        }
      } catch (_) {
        if (_disposed) return;
        _timer?.cancel();
        _timer = null;
        _currentSessionId = null;
        _state = RecorderState.idle;
        _elapsed = Duration.zero;
        _message = "No s'ha pogut accedir al micròfon.";
        _notify();
      }
      return;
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
      (_) {
        if (_disposed || _currentSessionId == null || _cut != null) return;
        _cut = _cutPiece().whenComplete(() => _cut = null);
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

    await _finish();
  }

  // The recording cannot go on: say so now and keep what arrived.
  void _onCaptureError() {
    if (_disposed || _state != RecorderState.recording) return;
    _partLost = true;
    unawaited(_finish());
  }

  Future<void> _sendThrough(Future<void> Function() send) async {
    _finishing = true;
    try {
      await send();
    } finally {
      _finishing = false;
      if (_disposed) _release();
    }
  }

  Future<void> _finish() => _sendThrough(_stopAndSend);

  Future<void> _stopAndSend() async {
    _timer?.cancel();
    _timer = null;
    _chunkTimer?.cancel();
    _chunkTimer = null;

    _state = RecorderState.sending;
    _elapsed = Duration.zero;
    _message = null;
    _notify();

    if (_isWeb) {
      try {
        await _webRecorder?.stop();
      } catch (_) {
        _partLost = true;
      }

      if (_dropped) return;

      try {
        if (_pendingChunkUploads.isNotEmpty) {
          await Future.wait(List<Future<void>>.from(_pendingChunkUploads));
        }
      } catch (_) {}

      while (!_dropped && _mp4ChunkBuffer.isNotEmpty) {
        await _flushMp4Buffer();
      }

      if (_dropped) return;

      try {
        if (_pendingChunkUploads.isNotEmpty) {
          await Future.wait(List<Future<void>>.from(_pendingChunkUploads));
        }
      } catch (_) {}
    } else {
      // A cut under way ends first. Then the recorder stops before anything
      // is waited for: what is said after the press is not part of the answer.
      await _cut;

      if (_dropped) return;

      try {
        final future = _sendCurrentMobileChunk(restart: false);
        _pendingChunkUploads.add(future);
        await future;
        _pendingChunkUploads.remove(future);
      } catch (_) {
        // Errors are recorded inside _sendCurrentMobileChunk.
      }

      if (_dropped) return;

      try {
        if (_pendingChunkUploads.isNotEmpty) {
          await Future.wait(List<Future<void>>.from(_pendingChunkUploads));
        }
      } catch (_) {}
    }

    if (_dropped) return;

    await _completeTranscription();
  }

  @override
  Future<void> retry() async {
    if (_disposed || _state != RecorderState.failed) return;
    await _sendThrough(_resend);
  }

  Future<void> _resend() async {

    final sessionId = _retrySessionId;
    if (sessionId == null) {
      _state = RecorderState.idle;
      _message = _recordAgain;
      _notify();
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
          await _upload(remaining[i]);
        } on ApiException catch (e) {
          if (e.statusCode == 422) {
            if (remaining[i].sessionId == _answerId) _arrived++;
            // Duplicate (session_id, chunk_index): piece already stored when a
            // previous response was lost on the way; continue with the rest.
            continue;
          }
          _failedChunks.addAll(remaining.sublist(i));
          rethrow;
        } catch (e) {
          _failedChunks.addAll(remaining.sublist(i));
          rethrow;
        }
      }

      for (final path in _failedFiles) {
        try {
          await _fileStore.delete(path);
        } catch (_) {}
      }
      _failedFiles.clear();

      if (questionId.isEmpty) {
        throw StateError('Pregunta diària no carregada');
      }

      if (_arrived == 0) {
        _retrySessionId = null;
        _message = _recordAgain;
        _state = RecorderState.failed;
        return;
      }

      if (!await SessionManager.stillSignedInAs(_account)) {
        _state = RecorderState.failed;
        return;
      }
      final TranscriptionResponse response;
      try {
        response = await _apiClient.completeSession(
          TranscriptionCompleteRequest(
            sessionId: sessionId,
            questionId: questionId,
          ),
        );
      } on ApiException catch (e) {
        // 422: nothing in it to store. 404: nothing left under this id.
        if (e.statusCode != 422 && e.statusCode != 404) rethrow;
        if (_dropped) return;
        _retrySessionId = null;
        _message = e.statusCode == 422 ? _recordAgain : _maybeStored;
        _state = RecorderState.failed;
        return;
      }
      if (_dropped) return;

      _transcript = response.transcription ?? response.partialText ?? '';
      _state = RecorderState.done;
      _message = 'Resposta enregistrada amb èxit.';
      _retrySessionId = null;
    } catch (_) {
      if (_dropped) return;
      _hasUploadError = true;
      _state = RecorderState.failed;
      _message ??=
          "No s'ha pogut completar la transcripció, però pots continuar.";
    } finally {
      _isUploading = false;
      if (!_dropped) {
        _notify();
      }
    }
  }

  Future<void> _startNewMobileRecording() async {
    // Asked once: a cut then has only the stop and the start between pieces.
    final dirPath = _dirPath ??= await _tempDirPath();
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
    _isNativeRecording = true;
  }

  /// Ends a piece and starts the next at once, so that nothing said is lost;
  /// the file is read and sent only after that.
  Future<void> _cutPiece() async {
    String? filePath;
    try {
      filePath = await _recorder.stop() ?? _currentChunkPath;
      _isNativeRecording = false;
      _currentChunkPath = null;
      // Stop may have been pressed meanwhile: then nothing new is started.
      if (!_dropped && _state == RecorderState.recording) {
        await _startNewMobileRecording();
      }
    } catch (_) {
      // Of the recording that did not start there is no file.
      if (filePath != null) _currentChunkPath = null;
      _onCaptureError();
    }

    if (_dropped) {
      // The page left while the next recording was starting.
      if (_isNativeRecording) {
        try {
          await _recorder.stop();
        } catch (_) {}
      }
      return;
    }
    if (filePath == null) return;

    // The index is fixed here, at the cut, whichever upload ends first.
    final upload = _sendPiece(filePath, _nextChunkIndex++);
    _pendingChunkUploads.add(upload);
    unawaited(upload.whenComplete(() => _pendingChunkUploads.remove(upload)));
  }

  Future<void> _sendPiece(String filePath, int index) async {
    _activeUploads++;
    _isUploading = true;
    _notify();

    try {
      final bytes = await _readPiece(filePath);
      if (bytes == null || _dropped) return;
      if (bytes.length > _minMobileChunkBytes) {
        await _sendAudioInChunks(bytes, filePath, index: index);
      } else {
        await _fileStore.delete(filePath);
      }
    } catch (_) {
      if (_dropped) return;
      _hasUploadError = true;
      _message = "Error en enviar l'àudio. Torna-ho a provar.";
    } finally {
      _activeUploads--;
      _isUploading = _activeUploads > 0;
      _notify();
    }
  }

  /// A file that cannot be read is gone for good: sending again cannot bring it
  /// back, so the answer goes on and says that a part is missing.
  Future<List<int>?> _readPiece(String filePath) async {
    try {
      if (await _fileStore.exists(filePath)) {
        return await _fileStore.readBytes(filePath);
      }
    } catch (_) {}
    _partLost = true;
    return null;
  }

  Future<void> _sendCurrentMobileChunk({bool restart = false}) async {
    assert(!restart, 'The restart: true branch has no caller and is omitted.');
    if (_dropped || _currentSessionId == null) return;
    try {
      // Stop met the upload of a middle piece: nothing was recorded after it.
      if (!_isNativeRecording && _currentChunkPath == null) return;

      final path = _isNativeRecording ? await _recorder.stop() : null;
      _isNativeRecording = false;
      if (_dropped) return;

      final filePath = path ?? _currentChunkPath;
      _currentChunkPath = null;
      if (filePath == null) return;

      final bytes = await _readPiece(filePath);
      if (bytes != null) {
        if (bytes.length > _minMobileChunkBytes) {
          _isUploading = true;
          _notify();
          try {
            await _sendAudioInChunks(bytes, filePath);
          } finally {
            _isUploading = _activeUploads > 0;
            if (!_dropped) _notify();
          }
        } else {
          try {
            await _fileStore.delete(filePath);
          } catch (_) {}
        }
      }
    } catch (_) {
      if (_dropped) return;
      _hasUploadError = true;
      _message = "Error en enviar l'àudio. Torna-ho a provar.";
    }
  }

  /// Sends one piece. A refusal that sending again cannot change is not an
  /// error to retry: the answer goes on without that piece.
  Future<void> _upload(TranscriptionChunkRequest request) async {
    if (!await SessionManager.stillSignedInAs(_account)) return;
    try {
      await _apiClient.uploadChunk(request);
    } on ApiException catch (e) {
      if (!const {400, 413, 415}.contains(e.statusCode)) rethrow;
      _partLost = true;
      return;
    }
    if (request.sessionId == _answerId) _arrived++;
  }

  Future<void> _sendAudioInChunks(
    List<int> audioBytes,
    String filePath, {
    int? index,
  }) async {
    if (audioBytes.length <= _maxMobileChunkSizeBytes) {
      final chunkIndex = index ?? _nextChunkIndex++;
      final chunkRequest = TranscriptionChunkRequest(
        sessionId: _currentSessionId!,
        chunkIndex: chunkIndex,
        audioBytes: audioBytes,
        filename: 'chunk_$chunkIndex.webm',
        contentType: 'audio/webm',
      );
      try {
        await _upload(chunkRequest);
      } catch (e) {
        _failedChunks.add(chunkRequest);
        _failedFiles.add(filePath);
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
          await _upload(pending[i]);
        } catch (e) {
          _failedChunks.addAll(pending.sublist(i));
          _failedFiles.add(filePath);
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
    if (_dropped || sessionId == null) return;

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

      if (_arrived == 0) {
        _message = _recordAgain;
        return;
      }

      if (!await SessionManager.stillSignedInAs(_account)) return;
      final response = await _apiClient.completeSession(
        TranscriptionCompleteRequest(
          sessionId: sessionId,
          questionId: questionId,
        ),
      );
      if (_dropped) return;

      _transcript = response.transcription ?? response.partialText ?? '';
      success = true;
    } catch (e) {
      if (_dropped) return;
      // Silence, nothing understandable: sending it again changes nothing.
      if (e is ApiException && e.statusCode == 422) {
        _retrySessionId = null;
        _message = _recordAgain;
      } else {
        _hasUploadError = true;
        _retrySessionId = sessionId;
        _message =
            "No s'ha pogut completar la transcripció, però pots continuar.";
      }
    } finally {
      _isUploading = false;
      _currentSessionId = null;
      _nextChunkIndex = 0;
      _mp4BufferFlushTimer?.cancel();
      _mp4BufferFlushTimer = null;
      _mp4ChunkBuffer.clear();
      _mp4Format = null;
      _mp4ContentType = null;
      if (!_dropped) {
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

  Future<void> _sendWebChunk(Uint8List bytes) async {
    if (_dropped || _currentSessionId == null) return;

    try {
      var detectedFormat = 'wav';
      var contentType = 'audio/wav';

      if (bytes.length > 4) {
        if (bytes.length > 12 &&
            bytes[0] == 0x52 &&
            bytes[1] == 0x49 &&
            bytes[2] == 0x46 &&
            bytes[3] == 0x46 &&
            bytes[8] == 0x57 &&
            bytes[9] == 0x41 &&
            bytes[10] == 0x56 &&
            bytes[11] == 0x45) {
          detectedFormat = 'wav';
          contentType = 'audio/wav';
        } else if (bytes[0] == 0x1A &&
            bytes[1] == 0x45 &&
            bytes[2] == 0xDF &&
            bytes[3] == 0xA3) {
          detectedFormat = 'webm';
          contentType = 'audio/webm';
        } else if ((bytes[0] == 0xFF && (bytes[1] & 0xE0) == 0xE0) ||
            (bytes.length > 3 &&
                bytes[0] == 0x49 &&
                bytes[1] == 0x44 &&
                bytes[2] == 0x33)) {
          detectedFormat = 'mp3';
          contentType = 'audio/mpeg';
        } else if (bytes.length > 8 &&
            bytes[4] == 0x66 &&
            bytes[5] == 0x74 &&
            bytes[6] == 0x79 &&
            bytes[7] == 0x70) {
          detectedFormat = 'm4a';
          contentType = 'audio/mp4';
        } else if (bytes.length > 4 &&
            bytes[0] == 0x4F &&
            bytes[1] == 0x67 &&
            bytes[2] == 0x67 &&
            bytes[3] == 0x53) {
          detectedFormat = 'ogg';
          contentType = 'audio/ogg';
        }
      }

      if (detectedFormat == 'webm') {
        await _sendChunkDirect(bytes, 'webm', 'audio/webm');
      } else if (detectedFormat == 'mp3' || detectedFormat == 'm4a') {
        await _handleMp4Chunk(bytes, detectedFormat, contentType);
      } else {
        await _sendChunkDirect(bytes, detectedFormat, contentType);
      }
    } catch (_) {
      if (_dropped) return;
      _hasUploadError = true;
      _message = "Error en enviar l'àudio. Torna-ho a provar.";
      _notify();
    }
  }

  Future<void> _handleMp4Chunk(
    Uint8List bytes,
    String format,
    String contentType,
  ) async {
    _mp4ChunkBuffer.add(bytes);
    _mp4Format = format;
    _mp4ContentType = contentType;
    _mp4BufferFlushTimer?.cancel();

    final combinedSize =
        _mp4ChunkBuffer.fold<int>(0, (sum, chunk) => sum + chunk.length);
    final shouldFlushNow = _mp4ChunkBuffer.length >= 2 ||
        combinedSize >= _minFirstMp4FlushBytes ||
        _mp4ChunkBuffer.length >= _maxMp4BufferChunks;

    if (shouldFlushNow) {
      await _flushMp4Buffer(format, contentType);
    } else {
      _mp4BufferFlushTimer = Timer(_mp4BufferFlushInterval, () {
        if (_dropped || _currentSessionId == null) return;
        final size =
            _mp4ChunkBuffer.fold<int>(0, (sum, chunk) => sum + chunk.length);
        final canFlush = _mp4ChunkBuffer.length >= 2 ||
            size >= _minFirstMp4FlushBytes ||
            _mp4ChunkBuffer.length >= _maxMp4BufferChunks;
        if (canFlush) {
          _triggerScheduledMp4Flush(format, contentType);
        } else {
          _mp4BufferFlushTimer = Timer(_mp4BufferFlushInterval, () {
            if (_dropped || _currentSessionId == null) return;
            final size2 = _mp4ChunkBuffer.fold<int>(
                0, (sum, chunk) => sum + chunk.length);
            final canFlush2 = _mp4ChunkBuffer.length >= 2 ||
                size2 >= _minFirstMp4FlushBytes ||
                _mp4ChunkBuffer.length >= _maxMp4BufferChunks;
            if (canFlush2) {
              _triggerScheduledMp4Flush(format, contentType);
            } else {
              _mp4BufferFlushTimer = Timer(_mp4BufferFlushInterval, () {
                _triggerScheduledMp4Flush(format, contentType);
              });
            }
          });
        }
      });
    }
  }

  void _triggerScheduledMp4Flush(String format, String contentType) {
    if (_dropped || _currentSessionId == null) return;
    final future = _flushMp4Buffer(format, contentType);
    _pendingChunkUploads.add(future);
    unawaited(future.whenComplete(() => _pendingChunkUploads.remove(future)));
  }

  Future<void> _flushMp4Buffer([String? format, String? contentType]) async {
    final resolvedFormat = format ?? _mp4Format;
    final resolvedContentType = contentType ?? _mp4ContentType;
    if (_dropped ||
        _mp4ChunkBuffer.isEmpty ||
        _currentSessionId == null ||
        resolvedFormat == null ||
        resolvedContentType == null) {
      return;
    }

    _mp4BufferFlushTimer?.cancel();
    _mp4BufferFlushTimer = null;

    // Take buffered bytes and clear before awaiting so pieces arriving mid-upload
    // are kept for the next flush and failures do not remain in both lists.
    final chunks = List<Uint8List>.from(_mp4ChunkBuffer);
    _mp4ChunkBuffer.clear();
    _mp4Format = null;
    _mp4ContentType = null;

    final totalSize = chunks.fold<int>(0, (sum, chunk) => sum + chunk.length);
    final combinedChunk = Uint8List(totalSize);

    var offset = 0;
    for (final chunk in chunks) {
      combinedChunk.setRange(offset, offset + chunk.length, chunk);
      offset += chunk.length;
    }

    try {
      await _sendChunkDirect(
        combinedChunk,
        resolvedFormat,
        resolvedContentType,
      );
    } catch (_) {
      if (_dropped) return;
      _hasUploadError = true;
      _message = "Error en enviar l'àudio MP4. Torna-ho a provar.";
    }
  }

  Future<void> _sendChunkDirect(
    Uint8List bytes,
    String format,
    String contentType,
  ) async {
    if (_dropped || _currentSessionId == null) return;

    _activeUploads++;
    _isUploading = true;
    _notify();

    // Reserve index before awaiting upload so concurrent or retried chunks
    // never collide on the same (session_id, chunk_index).
    final chunkIndex = _nextChunkIndex;
    _nextChunkIndex += 1;

    final chunkRequest = TranscriptionChunkRequest(
      sessionId: _currentSessionId!,
      chunkIndex: chunkIndex,
      audioBytes: bytes,
      filename: 'chunk_$chunkIndex.$format',
      contentType: contentType,
    );

    try {
      await _upload(chunkRequest);
      if (_dropped) return;
    } catch (_) {
      if (!_dropped) {
        _failedChunks.add(chunkRequest);
      }
      rethrow;
    } finally {
      _activeUploads = (_activeUploads - 1).clamp(0, 1 << 30);
      if (!_dropped) {
        _isUploading = _activeUploads > 0;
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
    if (!_finishing) _release();
    super.dispose();
  }

  void _release() {
    _timer?.cancel();
    _timer = null;
    _chunkTimer?.cancel();
    _chunkTimer = null;
    _mp4BufferFlushTimer?.cancel();
    _mp4BufferFlushTimer = null;
    _mp4ChunkBuffer.clear();
    _mp4Format = null;
    _mp4ContentType = null;
    _isNativeRecording = false;
    if (!_isWeb) {
      try {
        _nativeRecorder?.dispose();
      } catch (_) {}
    } else {
      try {
        _webRecorder?.dispose();
      } catch (_) {}
    }
  }
}
