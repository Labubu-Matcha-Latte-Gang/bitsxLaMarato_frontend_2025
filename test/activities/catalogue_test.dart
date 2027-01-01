import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/demo/demo_data.dart';
import 'package:bitsxlamarato_frontend_2025/domain/activity_registry.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/catalogue_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/memory_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/sorting_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/stroop_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/sudoku_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/wordle_page.dart';
import 'package:bitsxlamarato_frontend_2025/models/activity_models.dart';
import 'package:bitsxlamarato_frontend_2025/routing/page_transition.dart';
import 'package:bitsxlamarato_frontend_2025/routing/routes.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/theme/type.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/ns_dialog.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/shell/patient_shell.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/state_box.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

Future<List<Activity>> _activities() async =>
    DemoData.activities.map(Activity.fromJson).toList();

Activity _activity(String title) => Activity(
    id: 'fixture-$title', title: title, description: 'Una activitat.',
    activityType: 'logic', difficulty: 2);

Widget _page({bool tests = false, Future<List<Activity>> Function()? load}) =>
    PatientShell(
      currentRoute: tests ? '/tests' : '/activities',
      child: CataloguePage(tests: tests, loadActivities: load ?? _activities),
    );

Future<void> _open(WidgetTester tester,
    {bool tests = false, Future<List<Activity>> Function()? load}) async {
  await tester.pumpWidget(MaterialApp(
    theme: nsTheme(Brightness.dark),
    home: _page(tests: tests, load: load),
  ));
  await tester.pumpAndSettle();
}

Finder _dialogText(String text) => find.descendant(
    of: find.byType(NsDialog), matching: find.text(text));

