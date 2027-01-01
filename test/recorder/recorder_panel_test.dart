import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/features/screens/patient/recorder/recorder_controller.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/patient/recorder/recorder_panel.dart';
import 'package:bitsxlamarato_frontend_2025/models/transcription_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';

import '../utils/test_secure_storage.dart';

class _Web implements WebAudioRecorderClient {
  Future<void> Function(Uint8List bytes)? onChunk;

  @override
  void Function()? onError;

  @override
  Future<bool> ensurePermission() async => true;

  @override
  Future<void> start(Future<void> Function(Uint8List bytes) onChunk) async =>
      this.onChunk = onChunk;

  @override
  Future<void> stop() async {}

  @override
  void dispose() {}
}

class _Api implements TranscriptionClient {
  bool refuse = false;
  // Answers to the completion, first to last; then it succeeds.
  List<int> completions = [];

  @override
  Future<TranscriptionResponse> uploadChunk(
      TranscriptionChunkRequest request) async {
    if (refuse) throw ApiException('refused', 400);
    return TranscriptionResponse(status: 'ok');
  }

  @override
  Future<TranscriptionResponse> completeSession(
      TranscriptionCompleteRequest request) async {
    if (completions.isNotEmpty) {
      throw ApiException('no', completions.removeAt(0));
    }
    return TranscriptionResponse(status: 'completed', transcription: 'Hola.');
  }
}

Future<void> _recordAndStop(
    WidgetTester tester, _Web web, _Api api, List<bool> refused) async {
  final controller = RecorderController(
    questionId: 'q',
    isWeb: true,
    webRecorderFactory: (_) => web,
    apiClient: api,
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(MaterialApp(
    theme: nsTheme(Brightness.dark),
    home: Scaffold(
      body: RecorderPanel(
        questionText: 'Com et sents?',
        controller: controller,
        doneHeading: 'Resposta enregistrada!',
        nextLabel: 'Veure les activitats',
        onNext: () {},
      ),
    ),
  ));
  await controller.start();
  for (final refuse in refused) {
    api.refuse = refuse;
    await web.onChunk!(Uint8List(2000));
  }
  await tester.pump(const Duration(seconds: 10));
  await controller.stop();
  await tester.pumpAndSettle();
}

String _token(String sub) =>
    'x.${base64Url.encode(utf8.encode('{"sub":"$sub"}'))}.x';

void main() {
  setUp(() async {
    SessionManager.configure(secureStore: InMemorySecureStore());
    await SessionManager.saveToken(_token('a'));
  });

  testWidgets('a lost part is told beside the saved answer', (tester) async {
    await _recordAndStop(tester, _Web(), _Api(), [false, true]);
    expect(find.text('Resposta enregistrada!'), findsOneWidget);
    expect(find.text('Una part de la gravació no s’ha pogut processar.'),
        findsOneWidget);
    expect(
      tester.getSemantics(
          find.text('Una part de la gravació no s’ha pogut processar.')),
      containsSemantics(isLiveRegion: true),
    );
  });

  testWidgets('with nothing stored the patient is asked to record again',
      (tester) async {
    await _recordAndStop(tester, _Web(), _Api(), [true]);
    expect(
        find.text('No s’ha pogut enregistrar la resposta. Torna-la a explicar.'),
        findsOneWidget);
    expect(find.text('Comprova la connexió i torna-ho a provar.'), findsNothing);
    // The focused control is gone: the failure's heading takes the focus.
    expect(
        Focus.of(tester.element(find.text('No s’ha pogut enviar la gravació')))
            .hasPrimaryFocus,
        isTrue);
    await tester.tap(find.text('Torna-ho a provar'));
    await tester.pumpAndSettle();
    expect(find.text('Prem per començar'), findsWidgets);
    final mic = find.byWidgetPredicate(
        (w) => w is NsPressable && w.label == 'Prem per començar');
    expect(
        Focus.of(tester.element(
                find.descendant(of: mic, matching: find.byType(DecoratedBox))
                    .first))
            .hasPrimaryFocus,
        isTrue);
  });

  testWidgets('an answer that cannot be confirmed leaves only the way out',
      (tester) async {
    await _recordAndStop(
        tester, _Web(), _Api()..completions = [500, 404], [false]);
    await tester.tap(find.text('Torna-ho a provar'));
    await tester.pumpAndSettle();

    expect(find.text('No sabem si la resposta s’ha desat.'), findsOneWidget);
    expect(find.text('No s’ha pogut enviar la gravació'), findsNothing);
    expect(find.text('Torna-ho a provar'), findsNothing);
    expect(find.text('Veure les activitats'), findsOneWidget);
  });
}
