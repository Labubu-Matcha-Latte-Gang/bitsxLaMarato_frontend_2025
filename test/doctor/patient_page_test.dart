// The patient page: header, summary, tabs and states, and nothing of a session
// that has ended. All people and figures are invented.
import 'dart:async';

import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/patient_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/widgets/patient_summary_view.dart';
import 'package:bitsxlamarato_frontend_2025/routing/patient_key.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/patient_repository.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/ns_tabs.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/state_box.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/doctor.dart';
import '../helpers/sizes.dart';

final _now = DateTime(2025, 12, 22, 12);

String _ago(int days) =>
    _now.subtract(Duration(days: days)).toUtc().toIso8601String();

/// One memory score in each of the last weeks, the newest [last] days ago.
Map<String, dynamic> _record(String id, List<double> scores, {int last = 0}) => {
      ...recordJson(id, 'Nom', 'Autèntic'),
      'scores': [
        for (final (i, score) in scores.indexed)
          {
            'activity_title': 'Memory Animals',
            'completed_at': _ago(last + 7 * (scores.length - 1 - i)),
            'score': score,
            'seconds_to_finish': 60,
          },
      ],
    };

FakeBackend _backend({List<double> scores = const [9, 9, 9, 8, 8], int last = 0}) {
  final api = FakeBackend(
    people: {'real': ('Nom', 'Autèntic')},
    mine: ['real'],
    activity: {},
  );
  api.records['real'] = _record('real', scores, last: last);
  return api;
}

final _key = patientKey('real@exemple.test');

