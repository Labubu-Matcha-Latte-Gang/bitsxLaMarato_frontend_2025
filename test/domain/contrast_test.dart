import 'dart:ui';

import 'package:bitsxlamarato_frontend_2025/domain/contrast.dart';
import 'package:flutter_test/flutter_test.dart';

const black = Color(0xFF000000), white = Color(0xFFFFFFFF);

/// What the matrix paints for a grey of the source picture.
List<int> painted(List<double> m, int grey) => [
      for (var row = 0; row < 3; row++)
        (m[row * 5] * grey +
                m[row * 5 + 1] * grey +
                m[row * 5 + 2] * grey +
                m[row * 5 + 4])
            .round(),
    ];

void main() {
  test('contrast of known pairs', () {
    expect(contrastRatio(black, white), closeTo(21, .001));
    expect(contrastRatio(white, black), closeTo(21, .001));
    expect(contrastRatio(white, white), 1);
    // The usual examples around the limit of 4.5.
    expect(contrastRatio(const Color(0xFF767676), white), closeTo(4.54, .005));
    expect(contrastRatio(const Color(0xFF777777), white), closeTo(4.48, .005));
    expect(contrastRatio(qrDefaultFill, qrDefaultBack), closeTo(17.85, .005));
  });

  test('the matrix maps black and white exactly to the chosen colours', () {
    final m = qrColourMatrix(const Color(0xFF123456), const Color(0xFFFEDCBA));
    expect(painted(m, 0), [0x12, 0x34, 0x56]);
    expect(painted(m, 255), [0xFE, 0xDC, 0xBA]);
  });

  test('hex colours', () {
    expect(hexColour(const Color(0xFF0F172A)), '#0F172A');
    expect(parseHexColour('#a9c4ee'), const Color(0xFFA9C4EE));
    expect(parseHexColour('A9C4EE'), const Color(0xFFA9C4EE));
    for (final bad in ['', '#FFF', '#GGGGGG', '#FFFFFF0']) {
      expect(parseHexColour(bad), isNull, reason: bad);
    }
  });
}
