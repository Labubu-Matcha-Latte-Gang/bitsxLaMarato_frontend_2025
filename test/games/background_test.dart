// Time away from the app is not time played.
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/stroop_page.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the countdown holds while the app is hidden or paused',
      (tester) async {
    var time = DateTime(2025, 12, 22, 12);
    Future<void> pass(int seconds) async {
      time = time.add(Duration(seconds: seconds));
      await tester.pump(Duration(seconds: seconds));
    }

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      home: StroopPage(now: () => time),
    ));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Comença'));
    await tester.tap(find.text('Comença'));
    await tester.pump();
    await pass(5);
    expect(find.text('40 s'), findsOneWidget);

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await pass(60);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(find.text('40 s'), findsOneWidget);
    await pass(1);
    expect(find.text('39 s'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
