// Over every route of the app (plan T48): text at 200 % neither overflows nor
// is cut.
import 'package:bitsxlamarato_frontend_2025/routing/routes.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/icons.dart';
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
}
