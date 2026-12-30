import 'dart:async';

import 'package:bitsxlamarato_frontend_2025/features/screens/patient/recorder/recorder_controller.dart';
import 'package:bitsxlamarato_frontend_2025/models/transcription_models.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter_test/flutter_test.dart';

class _FakeWebRecorder implements WebAudioRecorderClient {
  bool granted = true;
  bool throwOnStart = false;
  int ensurePermissionCalls = 0;
  int startCalls = 0;
  int stopCalls = 0;
  int disposeCalls = 0;
  int? requestedChunkMillis;
  Future<void> Function(Uint8List bytes)? _onChunk;

  @override
  Future<bool> ensurePermission() async {
    ensurePermissionCalls++;
    return granted;
  }

  @override
  Future<void> start(Future<void> Function(Uint8List bytes) onChunk) async {
    startCalls++;
    if (throwOnStart) {
      throw StateError('mic access failed');
    }
    _onChunk = onChunk;
  }

  Future<void> emit(Uint8List bytes) async {
    await _onChunk?.call(bytes);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  void dispose() {
    disposeCalls++;
  }
}

class _FakeWebApiClient implements TranscriptionClient {
  final List<TranscriptionChunkRequest> uploads = [];
  final List<TranscriptionCompleteRequest> completions = [];
  final List<String> order = [];
  bool failNextUpload = false;
  Completer<void>? uploadGate;
  String transcript = 'Transcripció web.';

  @override
  Future<TranscriptionResponse> uploadChunk(
    TranscriptionChunkRequest request,
  ) async {
    order.add('upload:${request.sessionId}/${request.chunkIndex}:${request.filename}');
    if (uploadGate != null) {
      await uploadGate!.future;
    }
    if (failNextUpload) {
      failNextUpload = false;
      throw StateError('upload error');
    }
    uploads.add(request);
    return TranscriptionResponse(status: 'ok');
  }

