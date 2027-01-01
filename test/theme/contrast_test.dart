// Contrast of every text colour on every ground it can stand on, in both themes,
// computed from the tokens (plan T48). WCAG 2.2: 4.5 for text, 3 for large
// text and for the edges of controls.
import 'dart:io';
import 'dart:math' as math;

import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/stroop_page.dart';
import 'package:bitsxlamarato_frontend_2025/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _ratio(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

void main() {
  // The page's own loader, drawn before the app and its tokens are there.
  test('light: the loader subtitle is the quiet ink of the theme', () {
    final colour = RegExp(r'\.light \.loading-sub \{ color: #([0-9A-Fa-f]{6});')
        .firstMatch(File('web/index.html').readAsStringSync())
        ?.group(1);
    expect(colour, isNotNull);
    final sub = Color(0xFF000000 | int.parse(colour!, radix: 16));
    expect(sub, NsColors.light.ink2);
    expect(_ratio(sub, const Color(0xFFF3F6FB)), greaterThanOrEqualTo(4.5));
  });

  const themes = {'dark': NsColors.dark, 'light': NsColors.light};
  for (final MapEntry(key: theme, value: c) in themes.entries) {
    final grounds = {
      'bg': c.bg,
      'surface': c.surface,
      'surface2': c.surface2,
      'accentSoft': c.accentSoft,
      'place2': c.place2,
      'place4': c.place4,
      'place5': c.place5,
      'peerCell': c.peerCell,
    };
    final texts = {
      'ink': c.ink,
      'ink2': c.ink2,
      'accent': c.accent,
      'warn': c.warn,
      'error': c.error,
    };
    // The royal place is dark in both themes.
    const royal = NsColors.dark;
    test('$theme: text and edges on every ground', () {
      final low = [
        for (final g in grounds.entries) ...[
          for (final t in texts.entries)
            if (_ratio(t.value, g.value) < 4.5)
              '${t.key} on ${g.key}: ${_ratio(t.value, g.value)}',
          if (_ratio(c.outline, g.value) < 3)
            'outline on ${g.key}: ${_ratio(c.outline, g.value)}',
        ],
        if (_ratio(c.onAccent, c.accent) < 4.5) 'onAccent on accent',
        for (final g in {'royal': c.royal, 'royalTonal': c.royalTonal}.entries)
          for (final t in {
            'onRoyal': c.onRoyal,
            'onRoyalMuted': c.onRoyalMuted,
            'ink': royal.ink,
            'ink2': royal.ink2,
            'accent': royal.accent,
            'white': Colors.white,
          }.entries)
            if (_ratio(t.value, g.value) < 4.5)
              '${t.key} on ${g.key}: ${_ratio(t.value, g.value)}',
      ];
      expect(low, isEmpty);
    });
    // The words of the Stroop test, large, in their colours on the stage.
    test('$theme: the Stroop colours on the stage', () {
      for (final (name, colour) in stroopColours) {
        expect(_ratio(colour, c.stage), greaterThanOrEqualTo(3), reason: name);
      }
    });
  }
}
