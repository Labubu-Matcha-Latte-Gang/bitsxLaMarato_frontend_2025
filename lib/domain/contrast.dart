// Colour rules of the report QR: the contrast it needs and how it is coloured.
import 'dart:ui';

/// The design's colours, and the lowest contrast at which the code is trusted.
const qrDefaultFill = Color(0xFF0F172A);
const qrDefaultBack = Color(0xFFFFFFFF);
const qrMinContrast = 4.5;

/// The design's example of too little contrast, for the QA state.
const qrLowContrastFill = Color(0xFFA9C4EE);

/// WCAG contrast ratio, from 1 to 21.
double contrastRatio(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + .05) / ((x > y ? y : x) + .05);
}

/// Many scanners cannot read a code that is lighter than its background.
bool qrIsInverted(Color fill, Color back) =>
    fill.computeLuminance() > back.computeLuminance();

/// `#RRGGBB`.
String hexColour(Color c) =>
    '#${[c.r, c.g, c.b].map((v) => (v * 255).round().toRadixString(16).padLeft(2, '0')).join().toUpperCase()}';

/// The colour of `RRGGBB`, with or without `#`; null when it is not one.
Color? parseHexColour(String text) {
  final hex = text.trim().replaceFirst('#', '');
  return RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)
      ? Color(0xFF000000 | int.parse(hex, radix: 16))
      : null;
}

/// A colour matrix that turns a black on white picture into [fill] on [back].
/// The greys between them, on the edges of a scaled picture, blend the two.
List<double> qrColourMatrix(Color fill, Color back) => [
      back.r - fill.r, 0, 0, 0, fill.r * 255, //
      0, back.g - fill.g, 0, 0, fill.g * 255, //
      0, 0, back.b - fill.b, 0, fill.b * 255, //
      0, 0, 0, 1, 0,
    ];
