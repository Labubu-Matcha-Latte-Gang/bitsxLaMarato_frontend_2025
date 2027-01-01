// The recorder page inside the patient shell: turning the phone and leaving.
import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/features/screens/patient/home_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/patient/recorder/recorder_controller.dart';
import 'package:bitsxlamarato_frontend_2025/models/question_models.dart';
import 'package:bitsxlamarato_frontend_2025/models/transcription_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/shell/patient_shell.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/test_secure_storage.dart';

class _Web implements WebAudioRecorderClient {
  int disposals = 0;

  @override
  void Function()? onError;

  @override
  Future<bool> ensurePermission() async => true;

  @override
  Future<void> start(Future<void> Function(Uint8List bytes) onChunk) async {}

  @override
  Future<void> stop() async {}

  @override
  void dispose() => disposals++;
}

class _Api implements TranscriptionClient {
  @override
  Future<TranscriptionResponse> uploadChunk(
          TranscriptionChunkRequest request) async =>
      TranscriptionResponse(status: 'ok');

  @override
  Future<TranscriptionResponse> completeSession(
          TranscriptionCompleteRequest request) async =>
      TranscriptionResponse(status: 'completed', transcription: 'Hola.');
}

final _controllers = <RecorderController>[];
final _web = _Web();

Future<void> _openRecording(WidgetTester tester) async {
  _controllers.clear();
  _web.disposals = 0;
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: nsTheme(Brightness.dark),
    initialRoute: '/patient',
    onGenerateInitialRoutes: (_) => [_route(const RouteSettings(name: '/patient'))],
    onGenerateRoute: _route,
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byWidgetPredicate(
      (w) => w is NsPressable && w.label == 'Prem per començar'));
  await tester.pump(const Duration(seconds: 2));
  expect(_controllers.single.state, RecorderState.recording);
}

// The voice line never settles, so the transitions are pumped through.
Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
}

Route<void> _route(RouteSettings settings) => MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => settings.name != '/patient'
          ? const Text('elsewhere')
          : PatientShell(
              currentRoute: '/patient',
              child: PatientHomePage(
                loadQuestion: () async => Question(
                    id: 'q',
                    text: 'Com et sents?',
                    questionType: 'daily',
                    difficulty: 0),
                recorderBuilder: (_, {required isDemo, required oneSession}) {
                  final controller = RecorderController(
                    questionId: 'q',
                    isWeb: true,
                    webRecorderFactory: (_) => _web,
                    apiClient: _Api(),
                  );
                  _controllers.add(controller);
                  return controller;
                },
              ),
            ),
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    await SessionManager.saveToken(
        'x.${base64Url.encode(utf8.encode('{"sub":"a"}'))}.x');
  });

  testWidgets('turning the phone keeps the recording', (tester) async {
    await _openRecording(tester);
    for (final size in const [Size(844, 390), Size(390, 844)]) {
      tester.view.physicalSize = size;
      await tester.pump(const Duration(seconds: 1));
      expect(_controllers, hasLength(1), reason: '$size');
      expect(_controllers.single.state, RecorderState.recording);
      expect(_web.disposals, 0);
    }
  });

  testWidgets('the navigation asks before it drops a recording',
      (tester) async {
    await _openRecording(tester);
    await tester.tap(find.text('Activitats'));
    await _frames(tester);
    expect(find.text('Vols sortir?'), findsOneWidget);
    await tester.tap(find.text('Cancel·la'));
    await _frames(tester);
    expect(_controllers.single.state, RecorderState.recording);

    await tester.tap(find.text('Activitats'));
    await _frames(tester);
    await tester.tap(find.text('Surt'));
    await _frames(tester);
    expect(find.text('elsewhere'), findsOneWidget);
    expect(_web.disposals, 1);
  });

  testWidgets('back asks before it drops a recording', (tester) async {
    await _openRecording(tester);
    await tester.binding.handlePopRoute();
    await _frames(tester);
    expect(find.text('Vols sortir?'), findsOneWidget);
    await tester.tap(find.text('Cancel·la'));
    await _frames(tester);
    expect(_controllers.single.state, RecorderState.recording);
  });
}
