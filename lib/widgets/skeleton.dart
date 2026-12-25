// Grey blocks that stand for content still loading.
import 'package:flutter/material.dart';

import '../theme/motion.dart';
import '../theme/tokens.dart';

/// One block for each height, pulsing unless calm. Silent for screen readers:
/// the screen says what it is loading.
class NsSkeleton extends StatefulWidget {
  const NsSkeleton({super.key, this.heights = const [76, 76, 76]});

  final List<double> heights;

  @override
  State<NsSkeleton> createState() => _NsSkeletonState();
}

class _NsSkeletonState extends State<NsSkeleton>
    with SingleTickerProviderStateMixin {
  late final _pulse =
      AnimationController(vsync: this, duration: NsDuration.skeleton);
  late final _opacity = _pulse.drive(
      Tween(begin: 1.0, end: .45).chain(CurveTween(curve: Curves.easeInOut)));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (calm(context)) {
      _pulse.value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    return ExcludeSemantics(
      child: FadeTransition(
        opacity: _opacity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, height) in widget.heights.indexed) ...[
              if (i > 0) const SizedBox(height: 14),
              Container(
                height: height,
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(NsRadius.m),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
