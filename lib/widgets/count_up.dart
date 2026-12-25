// A score that counts up from zero when it appears.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

class NsCountUp extends StatelessWidget {
  const NsCountUp(this.value, {super.key, this.style});

  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Semantics(
        // A screen reader gets the score, not the numbers on the way.
        label: '$value',
        child: ExcludeSemantics(
          child: calm(context)
              ? Text('$value', style: style)
              : TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: value.toDouble()),
                  duration: NsDuration.countUp,
                  curve: const _EaseOutCubed(),
                  builder: (context, v, _) =>
                      Text('${v.round()}', style: style),
                ),
        ),
      );
}

class _EaseOutCubed extends Curve {
  const _EaseOutCubed();

  @override
  double transformInternal(double t) => 1 - math.pow(1 - t, 3).toDouble();
}
