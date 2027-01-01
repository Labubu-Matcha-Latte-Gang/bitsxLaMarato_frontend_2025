// The entrance of a place: it plays once, when the place first comes into view.
import 'package:flutter/material.dart';

import '../../../../theme/motion.dart';

/// Long enough for the last of the fog's labels.
const _total = Duration(milliseconds: 2700);

/// Runs the clock of a place's entrance and gives it to [child]'s [Entering]
/// widgets. When calm everything shows its last frame at once.
class Entrance extends StatefulWidget {
  const Entrance({super.key, required this.shown, required this.child});

  final bool shown;
  final Widget child;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: _total);

  void _run() {
    if (calm(context)) {
      _clock.value = 1;
    } else if (widget.shown && !_clock.isCompleted) {
      _clock.forward();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(Entrance old) {
    super.didUpdateWidget(old);
    _run();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _Clock(clock: _clock, child: widget.child);
}

class _Clock extends InheritedWidget {
  const _Clock({required this.clock, required super.child});

  final Animation<double> clock;

  @override
  bool updateShouldNotify(_Clock old) => clock != old.clock;
}

/// The eased part, 0 to 1, of the move that starts [delay] ms into the
/// entrance and takes [duration] ms.
double entered(double ms, int delay, int duration) =>
    NsCurve.out.transform(((ms - delay) / duration).clamp(0.0, 1.0));

/// Rebuilds with the milliseconds since the place's entrance began.
class Entering extends StatelessWidget {
  const Entering({super.key, required this.builder, this.child});

  final Widget Function(BuildContext context, double ms, Widget? child) builder;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final clock = context.dependOnInheritedWidgetOfExactType<_Clock>()!.clock;
    return AnimatedBuilder(
      animation: clock,
      child: child,
      builder: (context, child) =>
          builder(context, clock.value * _total.inMilliseconds, child),
    );
  }
}

/// Fades in while it rises. A button only [rises]: it is never invisible.
class Reveal extends StatelessWidget {
  const Reveal(
      {super.key, required this.delay, this.fade = true, required this.child});

  final int delay;
  final bool fade;
  final Widget child;

  @override
  Widget build(BuildContext context) => Entering(
        child: child,
        builder: (context, ms, child) => Transform.translate(
          offset: Offset(0, 18 * (1 - entered(ms, delay, 700))),
          child: Opacity(
              opacity: fade ? entered(ms, delay, 600) : 1, child: child),
        ),
      );
}
