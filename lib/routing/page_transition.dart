// Page change along the horizontal shared axis of the design.
import 'package:flutter/material.dart';

import '../theme/motion.dart';
import '../theme/tokens.dart';

/// Whole-page transition: outgoing 140 ms and 16 px, incoming 320 ms and 32 px,
/// instant when [calm] is true.
class NsPageRoute<T> extends PageRouteBuilder<T> {
  NsPageRoute({
    required super.settings,
    required WidgetBuilder builder,
    required int direction,
    required bool calm,
    required String title,
  }) : super(
          transitionDuration: calm ? Duration.zero : NsDuration.pageIn,
          reverseTransitionDuration: calm ? Duration.zero : NsDuration.pageOut,
          pageBuilder: (context, animation, secondaryAnimation) => Title(
            color: NsColors.of(context).accent,
            title: title,
            child: builder(context),
          ),
          transitionsBuilder: (context, animation, secondaryAnimation, child) =>
              _buildTransition(
                  context, animation, secondaryAnimation, child, direction),
        );
}

Widget _buildTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
  int direction,
) {
  if (calm(context)) return child;
  final enter = NsCurve.out.transform(animation.value);
  final outEnd =
      NsDuration.pageOut.inMilliseconds / NsDuration.pageIn.inMilliseconds;
  final exit = Interval(0, outEnd, curve: NsCurve.out)
      .transform(secondaryAnimation.value);
  return Opacity(
    opacity: enter * (1 - exit),
    child: Transform.translate(
      offset: Offset(
        32.0 * direction * (1 - enter) - 16.0 * direction * exit,
        0,
      ),
      child: child,
    ),
  );
}
