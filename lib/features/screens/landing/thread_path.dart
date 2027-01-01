// The line that threads the landing's five places: from the boxes it runs
// along to one path. A port of the design's `weave()` (D728-747).
import 'dart:math' as math;
import 'dart:ui';

/// What the thread runs along.
enum ThreadKind {
  /// The slot between the two lines of the first headline: a voice wave with a
  /// pause in the middle.
  voice,

  /// Straight along the middle of a box.
  flat,

  /// Under each line of the spoken sentence, straight under the hesitation.
  words,

  /// Through the circles of the four steps.
  nodes,

  /// Behind each row of portraits.
  faces,

  /// Into the last pair of buttons, where it stops.
  end,
}

/// One box the thread runs along, in the coordinates of the whole page.
class ThreadRun {
  const ThreadRun(
    this.kind,
    this.place,
    this.box, {
    this.parts = const [],
    this.hesitation,
  });

  final ThreadKind kind;
  final int place;
  final Rect box;

  /// The words of `words`, the portraits' rows of `faces`, and the first
  /// button of `end`.
  final List<Rect> parts;

  /// Which of [parts] is the hesitation word.
  final int? hesitation;
}

class ThreadPath {
  const ThreadPath(this.path, this.marks, this.length, this.gaps);

  final Path path;

  /// How long the path is once it has passed each place.
  final List<double> marks;
  final double length;

  /// Where the solid line is not drawn.
  final List<Rect> gaps;
}

/// A straight piece of the thread at the height [y].
class _Row {
  _Row(this.kind, this.place, this.y, this.x0, this.x1, [this.h = 0]);

  final ThreadKind kind;
  final int place;
  final double y, x0, h;
  double x1;
}

/// The distance of the vertical lanes from the edges.
double threadLane(double width) => width < 700
    ? 10
    : width < 1100
        ? 26
        : 46;

/// One path through [runs], in order, crossing from side to side so that each
/// place hands over to the next. [places] is the number of places.
ThreadPath weave(List<ThreadRun> runs, double width, {int places = 5}) {
  final rows = <_Row>[];
  final gaps = <Rect>[];
  // The gaps that lie under a line of words.
  final hesitations = <Rect>[];
  final lane = threadLane(width);
  for (final run in runs) {
    final box = run.box;
    final at = run.place;
    switch (run.kind) {
      case ThreadKind.words:
        final lines = <_Row>[];
        for (final (i, word) in run.parts.indexed) {
          final y = word.bottom - 3;
          if (lines.isNotEmpty && (lines.last.y - y).abs() < 8) {
            lines.last.x1 = word.right;
          } else {
            lines.add(_Row(ThreadKind.words, at, y, word.left, word.right));
          }
          if (i == run.hesitation) {
            final gap = Rect.fromLTWH(word.left, y - 9, word.width - 6, 18);
            gaps.add(gap);
            hesitations.add(gap);
          }
        }
        rows.addAll(lines);
      case ThreadKind.nodes:
        rows.add(_Row(ThreadKind.flat, at, box.top + 14, box.left, box.right));
      case ThreadKind.faces:
        double? last;
        for (final part in run.parts) {
          final y = part.center.dy;
          if (y != last) {
            rows.add(_Row(ThreadKind.flat, at, y, box.left, box.right));
          }
          last = y;
        }
      case ThreadKind.end:
        final first = run.parts.first;
        rows.add(_Row(ThreadKind.end, at, first.center.dy, first.left + 6,
            box.right - 6));
      case ThreadKind.voice:
        rows.add(_Row(ThreadKind.voice, at, box.center.dy, 0, width - lane - 40,
            box.height));
        gaps.add(Rect.fromLTWH(width * .42, box.top, width * .15, box.height));
      case ThreadKind.flat:
        rows.add(_Row(ThreadKind.flat, at, box.center.dy, box.left, box.right));
    }
  }

  final path = Path();
  double measured() {
    final metrics = path.computeMetrics().iterator;
    return metrics.moveNext() ? metrics.current.length : 0;
  }

  final marks = List<double>.filled(places, 0);
  final lanes = [lane, width - lane];
  var side = 0;
  for (final (i, row) in rows.indexed) {
    final direction = side == 1 ? -1.0 : 1.0;
    final next = i + 1 < rows.length ? rows[i + 1] : null;
    double corner(double height) => math.min(26, height / 2);
    final from = direction > 0 ? row.x0 : row.x1;
    final to = direction > 0 ? row.x1 : row.x0;
    if (i == 0) {
      path.moveTo(0, row.y);
    } else {
      final c = corner(row.y - rows[i - 1].y);
      path
        ..lineTo(lanes[side], row.y - c)
        ..quadraticBezierTo(
            lanes[side], row.y, lanes[side] + direction * c, row.y);
    }
    if (row.kind == ThreadKind.end) {
      path.lineTo(from, row.y);
      marks[row.place] = measured();
      break;
    }
    path.lineTo(from, row.y);
    if (row.kind != ThreadKind.flat) {
      final voice = row.kind == ThreadKind.voice;
      final step = direction * (voice ? 3 : 2);
      for (var x = from; direction > 0 ? x <= to : x >= to; x += step) {
        final u = (x - from).abs() / (to - from).abs();
        final double height;
        if (voice) {
          final pause = x > width * .41 && x < width * .58;
          height = pause
              ? 0
              : row.h *
                  .42 *
                  [
                    1.0,
                    u * 8,
                    (1 - u) * 8,
                    (x - width * .41).abs() / 50,
                    (x - width * .58).abs() / 50,
                  ].reduce(math.min) *
                  (.25 + .75 * (math.sin(u * 19) * math.cos(u * 7.3)).abs());
        } else {
          final still = hesitations.any((gap) =>
              x > gap.left - 4 &&
              x < gap.right + 4 &&
              (gap.top + 9 - row.y).abs() < 4);
          height = still ? 0 : 3.2 * math.min(1, math.min(u, 1 - u) * 20);
        }
        path.lineTo(x, row.y + math.sin(x * (voice ? .21 : .39)) * height);
      }
    }
    if (next != null) {
      final c = corner(next.y - row.y);
      final over = lanes[1 - side];
      path
        ..lineTo(over - direction * c, row.y)
        ..quadraticBezierTo(over, row.y, over, row.y + c);
      side = 1 - side;
    }
    marks[row.place] = measured();
  }
  return ThreadPath(path, marks, measured(), gaps);
}

/// How long the drawn part should be with the page scrolled to [pixels], when
/// the places start at [tops].
double threadGoal(List<double> marks, List<double> tops, double pixels) {
  var i = tops.lastIndexWhere((top) => top <= pixels + 1);
  if (i < 0) i = 0;
  if (i + 1 >= tops.length) return marks[i];
  final part = math.max(0.0, (pixels - tops[i]) / (tops[i + 1] - tops[i]));
  return marks[i] + (marks[i + 1] - marks[i]) * part;
}
