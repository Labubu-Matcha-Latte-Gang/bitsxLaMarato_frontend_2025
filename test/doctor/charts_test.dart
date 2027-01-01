// The score and speed charts, reached through the tabs of the patient page.
// All people and figures are invented.
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/panels/speed_panel.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/patient_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/doctor/widgets/doctor_table.dart';
import 'package:bitsxlamarato_frontend_2025/routing/patient_key.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/patient_repository.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/chips.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/week_chart.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/doctor.dart';
import '../helpers/sizes.dart';

final _now = DateTime(2025, 12, 22, 12);

/// A run [week] windows back, 0 for the newest.
Map<String, dynamic> _run(String title, int week, double score, int seconds) => {
      'activity_title': title,
      'completed_at':
          _now.subtract(Duration(days: 7 * week)).toUtc().toIso8601String(),
      'score': score,
      'seconds_to_finish': seconds,
    };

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

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Widget page(String email) => PatientPage(
      id: patientKey(email), repository: repository, now: () => _now);

  Future<void> open(WidgetTester tester, List<Map<String, dynamic>> runs,
      {Size size = const Size(1440, 900)}) async {
    final api = FakeBackend(
        people: {'real': ('Nom', 'Autèntic')}, mine: ['real'], activity: {});
    api.records['real'] = {
      ...recordJson('real', 'Nom', 'Autèntic'),
      'scores': runs,
    };
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      navigatorKey: NavigationService.navigatorKey,
      home: page('real@exemple.test'),
    ));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  WeekChart chart(WidgetTester tester) =>
      tester.widget(find.byType(WeekChart));

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pump();
    await tester.tap(what);
    await settle(tester);
  }

  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is NsButton && w.label == label);
  Finder chip(String label) =>
      find.byWidgetPredicate((w) => w is NsChip && w.label == label);
  DoctorTable table(WidgetTester tester) =>
      tester.widget(find.byType(DoctorTable));

  testWidgets('scores: eight points, sentence, table and axis',
      (tester) async {
    await open(tester, [
      for (var week = 0; week < 8; week++)
        _run('Memory Animals', week, 9 - week * .1, 100),
    ]);
    expect(chart(tester).values, [83, 84, 85, 86, 87, 88, 89, 90]);
    expect(chart(tester).ticks, [60, 80, 100]);
    expect(
        chart(tester).label,
        'Progressió global: de 83 punts el 3 de novembre a 90 '
        'la setmana del 22 des, sobre 100');
    expect(find.bySemanticsLabel(chart(tester).label), findsOneWidget);

    await tap(tester, button('Taula'));
    expect(find.byType(WeekChart), findsNothing);
    expect(table(tester).header,
        ['Setmana', 'Progressió global', 'Memòria', 'Paraules', 'Concentració']);
    expect(table(tester).rows.first, ['3 nov', '83', '83', '—', '—']);
    expect([for (final r in table(tester).rows) r[1]],
        ['83', '84', '85', '86', '87', '88', '89', '90']);
    await tap(tester, button('Gràfic'));
    expect(find.byType(WeekChart), findsOneWidget);
    await close(tester);
  });

  // A view that starts to scroll is built anew on the web, which drops the
  // focus of "Taula".
  testWidgets('the panel offers scrolling with its chart too', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, [_run('Memory Animals', 0, 9, 100)]);
    SemanticsNode? node =
        tester.getSemantics(find.text('Progressió de puntuacions'));
    while (node != null &&
        !node.getSemanticsData().hasAction(SemanticsAction.scrollUp)) {
      node = node.parent;
    }
    expect(node, isNotNull);
    await close(tester);
    semantics.dispose();
  });

  testWidgets('scores: the axis goes lower with the series, gaps stay',
      (tester) async {
    await open(tester, [
      _run('Memory Animals', 7, 5, 60),
      _run('Memory Animals', 5, 9, 60),
      _run('Wordle', 0, 3, 60),
    ]);
    expect(chart(tester).values,
        [50, null, 90, null, null, null, null, 30]);
    expect(chart(tester).ticks, [0, 20, 40, 60, 80, 100]);
    await tap(tester, chip('Memòria'));
    expect(chart(tester).values,
        [50, null, 90, null, null, null, null, null]);
    expect(chart(tester).ticks, [40, 60, 80, 100]);
    expect(
        chart(tester).label,
        'Memòria: de 50 punts el 3 de novembre a 90 '
        'la setmana del 17 nov, sobre 100');
    await close(tester);
  });

  testWidgets('no point and one point', (tester) async {
    await open(tester, [_run('Memory Animals', 0, 8, 0)]);
    expect(chart(tester).values.whereType<double>(), [80]);
    expect(chart(tester).label, contains('de 80 punts el 22 de desembre'));
    await tap(tester, chip('Paraules'));
    expect(chart(tester).values.whereType<double>(), isEmpty);
    expect(chart(tester).label, 'Paraules: —');
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('speed: mean seconds of finished runs', (tester) async {
    await open(tester, [
      _run('Memory Animals', 1, 8, 100),
      _run('Memory Animals', 0, 8, 110),
      _run('Memory Animals', 0, 8, 131),
      _run('Memory Animals', 0, 8, 0),
      _run('Stroop Test', 0, 8, 60),
    ]);
    await tap(tester, find.text('Velocitat'));
    expect(chart(tester).values,
        [null, null, null, null, null, null, 100, 121]);
    expect(chart(tester).ticks, [0, 60, 120, 180]);
    expect(
        chart(tester).label,
        'Memory Animals: de 100 segons el 15 de desembre a 121 '
        'la setmana del 22 des');
    expect(
        find.text('Memory Animals. Segons per completar (menys és millor)'),
        findsOneWidget);
    await tap(tester, button('Taula'));
    expect(table(tester).header,
        ['Setmana', 'Memòria', 'Paraules', 'Concentració']);
    expect(table(tester).rows.last, ['22 des', '121 s', '—', '60 s']);
    await close(tester);
  });

  test('speed axis: the next full minute above the highest', () {
    expect(speedTicks([]), [0, 60]);
    expect(speedTicks([59]), [0, 60]);
    expect(speedTicks([60]), [0, 60, 120]);
    expect(speedTicks([196]), [0, 60, 120, 180, 240]);
    expect(speedTicks([3600]).last, greaterThan(3600));
    expect(speedTicks([3600]).length, lessThan(8));
  });

  testWidgets('the pointer shows the week and value, not over a gap',
      (tester) async {
    await open(tester, [
      _run('Memory Animals', 7, 7, 60),
      _run('Memory Animals', 0, 8, 60),
    ]);
    final box = tester.getRect(find.byType(WeekChart));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(Offset(box.right - 22, box.center.dy));
    await tester.pump();
    expect(find.text('22 des: 80 punts'), findsOneWidget);
    await mouse.moveTo(box.center);
    await tester.pump();
    expect(find.textContaining('punts'), findsNothing);
    await mouse.moveTo(Offset(box.left + 48, box.center.dy));
    await tester.pump();
    expect(find.text('3 nov: 70 punts'), findsOneWidget);
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(find.text('3 nov: 70 punts'), findsNothing);
    await close(tester);
  });

  testWidgets('at 390x844 the tab content scrolls and the page does not',
      (tester) async {
    await open(tester, [_run('Memory Animals', 0, 8, 60)],
        size: const Size(390, 844));
    await tap(tester, button('Taula'));
    final states = tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .where((s) => s.position.axis == Axis.vertical)
        .toList();
    expect(states.first.position.maxScrollExtent, 0);
    expect(states.last.position.maxScrollExtent, greaterThan(0));
    await close(tester);
  });

  testWidgets('both charts and tables fit every size', (tester) async {
    await DemoMode.activate(role: 'doctor');
    for (final tab in ['Puntuacions', 'Velocitat']) {
      for (final asTable in [false, true]) {
        await pumpAtSizes(
          tester,
          () => page('demo@exemple.test'),
          act: () async {
            await settle(tester);
            await tap(tester, find.text(tab));
            if (asTable) await tap(tester, button('Taula'));
          },
          check: (_) => expect(
              find.byType(asTable ? DoctorTable : WeekChart,
              skipOffstage: false), findsOneWidget),
        );
      }
    }
    await tester.pump(const Duration(seconds: 6));
  });
}
