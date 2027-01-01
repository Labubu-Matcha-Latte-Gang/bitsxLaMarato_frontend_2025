// The values of Spec 3.2 that no other test would notice.
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/landing_bars.dart';
import 'package:bitsxlamarato_frontend_2025/theme/motion.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/week_chart.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => MaterialApp(
    theme: nsTheme(Brightness.dark), home: Material(child: child));

void main() {
  for (final at in [0, 4]) {
    testWidgets('the next arrow dips 3 px under the pointer, place $at',
        (tester) async {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(() => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic);
      await tester.pumpWidget(_app(LandingDock(
          lang: 'ca', ground: null, tight: false, at: at, onSection: (_) {})));
      final arrow = find.ancestor(
          of: find.byType(AnimatedRotation),
          matching: find.byType(AnimatedContainer));
      double dip() => tester
          .widget<AnimatedContainer>(arrow.first)
          .transform!
          .getTranslation()
          .y;
      expect(dip(), 0);
      final mouse =
          await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byType(AnimatedRotation)));
      await tester.pumpAndSettle();
      // Not on the last place, where the arrow points back up.
      expect(dip(), at == 4 ? 0 : 3);
    });
  }

  testWidgets('a point of a chart fades in ease-out', (tester) async {
    await tester.pumpWidget(_app(const Center(
      child: SizedBox(
        width: 600,
        height: 300,
        child: WeekChart(
            values: [60, 80],
            weeks: ['1', '2'],
            ticks: [0, 100],
            label: 'x',
            tip: _tip),
      ),
    )));
    // 200 ms: the first dot is 80 ms into its 250 ms.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final alphas = <double>[];
    expect(
        find.byType(CustomPaint).last,
        paints
          ..everything((method, arguments) {
            if (method == #drawCircle) {
              alphas.add((arguments[2] as Paint).color.a);
            }
            return true;
          }));
    expect(alphas.first, closeTo(NsCurve.out.transform(80 / 250), .01));
  });
}

String _tip(int index) => '';