  @override
  Future<TranscriptionResponse> completeSession(
    TranscriptionCompleteRequest request,
  ) async {
    order.add('complete:${request.sessionId}');
    completions.add(request);
    return TranscriptionResponse(
      status: 'completed',
      transcription: transcript,
    );
  }
}

Uint8List _wavBytes([int length = 32]) {
  final b = Uint8List(length);
  b.setRange(0, 4, [0x52, 0x49, 0x46, 0x46]); // RIFF
  b.setRange(8, 12, [0x57, 0x41, 0x56, 0x45]); // WAVE
  return b;
}

Uint8List _webmBytes([int length = 32]) {
  final b = Uint8List(length);
  b.setRange(0, 4, [0x1A, 0x45, 0xDF, 0xA3]);
  return b;
}

Uint8List _mp3FrameBytes([int length = 32, int fill = 0x11]) {
  final b = Uint8List(length)..fillRange(0, length, fill);
  b[0] = 0xFF;
  b[1] = 0xFB;
  return b;
}

Uint8List _mp3Id3Bytes([int length = 32, int fill = 0x22]) {
  final b = Uint8List(length)..fillRange(0, length, fill);
  b.setRange(0, 3, [0x49, 0x44, 0x33]); // ID3
  return b;
}

Uint8List _m4aBytes([int length = 32, int fill = 0x33]) {
  final b = Uint8List(length)..fillRange(0, length, fill);
  b.setRange(4, 8, [0x66, 0x74, 0x79, 0x70]); // ftyp
  return b;
}

Uint8List _oggBytes([int length = 32]) {
  final b = Uint8List(length);
  b.setRange(0, 4, [0x4F, 0x67, 0x67, 0x53]); // OggS
  return b;
}

void main() {
  late _FakeWebRecorder webRecorder;
  late _FakeWebApiClient api;

  RecorderController makeWebController({
    bool oneSession = false,
    String questionId = 'q-web',
    String sessionId = 'S-web',
  }) {
    var count = 0;
    return RecorderController(
      questionId: questionId,
      oneSession: oneSession,
      isWeb: true,
      webRecorderFactory: (ms) {
        webRecorder.requestedChunkMillis = ms;
        return webRecorder;
      },
      apiClient: api,
      createSessionId: () => '${sessionId}_${count++}'.replaceFirst('_0', ''),
    );
  }

  setUp(() {
    webRecorder = _FakeWebRecorder();
    api = _FakeWebApiClient();
  });

  test('detects WebM, WAV, MP3, M4A and OGG with exact filenames and MIME types',
      () {
    fakeAsync((async) {
      final c = makeWebController(oneSession: false);
      c.start();
      async.flushMicrotasks();
      expect(webRecorder.requestedChunkMillis, 6000);

      webRecorder.emit(_webmBytes());
      async.flushMicrotasks();
      webRecorder.emit(_wavBytes());
      async.flushMicrotasks();
      webRecorder.emit(_oggBytes());
      async.flushMicrotasks();
      // Large (>=10 KB) MP3 and M4A chunks flush immediately.
      webRecorder.emit(_mp3FrameBytes(10 * 1024));
      async.flushMicrotasks();
      webRecorder.emit(_m4aBytes(10 * 1024));
      async.flushMicrotasks();

      expect(
        api.uploads
            .map((r) => '${r.sessionId}/${r.chunkIndex}:${r.filename}:${r.contentType}')
            .toList(),
        [
          'S-web/0:chunk_0.webm:audio/webm',
          'S-web/1:chunk_1.wav:audio/wav',
          'S-web/2:chunk_2.ogg:audio/ogg',
          'S-web/3:chunk_3.mp3:audio/mpeg',
          'S-web/4:chunk_4.m4a:audio/mp4',
        ],
      );

      c.dispose();
    });
  });

  test(
      'single MP4 or MP3 piece under 10 KB waits; second piece sends both combined',
      () {
    fakeAsync((async) {
      final c = makeWebController();
      c.start();
      async.flushMicrotasks();

      final part1 = _m4aBytes(4000, 0x33);
      final part2 = _m4aBytes(3000, 0x44);

      webRecorder.emit(part1);
      async.flushMicrotasks();
      expect(api.uploads, isEmpty);

      webRecorder.emit(part2);
      async.flushMicrotasks();
      expect(api.uploads, hasLength(1));
      expect(api.uploads.single.filename, 'chunk_0.m4a');
      expect(api.uploads.single.contentType, 'audio/mp4');
      expect(api.uploads.single.audioBytes, [...part1, ...part2]);

      // Verify ID3-header MP3 under 10 KB also waits and combines on 2nd piece.
      final mp3Part1 = _mp3Id3Bytes(1500, 0x22);
      final mp3Part2 = _mp3Id3Bytes(1600, 0x55);
      webRecorder.emit(mp3Part1);
      async.flushMicrotasks();
      expect(api.uploads, hasLength(1));

      webRecorder.emit(mp3Part2);
      async.flushMicrotasks();
      expect(api.uploads, hasLength(2));
      expect(api.uploads[1].filename, 'chunk_1.mp3');
      expect(api.uploads[1].contentType, 'audio/mpeg');
      expect(api.uploads[1].audioBytes, [...mp3Part1, ...mp3Part2]);

      // Single buffered piece flushes after timer intervals even without a 2nd piece.
      final solo = _m4aBytes(512, 0x77);
      webRecorder.emit(solo);
      async.flushMicrotasks();
      expect(api.uploads, hasLength(2));
      async.elapse(const Duration(seconds: 9));
      async.flushMicrotasks();
      expect(api.uploads, hasLength(3));
      expect(api.uploads[2].audioBytes, solo);

      c.dispose();
    });
  });

  test('completion runs only after the last web piece finishes uploading', () {
    fakeAsync((async) {
      final c = makeWebController();
      c.start();
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 10));

      final gate = Completer<void>();
      api.uploadGate = gate;
      unawaited(webRecorder.emit(_wavBytes()));
      async.flushMicrotasks();

      var stopped = false;
      c.stop().then((_) => stopped = true);
      async.flushMicrotasks();

      expect(c.state, RecorderState.sending);
      expect(api.completions, isEmpty);
      expect(stopped, isFalse);

      gate.complete();
      api.uploadGate = null;
      async.flushMicrotasks();

      expect(stopped, isTrue);
      expect(c.state, RecorderState.done);
      expect(c.transcript, 'Transcripció web.');
      expect(api.completions, hasLength(1));
      expect(
        api.order,
        ['upload:S-web/0:chunk_0.wav', 'complete:S-web'],
      );

      c.dispose();
    });
  });

  test('web start failure sets message and returns state to idle', () async {
    webRecorder.throwOnStart = true;
    final c = makeWebController();
    addTearDown(c.dispose);

    await c.start();

    expect(c.state, RecorderState.idle);
    expect(c.message, "No s'ha pogut accedir al micròfon.");
  });

  test('web chunk upload failure leads to failed state on stop', () {
    fakeAsync((async) {
      final c = makeWebController();
      c.start();
      async.flushMicrotasks();

      api.failNextUpload = true;
      webRecorder.emit(_wavBytes());
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 10));
      c.stop();
      async.flushMicrotasks();

      expect(c.state, RecorderState.failed);
      expect(c.message, isNotEmpty);
      expect(api.completions, isEmpty);

      c.dispose();
    });
  });
}
