// How the landing moves between its places: one place for each gesture, both
// ways. A place taller than the window scrolls inside its own limits first.
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../../../theme/motion.dart';
import '../../../theme/tokens.dart';

/// A movement past this part of the window goes on to the next place.
const landingThreshold = .08;

/// Seconds of its speed that a released finger adds to its movement.
const landingFlingLead = .1;

/// Wheel events closer together than this belong to one gesture.
const landingWheelGap = Duration(milliseconds: 200);

/// A push this strong the other way starts a new wheel gesture at once; less
/// is the jitter of a trackpad.
const _reversal = 20.0;

/// The offsets where each place can rest: its top, and for a taller one also
/// everything down to its bottom edge.
List<(double, double)> restRanges(List<double> heights, double viewport) {
  final ranges = <(double, double)>[];
  var top = 0.0;
  for (final h in heights) {
    ranges.add((top, top + math.max(0.0, h - viewport)));
    top += h;
  }
  return ranges;
}

/// The place whose resting range is nearest to [pixels].
int placeNear(List<(double, double)> ranges, double pixels) {
  var best = 0;
  var distance = double.infinity;
  for (final (i, (lo, hi)) in ranges.indexed) {
    final d = (pixels - pixels.clamp(lo, hi)).abs();
    if (d < distance) (best, distance) = (i, d);
  }
  return best;
}

/// How far a finger that went down at [from] may drag: to the neighbour place
/// only when it started at that edge of its own.
(double, double) dragLimits(List<(double, double)> ranges, double from) {
  final i = placeNear(ranges, from);
  final (lo, hi) = ranges[i];
  final min = from <= lo + 1 && i > 0 ? ranges[i - 1].$2 : lo;
  final max = from >= hi - 1 && i < ranges.length - 1 ? ranges[i + 1].$1 : hi;
  return (math.min(min, from), math.max(max, from));
}

/// Where a drag that began at [from] and is released at [pixels] with
/// [velocity] comes to rest.
double landingRest({
  required List<(double, double)> ranges,
  required double viewport,
  required double from,
  required double pixels,
  required double velocity,
}) {
  final (lo, hi) = ranges[placeNear(ranges, from)];
  final (min, max) = dragLimits(ranges, from);
  final limit = viewport * landingThreshold;
  final fling = velocity * landingFlingLead;
  // A flick back takes the movement back.
  if (max > hi && fling >= -limit && pixels + fling - hi > limit) return max;
  if (min < lo && fling <= limit && lo - pixels - fling > limit) return min;
  // Inside a taller place the momentum goes on, up to its limits.
  final end = hi > lo && velocity != 0 && pixels > lo && pixels < hi
      ? FrictionSimulation(.135, pixels, velocity).finalX
      : pixels;
  return end.clamp(lo, hi);
}

/// How far the leaving effect of a place has gone at [pixels], 0 to 1: nothing
/// up to its last resting offset, all of it after 80% of the way out (the CSS
/// `exit 0%` to `exit 80%` of a view timeline). Nothing again once the place
/// is out of the window: a faded layer that nobody sees would still cost.
double leaveProgress(
    (double, double) range, double height, double viewport, double pixels) {
  final way = .8 * math.min(height, viewport);
  if (way <= 0 || pixels >= range.$1 + height) return 0;
  return ((pixels - range.$2) / way).clamp(0.0, 1.0);
}

/// The place that is left sinks back, tied to the scroll (D198-199). Only the
/// layers move: the [child], a repaint boundary, is not painted again.
class LandingLeave extends StatelessWidget {
  const LandingLeave(
      {super.key,
      required this.scroll,
      required this.index,
      required this.child});

  final LandingScroll scroll;
  final int index;
  final Widget child;

  double _progress() {
    final controller = scroll.controller;
    final heights = scroll.heights();
    if (!controller.hasClients || index >= heights.length) return 0;
    final viewport = controller.position.viewportDimension;
    return leaveProgress(restRanges(heights, viewport)[index], heights[index],
        viewport, controller.position.pixels);
  }

