import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/theme/tokens.dart';
import 'package:bitsxlamarato_frontend_2025/theme/type.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
  return x > y ? x / y : y / x;
}

List<Color> all(NsColors c) => [
      c.bg, c.surface, c.surface2, c.line, c.outline, c.ink, c.ink2, //
      c.accent, c.onAccent, c.accentSoft, c.warn, c.error, c.royal,
      c.onRoyal, c.onRoyalMuted, c.royalTonal, c.place2, c.place4, c.place5,
      c.mark, c.peerCell, c.stage, c.cardFace, c.cardEdge, c.backdrop,
    ];

/// (text, ground) wherever the design puts text.
List<(Color, Color)> textPairs(NsColors c) {
  const d = NsColors.dark; // the royal area is dark in both themes
  return [
    for (final ground in [c.bg, c.surface, c.surface2, c.accentSoft])
      for (final text in [c.ink, c.ink2, c.accent, c.warn, c.error])
        (text, ground),
    (c.onAccent, c.accent),
    (c.ink, c.peerCell), // Sudoku digits
    (c.accent, c.peerCell),
    for (final ground in [c.place2, c.place4, c.place5])
      for (final text in [c.ink, c.ink2, c.accent]) (text, ground),
    for (final text in [d.ink, d.ink2, d.accent, c.onRoyal, c.onRoyalMuted])
      (text, c.royal),
    (d.ink, c.royalTonal),
  ];
}

void main() {
  test('every text pair has a contrast of 4.5 or more in both themes', () {
    for (final c in [NsColors.dark, NsColors.light]) {
      for (final (text, ground) in textPairs(c)) {
        expect(contrast(text, ground), greaterThanOrEqualTo(4.5),
            reason: '$text on $ground');
      }
    }
  });

  test('the measured figures of the design come out of these colours', () {
    const d = NsColors.dark, l = NsColors.light;
    expect(contrast(l.warn, l.accentSoft), closeTo(5.16, .01));
    expect(contrast(l.accent, l.place2), closeTo(5.21, .01));
    expect(contrast(d.onAccent, d.accent), closeTo(9.98, .01));
    expect(contrast(l.onAccent, l.accent), closeTo(7.09, .01));
  });

  test('lerp ends equal the inputs', () {
    const d = NsColors.dark, l = NsColors.light;
    expect(all(d.lerp(l, 0)), all(d));
    expect(all(d.lerp(l, 1)), all(l));
  });

  test('nsText carries both font variations', () {
    final style = nsText(30, 680, tracking: -.02);
    expect(style.fontVariations,
        const [FontVariation('wght', 680), FontVariation('opsz', 30)]);
    expect(style.fontWeight, FontWeight.w700);
    expect(style.letterSpacing, closeTo(-.6, 1e-9));
    expect(nsText(96, 800).fontVariations!.last.value, 32);
    expect(nsText(12, 500).fontVariations!.last.value, 14);
  });

  test('fluid sizes follow the window', () {
    expect(landingDisplaySize(const Size(1440, 900)), closeTo(99.36, 1e-9));
    expect(landingDisplaySize(const Size(1366, 650)), closeTo(81.25, 1e-9));
    expect(landingDisplaySize(const Size(390, 844)), 40);
    expect(landingDisplaySize(const Size(360, 740)), closeTo(37.44, 1e-9));
    expect(pageTitleSize(const Size(2000, 900)), 40);
    expect(bigTextSize(const Size(360, 740)), 22);
  });

  test('the themes carry the tokens', () {
    for (final (brightness, c) in [
      (Brightness.dark, NsColors.dark),
      (Brightness.light, NsColors.light),
    ]) {
      final theme = nsTheme(brightness);
      expect(theme.extension<NsColors>(), same(c));
      expect(theme.colorScheme.brightness, brightness);
      expect(theme.colorScheme.surface, c.bg);
      expect(theme.colorScheme.primary, c.accent);
    }
  });
}
