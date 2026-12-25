import 'package:bitsxlamarato_frontend_2025/features/screens/landing/landing_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpLanding(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // The test font is far wider than the real one and would overflow the cards.
  tester.platformDispatcher.textScaleFactorTestValue = 0.5;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(const MaterialApp(home: LandingPage()));
}

void main() {
  testWidgets('Landing page shows the button into the app',
      (WidgetTester tester) async {
    await _pumpLanding(tester);

    expect(find.text('ENTRA A L\'APP'), findsOneWidget);
  });

  testWidgets('Theme toggle updates the icon', (WidgetTester tester) async {
    await _pumpLanding(tester);

    final darkModeToggle = find.byIcon(Icons.wb_sunny);
    expect(darkModeToggle, findsOneWidget);

    await tester.tap(darkModeToggle);
    await tester.pump();

    expect(find.byIcon(Icons.nightlight_round), findsOneWidget);
  });
}
