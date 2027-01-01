// The design's focus outline.
import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Paints the outline over [child] without taking any room. The caller decides
/// when: `show` is meant for keyboard focus.
class FocusRing extends StatelessWidget {
  const FocusRing({
    super.key,
    required this.show,
    required this.child,
    this.radius = NsRadius.full,
    this.offset = 3,
    this.width = 3,
    this.color,
  });

  final bool show;
  final Widget child;

  /// Corner radius of the [child].
  final double radius;

  /// Room between the child's edge and the outline; negative draws it inside.
  final double offset;
  final double width;

  /// The accent when null.
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: show
            ? _RingPainter(
                radius, offset, width, color ?? NsColors.of(context).accent)
            : null,
        child: child,
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.radius, this.offset, this.width, this.color);

  final double radius, offset, width;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // A larger radius than the box allows would be scaled unevenly.
    final r = radius.clamp(0.0, size.shortestSide / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(r))
          .inflate(offset + width / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.radius != radius ||
      old.offset != offset ||
      old.width != width ||
      old.color != color;
}
