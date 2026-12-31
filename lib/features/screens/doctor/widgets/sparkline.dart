import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../theme/motion.dart';
import '../../../../theme/tokens.dart';

/// The trend of up to eight weekly scores, oldest first (D929-931). Every line
/// has the same span of 36 points, so that slopes compare, and is centred on
/// its own values. A week without data is a gap; a week alone is a dot.
class Sparkline extends StatelessWidget {
  const Sparkline({super.key, required this.values, required this.width});

  final List<int?> values;

  /// 96, or 78 on phones, where the picture is scaled down.
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    Widget paint(double drawn) => SizedBox(
          // The picture is 44 px high and reaches 4 px above and below.
          width: width,
          height: 36,
          child: CustomPaint(
            painter: SparklinePainter(values, c.accent, c.bg, drawn),
          ),
        );
    return ExcludeSemantics(
      child: calm(context)
          ? paint(1)
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 800),
              curve: NsCurve.out,
              builder: (_, value, __) => paint(value),
            ),
    );
  }
}

class SparklinePainter extends CustomPainter {
  SparklinePainter(this.values, this.color, this.ground, this.drawn);

  final List<int?> values;
  final Color color, ground;

  /// How much of the line is drawn, 0 to 1.
  final double drawn;

  static const _w = 96.0, _h = 44.0;

  /// The points in the 96 x 44 picture, null for a week without data.
  static List<Offset?> points(List<int?> values) {
    final known = values.whereType<int>();
    if (known.isEmpty) return const [];
    final low = known.reduce(math.min), high = known.reduce(math.max);
    final mid = (low + high) / 2;
    final lo = math.min(mid - 18, low.toDouble());
    final hi = math.max(mid + 18, high.toDouble());
    final step = (_w - 12) / math.max(1, values.length - 1);
    return [
      for (final (i, value) in values.indexed)
        value == null
            ? null
            : Offset(5 + i * step,
                _h - 5 - (value - lo) / (hi - lo) * (_h - 10)),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final at = points(values);
    if (at.isEmpty) return;
    final scale = size.width / _w;
    canvas
      ..translate(0, (size.height - _h * scale) / 2)
      ..scale(scale);

    final path = Path();
    final alone = <Offset>[];
    final last = at.lastIndexWhere((p) => p != null);
    for (var i = 0; i < at.length; i++) {
      final point = at[i];
      if (point == null) continue;
      final before = i > 0 && at[i - 1] != null;
      final after = i + 1 < at.length && at[i + 1] != null;
      if (before) {
        path.lineTo(point.dx, point.dy);
      } else {
        path.moveTo(point.dx, point.dy);
      }
      if (!before && !after && i != last) alone.add(point);
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final total = path
        .computeMetrics()
        .fold<double>(0, (sum, metric) => sum + metric.length);
    var left = total * drawn;
    for (final metric in path.computeMetrics()) {
      if (left <= 0) break;
      canvas.drawPath(
          metric.extractPath(0, math.min(left, metric.length)), line);
      left -= metric.length;
    }

    final fade = Paint()..color = color.withValues(alpha: drawn);
    for (final point in alone) {
      canvas.drawCircle(point, 2, fade);
    }
    canvas
      ..drawCircle(
          at[last]!, 4, Paint()..color = ground.withValues(alpha: drawn))
      ..drawCircle(
          at[last]!,
          4,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = color.withValues(alpha: drawn));
  }

  @override
  bool shouldRepaint(SparklinePainter oldDelegate) =>
      oldDelegate.drawn != drawn ||
      oldDelegate.values != values ||
      oldDelegate.color != color ||
      oldDelegate.ground != ground;
}
