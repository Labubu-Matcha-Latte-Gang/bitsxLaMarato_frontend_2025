// The text pieces the places of the landing share.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';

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
          // Aligned, or a stretching parent would give it the full width again.
          return Align(
            alignment: Alignment.topLeft,
            heightFactor: 1,
            child: SizedBox(
                width: wanted > 1 ? high : null,
                child: Text(text, style: style)),
          );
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

/// The window as the landing's layouts see it.
extension LandingWindow on Size {
  bool get narrow => width < NsWidth.twoColumns;
  bool get shortNarrow => narrow && height <= NsHeight.shortNarrowMax;
  bool get shortWide => !narrow && height <= NsHeight.shortWideMax;
}

/// Running text of a place: at most 48 characters wide, as the design's `48ch`.
class LandingLead extends StatelessWidget {
  const LandingLead(this.text, {super.key, required this.size});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).shortNarrow;
    final style = nsText(size, 400, height: compact ? 1.45 : 1.5)
        .copyWith(color: NsColors.of(context).ink2);
    final zero = TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = zero.width * 48;
    zero.dispose();
    return Align(
      alignment: Alignment.centerLeft,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: Text(text, style: style),
      ),
    );
  }
}
