import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bitsxlamarato_frontend_2025/features/screens/patient/recorder/demo_recorder.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/patient/recorder/recorder_controller.dart';
import 'package:bitsxlamarato_frontend_2025/models/transcription_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter_test/flutter_test.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:record/record.dart';

import '../utils/test_secure_storage.dart';

class _MemoryAudioFileStore implements AudioFileStore {
  final Map<String, Uint8List> files = {};
  bool failNextRead = false;

  @override
  Future<bool> exists(String path) async => files.containsKey(path);

  @override
  Future<List<int>> readBytes(String path) async {
    if (failNextRead) {
      failNextRead = false;
      throw StateError('unreadable file');
    }
    return files[path]!;
  }

  @override
  Future<void> delete(String path) async {
    files.remove(path);
  }
}

class _FakeNativeRecorder implements NativeAudioRecorder {
  _FakeNativeRecorder({this.fileStore, this.tempDir});

  final _MemoryAudioFileStore? fileStore;
  final Directory? tempDir;
  bool granted = true;
  bool throwOnPermission = false;
  bool throwOnStart = false;
  int hasPermissionCalls = 0;
  int startCalls = 0;
  int stopCalls = 0;
  int disposeCalls = 0;
  String? currentPath;
  int nextFileSizeBytes = 1500;
  Completer<bool>? permissionCompleter;
  bool recording = false;
  Completer<void>? startGate;
  Completer<void>? stopGate;
  // 'start', 'stop' and the file and upload events, in the order they happen.
  List<String> events = [];

  @override
  Future<bool> hasPermission() async {
    hasPermissionCalls++;
    if (throwOnPermission) {
      throw StateError('permission error');
    }
    if (permissionCompleter != null) {
      return permissionCompleter!.future;
    }
    return granted;
  }

  @override
  Future<void> start(RecordConfig config, {required String path}) async {
    startCalls++;
    events.add('start');
    if (throwOnStart) {
      throw StateError('start error');
    }
    await startGate?.future;
    recording = true;
    currentPath = path;
  }

  @override
  Future<String?> stop() async {
    stopCalls++;
    events.add('stop');
    await stopGate?.future;
    recording = false;
    final path = currentPath;
    if (path != null && nextFileSizeBytes > 0) {
      final bytes = Uint8List(nextFileSizeBytes);
      if (fileStore != null) {
        fileStore!.files[path] = bytes;
      } else {
        final file = File(path);
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes);
      }
    }
    return path;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

class _RecordedUpload {
  _RecordedUpload(this.request);
  final TranscriptionChunkRequest request;
}

class _FakeApiClient implements TranscriptionClient {
  final List<_RecordedUpload> uploads = [];
  final List<TranscriptionChunkRequest> attemptedUploads = [];
  final Set<String> storedKeys = {};
  final List<TranscriptionCompleteRequest> completions = [];
  final List<String> eventOrder = [];

  bool failNextUpload = false;
  bool failAllUploads = false;
  bool failNextComplete = false;
  bool dropResponseNextUpload = false;
  Completer<void>? uploadGate;
  // Holds only the next upload.
  Completer<void>? holdNext;
  Completer<void>? completeGate;
  int? refuseStatus;
  int? completeStatus;
  String responseTranscript = 'Transcripció de prova.';

  @override
  Future<TranscriptionResponse> uploadChunk(
    TranscriptionChunkRequest request,
  ) async {
    final key = '${request.sessionId}/${request.chunkIndex}';
    attemptedUploads.add(request);
    eventOrder.add('upload:$key');
    final held = holdNext;
    holdNext = null;
    await held?.future;
    if (uploadGate != null) {
      await uploadGate!.future;
    }
    if (failAllUploads || failNextUpload) {
      failNextUpload = false;
      throw StateError('network upload failure');
    }
    if (refuseStatus != null) {
      throw ApiException('refused', refuseStatus!);
    }
    if (!storedKeys.add(key)) {
      throw ApiException('Duplicate chunk ($key)', 422);
    }
    if (dropResponseNextUpload) {
      dropResponseNextUpload = false;
      uploads.add(_RecordedUpload(request));
      throw StateError('connection dropped after server stored chunk');
    }
    uploads.add(_RecordedUpload(request));
    return TranscriptionResponse(status: 'ok');
  }

