// What was said, with a piece of wave under every word.
import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';

class Transcript extends StatelessWidget {
  const Transcript(
    this.text, {
    super.key,
    this.size = 18,
    this.weight = 520,
    this.align = WrapAlignment.start,
  });

  /// Shown as it is: a real transcript is never cleaned up here.
  final String text;
  final double size;
  final int weight;
  final WrapAlignment align;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final words = text.split(RegExp(r'\s+'))..removeWhere((w) => w.isEmpty);
    // The design's spacing is in em, so it grows with the reader's text size.
    final em = MediaQuery.textScalerOf(context).scale(size);
    final style = nsText(size, weight, height: 1.25).copyWith(color: c.ink);
    // One sentence for a screen reader, not one stop per word.
    return Semantics(
      label: words.join(' '),
      child: ExcludeSemantics(
        child: Wrap(
          alignment: align,
          runSpacing: .55 * em,
          children: [
            for (final word in words)
              CustomPaint(
                painter: _WavePainter(c.accent),
                child: Padding(
                  padding: EdgeInsets.only(bottom: .62 * em),
                  // The space is part of the word, so that the waves of a
                  // line touch.
                  child: Text('$word ', style: style),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Whole 16 px periods, stretched to the width, in the bottom 10 px.
class _WavePainter extends CustomPainter {
  const _WavePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final periods = (size.width / 16).round().clamp(1, 1000);
    final unit = size.width / periods / 16;
    final top = size.height - 10;
    final path = Path()..moveTo(0, top + 5);
    for (var i = 0; i < periods; i++) {
      double x(double at) => (i * 16 + at) * unit;
      path
        ..cubicTo(x(2.7), top + .6, x(5.3), top + .6, x(8), top + 5)
        ..cubicTo(x(10.7), top + 9.4, x(13.3), top + 9.4, x(16), top + 5);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.color != color;
}
