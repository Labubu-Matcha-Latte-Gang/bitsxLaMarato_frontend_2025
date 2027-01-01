// Over every route of the app (plan T48): text at 200 % neither overflows nor
// is cut, and the keyboard focus is never hidden under a bar or a strip.
import 'package:bitsxlamarato_frontend_2025/routing/routes.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/icons.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app.dart';

/// The texts on screen that do not show all their words. The pictures of
/// the games are drawn at one size and are left out (`TextScaler.noScaling`).
List<String> _cut(WidgetTester tester) => [
      for (final p in tester.allRenderObjects.whereType<RenderParagraph>())
        if (p.attached &&
            p.hasSize &&
            p.textScaler != TextScaler.noScaling &&
            (p.didExceedMaxLines ||
                (p.softWrap
                    ? p.size.height + .5 < p.getMaxIntrinsicHeight(p.size.width)
                    // One line: it may run past its box, not past the window.
                    : p.localToGlobal(Offset.zero).dx +
                            p.getMaxIntrinsicWidth(double.infinity) >
                        tester.view.physicalSize.width + .5)))
          '"${p.text.toPlainText()}" ${p.size}',
    ];

/// Whether something that is not [box] or part of it lies over [at].
bool _covered(WidgetTester tester, RenderBox box, Offset at) {
  final result = HitTestResult();
  tester.binding.hitTestInView(result, at, tester.view.viewId);
  // A bar over it takes the hit: then nothing of [box] is reached.
  return !result.path.any((entry) {
    var target = entry.target is RenderObject
        ? entry.target as RenderObject
        : null;
    for (; target != null; target = target.parent) {
      if (identical(target, box)) return true;
    }
    return false;
  });
}

void main() {
  setUpAll(() async {
    final font = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await font.load();
  });

  for (final size in [const Size(360, 740), const Size(1440, 900)]) {
    for (final path in routePaths) {
      testWidgets('$path at ${size.width.toInt()}, text 200 %', (tester) async {
        setWindow(tester, size);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await useSession(path);
        await openApp(tester, '$path${queries[path] ?? ''}');
        await arrive(tester);
        await steps(tester, 30);
        expect(tester.takeException(), isNull);
        expect(_cut(tester), isEmpty);
        await closeApp(tester);
      });
    }
  }

  // WCAG 1.4.10: 320 px wide, without a sideways scroll of the page.
  for (final path in routePaths) {
    testWidgets('$path at 320 px does not overflow', (tester) async {
      setWindow(tester, const Size(320, 640));
      await useSession(path);
      await openApp(tester, '$path${queries[path] ?? ''}');
      await arrive(tester);
      await steps(tester, 30);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  }

  // The design's link is 44 px high; in a short window the wordmark was 37.
  for (final path in ['/', '/auth', '/patient', '/doctor']) {
    testWidgets('$path: the wordmark is 44 px to press', (tester) async {
      setWindow(tester, const Size(1366, 650));
      await useSession(path);
      await openApp(tester, path);
      await arrive(tester);
      await steps(tester, 30);
      final mark = find.ancestor(
          of: find.byType(NsMark), matching: find.byType(NsPressable));
      expect(tester.getSize(mark.first).height, greaterThanOrEqualTo(44));
      await closeApp(tester);
    });
  }

  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    for (final path in routePaths) {
      testWidgets('$path at ${size.width.toInt()}: focus is never hidden',
          (tester) async {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        addTearDown(() => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic);
        setWindow(tester, size);
        await useSession(path);
        await openApp(tester, '$path${queries[path] ?? ''}');
        await arrive(tester);
        await steps(tester, 30);
        final hidden = <String>{};
        // A heading has no focus ring, so Tab must not stop on one.
        final headings = <String>{};
        for (var i = 0; i < 60; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await steps(tester, 25);
          final node = FocusManager.instance.primaryFocus;
          final box = node?.context?.findRenderObject();
          if (node is FocusScopeNode || box is! RenderBox) continue;
          final own = node!.context!;
          bool isHeading(Widget w) =>
              w is Semantics && w.properties.header == true;
          final around = own.findAncestorWidgetOfExactType<Semantics>();
          final within = find.descendant(
              of: find.byElementPredicate((e) => e == own),
              matching: find.byWidgetPredicate(isHeading));
          if (around != null && isHeading(around) ||
              within.evaluate().isNotEmpty) {
            headings.add('$i');
          }
          final rect = MatrixUtils.transformRect(
              box.getTransformTo(null), Offset.zero & box.size);
          final points = [
            rect.center,
            rect.topCenter + const Offset(0, 3),
            rect.bottomCenter - const Offset(0, 3),
          ];
          final screen = Offset.zero & size;
          if (points.any(
              (p) => !screen.contains(p) || _covered(tester, box, p))) {
            final name = node.context!
                .findAncestorWidgetOfExactType<Semantics>()
                ?.properties
                .label;
            hidden.add('$name ${node.context!.widget.runtimeType} $rect');
          }
        }
        expect(hidden, isEmpty);
        expect(headings, isEmpty);
        await closeApp(tester);
      });
    }
  }

  testWidgets('after a page change the doctor\u2019s heading has the focus',
      (tester) async {
    setWindow(tester, const Size(1440, 900));
    await useSession('/doctor');
    await openApp(tester, '/');
    await arrive(tester);
    NavigationService.navigatorKey.currentState!.pushNamed('/doctor');
    await arrive(tester);
    await steps(tester, 25);
    final node = FocusManager.instance.primaryFocus!;
    expect(node, isNot(isA<FocusScopeNode>()));
    final focused = node.context!;
    expect(
        find.descendant(
            of: find.byElementPredicate((e) => e == focused),
            matching: find.text('Els meus pacients')),
        findsOneWidget);
    await closeApp(tester);
  });

}