void main() {
  late PatientRepository repository;

  // How high the page is depends on the real font's widths.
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

  Widget page([String? id]) =>
      PatientPage(id: id ?? _key, repository: repository, now: () => _now);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester,
      {String? id, Size size = const Size(1440, 900)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      navigatorKey: NavigationService.navigatorKey,
      home: page(id),
    ));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is NsButton && w.label == label);

  /// Nothing that names or describes the patient of the fake backend.
  void expectNothing() {
    for (final text in ['Nom Autèntic', 'real@exemple.test', '50 anys']) {
      expect(find.textContaining(text, findRichText: true), findsNothing,
          reason: text);
    }
    expect(find.byType(PatientSummaryView), findsNothing);
    expect(find.byType(NsTabs<PatientTab>), findsNothing);
    expect(button('Codi QR'), findsNothing);
  }

  testWidgets('header, summary and tabs; a missing fact is left out',
      (tester) async {
    final api = _backend();
    await open(tester);
    expect(api.requests, [
      '/user/doctor/patients/mine?include=activity',
      '/user/real@exemple.test?graphs=false',
    ]);
    expect(find.text('Nom Autèntic'), findsOneWidget);
    expect(find.text('real@exemple.test'), findsOneWidget);
    expect(find.textContaining('50 anys', findRichText: true), findsOneWidget);
    expect(find.textContaining('Dona', findRichText: true), findsOneWidget);
    for (final name in ['Pes', 'Alçada', 'Diagnòstic']) {
      expect(find.textContaining(name, findRichText: true), findsNothing);
    }
    expect(button('Codi QR'), findsOneWidget);
    expect(button('Descarrega l’informe'), findsOneWidget);
    // Today and a week ago.
    expect(find.text('2 dies'), findsOneWidget);
    for (final tab in PatientTab.values) {
      expect(find.text(tab.label), findsOneWidget);
    }
    await close(tester);
  });

  for (final (name, scores, last, sentence, flagged) in <(String, List<double>, int, String, bool)>[
    (
      'fell',
      [9.0, 9, 9, 8, 8],
      0,
      'La puntuació global ha baixat 10 punts en 4 setmanes. On més canvia és en memòria (−10).',
      true
    ),
    (
      'rose',
      [8.0, 8, 8, 9, 9],
      0,
      'La puntuació global ha pujat 10 punts en 4 setmanes. On més canvia és en memòria (+10).',
      false
    ),
    (
      'held',
      [8.0, 8, 8, 8, 8],
      0,
      'La puntuació global s’ha mantingut estable les darreres 4 setmanes.',
      false
    ),
    (
      'short',
      [8.0],
      0,
      'Encara no hi ha prou setmanes per calcular el canvi.',
      false
    ),
    (
      'idle, held',
      [8.0, 8, 8, 8, 8],
      12,
      'Fa 12 dies que no hi ha activitat. Fins llavors, la puntuació global era estable.',
      true
    ),
    (
      'idle, fell',
      [9.0, 9, 9, 8, 8],
      12,
      'Fa 12 dies que no hi ha activitat. Fins llavors, la puntuació global havia baixat 10 punts en 4 setmanes.',
      true
    ),
  ]) {
    testWidgets('the sentence: $name', (tester) async {
      _backend(scores: scores, last: last);
      await open(tester);
      expect(find.textContaining(sentence, findRichText: true), findsOneWidget);
      expect(find.text('Per revisar'), flagged ? findsOneWidget : findsNothing);
      await close(tester);
    });
  }

  testWidgets('an unknown key shows the error and asks for no record',
      (tester) async {
    final api = _backend();
    await open(tester, id: patientKey('other@exemple.test'));
    expect(find.text('No s’ha pogut carregar el pacient'), findsOneWidget);
    expect(api.requests, hasLength(1));
    expect(button('Els meus pacients'), findsOneWidget);
    expectNothing();
    await close(tester);
  });

  testWidgets('403 shows the error without the server’s text, then retries',
      (tester) async {
    final api = _backend();
    api.statuses['real@exemple.test'] = 403;
    await open(tester);
    expect(find.text('No s’ha pogut carregar el pacient'), findsOneWidget);
    expect(
        find.text('Revisa la connexió o comprova que encara el tens assignat.'),
        findsOneWidget);
    expectNothing();

    api.statuses.clear();
    await tester.tap(button('Torna-ho a provar'));
    await settle(tester);
    expect(find.text('Nom Autèntic'), findsOneWidget);
    await close(tester);
  });

  testWidgets('loading: the header from the list before the record',
      (tester) async {
    final api = _backend();
    final gate = api.gates['real@exemple.test'] = Completer<void>();
    await open(tester);
    expect(find.text('S’està carregant el pacient…'), findsOneWidget);
    expect(find.text('Nom Autèntic'), findsOneWidget);
    expect(button('Codi QR'), findsNothing);
    gate.complete();
    await settle(tester);
    expect(find.byType(PatientSummaryView), findsOneWidget);
    await close(tester);
  });

  testWidgets('a patient without data has no summary, tabs or actions',
      (tester) async {
    _backend(scores: []);
    await open(tester);
    expect(find.text('Encara no hi ha dades'), findsOneWidget);
    expect(find.byType(NsTabs<PatientTab>), findsNothing);
    expect(find.byType(PatientSummaryView), findsNothing);
    expect(button('Codi QR'), findsNothing);
    await close(tester);
  });

  testWidgets('tabs by keyboard', (tester) async {
    _backend();
    await open(tester);
    NsTabs<PatientTab> tabs() => tester.widget(find.byType(NsTabs<PatientTab>));
    FocusNode node(String label) => Focus.of(tester.element(find.text(label)));
    node('Puntuacions').requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settle(tester);
    expect(tabs().value, PatientTab.speed);
    expect(node('Velocitat').hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await settle(tester);
    expect(tabs().value, PatientTab.results);
    await close(tester);
  });

  // The page's own guard: ApiService drops an answer of another kind of
  // session itself, but not what is already on screen, and not another
  // doctor's sign-in.
  testWidgets('what is on screen goes when the session ends', (tester) async {
    final api = _backend();
    await open(tester);
    expect(find.text('Nom Autèntic'), findsOneWidget);
    final asked = api.requests.length;
    await DemoMode.activate(role: 'doctor');
    await settle(tester);
    expectNothing();
    expect(find.text('No s’ha pogut carregar el pacient'), findsOneWidget);
    expect(api.requests, hasLength(asked));
    await DemoMode.deactivate();
    await close(tester);
  });

  testWidgets('a record that arrives for another doctor is not shown',
      (tester) async {
    final api = _backend();
    final gate = api.gates['real@exemple.test'] = Completer<void>();
    await open(tester);
    await SessionManager.saveUserData({
      'email': 'altre@exemple.test',
      'name': 'Altre',
      'surname': 'Metge',
      'user_type': 'doctor',
    });
    await tester.pump();
    gate.complete();
    await settle(tester);
    expectNothing();
    expect(find.text('No s’ha pogut carregar el pacient'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the demo asks the backend nothing', (tester) async {
    final api = _backend();
    await DemoMode.activate(role: 'doctor');
    await open(tester, id: patientKey('demo@exemple.test'));
    expect(find.text('Demo Pacient'), findsOneWidget);
    expect(find.byType(PatientSummaryView), findsOneWidget);
    expect(api.requests, isEmpty);
    await close(tester);
  });

  testWidgets('every size: loaded, without data, error; the page stays still',
      (tester) async {
    _backend();
    await DemoMode.activate(role: 'doctor');
    await pumpAtSizes(
      tester,
      () => page(patientKey('demo@exemple.test')),
      act: () => settle(tester),
      check: (size) {
        expect(find.byType(PatientSummaryView), findsOneWidget);
        if (size == const Size(390, 844)) {
          final outer = tester.state<ScrollableState>(
              find.byType(Scrollable).first);
          expect(outer.position.maxScrollExtent, 0);
        }
      },
    );
    await pumpAtSizes(tester, () => page('0'),
        act: () => settle(tester),
        check: (_) => expect(find.byType(StateBox), findsOneWidget));
    await tester.pump(const Duration(seconds: 6));
  });

  // These two addresses have the same key.
  for (final (what, email, shown) in [
    ('from the list', 'p2222382@exemple.test', 'Dos Segon'),
    ('from the address alone', null, null),
  ]) {
    testWidgets('two patients with one key, opened $what', (tester) async {
      FakeBackend(
        people: {'p2039599': ('U', 'Primer'), 'p2222382': ('Dos', 'Segon')},
        mine: ['p2039599', 'p2222382'],
        activity: {},
      );
      final key = patientKey('p2039599@exemple.test');
      expect(patientKey('p2222382@exemple.test'), key);
      await tester.pumpWidget(MaterialApp(
        theme: nsTheme(Brightness.dark),
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          settings: RouteSettings(arguments: email),
          builder: (_) => page(key),
        ),
      ));
      await settle(tester);
      expect(find.text('U Primer'), findsNothing);
      if (shown != null) {
        expect(find.text(shown), findsOneWidget);
      } else {
        expect(find.text('Dos Segon'), findsNothing);
        expect(find.byType(StateBox), findsOneWidget);
      }
      await close(tester);
    });
  }
}
