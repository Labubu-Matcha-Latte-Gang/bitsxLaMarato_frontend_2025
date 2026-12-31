import 'package:bitsxlamarato_frontend_2025/features/screens/activities/recommended_page.dart';
import 'package:bitsxlamarato_frontend_2025/models/activity_models.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/theme/type.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/card_fan.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/shell/patient_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/sizes.dart';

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

  testWidgets('a Sorting recommendation returns to the catalogue', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      routes: {
        '/activities': (_) => const Scaffold(body: Text('Activity catalogue')),
        '/activities/sorting?level=guided': (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tancar'),
          ),
        ),
      },
      home: PatientShell(
        currentRoute: '/recommended',
        child: RecommendedPage(loadActivities: () async => [activity('Sorting')]),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comença l’activitat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tancar'));
    await tester.pumpAndSettle();
    expect(find.text('Activity catalogue'), findsOneWidget);
  });
}