  @override
  Widget build(BuildContext context) {
    final still = calm(context);
    final window = MediaQuery.sizeOf(context).height;
    return RepaintBoundary(
      child: ListenableBuilder(
        listenable: Listenable.merge([scroll.controller, scroll.layout]),
        child: child,
        // The same widgets at rest and on the way: the place keeps its state.
        builder: (context, child) {
          final p = still ? 0.0 : _progress();
          final scale = 1 - .04 * p;
          return Opacity(
            opacity: 1 - .85 * p,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..translate(0.0, .12 * window * p)
                ..scale(scale, scale),
              child: child,
            ),
          );
        },
      ),
    );
  }
}

/// Owns the scroll position of the landing and everything that moves it.
class LandingScroll {
  LandingScroll({required this.heights});

  /// Height of each place as last laid out. The physics asks during layout, so
  /// this must not read any render box.
  final List<double> Function() heights;
  final controller = ScrollController();

  /// Fires after a layout was measured: the heights may have changed without
  /// any scrolling.
  final layout = ValueNotifier(0);

  void measured() => layout.value++;

  /// Read by the physics while it runs, set by the widget in every build.
  bool isCalm = false;

  /// Where the finger that drags now went down.
  double? dragFrom;

  /// The place a jump is travelling to.
  int? _target;

  Duration? _wheelTime;
  double _wheelSum = 0;
  int _wheelDirection = 0;
  bool _wheelSpent = false, _wheelInside = false;
  (double, double) _wheelRange = (0, 0);
  int _wheelPlace = 0;

  ScrollPosition get _position => controller.position;

  List<(double, double)> get ranges =>
      restRanges(heights(), _position.viewportDimension);

  double _clampToScroll(double pixels) =>
      pixels.clamp(_position.minScrollExtent, _position.maxScrollExtent);

  /// The place the landing is on, or is travelling to.
  int get place => _target ?? placeNear(ranges, _position.pixels);

  void _move(double to, {bool instant = false}) {
    final end = _clampToScroll(to);
    if (instant || isCalm) {
      controller.jumpTo(end);
      _target = null;
      return;
    }
    final target = _target;
    controller
        .animateTo(end, duration: NsDuration.dock, curve: NsCurve.inOut)
        .whenComplete(() {
      if (_target == target) _target = null;
    });
  }

  /// Goes to the top of the place [index].
  void goTo(int index, {bool instant = false}) {
    if (!controller.hasClients) return;
    final r = ranges;
    if (r.isEmpty) return;
    final i = index.clamp(0, r.length - 1);
    _target = i;
    _move(r[i].$1, instant: instant);
  }

  /// Brings [top] to [bottom] of the place [index] into the window, at an
  /// offset where the landing can rest.
  void reveal(int index, double top, double bottom) {
    if (!controller.hasClients || index >= heights().length) return;
    final (lo, hi) = ranges[index];
    final window = _position.viewportDimension, pixels = _position.pixels;
    if (pixels >= lo - 1 &&
        pixels <= hi + 1 &&
        lo + top >= pixels - 1 &&
        lo + bottom <= pixels + window + 1) {
      return;
    }
    _target = index;
    _move((lo + top - (window - (bottom - top)) / 2).clamp(lo, hi));
  }

  /// The neighbour of the place [from]: its top going down, and going back the
  /// end of it, so that a taller place is read backwards without a gap.
  void _leave(int from, int direction) {
    final r = ranges;
    final i = from + direction;
    if (i < 0 || i >= r.length) return;
    _target = i;
    _move(direction > 0 ? r[i].$1 : r[i].$2);
  }

  /// One wheel or trackpad event. The events of one gesture come close
  /// together, so only their times tell where it ends.
  void wheel(double delta, Duration time) {
    if (!controller.hasClients || delta == 0 || heights().isEmpty) return;
    final sign = delta > 0 ? 1 : -1;
    final again = _wheelTime == null ||
        time - _wheelTime! > landingWheelGap ||
        (sign != _wheelDirection && delta.abs() >= _reversal);
    _wheelTime = time;
    if (again) {
      final r = ranges;
      _wheelPlace = place;
      _wheelRange = r[_wheelPlace];
      _wheelSum = 0;
      _wheelSpent = false;
      _wheelDirection = sign;
      final (lo, hi) = _wheelRange;
      final pixels = _position.pixels;
      // Room left inside a taller place: this gesture stays in it.
      _wheelInside = _target == null &&
          pixels >= lo - 1 &&
          pixels <= hi + 1 &&
          (sign > 0 ? pixels < hi - 1 : pixels > lo + 1);
    }
    if (_wheelInside) {
      final (lo, hi) = _wheelRange;
      controller.jumpTo((_position.pixels + delta).clamp(lo, hi));
      return;
    }
    if (_wheelSpent) return;
    _wheelSum += delta;
    if (_wheelSum.abs() <= _position.viewportDimension * landingThreshold) {
      return;
    }
    _wheelSpent = true;
    _wheelDirection = _wheelSum > 0 ? 1 : -1;
    _leave(_wheelPlace, _wheelDirection);
  }

