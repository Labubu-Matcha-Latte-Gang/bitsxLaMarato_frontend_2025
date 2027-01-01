// The first two places: the demo buttons and the twenty people.
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/landing_screen.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/places/people_figure.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/places/start_place.dart';
import 'package:bitsxlamarato_frontend_2025/l10n/landing_strings.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/test_secure_storage.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    ApiService.reset();
  });

  tearDown(() async {
    await DemoMode.deactivate();
    ApiService.reset();
  });

  Future<void> pump(WidgetTester tester,
      {Size size = const Size(1440, 2000),
      int place = 0,
      bool settle = true}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: LandingScreen(initialPlace: place),
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings, builder: (_) => Text('screen ${settings.name}')),
    ));
    if (settle) await tester.pumpAndSettle();
  }

  for (final (button, kind, home) in [
    ('Demo pacient', SessionKind.demoPatient, '/patient'),
    ('Demo doctor', SessionKind.demoDoctor, '/doctor'),
  ]) {
    testWidgets('$button starts the demo and opens $home', (tester) async {
      await pump(tester);
      await tester.tap(find.descendant(
          of: find.byType(StartPlace), matching: find.text(button)));
      await tester.pumpAndSettle();
      expect(SessionManager.kind.value, kind);
      expect(find.text('screen $home'), findsOneWidget);
      expect(find.byType(LandingScreen, skipOffstage: false), findsNothing);
    });
  }

  testWidgets('twenty people: 3 affected, up to 7 more, 10 not',
      (tester) async {
    await pump(tester, place: 1);
    final painters = tester
        .widgetList<CustomPaint>(find.descendant(
            of: find.byType(PeopleFigure), matching: find.byType(CustomPaint)))
        .map((w) => w.painter)
        .whereType<PersonPainter>()
        .toList();
    expect(painters, hasLength(20));
    final dark = nsTheme(Brightness.dark).colorScheme;
    int filled(double alpha) =>
        painters.where((p) => (p.fill.a - alpha).abs() < .01).length;
    expect(filled(1), 3);
    expect(filled(.34), 7);
    expect(filled(0), 10);
    expect(painters.first.fill, dark.primary);
  });

  testWidgets('the caption is what a screen reader gets for the drawing',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, place: 1);
    expect(
        find.bySemanticsLabel(landingText('fogCaption', 'ca')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('de cada 20|sense dèficit')),
        findsNothing);
    expect(
        find.text('50%', findRichText: true, skipOffstage: false), findsNothing,
        reason: 'the share is part of its label');
    semantics.dispose();
  });

  testWidgets('a place enters once, and its buttons are never invisible',
      (tester) async {
    await pump(tester, settle: false);
    await tester.pump();
    Iterable<double> opacities(Finder of) => tester
        .widgetList<Opacity>(
            find.ancestor(of: of, matching: find.byType(Opacity)))
        .map((o) => o.opacity);
    expect(opacities(find.text('Demo pacient')), everyElement(1));
    expect(opacities(find.text(landingText('heroText', 'ca'))), contains(0));
    await tester.pumpAndSettle();
    expect(
        opacities(find.text(landingText('heroText', 'ca'))), everyElement(1));
  });
}
