// The text pieces the places of the landing share.
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Text broken into lines of about equal length, as the design's
/// `text-wrap: balance`: the narrowest width that needs no extra line.
class BalancedText extends StatelessWidget {
  const BalancedText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final painter = TextPainter(
            text: TextSpan(
                text: text,
                style: DefaultTextStyle.of(context).style.merge(style)),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          );
          int lines(double width) {
            painter.layout(maxWidth: width);
            return painter.computeLineMetrics().length;
          }

          final full = box.maxWidth;
          final wanted = lines(full);
          var low = math.min(painter.minIntrinsicWidth, full), high = full;
          if (wanted > 1) {
            while (high - low > 1) {
              final middle = (low + high) / 2;
              lines(middle) > wanted ? low = middle : high = middle;
            }
          }
          painter.dispose();
          return SizedBox(
              width: wanted > 1 ? high : null, child: Text(text, style: style));
        },
      );
}

/// The heading of one place. A jump to the place moves the focus here.
class LandingHeading extends StatelessWidget {
  const LandingHeading({super.key, required this.focus, required this.child});

  final FocusNode focus;
  final Widget child;

  @override
  Widget build(BuildContext context) => Focus(
        focusNode: focus,
        skipTraversal: true,
        child: Semantics(container: true, header: true, child: child),
      );
}
