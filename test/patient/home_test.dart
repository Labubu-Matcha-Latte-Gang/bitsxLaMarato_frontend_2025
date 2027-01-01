import 'package:bitsxlamarato_frontend_2025/features/screens/patient/home_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/patient/recorder/recorder_controller.dart';
import 'package:bitsxlamarato_frontend_2025/models/question_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/theme/tokens.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/shell/patient_shell.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/transcript.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

const _demoNote = 'Resposta de mostra. A la demo no es grava la teva veu.';

Future<Question> _question() async => Question(
      id: 'daily-test',
      text: 'Com et sents avui? Explica’ns com ha anat el teu dia.',
      questionType: 'daily',
      difficulty: 0,
    );

Finder _mic(String label) => find.byWidgetPredicate(
      (widget) => widget is NsPressable && widget.label == label,
    );

Finder _liveMessage(String text) => find.ancestor(
      of: find.text(text),
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.liveRegion == true,
      ),
    );

class _Recorder extends ChangeNotifier implements VoiceRecorder {
  @override
  RecorderState state = RecorderState.idle;

  @override
  Duration elapsed = Duration.zero;

  @override
  String? message;

  @override
  String? transcript;

  int starts = 0;
  int retries = 0;

  @override
  bool get isUploading => state == RecorderState.sending;

  @override
  bool get hasReachedMinimumDuration => elapsed.inSeconds >= 10;

  void show(RecorderState next) {
    state = next;
    notifyListeners();
  }

  @override
  Future<void> start() async {
    starts++;
    show(starts == 1 ? RecorderState.denied : RecorderState.recording);
  }

  @override
  Future<void> stop() async {
    if (!hasReachedMinimumDuration) {
      message = 'Encara falten 10 segons per poder aturar.';
      notifyListeners();
      return;
    }
    show(RecorderState.sending);
  }

