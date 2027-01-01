// Draws the landing's thread: dotted all along, solid as far as the reader has
// come. Each place paints its own slice, above its ground and under what it
// holds, in its own accent.
import 'dart:math' as math;
import 'dart:ui' show ClipOp, PointMode;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'thread_path.dart';

/// The time constant of the solid line's easing, in milliseconds.
const _ease = 150.0;

const _dotSpacing = 9.0;

/// Where the places put the boxes the thread runs along.
class ThreadKeys {
  final voice = GlobalKey();
  final fogBar = GlobalKey();
  final words = List.generate(12, (_) => GlobalKey());
  final nodes = GlobalKey();
  final faces = GlobalKey();
  final faceRows = List.generate(2, (_) => GlobalKey());
  final end = GlobalKey();
  final endFirst = GlobalKey();
}

/// The box of [key] inside [page], as laid out: entrances move and scale what
/// is drawn, not where it belongs.
Rect? layoutRect(GlobalKey key, RenderObject page) =>
    layoutRectOf(key.currentContext?.findRenderObject(), page);

/// Where [box] is laid out in [page]; null when it is not in it.
Rect? layoutRectOf(RenderObject? box, RenderObject page) {
  if (box is! RenderBox || !box.hasSize) return null;
  var offset = Offset.zero;
  RenderObject? node = box;
  while (node != null && node != page) {
    final data = node.parentData;
    if (data is BoxParentData) offset += data.offset;
    node = node.parent;
  }
  return node == null ? null : offset & box.size;
}

/// The thread's path and how much of it is drawn solid.
class LandingThread extends ChangeNotifier {
  LandingThread(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;

  List<ThreadRun> runs = const [];
  ThreadPath? woven;
  List<double> tops = const [];

  /// The dots of each place.
  List<List<Offset>> dots = const [];

  /// How long the solid part is now, and where it is going.
  double drawn = 0, _goal = 0;
  Duration? _last;
  double _width = 0, _height = 0;

  /// The part of the path solid as far as [drawn].
  Path? _solid;

  bool get moving => _ticker.isActive;

  /// Takes the boxes of the last layout; weaves again only if one has moved.
  void lay(List<ThreadRun> found, List<double> placeTops, double width,
      double height) {
    if (woven != null &&
        width == _width &&
        height == _height &&
        listEquals(placeTops, tops) &&
        _sameRuns(found, runs)) {
      return;
    }
    final kept =
        woven == null || woven!.length == 0 ? 0.0 : drawn / woven!.length;
    runs = found;
    tops = placeTops;
    _width = width;
    _height = height;
    final path = woven = weave(found, width, places: placeTops.length);
    dots = List.generate(placeTops.length, (_) => <Offset>[]);
    for (final metric in path.path.computeMetrics()) {
      var place = 0;
      for (var at = 0.0; at < metric.length; at += _dotSpacing) {
        final dot = metric.getTangentForOffset(at)!.position;
        // The path only goes down the page.
        while (place + 1 < tops.length && dot.dy > tops[place + 1] + 3) {
          place++;
        }
        dots[place].add(dot);
      }
    }
    drawn = kept * path.length;
    _solid = null;
    notifyListeners();
  }

  static bool _sameRuns(List<ThreadRun> a, List<ThreadRun> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].kind != b[i].kind ||
          a[i].box != b[i].box ||
          !listEquals(a[i].parts, b[i].parts)) {
        return false;
      }
    }
    return true;
  }

  /// Follows the page, scrolled to [pixels]: at once when [calm], else easing
  /// from wherever the line is, so that it can turn back at any time.
  void follow(double pixels, {required bool calm}) {
    final path = woven;
    if (path == null) return;
    _goal = threadGoal(path.marks, tops, pixels);
    if (calm || (_goal - drawn).abs() < 1) {
      _ticker.stop();
      _draw(_goal);
    } else if (!_ticker.isActive) {
      _last = null;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final dt = _last == null ? 16.0 : (elapsed - _last!).inMicroseconds / 1000;
    _last = elapsed;
    var next = drawn + (_goal - drawn) * (1 - math.exp(-dt / _ease));
    if ((_goal - next).abs() < 1) {
      next = _goal;
      _ticker.stop();
    }
    _draw(next);
  }

  void _draw(double length) {
    if (length == drawn && _solid != null) return;
    drawn = length;
    _solid = null;
    notifyListeners();
  }

  Path get solid {
    final path = Path();
    if (_solid != null) return _solid!;
    for (final metric in woven!.path.computeMetrics()) {
      path.addPath(metric.extractPath(0, drawn), Offset.zero);
    }
    return _solid = path;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// The slice of the thread that crosses the place [place].
class ThreadPainter extends CustomPainter {
  ThreadPainter(this.thread, this.place, this.color) : super(repaint: thread);

  final LandingThread thread;
  final int place;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final woven = thread.woven;
    if (woven == null || place >= thread.tops.length) return;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(0, -thread.tops[place]);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: .5);
    canvas.drawPoints(PointMode.points, thread.dots[place], paint);
    // Nothing solid below the last point reached.
    final from = place == 0 ? 0.0 : woven.marks[place - 1];
    if (thread.drawn > from) {
      for (final gap in woven.gaps) {
        canvas.clipRect(gap, clipOp: ClipOp.difference);
      }
      canvas.drawPath(thread.solid, paint..color = color);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ThreadPainter old) =>
      old.thread != thread || old.place != place || old.color != color;
}
