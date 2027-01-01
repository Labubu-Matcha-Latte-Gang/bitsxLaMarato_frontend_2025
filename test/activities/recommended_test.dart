import 'dart:math';

import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/sorting_engine.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/sorting_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/recommended_page.dart';
import 'package:bitsxlamarato_frontend_2025/models/activity_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/theme/type.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/card_fan.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/shell/patient_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

Activity activity(String name) => Activity(
      id: name, title: name, description: 'Una activitat.', activityType: 'memory',
      difficulty: 2,
    );

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('recommendation fits all viewports at scale $scale', (tester) async {
      await pumpAtSizes(tester, () => PatientShell(
        currentRoute: '/recommended',
        child: RecommendedPage(loadActivities: () async => [activity('Memory Animals')]),
      ), textScale: scale, check: (_) {
        expect(find.text('Memory Animals', skipOffstage: false), findsOneWidget);
        expect(find.byType(CardFan, skipOffstage: false), findsOneWidget);
      });
    });
  }

  testWidgets('retries and shows an 18 px empty state inside the shell', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: PatientShell(
        currentRoute: '/recommended',
        child: RecommendedPage(loadActivities: () async {
          if (++calls == 1) throw StateError('offline');
          return [];
        }),
      ),
    ));
    await tester.pumpAndSettle();
    final error = find.text('Comprova la connexió i torna-ho a provar.');
    expect(tester.widget<Text>(error).style!.fontSize, 18);
    await tester.tap(find.text('Torna-ho a provar'));
    await tester.pumpAndSettle();
    final empty = find.text('Mentrestant, en pots triar una del catàleg.');
    expect(tester.widget<Text>(empty).style!.fontSize, 18);
    expect(NsTextSize.of(tester.element(empty)), 18);
  });

  testWidgets('shows the type of an activity the app does not know', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: PatientShell(
        currentRoute: '/recommended',
        child: RecommendedPage(loadActivities: () async => [
          Activity(id: 'secret-id', title: 'Prova', description: 'Descripció.',
              activityType: 'speed', difficulty: 1.5),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Tipus'), findsOneWidget);
    expect(find.text('speed'), findsOneWidget);
    expect(find.textContaining('secret-id'), findsNothing);
  });

  testWidgets('a non-memory recommendation starts its registered named route', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      routes: {
        '/activities/sudoku?level=easy': (_) => const Scaffold(body: Text('Sudoku route')),
      },
      home: PatientShell(
        currentRoute: '/recommended',
        child: RecommendedPage(loadActivities: () async => [activity('Sudoku (fàcil)')]),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(CardFan), findsNothing);
    await tester.tap(find.text('Comença l’activitat'));
    await tester.pumpAndSettle();
    expect(find.text('Sudoku route'), findsOneWidget);
  });

  testWidgets('a Sorting recommendation opens the game; Back returns to it and '
      'leaving after the result lands on the catalogue', (tester) async {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    await SessionManager.saveToken('token');
    ApiService.configure(
      baseUrl: 'http://api.test',
      client: MockClient((_) async => http.Response('{}', 200)),
    );
    addTearDown(() async {
      await SessionManager.logout();
      ApiService.reset();
    });
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final time = DateTime(2025, 12, 22, 12);
    final entry = sortingEntries['guided']!;
    // The same game without a screen: it knows the right target of each card.
    final shadow = SortingEngine(
        id: entry.id,
        difficulty: entry.difficulty,
        random: Random(1),
        now: () => time)
      ..start();
    addTearDown(shadow.dispose);

    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      navigatorKey: NavigationService.navigatorKey,
      routes: {
        '/activities': (_) => const Scaffold(body: Text('Activity catalogue')),
        '/activities/sorting?level=guided': (_) => SortingPage(
            level: 'guided', now: () => time, random: Random(1)),
      },
      home: PatientShell(
        currentRoute: '/recommended',
        child: RecommendedPage(loadActivities: () async => [activity('Sorting')]),
      ),
    ));
    await tester.pumpAndSettle();
    Future<void> press(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await press(find.text('Comença l’activitat'));
    expect(find.byType(SortingPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SortingPage), findsNothing);
    expect(find.byType(RecommendedPage), findsOneWidget);

    await press(find.text('Comença l’activitat'));
    await press(find.text('Comença'));
    while (!shadow.finished) {
      final target = sortingReferences.indexWhere((r) =>
          sortingMatches(shadow.currentCard, r, shadow.currentRule));
      final name = const [
        'Triangle, vermell, 1 símbol',
        'Quadrat, turquesa, 2 símbols',
        'Cercle, blau, 3 símbols',
        'Estrella, groc, 4 símbols',
      ][target];
      await tester.tap(find.byWidgetPredicate(
          (w) => w is NsPressable && w.label == name));
      shadow.select(target);
      await tester.pumpAndSettle();
    }
    expect(find.text('Activitat completada!'), findsOneWidget);
    await press(find.text('Tanca'));
    expect(find.text('Activity catalogue'), findsOneWidget);
    expect(find.byType(SortingPage), findsNothing);
    // Nothing is left under the catalogue.
    expect(Navigator.of(tester.element(find.text('Activity catalogue'))).canPop(),
        isFalse);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpWidget(const SizedBox());
  });
}