  /// An arrow or page key: further into a taller place, else to the next one.
  void step(int direction) {
    if (!controller.hasClients || heights().isEmpty) return;
    final at = place;
    final (lo, hi) = ranges[at];
    final pixels = _position.pixels;
    final inside =
        _target == null && (direction > 0 ? pixels < hi - 4 : pixels > lo + 4);
    if (inside) {
      _move((pixels + direction * _position.viewportDimension * .7)
          .clamp(lo, hi));
    } else {
      _leave(at, direction);
    }
  }

  void dispose() {
    controller.dispose();
    layout.dispose();
  }
}

/// The drag half of the rule. The finger moves the page freely up to the
/// neighbour place; on release it goes where [landingRest] says.
class LandingPhysics extends ScrollPhysics {
  const LandingPhysics(this.scroll, {super.parent});

  final LandingScroll scroll;

  @override
  LandingPhysics applyTo(ScrollPhysics? ancestor) =>
      LandingPhysics(scroll, parent: buildParent(ancestor));

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    final from = scroll.dragFrom ??= position.pixels;
    if (scroll.heights().isEmpty) return offset;
    final (min, max) = dragLimits(
        restRanges(scroll.heights(), position.viewportDimension), from);
    return position.pixels - (position.pixels - offset).clamp(min, max);
  }

  @override
  Simulation? createBallisticSimulation(
      ScrollMetrics position, double velocity) {
    final from = scroll.dragFrom;
    scroll.dragFrom = null;
    final ranges = restRanges(scroll.heights(), position.viewportDimension);
    if (ranges.isEmpty) return null;
    final pixels = position.pixels;
    final (lo, hi) = ranges[placeNear(ranges, pixels)];
    final target = (from == null
            ? pixels.clamp(lo, hi)
            : landingRest(
                ranges: ranges,
                viewport: position.viewportDimension,
                from: from,
                pixels: pixels,
                velocity: velocity))
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    final tolerance = toleranceFor(position);
    final distance = target - pixels;
    if (distance.abs() < tolerance.distance) return null;
    if (scroll.isCalm) return _Arrived(target);
    // A faster start than this would carry the spring past its target.
    final most = distance.abs() * 8;
    return ScrollSpringSimulation(
        spring, pixels, target, velocity.clamp(-most, most),
        tolerance: tolerance);
  }
}

/// The end of a move at once, for reduced motion.
class _Arrived extends Simulation {
  _Arrived(this.end);

  final double end;

  @override
  double x(double time) => end;

  @override
  double dx(double time) => 0;

  @override
  bool isDone(double time) => true;
}

/// Takes the wheel before the scroll view below does, which would jump by
/// every single event.
class LandingWheel extends StatelessWidget {
  const LandingWheel({super.key, required this.scroll, required this.child});

  final LandingScroll scroll;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          // Above the child, so it is asked first, and still there while the
          // scroll view ignores the pointer during a move.
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerSignal: (event) {
                if (event is! PointerScrollEvent) return;
                // The first to register wins.
                GestureBinding.instance.pointerSignalResolver.register(event,
                    (_) => scroll.wheel(event.scrollDelta.dy, event.timeStamp));
              },
            ),
          ),
        ],
      );
}

/// Room around the content of one place.
EdgeInsets landingPlacePadding(Size window, {required bool tight}) {
  final side = (window.width * .084).clamp(26.0, 124.0);
  final narrow = window.width < NsWidth.twoColumns;
  final (top, bottom) = tight
      ? (16.0, 20.0)
      : narrow && window.height <= NsHeight.shortNarrowMax
          ? (58.0, 64.0)
          : !narrow && window.height <= NsHeight.shortWideMax
              ? (62.0, 66.0)
              : narrow
                  ? (64.0, 70.0)
                  : (76.0, 84.0);
  return EdgeInsets.fromLTRB(side, top, side, bottom);
}
