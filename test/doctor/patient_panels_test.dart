// The tabs Parla, Respostes and Resultats, reached through the patient page.
// All people and figures are invented.
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/panels/results_panel.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/patient_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/panels/panel_parts.dart';
import 'package:bitsxlamarato_frontend_2025/routing/patient_key.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/patient_repository.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/transcript.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/doctor.dart';
import '../helpers/sizes.dart';

final _now = DateTime(2025, 12, 22, 12);

String _ago(int days) =>
    _now.subtract(Duration(days: days)).toUtc().toIso8601String();

Map<String, dynamic> _score(int daysAgo, String title, double score,
        {int seconds = 125, String? type}) =>
    {
      'activity_title': title,
      'activity_type': type,
      'completed_at': _ago(daysAgo),
      'score': score,
      'seconds_to_finish': seconds,
    };

Map<String, dynamic> _answer(
        int daysAgo, String type, String question, String? text,
        [Map<String, num> analysis = const {}]) =>
    {
      'question': {'id': 'q$daysAgo$type', 'text': question, 'question_type': type},
      'answered_at': _ago(daysAgo),
      'answer_text': text,
      'analysis': analysis,
    };

final _key = patientKey('real@exemple.test');

void main() {
  late PatientRepository repository;

  setUpAll(() async {
    final font = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await font.load();
  });

  setUp(() async {
    await signInDoctor();
    repository = PatientRepository();
  });

  tearDown(() async {
    repository.dispose();
    await signOut();
  });

  void record({
    List<Map<String, dynamic>>? scores,
    List<Map<String, dynamic>> sessions = const [],
    List<Map<String, dynamic>> answers = const [],
  }) {
    final api = FakeBackend(
      people: {'real': ('Nom', 'Autèntic')},
      mine: ['real'],
      activity: {},
    );
    api.records['real'] = {
      ...recordJson('real', 'Nom', 'Autèntic'),
      'scores': scores ?? [_score(0, 'Memory Animals', 8)],
      'sessions': sessions,
      'questions': answers,
    };
  }

  Widget page([String? id]) =>
      PatientPage(id: id ?? _key, repository: repository, now: () => _now);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tab(WidgetTester tester, PatientTab tab) async {
    await tester.ensureVisible(find.text(tab.label));
    await tester.pump();
    await tester.tap(find.text(tab.label));
    await settle(tester);
  }

  Future<void> open(WidgetTester tester, PatientTab at,
      {Size size = const Size(1440, 900), String? id}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      navigatorKey: NavigationService.navigatorKey,
      home: page(id),
    ));
    await settle(tester);
    await tab(tester, at);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  testWidgets('speech: the last eight sessions, nine names, gaps as a dash',
      (tester) async {
    record(sessions: [
      // Newest first: the panel orders them itself. The ninth is too old.
      for (var i = 0; i < 9; i++)
        {
          'created_at': _ago(i),
          'metrics': {
            'sentence_count': i == 0 ? 6 : 5,
            'pronoun_noun_ratio': 0.5,
            'avg_sentence_length': 12.4,
            'unknown_key': 99,
            if (i == 8) 'noun_count': 14,
          },
        },
    ]);
    await open(tester, PatientTab.speech);
    expect(find.text('Evolució de les mètriques de la parla'), findsOneWidget);
    expect(find.text('Darreres 8 respostes. El número és el darrer valor.'),
        findsOneWidget);
    for (final name in speechMetrics.values) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    expect(find.text('6'), findsOneWidget);
    expect(find.text('0,50'), findsOneWidget);
    expect(find.text('12,4'), findsOneWidget);
    // The six that no session has, the ninth session's among them.
    expect(find.text('—'), findsNWidgets(6));
    expect(find.text('99'), findsNothing);
    expect(find.textContaining('unknown'), findsNothing);
    // The trend line in words: its two ends.
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp(r'primer valor 5, darrer valor 6$')),
        findsOneWidget);
    semantics.dispose();
    await close(tester);
  });

  testWidgets('speech: without sessions, one value per answer', (tester) async {
    record(answers: [
      _answer(1, 'words', 'Pregunta', 'Text', {'noun_count': 9}),
      _answer(2, 'diary', 'Diari', 'Text', {'noun_count': 11}),
      // Carries none of the nine.
      _answer(3, 'speed', 'Pregunta', 'Text', {'sentiment': .2}),
    ]);
    await open(tester, PatientTab.speech);
    expect(find.text('Darreres 2 respostes. El número és el darrer valor.'),
        findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    await close(tester);
  });

  testWidgets('speech: one answer is counted in the singular', (tester) async {
    record(answers: [
      _answer(1, 'words', 'Pregunta', 'Text', {'noun_count': 9}),
    ]);
    await open(tester, PatientTab.speech);
    expect(find.text('Darrera resposta. El número és el darrer valor.'),
        findsOneWidget);
    await close(tester);
  });

  testWidgets('speech: nothing at all shows nine dashes and no count',
      (tester) async {
    record();
    await open(tester, PatientTab.speech);
    expect(find.text('—'), findsNWidgets(9));
    expect(find.textContaining('Darreres'), findsNothing);
    await close(tester);
  });

  testWidgets('answers: the newest of the day and of the diary, its metrics',
      (tester) async {
    record(answers: [
      _answer(5, 'words', 'Vella?', 'Resposta vella'),
      _answer(0, 'concentration', 'Com et sents avui?', 'Avui bé', {
        'sentiment': .7,
        'coherence': .85,
        'vocabulary_richness': .6,
        'unknown_key': 3,
      }),
      _answer(1, 'diary', 'Què has fet?', 'He caminat', {'noun_count': 12}),
    ]);
    await open(tester, PatientTab.answers);
    expect(find.text('Respostes de preguntes'), findsOneWidget);
    expect(find.text('Respostes del diari'), findsOneWidget);
    // The summary above says it too.
    expect(find.text('Avui, 12:00'), findsNWidgets(2));
    expect(find.text('Ahir'), findsOneWidget);
    expect(find.text('Com et sents avui?'), findsOneWidget);
    expect(tester.widgetList<Transcript>(find.byType(Transcript)).map((t) => t.text),
        ['Avui bé', 'He caminat']);
    for (final fact in [
      'Sentiment 0,70',
      'Coherència 0,85',
      'Riquesa de vocabulari 0,60',
      'Freqüència de substantius 12',
    ]) {
      expect(
          find.byWidgetPredicate((w) =>
              w is Semantics &&
              w.properties.label == fact.replaceFirst(RegExp(r' (?=[\d,]+$)'), ': ')),
          findsOneWidget,
          reason: fact);
    }
    expect(find.textContaining('unknown', findRichText: true), findsNothing);
    await close(tester);
  });

  testWidgets('answers: none shows a dash in both, and no facts',
      (tester) async {
    record();
    await open(tester, PatientTab.answers);
    expect(find.text('—'), findsNWidgets(2));
    expect(find.byType(Transcript), findsNothing);
    expect(find.textContaining('Sentiment', findRichText: true), findsNothing);
    await close(tester);
  });

  testWidgets('results: areas, the last ten, names, date and time',
      (tester) async {
    record(scores: [
      for (var i = 0; i < 12; i++) _score(i, 'TEST - Stroop Test', 7),
      _score(0, 'Memory dels animals', 9, seconds: 65),
    ]);
    await open(tester, PatientTab.results);
    expect(find.text('Puntuació mitjana per àmbit'), findsOneWidget);
    expect(find.text('Puntuacions recents'), findsOneWidget);
    // The registry's names, never the API's.
    expect(find.text('Memory Animals'), findsOneWidget);
    expect(find.text('Stroop Test'), findsNWidgets(9));
    expect(find.text('22 des, 1 min 05 s'), findsOneWidget);
    expect(find.text('13 des, 2 min 05 s'), findsNothing);
    expect(find.text('14 des, 2 min 05 s'), findsOneWidget);
    // No words score: a dash for that area only.
    expect(find.text('—'), findsOneWidget);
    await close(tester);
  });

  for (final still in [false, true]) {
    testWidgets('results: the scores count up when the tab is picked'
        '${still ? ', not when calm' : ''}', (tester) async {
      if (still) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      }
      final semantics = tester.ensureSemantics();
      record();
      await open(tester, PatientTab.scores);
      await tester.ensureVisible(find.text(PatientTab.results.label));
      await tester.pump();
      await tester.tap(find.text(PatientTab.results.label));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      // On screen the numbers are on their way; a screen reader has the score.
      final shown = find.descendant(
          of: find.byType(ResultsPanel), matching: find.text('80'));
      expect(shown, still ? findsNWidgets(2) : findsNothing);
      expect(find.bySemanticsLabel(RegExp(r'Memory Animals\n80')),
          findsOneWidget);
      await settle(tester);
      expect(shown, findsNWidgets(2));
      semantics.dispose();
      await close(tester);
    });
  }

  testWidgets('a long answer scrolls at every size', (tester) async {
    record(answers: [
      _answer(0, 'words', 'Pregunta llarga? ' * 6, 'paraula ' * 300, {
        for (final key in speechMetrics.keys) key: 12.5,
      }),
      _answer(1, 'diary', 'Diari', 'x' * 120),
    ]);
    for (final size in nsSizes) {
      await open(tester, PatientTab.answers, size: size);
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.pumpWidget(const SizedBox());
    }
    await close(tester);
  });

  testWidgets('every size, each of the three tabs, demo patients',
      (tester) async {
    await DemoMode.activate(role: 'doctor');
    for (final at in [
      PatientTab.speech,
      PatientTab.answers,
      PatientTab.results
    ]) {
      for (final scale in [1.0, 1.3]) {
        await pumpAtSizes(
            tester, () => page(patientKey('demo@exemple.test')),
            textScale: scale, act: () async {
          await settle(tester);
          await tab(tester, at);
        });
      }
    }
    await tester.pump(const Duration(seconds: 6));
  });
}
