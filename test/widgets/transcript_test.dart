import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/theme/tokens.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/transcript.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/sizes.dart';

// Invented, as all sample text.
const sentence = 'Avui em sento força bé.  He dormit [1.2] bé i tinc energia '
    'per fer les activitats.';
const plain = 'Avui em sento força bé. He dormit [1.2] bé i tinc energia '
    'per fer les activitats.';

final waves = find.descendant(
    of: find.byType(Transcript), matching: find.byType(CustomPaint));

Future<void> pump(WidgetTester tester, {double width = 1440}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: nsTheme(Brightness.dark),
    home: const Material(child: Transcript(sentence)),
  ));
}

void main() {
  testWidgets('a wave under every word, in the accent colour', (tester) async {
    await pump(tester);

    expect(waves, findsNWidgets(plain.split(' ').length));
    expect(find.text('[1.2] '), findsOneWidget);
    expect(waves.first,
        paints..path(color: NsColors.dark.accent, strokeWidth: 2));
    // The space belongs to the word: the next wave starts where this ends.
    expect(tester.getRect(waves.at(1)).left,
        closeTo(tester.getRect(waves.at(0)).right, .01));
    final space = TextPainter(
      text: TextSpan(
          text: 'Avui',
          style: tester.widget<Text>(find.text('Avui ')).style),
      textDirection: TextDirection.ltr,
    )..layout();
    expect(tester.getSize(waves.first).width, greaterThan(space.width + 1));
    space.dispose();
  });

  testWidgets('the words wrap at 360 px', (tester) async {
    await pump(tester, width: 360);

    final rects = [
      for (var i = 0; i < waves.evaluate().length; i++)
        tester.getRect(waves.at(i))
    ];
    expect(rects.map((r) => r.top).toSet().length, greaterThan(1));
    expect(rects.every((r) => r.right <= 360), isTrue);
  });

  testWidgets('a screen reader gets the plain sentence once', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);

    expect(find.bySemanticsLabel(plain), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Avui')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('fits every size, also with text scale 2.0', (tester) async {
    for (final scale in [1.0, 2.0]) {
      await pumpAtSizes(tester, () => const Transcript(sentence, size: 30),
          textScale: scale);
    }
  });
}
