import 'package:bitsxlamarato_frontend_2025/features/screens/patient/diary_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/patient/home_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/patient/recorder/demo_recorder.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/patient/recorder/recorder_controller.dart';
import 'package:bitsxlamarato_frontend_2025/models/question_models.dart';
import 'package:bitsxlamarato_frontend_2025/models/transcription_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/shell/patient_shell.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/transcript.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

Future<Question> _question() async => Question(
      id: 'diary-test',
      text: 'Quines activitats has fet avui que t’han fet sentir bé?',
      questionType: 'diary',
      difficulty: 0,
    );

Finder _mic(String label) => find.byWidgetPredicate(
      (widget) => widget is NsPressable && widget.label == label,
    );

class _AudioFileStore implements AudioFileStore {
  final files = <String, List<int>>{};

  @override
  Future<void> delete(String path) async {
    files.remove(path);
  }

  @override
  Future<bool> exists(String path) async => files.containsKey(path);

  @override
  Future<List<int>> readBytes(String path) async => files[path]!;
}

class _NativeRecorder implements NativeAudioRecorder {
  _NativeRecorder(this.store);

  final _AudioFileStore store;
  String? _path;

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<void> start(RecordConfig config, {required String path}) async {
    _path = path;
  }

  @override
  Future<String?> stop() async {
    final path = _path!;
    _path = null;
    store.files[path] = List.filled(1500, 0);
    return path;
  }

  @override
  Future<void> dispose() async {}
}

class _Client implements TranscriptionClient {
  final uploads = <TranscriptionChunkRequest>[];
  final completions = <TranscriptionCompleteRequest>[];

  @override
  Future<TranscriptionResponse> uploadChunk(TranscriptionChunkRequest request) async {
    uploads.add(request);
    return TranscriptionResponse(status: 'ok');
  }

  @override
  Future<TranscriptionResponse> completeSession(
    TranscriptionCompleteRequest request,
  ) async {
    expect(uploads.length, 4);
    completions.add(request);
    return TranscriptionResponse(status: 'completed', transcription: 'Mostra.');
  }
}

void main() {
  // Nothing is sent for someone who is not signed in.
  setUp(() async {
    SessionManager.configure(secureStore: InMemorySecureStore());
    await SessionManager.saveToken('a');
  });

  for (final diary in [true, false]) {
  final page = diary ? 'diary' : 'daily question';
  testWidgets('$page uses one native session through two middle pieces and the tail',
      (tester) async {
    final store = _AudioFileStore();
    final api = _Client();
    var nextTime = 0;
    var nextSession = 0;
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      routes: {'/patient': (_) => const Scaffold(body: Text('Avui'))},
      home: Scaffold(
        body: (diary ? PatientDiaryPage.new : PatientHomePage.new)(
          loadQuestion: _question,
          recorderBuilder: (question, {required isDemo}) {
            expect(isDemo, isFalse);
            return RecorderController(
              questionId: question.id,
              isWeb: false,
              nativeRecorder: _NativeRecorder(store),
              fileStore: store,
              apiClient: api,
              tempDirPath: () async => '/recordings',
              now: () => DateTime.fromMillisecondsSinceEpoch(nextTime++),
              createSessionId: () => 'diary-${nextSession++}',
            );
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Diari personal'), diary ? findsOneWidget : findsNothing);
    expect(find.text('Quines activitats has fet avui que t’han fet sentir bé?'), findsOneWidget);

    await tester.tap(_mic('Prem per començar'));
    await tester.pump();
    for (var piece = 1; piece <= 3; piece++) {
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(api.uploads.length, piece);
    }
    await tester.tap(_mic('Atura i envia'));
    await tester.pumpAndSettle();

    expect(api.uploads.map((request) => request.sessionId), List.filled(4, 'diary-0'));
    expect(api.uploads.map((request) => request.chunkIndex), [0, 1, 2, 3]);
    expect(api.completions.single.sessionId, 'diary-0');
    expect(api.completions.single.questionId, 'diary-test');
    if (!diary) return;
    expect(find.text('Gravació completada!'), findsOneWidget);
    expect(find.text('La teva entrada d’avui ja és al diari.'), findsOneWidget);
    expect(find.byType(Transcript), findsNothing);

    await tester.tap(find.text('Tanca'));
    await tester.pumpAndSettle();
    expect(find.text('Avui'), findsOneWidget);
  });
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('diary at all sizes, scale $scale', (tester) async {
      await pumpAtSizes(
        tester,
        () => PatientShell(
          currentRoute: '/diary',
          child: PatientDiaryPage(
            loadQuestion: _question,
            recorderBuilder: (_, {required isDemo}) =>
                DemoRecorder(),
          ),
        ),
        textScale: scale,
        check: (_) => expect(find.text('Diari personal'), findsOneWidget),
      );
    });
  }
}