  @override
  Future<void> retry() async {
    retries++;
    show(RecorderState.sending);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    SessionManager.profile.value = {'name': 'Anna Maria'};
  });

  tearDown(SessionManager.leaveDemo);

  testWidgets('daily recorder actions, live hint, failure and retry', (tester) async {
    final recorder = _Recorder();
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: Scaffold(
        body: PatientHomePage(
          loadQuestion: _question,
          recorderBuilder: (question, {required isDemo}) {
            expect(question.id, 'daily-test');
            expect(isDemo, isFalse);
            return recorder;
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Hola, Anna'), findsOneWidget);

    await tester.tap(_mic('Prem per començar'));
    await tester.pumpAndSettle();
    expect(find.text('No podem sentir-te'), findsOneWidget);
    expect(_liveMessage('No podem sentir-te'), findsOneWidget);
    // The reason and the remedy are one message.
    expect(
      tester.getSemantics(find.text('No podem sentir-te')),
      containsSemantics(isLiveRegion: true),
    );
    expect(tester.getSemantics(find.text('No podem sentir-te')).label,
        contains('no té permís'));
    await tester.tap(_mic('Torna a demanar el micròfon'));
    await tester.pump();
    expect(recorder.starts, 2);
    expect(find.text('Gravant…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    // The title is said once: it does not change with the hint under it.
    expect(
      tester.getSemantics(find.text('Gravant…')),
      containsSemantics(isLiveRegion: true, label: 'Gravant…'),
    );

    await tester.tap(_mic('Atura i envia'));
    await tester.pump();
    const hint = 'Encara falten 10 segons per poder aturar.';
    expect(find.text(hint), findsOneWidget);
    expect(_liveMessage(hint), findsOneWidget);

    recorder.elapsed = const Duration(seconds: 10);
    recorder.show(RecorderState.recording);
    await tester.pump();
    expect(find.text('Quan acabis, prem el botó per enviar.'), findsOneWidget);
    await tester.tap(_mic('Atura i envia'));
    await tester.pumpAndSettle();
    expect(tester.widget<NsPressable>(_mic('S’està processant la resposta')).onPressed, isNull);
    expect(_liveMessage('S’està processant la resposta'), findsOneWidget);

    recorder.show(RecorderState.failed);
    await tester.pumpAndSettle();
    expect(_liveMessage('No s’ha pogut enviar la gravació'), findsOneWidget);
    await tester.tap(find.text('Torna-ho a provar'));
    await tester.pumpAndSettle();
    expect(recorder.retries, 1);

    recorder.transcript = 'Em sento bé.';
    recorder.show(RecorderState.done);
    await tester.pumpAndSettle();
    expect(tester.widget<Transcript>(find.byType(Transcript)).text, 'Em sento bé.');
    expect(find.text(_demoNote), findsNothing);
    expect(_liveMessage('Resposta enregistrada!'), findsOneWidget);
    expect(
      tester.widget<NsButton>(
        find.ancestor(of: find.text('Veure les activitats'), matching: find.byType(NsButton)),
      ).focusNode?.hasFocus,
      isTrue,
    );
  });

  testWidgets('the focus ring of the microphone shows on its fill',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: Scaffold(
        body: PatientHomePage(
          loadQuestion: _question,
          recorderBuilder: (_, {required isDemo}) => _Recorder(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    // Inside the accent circle, as the design draws it (`.mic:focus-visible`).
    expect(tester.widget<NsPressable>(_mic('Prem per començar')).ringColor,
        NsColors.dark.onAccent);
  });

  testWidgets('a microphone refused again is said again', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: Scaffold(
        body: PatientHomePage(
          loadQuestion: _question,
          recorderBuilder: (_, {required isDemo}) =>
              _Recorder()..state = RecorderState.denied,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    tester.takeAnnouncements();
    // The state and so the live text stay as they are.
    await tester.tap(_mic('Torna a demanar el micròfon'));
    await tester.pumpAndSettle();
    final said = [for (final a in tester.takeAnnouncements()) a.message];
    expect(said, hasLength(1));
    expect(said.single, startsWith('No podem sentir-te'));
    expect(said.single, contains('no té permís'));
  });

  testWidgets('a failed question can be loaded again', (tester) async {
    var loads = 0;
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: Scaffold(
        body: PatientHomePage(
          loadQuestion: () async {
            if (++loads == 1) throw StateError('offline');
            return _question();
          },
          recorderBuilder: (_, {required isDemo}) => _Recorder(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('No s’ha pogut carregar la pregunta'), findsOneWidget);
    await tester.tap(find.text('Torna-ho a provar'));
    await tester.pumpAndSettle();
    expect(_mic('Prem per començar'), findsOneWidget);
  });

  testWidgets('a saved silent answer omits the transcript introduction',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: Scaffold(
        body: PatientHomePage(
          loadQuestion: _question,
          recorderBuilder: (_, {required isDemo}) =>
              _Recorder()
                ..state = RecorderState.done
                ..transcript = ' ',
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Resposta enregistrada!'), findsOneWidget);
    expect(find.text('Això és el que hem entès:'), findsNothing);
    expect(find.byType(Transcript), findsNothing);
  });

  for (final scale in [1.0, 2.0]) {
    for (final state in RecorderState.values) {
      testWidgets('demo daily recorder $state at all sizes, scale $scale', (tester) async {
        SessionManager.enterDemo({'name': 'Demo', 'user_type': 'patient'});
        await pumpAtSizes(
          tester,
          () => PatientShell(
            currentRoute: '/patient',
            child: PatientHomePage(
              loadQuestion: _question,
              recorderBuilder: (_, {required isDemo}) => _Recorder()
                ..state = state
                ..transcript = 'Avui em sento força bé. He dormit bé i tinc energia '
                    'per fer les activitats cognitives.',
            ),
          ),
          textScale: scale,
          act: state == RecorderState.done
              ? () async {
                  await tester.scrollUntilVisible(
                    find.text(_demoNote),
                    100,
                    scrollable: find.descendant(
                      of: find.byType(CustomScrollView),
                      matching: find.byType(Scrollable),
                    ),
                  );
                }
              : null,
          check: (_) {
            expect(find.text('Hola, Demo', skipOffstage: false), findsOneWidget);
            expect(find.text(_demoNote), state == RecorderState.done ? findsOneWidget : findsNothing);
          },
        );
      });
    }
  }
}