  @override
  Future<TranscriptionResponse> completeSession(
    TranscriptionCompleteRequest request,
  ) async {
    eventOrder.add('complete:${request.sessionId}');
    if (completeGate != null) {
      await completeGate!.future;
    }
    if (failNextComplete) {
      failNextComplete = false;
      throw StateError('network complete failure');
    }
    if (completeStatus != null) {
      throw ApiException('refused', completeStatus!);
    }
    completions.add(request);
    return TranscriptionResponse(
      status: 'completed',
      transcription: responseTranscript,
    );
  }
}

String _token(String sub) =>
    'x.${base64Url.encode(utf8.encode('{"sub":"$sub"}'))}.x';

void main() {
  late Directory tempDir;
  late _MemoryAudioFileStore fileStore;
  late _FakeNativeRecorder recorder;
  late _FakeApiClient api;

  RecorderController makeController({
    String questionId = 'q-1',
    Future<String> Function()? dirPath,
  }) {
    return RecorderController(
      questionId: questionId,
      isWeb: false,
      nativeRecorder: recorder,
      apiClient: api,
      fileStore: fileStore,
      tempDirPath: dirPath ?? () async => tempDir.path,
      createSessionId: () => 'S',
      now: () => DateTime(2026, 12, 30, 12, 0, recorder.startCalls),
    );
  }

  setUp(() async {
    SessionManager.configure(secureStore: InMemorySecureStore());
    await SessionManager.saveToken(_token('a'));
    tempDir = Directory.systemTemp.createTempSync('neurosight_rec_test_');
    fileStore = _MemoryAudioFileStore();
    recorder = _FakeNativeRecorder(fileStore: fileStore, tempDir: tempDir);
    api = _FakeApiClient();
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('refused permission sets denied state and does not start recording',
      () async {
    recorder.granted = false;
    final c = makeController();
    addTearDown(c.dispose);

    await c.start();

    expect(c.state, RecorderState.denied);
    expect(c.message, isNotEmpty);
    expect(recorder.startCalls, 0);
    expect(api.uploads, isEmpty);

    // Granting permission later allows recording on next start.
    recorder.granted = true;
    await c.start();
    expect(c.state, RecorderState.recording);
    expect(recorder.startCalls, 1);
  });

  test('9 s cannot stop and stays recording; 10 s stops and completes', () {
    fakeAsync((async) {
      final c = makeController();
      c.start();
      async.flushMicrotasks();
      expect(c.state, RecorderState.recording);

      async.elapse(const Duration(seconds: 9));
      expect(c.elapsed, const Duration(seconds: 9));
      expect(c.hasReachedMinimumDuration, isFalse);

      c.stop();
      async.flushMicrotasks();
      expect(c.state, RecorderState.recording);
      expect(c.message, contains('10 segons'));
      expect(api.completions, isEmpty);

      async.elapse(const Duration(seconds: 1));
      expect(c.elapsed, const Duration(seconds: 10));
      expect(c.hasReachedMinimumDuration, isTrue);

      c.stop();
      async.flushMicrotasks();
      expect(c.state, RecorderState.done);
      expect(c.transcript, 'Transcripció de prova.');
      expect(api.completions, hasLength(1));

      c.dispose();
    });
  });

  test(
      'phone path with two middle pieces sends S/0, S/1, S/2, S/3, completion S',
      () {
    fakeAsync((async) {
      final c = makeController(
        questionId: 'diary-q-1',
      );
      c.start();
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 15));
      expect(api.uploads, hasLength(3));

      c.stop();
      async.flushMicrotasks();

      expect(c.state, RecorderState.done);
      expect(
        api.uploads
            .map((u) => '${u.request.sessionId}/${u.request.chunkIndex}')
            .toList(),
        ['S/0', 'S/1', 'S/2', 'S/3'],
      );
      expect(
        api.completions.map((r) => '${r.sessionId}:${r.questionId}').toList(),
        ['S:diary-q-1'],
      );

      c.dispose();
    });
  });

  test(
      'reserves index after failed piece so next and retry never collide',
      () {
    fakeAsync((async) {
      final c = makeController();
      c.start();
      async.flushMicrotasks();

      // Piece 0 succeeds (S/0), piece 1 fails (S/1), piece 2 gets S/2, stop S/3.
      async.elapse(const Duration(seconds: 5));
      api.failNextUpload = true;
      async.elapse(const Duration(seconds: 10));
      c.stop();
      async.flushMicrotasks();

      expect(c.state, RecorderState.failed);
      expect(
        api.attemptedUploads
            .map((r) => '${r.sessionId}/${r.chunkIndex}')
            .toList(),
        ['S/0', 'S/1', 'S/2', 'S/3'],
      );

      c.retry();
      async.flushMicrotasks();

      expect(c.state, RecorderState.done);
      expect(
        api.uploads
            .map((u) => '${u.request.sessionId}/${u.request.chunkIndex}')
            .toList(),
        ['S/0', 'S/2', 'S/3', 'S/1'],
      );
      expect(api.completions.map((r) => r.sessionId).toList(), ['S']);

      c.dispose();
    });
  });

  test(
      'four failed pieces are all retried in order once each and complete with the same session id',
      () {
    fakeAsync((async) {
      api = _FakeApiClient();
      final c = makeController();
      c.start();
      async.flushMicrotasks();

      // Four consecutive failed pieces (at 5s, 10s, 15s, 20s), then final at 21s.
      api.failAllUploads = true;
      async.elapse(const Duration(seconds: 20));
      expect(c.state, RecorderState.recording);

      async.elapse(const Duration(seconds: 1));
      api.failAllUploads = false;
      c.stop();
      async.flushMicrotasks();

      expect(c.state, RecorderState.failed);
      expect(api.completions, isEmpty);

      c.retry();
      async.flushMicrotasks();

      expect(c.state, RecorderState.done);
      final expectedRetries = ['S/0', 'S/1', 'S/2', 'S/3'];
      expect(
        api.uploads
            .map((u) => '${u.request.sessionId}/${u.request.chunkIndex}')
            .toList(),
        ['S/4', ...expectedRetries],
      );
      expect(api.completions.map((r) => r.sessionId).toList(), ['S']);

      c.dispose();
    });
  });

  test(
      'stop at 10 s while middle piece is still uploading waits and does not send the same file twice',
      () {
    fakeAsync((async) {
      // Case A: 10 s piece is still uploading and succeeds after stop() is called.
      final c = makeController();
      c.start();
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 5));
      expect(api.uploads, hasLength(1)); // S/0

      final gate = Completer<void>();
      api.uploadGate = gate;
      async.elapse(const Duration(seconds: 5)); // 10 s -> S/1 in flight

      // Nearly nothing is said between that cut and the stop.
      recorder.nextFileSizeBytes = 500;
      var stopped = false;
      c.stop().then((_) => stopped = true);
      async.flushMicrotasks();

      expect(c.state, RecorderState.sending);
      expect(stopped, isFalse);
      expect(api.completions, isEmpty);

      gate.complete();
      api.uploadGate = null;
      async.flushMicrotasks();

      expect(stopped, isTrue);
      expect(c.state, RecorderState.done);
      expect(
        api.attemptedUploads
            .map((r) => '${r.sessionId}/${r.chunkIndex}')
            .toList(),
        ['S/0', 'S/1'],
      );
      expect(api.completions.map((r) => r.sessionId).toList(), ['S']);
      c.dispose();

      // Case B: 10 s piece is in flight, stop() is called, then S/1 fails.
      // _currentChunkPath was cleared on read so stop() never sends it again.
      api = _FakeApiClient();
      recorder.nextFileSizeBytes = 1500;
      final c2 = makeController();
      c2.start();
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 5));
      final gate2 = Completer<void>();
      api.uploadGate = gate2;
      async.elapse(const Duration(seconds: 5));

      recorder.nextFileSizeBytes = 500;
      c2.stop();
      async.flushMicrotasks();

      api.failNextUpload = true;
      gate2.complete();
      api.uploadGate = null;
      async.flushMicrotasks();

      expect(c2.state, RecorderState.failed);
      expect(
        api.attemptedUploads
            .map((r) => '${r.sessionId}/${r.chunkIndex}')
            .toList(),
        ['S/0', 'S/1'],
      );

      c2.retry();
      async.flushMicrotasks();
      expect(c2.state, RecorderState.done);
      expect(
        api.uploads
            .map((u) => '${u.request.sessionId}/${u.request.chunkIndex}')
            .toList(),
        ['S/0', 'S/1'],
      );
      expect(api.completions.map((r) => r.sessionId).toList(), ['S']);
      c2.dispose();
    });
  });

  test(
      'lost upload response gets 422 on retry, treats piece as already stored and completes',
      () {
    fakeAsync((async) {
      api = _FakeApiClient();
      final c = makeController();
      c.start();
      async.flushMicrotasks();

      api.dropResponseNextUpload = true;
      async.elapse(const Duration(seconds: 10));
      c.stop();
      async.flushMicrotasks();

      expect(c.state, RecorderState.failed);
      expect(api.storedKeys, containsAll(['S/0', 'S/1', 'S/2']));

      c.retry();
      async.flushMicrotasks();

      expect(c.state, RecorderState.done);
      expect(
        api.attemptedUploads
            .map((r) => '${r.sessionId}/${r.chunkIndex}')
            .toList(),
        ['S/0', 'S/1', 'S/2', 'S/0'],
      );
      expect(api.completions.map((r) => r.sessionId).toList(), ['S']);
      c.dispose();
    });
  });

  test('completion waits until after the last piece upload settles', () {
    fakeAsync((async) {
      final c = makeController();
      c.start();
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 10));
      final gate = Completer<void>();
      api.uploadGate = gate;

      var stopFinished = false;
      c.stop().then((_) => stopFinished = true);
      async.flushMicrotasks();

      expect(c.state, RecorderState.sending);
      expect(api.completions, isEmpty);
      expect(stopFinished, isFalse);

      gate.complete();
      api.uploadGate = null;
      async.flushMicrotasks();

      expect(stopFinished, isTrue);
      expect(c.state, RecorderState.done);
      expect(api.completions, hasLength(1));
      final lastUploadIndex = api.eventOrder.lastIndexWhere(
        (e) => e.startsWith('upload:'),
      );
      final completeIndex = api.eventOrder.indexWhere(
        (e) => e.startsWith('complete:'),
      );
      expect(completeIndex, greaterThan(lastUploadIndex));

      c.dispose();
    });
  });

  test('upload failure moves controller to failed and retry succeeds', () {
    fakeAsync((async) {
      final c = makeController();
      c.start();
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 10));
      api.failNextUpload = true;

      c.stop();
      async.flushMicrotasks();

      expect(c.state, RecorderState.failed);
      expect(c.message, isNotEmpty);
      expect(api.completions, isEmpty);

      c.retry();
      async.flushMicrotasks();

      expect(c.state, RecorderState.done);
      expect(c.transcript, 'Transcripció de prova.');
      expect(api.uploads.last.request.chunkIndex, 2);
      expect(api.completions, hasLength(1));

      c.dispose();
    });
  });

  test('no notifications are emitted after dispose', () {
    fakeAsync((async) {
      final c = makeController();
      var notifications = 0;
      c.addListener(() => notifications++);

      c.start();
      async.flushMicrotasks();
      expect(notifications, greaterThan(0));

      final gate = Completer<void>();
      api.uploadGate = gate;
      async.elapse(const Duration(seconds: 5));

      final beforeDispose = notifications;
      c.dispose();

      gate.complete();
      async.elapse(const Duration(seconds: 30));
      async.flushMicrotasks();

      expect(notifications, beforeDispose);
    });
  });

  test(
      'DemoRecorder counts seconds, enforces 10s, sends for 1.8s, guards dispose, and never touches recorder plugin',
      () {
    fakeAsync((async) {
      final demo = DemoRecorder();
      var notifications = 0;
      demo.addListener(() => notifications++);

      demo.start();
      async.flushMicrotasks();
      expect(demo.state, RecorderState.recording);
      expect(recorder.hasPermissionCalls, 0);
      expect(recorder.startCalls, 0);

      async.elapse(const Duration(seconds: 9));
      expect(demo.elapsed, const Duration(seconds: 9));
      demo.stop();
      async.flushMicrotasks();
      expect(demo.state, RecorderState.recording);
      expect(demo.message, 'Encara falten 1 segons per poder aturar.');

      async.elapse(const Duration(seconds: 1));
      demo.stop();
      async.flushMicrotasks();
      expect(demo.state, RecorderState.sending);

      async.elapse(const Duration(milliseconds: 1700));
      expect(demo.state, RecorderState.sending);

      async.elapse(const Duration(milliseconds: 100));
      expect(demo.state, RecorderState.done);
      expect(demo.transcript, DemoRecorder.defaultSampleTranscript);
      expect(recorder.hasPermissionCalls, 0);
      expect(recorder.startCalls, 0);

      // Guard notifications after dispose during recording/sending.
      demo.start();
      async.elapse(const Duration(seconds: 10));
      demo.stop();
      final countAtDispose = notifications;
      demo.dispose();
      async.elapse(const Duration(seconds: 15));
      expect(notifications, countAtDispose);
    });
  });

  test('large final chunk splits into 10 MB pieces and small middle chunk skips',
      () {
    fakeAsync((async) {
      final c = makeController();
      c.start();
      async.flushMicrotasks();

      // Middle chunk <= 1000 bytes is skipped; its index stays unused.
      recorder.nextFileSizeBytes = 500;
      async.elapse(const Duration(seconds: 5));
      expect(api.uploads, isEmpty);

      // Large final chunk (> 10 MB) splits into 2 pieces with rising index.
      async.elapse(const Duration(seconds: 5));
      recorder.nextFileSizeBytes = 10 * 1024 * 1024 + 512;
      c.stop();
      async.flushMicrotasks();

      expect(c.state, RecorderState.done);
      expect(api.uploads, hasLength(2));
      expect(api.uploads[0].request.chunkIndex, 2);
      expect(api.uploads[0].request.audioBytes.length, 10 * 1024 * 1024);
      expect(api.uploads[1].request.chunkIndex, 3);
      expect(api.uploads[1].request.audioBytes.length, 512);

      c.dispose();
    });
  });

  test('isWeb uses WebAudioRecorderClient without touching native recorder',
      () async {
    final webCtrl = RecorderController(
      questionId: 'q-web',
      isWeb: true,
      webRecorderFactory: (_) => _DummyWebRecorder(),
      apiClient: api,
    );
    addTearDown(webCtrl.dispose);
    await webCtrl.start();
    expect(webCtrl.state, RecorderState.recording);
  });

  List<String> keys(Iterable<TranscriptionChunkRequest> requests) =>
      [for (final r in requests) '${r.sessionId}/${r.chunkIndex}'];

  test('a slow upload neither stops the microphone nor delays the next cut',
      () {
    fakeAsync((async) {
      final c = makeController();
      c.start();
      async.flushMicrotasks();

      final slow = api.holdNext = Completer<void>();
      async.elapse(const Duration(seconds: 5)); // S/0 starts and hangs
      async.elapse(const Duration(seconds: 15)); // three more cuts

      expect(recorder.startCalls, 5);
      expect(recorder.recording, isTrue);
      // Every cut starts the next recording at once.
      expect(recorder.events, [
        'start',
        for (var i = 0; i < 4; i++) ...['stop', 'start'],
      ]);
      expect(keys(api.attemptedUploads), ['S/0', 'S/1', 'S/2', 'S/3']);

      async.elapse(const Duration(seconds: 2));
      c.stop();
      async.flushMicrotasks();
      expect(api.completions, isEmpty); // S/0 is still on its way
      slow.complete();
      async.flushMicrotasks();

      expect(c.state, RecorderState.done);
      expect(keys(api.attemptedUploads), ['S/0', 'S/1', 'S/2', 'S/3', 'S/4']);
      expect(api.completions, hasLength(1));
      expect(fileStore.files, isEmpty);
      c.dispose();
    });
  });

  test('stop ends the capture at once while an upload hangs', () {
    fakeAsync((async) {
      for (final after in ['nothing', 'leave', 'sign-out']) {
        SessionManager.saveToken(_token('a'));
        async.flushMicrotasks();
        api = _FakeApiClient();
        recorder = _FakeNativeRecorder(fileStore: fileStore, tempDir: tempDir);
        final c = makeController();
        c.start();
        async.flushMicrotasks();
        final slow = api.holdNext = Completer<void>();
        async.elapse(const Duration(seconds: 12)); // S/0 hangs, S/1 arrives

        c.stop();
        async.flushMicrotasks();

        expect(recorder.recording, isFalse, reason: after);
        expect(recorder.events, ['start', 'stop', 'start', 'stop', 'start', 'stop']);
        // The last piece has its place before the slow one is done.
        expect(keys(api.attemptedUploads), ['S/0', 'S/1', 'S/2']);
        expect(api.completions, isEmpty);

        if (after == 'leave') c.dispose();
        if (after == 'sign-out') SessionManager.logout();
        async.elapse(const Duration(seconds: 30));
        slow.complete();
        async.flushMicrotasks();

        expect(recorder.startCalls, 3);
        expect(api.attemptedUploads, hasLength(3));
        expect(api.completions, hasLength(after == 'sign-out' ? 0 : 1),
            reason: after);
        if (after != 'leave') c.dispose();
      }
    });
  });

  test('a cut asks for nothing between stopping and starting again', () {
    fakeAsync((async) {
      var lookups = 0;
      final c = makeController(
        dirPath: () => lookups++ == 0
            ? Future.value(tempDir.path)
            : Completer<String>().future,
      );
      c.start();
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 10));

      expect(recorder.events, ['start', 'stop', 'start', 'stop', 'start']);
      c.stop();
      async.flushMicrotasks();
      expect(recorder.recording, isFalse);
      expect(c.state, RecorderState.done);
      c.dispose();
    });
  });

  test('a piece whose file cannot be read is told as a missing part', () {
    fakeAsync((async) {
      for (final last in [false, true]) {
        api = _FakeApiClient();
        final c = makeController();
        c.start();
        async.flushMicrotasks();
        fileStore.failNextRead = !last;
        async.elapse(const Duration(seconds: 10)); // a middle piece is lost
        fileStore.failNextRead = last;
        c.stop();
        async.flushMicrotasks();

        expect(c.state, RecorderState.done, reason: 'last: $last');
        expect(c.partLost, isTrue, reason: 'last: $last');
        expect(api.uploads, hasLength(2));
        expect(api.completions, hasLength(1));
        c.dispose();
      }
    });
  });

  test('a completion the server can never accept is not retried', () {
    fakeAsync((async) {
      for (final (status, lost, unconfirmed) in [
        (422, false, false), // nothing understandable in it
        (422, true, false),
        (404, true, true), // stored before the answer was lost, or never there
      ]) {
        api = _FakeApiClient();
        final c = makeController();
        c.start();
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 10));
        if (lost) {
          api.failNextComplete = true;
        } else {
          api.completeStatus = status;
        }
        c.stop();
        async.flushMicrotasks();
        if (lost) {
          expect(c.canResend, isTrue);
          api.completeStatus = status;
          c.retry();
          async.flushMicrotasks();
        }

        expect(c.state, RecorderState.failed, reason: '$status $lost');
        expect(c.canResend, isFalse, reason: '$status $lost');
        expect(c.unconfirmed, unconfirmed);
        expect(
          c.message,
          unconfirmed
              ? 'No sabem si la resposta s’ha desat.'
              : 'No s’ha pogut enregistrar la resposta. Torna-la a explicar.',
        );
        c.dispose();
      }
    });
  });

  test('failed middle pieces keep their index and file until the retry', () {
    fakeAsync((async) {
      final c = makeController();
      c.start();
      async.flushMicrotasks();
      api.failAllUploads = true;
      async.elapse(const Duration(seconds: 10)); // S/0 and S/1 fail
      api.failAllUploads = false;
      expect(recorder.recording, isTrue);
      async.elapse(const Duration(seconds: 5));
      c.stop();
      async.flushMicrotasks();
      expect(c.state, RecorderState.failed);
      expect(fileStore.files, hasLength(2));

      c.retry();
      async.flushMicrotasks();

      expect(c.state, RecorderState.done);
      expect(keys(api.uploads.map((u) => u.request)),
          ['S/2', 'S/3', 'S/0', 'S/1']);
      expect(fileStore.files, isEmpty);
      c.dispose();
    });
  });

  test('a recording that cannot restart is said at once and completed', () {
    fakeAsync((async) {
      final c = makeController();
      c.start();
      async.flushMicrotasks();
      recorder.throwOnStart = true;
      async.elapse(const Duration(seconds: 5));

      expect(c.state, RecorderState.done);
      expect(c.partLost, isTrue);
      expect(keys(api.uploads.map((u) => u.request)), ['S/0']);
      expect(api.completions, hasLength(1));
      c.dispose();
    });
  });

  test('stop while a cut is taking the file or starting the next recording', () {
    fakeAsync((async) {
      for (final starting in [false, true]) {
        api = _FakeApiClient();
        recorder = _FakeNativeRecorder(fileStore: fileStore, tempDir: tempDir);
        final c = makeController();
        c.start();
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 9));
        final gate = Completer<void>();
        if (starting) {
          recorder.startGate = gate;
        } else {
          recorder.stopGate = gate;
        }
        async.elapse(const Duration(seconds: 1)); // the 10 s cut hangs
        c.stop();
        async.flushMicrotasks();
        expect(api.completions, isEmpty);
        gate.complete();
        async.flushMicrotasks();

        expect(c.state, RecorderState.done, reason: 'starting: $starting');
        expect(recorder.recording, isFalse);
        expect(recorder.startCalls, starting ? 3 : 2);
        expect(keys(api.uploads.map((u) => u.request)),
            ['S/0', 'S/1', if (starting) 'S/2']);
        expect(api.completions, hasLength(1));
        c.dispose();
      }
    });
  });

  test('leaving while a cut starts the next recording leaves none running', () {
    fakeAsync((async) {
      final c = makeController();
      c.start();
      async.flushMicrotasks();
      final gate = recorder.startGate = Completer<void>();
      async.elapse(const Duration(seconds: 5));
      c.dispose();
      gate.complete();
      async.flushMicrotasks();

      expect(recorder.recording, isFalse);
      expect(api.completions, isEmpty);
    });
  });

  test('a last piece of 1000 bytes or less is not sent', () {
    fakeAsync((async) {
      final c = makeController();
      c.start();
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 10));
      recorder.nextFileSizeBytes = 1000;
      c.stop();
      async.flushMicrotasks();

      expect(c.state, RecorderState.done);
      expect(api.uploads, hasLength(2));
      expect(c.partLost, isFalse);
      c.dispose();
    });
  });

  test('a refused piece does not hold back the ones that arrived', () {
    fakeAsync((async) {
      final c = makeController();
      c.start();
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 5)); // S/0 arrives
      api.refuseStatus = 400;
      async.elapse(const Duration(seconds: 5)); // S/1 refused
      api.refuseStatus = null;
      expect(c.state, RecorderState.recording);
      c.stop();
      async.flushMicrotasks();

      expect(c.state, RecorderState.done);
      expect(c.partLost, isTrue);
      expect(api.completions, hasLength(1));
      c.dispose();
    });
  });

  test('when every piece is refused the patient is asked to record again', () {
    fakeAsync((async) {
      final c = makeController();
      c.start();
      async.flushMicrotasks();
      api.refuseStatus = 400;
      async.elapse(const Duration(seconds: 10));
      c.stop();
      async.flushMicrotasks();

      expect(c.state, RecorderState.failed);
      expect(c.canResend, isFalse);
      expect(api.completions, isEmpty);
      c.retry();
      async.flushMicrotasks();
      expect(c.state, RecorderState.idle);
      c.dispose();
    });
  });

  test('a piece refused on retry is dropped and the rest completes', () {
    fakeAsync((async) {
      final c = makeController();
      c.start();
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 5));
      api.failNextUpload = true;
      async.elapse(const Duration(seconds: 5));
      c.stop();
      async.flushMicrotasks();
      expect(c.state, RecorderState.failed);
      expect(c.canResend, isTrue);

      api.refuseStatus = 400;
      c.retry();
      async.flushMicrotasks();

      expect(c.state, RecorderState.done);
      expect(c.partLost, isTrue);
      c.dispose();
    });
  });

  test('leaving after stop still sends the pieces and completes', () {
    fakeAsync((async) {
      for (final web in [false, true]) {
        api = _FakeApiClient();
        final dummy = _DummyWebRecorder();
        final c = web
            ? RecorderController(
                questionId: 'q',
                isWeb: true,
                webRecorderFactory: (_) => dummy,
                apiClient: api,
              )
            : makeController();
        c.start();
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 10));
        if (web) {
          dummy.onChunk!(Uint8List(2000));
          async.flushMicrotasks();
        }

        api.uploadGate = Completer<void>();
        if (web) dummy.onChunk!(Uint8List(2000));
        c.stop();
        async.flushMicrotasks();
        c.dispose(); // the patient goes elsewhere
        api.uploadGate!.complete();
        api.uploadGate = null;
        async.flushMicrotasks();

        expect(api.completions, hasLength(1), reason: 'web: $web');
        if (!web) expect(recorder.disposeCalls, 1);
      }
    });
  });

  test('nothing more is sent after sign-out, another account or the demo', () {
    fakeAsync((async) {
     for (final (left, change) in <(bool, void Function())>[
       (true, () => SessionManager.saveToken(_token('b'))),
       (false, () => SessionManager.logout()),
       (true, () => SessionManager.enterDemo({'user_type': 'patient'})),
     ]) {
      SessionManager.saveToken(_token('a'));
      async.flushMicrotasks();
      api = _FakeApiClient();
      final c = makeController();
      c.start();
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 5));
      api.uploadGate = Completer<void>();
      async.elapse(const Duration(seconds: 5)); // S/1 in flight
      // The recorder is still closing the last file when the change happens.
      final closing = recorder.stopGate = Completer<void>();
      c.stop();
      async.flushMicrotasks();
      if (left) c.dispose();
      change();
      async.flushMicrotasks();
      recorder.stopGate = null;
      closing.complete();
      api.uploadGate!.complete();
      api.uploadGate = null;
      async.flushMicrotasks();

      expect(api.attemptedUploads, hasLength(2));
      expect(api.completions, isEmpty);
      if (!left) c.dispose();
      SessionManager.leaveDemo();
      async.flushMicrotasks();
     }
    });
  });
}

class _DummyWebRecorder implements WebAudioRecorderClient {
  @override
  void Function()? onError;

  @override
  Future<bool> ensurePermission() async => true;

  Future<void> Function(Uint8List bytes)? onChunk;

  @override
  Future<void> start(Future<void> Function(Uint8List bytes) onChunk) async =>
      this.onChunk = onChunk;

  @override
  Future<void> stop() async {}

  @override
  void dispose() {}
}