void main() {
  setUp(() => SessionManager.configure(secureStore: InMemorySecureStore()));
  tearDown(SessionManager.leaveDemo);

  testWidgets('every playable registry entry has a route that builds its game',
      (tester) async {
    SessionManager.enterDemo({'name': 'Demo', 'user_type': 'patient'});
    final state = AppState();
    addTearDown(state.dispose);
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    const pages = {
      '/activities/memory-animals': MemoryPage,
      '/activities/memory-monuments': MemoryPage,
      '/activities/sudoku': SudokuPage,
      '/activities/wordle': WordlePage,
      // The old page until T30.
      '/activities/sorting': SortingPage,
      '/tests/stroop': StroopPage,
    };
    for (final entry in allRegisteredActivities) {
      if (!entry.available) {
        expect(entry.route, isNull, reason: entry.displayName);
        continue;
      }
      final route = buildRoute(RouteSettings(name: entry.route), state, calm: true)
          as NsPageRoute<dynamic>;
      expect(route.settings.name, entry.route, reason: entry.displayName);
      final page = route.pageBuilder(
          context, kAlwaysCompleteAnimation, kAlwaysDismissedAnimation);
      expect(page.runtimeType, pages[Uri.parse(entry.route!).path],
          reason: entry.displayName);
    }
  });

  testWidgets('an empty list from the server leaves a state box', (tester) async {
    await _open(tester, load: () async => []);
    expect(find.byType(StateBox), findsOneWidget);
  });

  for (final scale in [1.0, 2.0]) {
    for (final tests in [false, true]) {
      testWidgets('catalogue tests=$tests fits all sizes at scale $scale', (tester) async {
        await pumpAtSizes(tester, () => _page(tests: tests), textScale: scale);
      });
    }
  }

  testWidgets('groups only returned activities and searches without accents', (tester) async {
    await _open(tester, load: () async => [
      _activity('Sudoku (mitjà)'),
      _activity('Memory Animals'),
      _activity('Activitat pròpia'),
    ]);
    expect(find.text('Sudoku'), findsOneWidget);
    expect(find.text('Memory'), findsOneWidget);
    expect(find.text('Wordle'), findsNothing);
    expect(find.text('Activitat pròpia'), findsOneWidget);
    // Neither the id nor the difficulty of an activity is shown.
    expect(find.textContaining('fixture-'), findsNothing);
    expect(find.textContaining('Dificultat'), findsNothing);
    await tester.enterText(find.byType(TextField), 'MITJA');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect([for (final a in tester.takeAnnouncements()) a.message],
        ['1 resultat']);
    expect(find.text('Sudoku (mitjà)'), findsOneWidget);
    expect(find.text('Memory Animals'), findsNothing);
    await tester.enterText(find.byType(TextField), 'escacs');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect([for (final a in tester.takeAnnouncements()) a.message],
        ['Cap resultat']);
    expect(find.text('Cap activitat coincideix amb la cerca'), findsOneWidget);
    await tester.tap(find.text('Mostra-les totes'));
    await tester.pumpAndSettle();
    expect(find.text('Sudoku'), findsOneWidget);
  });

  testWidgets('demo sorting keeps its original title and API sorting shows WCST titles', (tester) async {
    await _open(tester);
    await tester.tap(find.text('Sorting'));
    await tester.pumpAndSettle();
    expect(_dialogText('Sorting'), findsNWidgets(2));
    expect(_dialogText(sortingNames['std']!), findsOneWidget);
    expect(_dialogText(sortingNames['flex']!), findsOneWidget);
    expect(NsTextSize.of(tester.element(_dialogText(sortingNames['std']!))), 18);
    await tester.ensureVisible(_dialogText('Tanca'));
    await tester.pump();
    await tester.tap(_dialogText('Tanca'));
    await tester.pumpAndSettle();
    expect(find.byType(NsDialog), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _open(tester, load: () async => [
      for (final name in sortingNames.values) _activity(name),
    ]);
    await tester.tap(find.text('Sorting'));
    await tester.pumpAndSettle();
    for (final name in sortingNames.values) {
      expect(_dialogText(name), findsOneWidget);
    }
  });

  for (final width in [1440.0, 390.0]) {
    testWidgets('unavailable test dialog keeps 18 px equal-width actions at $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SessionManager.enterDemo({'name': 'Demo', 'user_type': 'patient'});
      await _open(tester, tests: true);
      expect(find.textContaining('WCST'), findsNothing);
      await tester.ensureVisible(find.text('Memoritzar seqüències'));
      await tester.tap(find.text('Memoritzar seqüències'));
      await tester.pumpAndSettle();
      final close = _dialogText('Tanca');
      final open = _dialogText('Obre el Stroop Test');
      final closeButton = find.ancestor(of: close, matching: find.byType(NsButton));
      final openButton = find.ancestor(of: open, matching: find.byType(NsButton));
      expect(NsTextSize.of(tester.element(closeButton)), 18);
      expect(NsTextSize.of(tester.element(openButton)), 18);
      expect(tester.getSize(closeButton).width, tester.getSize(openButton).width);
      expect(tester.getTopLeft(closeButton).dy, lessThan(tester.getTopLeft(openButton).dy));
      await tester.ensureVisible(close);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.byType(NsDialog), findsNothing);
    });
  }

  testWidgets('unknown activity remains visible and shows its unavailable message', (tester) async {
    await _open(tester, load: () async => [_activity('Activitat pròpia')]);
    await tester.tap(find.text('Activitat pròpia'));
    await tester.pumpAndSettle();
    expect(_dialogText('Aquesta activitat no està disponible en aquesta versió.'), findsOneWidget);
  });

  testWidgets('load error and retry use the 18 px patient style', (tester) async {
    var attempts = 0;
    await _open(tester, load: () async {
      if (++attempts == 1) throw StateError('offline');
      return [_activity('Memory Animals')];
    });
    final error = find.text('Comprova la connexió i torna-ho a provar.');
    expect(tester.widget<Text>(error).style!.fontSize, 18);
    await tester.tap(find.text('Torna-ho a provar'));
    await tester.pumpAndSettle();
    expect(find.text('Memory'), findsOneWidget);
  });

  for (final width in [999.0, 1000.0, 1199.0, 1200.0]) {
    testWidgets('the Stroop block uses the expected radius at $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: nsTheme(Brightness.dark),
        home: const Scaffold(body: Center(child: StroopPictureBlock())),
      ));
      final box = tester.widget<Container>(find.descendant(
          of: find.byType(StroopPictureBlock), matching: find.byType(Container)).first);
      final radius = width == 1000 || width == 1199 ? 14.0 : 20.0;
      expect((box.decoration as BoxDecoration).borderRadius, BorderRadius.circular(radius));
    });
  }

  const destinations = [
    ('Memory', 'Memory Animals', MemoryPage),
    ('Memory', 'Memory Monuments', MemoryPage),
    ('Sudoku', 'Sudoku (fàcil)', SudokuPage),
    ('Wordle', 'Wordle Fàcil', WordlePage),
  ];
  for (final (family, title, page) in destinations) {
    testWidgets('tapping $title opens $page through the real route table', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SessionManager.enterDemo({'name': 'Demo', 'user_type': 'patient', 'already_responded_today': true});
      final state = AppState();
      addTearDown(state.dispose);
      await tester.pumpWidget(MaterialApp(
        theme: nsTheme(Brightness.dark),
        onGenerateRoute: (settings) => buildRoute(settings, state, calm: true),
        home: _page(),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text(family));
      await tester.pumpAndSettle();
      final row = _dialogText(title);
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byType(page), findsOneWidget);
    });
  }
}
