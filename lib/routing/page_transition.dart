// Page change along the horizontal shared axis of the design, and the names that
// fly from one screen to the next.
import 'package:flutter/material.dart';

import '../services/session_manager.dart';
import '../theme/motion.dart';
import 'patient_key.dart';

/// The tag of a patient's name, in the list and over the patient's page.
Object patientNameTag(String email) => ('patient', patientKey(email));

/// The tag of the title of the game at [route].
Object gameTitleTag(String? route) => ('game', route);

/// Whether the screen at [route] carries a shared name as its title.
bool _named(String? route) {
  final path = Uri.tryParse(route ?? '')?.path ?? '';
  return path == '/doctor/patient' ||
      path == '/tests/stroop' ||
      path.startsWith('/activities/');
}

/// Whole-page transition: outgoing 140 ms and 16 px, incoming 320 ms and 32 px,
/// instant when [calm] is true. To and from a screen with a shared name the
/// route runs 360 ms both ways, for the name's flight; the page still moves in
/// its own times.
class NsPageRoute<T> extends PageRouteBuilder<T> {
  NsPageRoute({
    required super.settings,
    required WidgetBuilder builder,
    required this.direction,
    required bool calm,
  }) : super(
          transitionDuration: calm
              ? Duration.zero
              : _named(settings?.name)
                  ? NsDuration.sharedName
                  : NsDuration.pageIn,
          reverseTransitionDuration: calm
              ? Duration.zero
              : _named(settings?.name)
                  ? NsDuration.sharedName
                  : NsDuration.pageOut,
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
        );

  final int direction;

  /// Where the animation stood when this route was popped.
  double _poppedAt = 1;

  /// The route above, whose animation is this one's secondary animation.
  NsPageRoute<dynamic>? _next;

  @override
  bool didPop(T? result) {
    _poppedAt = controller?.value ?? 1;
    return super.didPop(result);
  }

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    if (nextRoute is NsPageRoute) _next = nextRoute;
    super.didChangeNext(nextRoute);
  }

  @override
  void didPopNext(Route<dynamic> nextRoute) {
    if (nextRoute is NsPageRoute) _next = nextRoute;
    super.didPopNext(nextRoute);
  }

  /// [animation] of [route] as the page moves: 320 ms in, 140 ms out, whatever
  /// the route itself takes.
  static double _page(
      Animation<double> animation, NsPageRoute<dynamic>? route) {
    final value = animation.value;
    if (route == null) return value;
    double share(Duration all, Duration part) =>
        all.inMicroseconds / part.inMicroseconds;
    final forward = share(route.transitionDuration, NsDuration.pageIn);
    if (animation.status != AnimationStatus.reverse) {
      return (value * forward).clamp(0.0, 1.0);
    }
    final from = (route._poppedAt * forward).clamp(0.0, 1.0);
    final back = share(route.reverseTransitionDuration, NsDuration.pageOut);
    return (from - (route._poppedAt - value) * back).clamp(0.0, 1.0);
  }

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    if (calm(context)) return child;
    final enter = NsCurve.out.transform(_page(animation, this));
    final outEnd =
        NsDuration.pageOut.inMilliseconds / NsDuration.pageIn.inMilliseconds;
    final exit = Interval(0, outEnd, curve: NsCurve.out)
        .transform(_page(secondaryAnimation, _next));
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
}

/// A name that flies to the screen that has the same [tag], 360 ms. The two
/// texts change into each other on the way. Nothing flies when calm.
class SharedName extends StatelessWidget {
  const SharedName({super.key, required this.tag, required this.child});

  final Object tag;
  final Widget child;

  static String _session() => '${SessionManager.kind.value} '
      '${SessionManager.profile.value?['email']}';

  static Widget _flight(
    BuildContext context,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromContext,
    BuildContext toContext,
  ) {
    // The text as it stands at one end, scaled to the box on the way.
    Widget end(BuildContext hero) {
      final style = DefaultTextStyle.of(hero);
      final size = (hero.findRenderObject()! as RenderBox).size;
      return FittedBox(
        fit: BoxFit.contain,
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: size,
          child: DefaultTextStyle(
            style: style.style,
            textAlign: style.textAlign,
            softWrap: style.softWrap,
            overflow: style.overflow,
            maxLines: style.maxLines,
            child: (hero.widget as Hero).child,
          ),
        ),
      );
    }

    final from = end(fromContext), to = end(toContext);
    final session = _session();
    return ListenableBuilder(
      listenable: Listenable.merge(
          [animation, SessionManager.kind, SessionManager.profile]),
      builder: (context, _) {
        // A name must not outlive its session, not even for a flight.
        if (_session() != session) return const SizedBox.shrink();
        final t = direction == HeroFlightDirection.push
            ? animation.value
            : 1 - animation.value;
        // The screens' own texts are the ones a screen reader reads.
        return ExcludeSemantics(
          child: Stack(fit: StackFit.expand, children: [
            Opacity(opacity: 1 - t, child: from),
            Opacity(opacity: t, child: to),
          ]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (calm(context)) return child;
    return Hero(
      tag: tag,
      flightShuttleBuilder: _flight,
      // The title stays readable to a screen reader while its picture flies.
      placeholderBuilder: (context, size, child) => SizedBox.fromSize(
        size: size,
        child: Opacity(opacity: 0, alwaysIncludeSemantics: true, child: child),
      ),
      child: child,
    );
  }
}
