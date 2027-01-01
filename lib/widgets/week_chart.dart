// A line over a few weeks: grid, week names, first and last value, and a
// pointer line with the value under it (D976-983).
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/motion.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';

/// Fills its parent. The line draws itself once; new [values] glide from the
/// old ones. A null value is a gap.
class WeekChart extends StatefulWidget {
  const WeekChart({
    super.key,
    required this.values,
    required this.weeks,
    required this.ticks,
    required this.label,
    required this.tip,
    this.colors,
  });

  /// One value for each of [weeks], oldest first.
  final List<double?> values;
  final List<String> weeks;

  /// The grid lines, lowest first; the first and last bound the axis.
  final List<double> ticks;

  /// What the picture says, as a sentence for screen readers.
  final String label;

  /// The text shown over the week with this index, which has a value.
  final String Function(int index) tip;

  /// The theme's when null.
  final NsColors? colors;

  @override
  State<WeekChart> createState() => _WeekChartState();
}

class _WeekChartState extends State<WeekChart> with TickerProviderStateMixin {
  late final _draw =
      AnimationController(vsync: this, duration: NsDuration.lineDraw);
  late final _glide = AnimationController(
      vsync: this, duration: NsDuration.seriesChange, value: 1);
  late List<double?> _from = widget.values;
  bool _started = false;

  /// The week under the pointer.
  int? _at;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (calm(context)) {
      _draw.value = 1;
      _glide.value = 1;
    } else if (!_started) {
      _draw.forward();
    }
    _started = true;
  }

  @override
  void didUpdateWidget(WeekChart old) {
    super.didUpdateWidget(old);
    if (_same(old.values, widget.values)) return;
    _from = _between(_from, old.values);
    _at = null;
    calm(context) ? _glide.value = 1 : _glide.forward(from: 0);
  }

  @override
  void dispose() {
    _draw.dispose();
    _glide.dispose();
    super.dispose();
  }

  static bool _same(List<double?> a, List<double?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Where the glide from [from] to [to] stands.
  List<double?> _between(List<double?> from, List<double?> to) {
    final t = 1 - math.pow(1 - _glide.value, 4).toDouble();
    return [
      for (final (i, value) in to.indexed)
        value == null || i >= from.length || from[i] == null
            ? value
            : from[i]! + (value - from[i]!) * t,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors ?? NsColors.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    return Semantics(
      container: true,
      image: true,
      label: widget.label,
      child: ExcludeSemantics(
        child: LayoutBuilder(builder: (context, box) {
          final frame = _Frame(box.biggest, widget.weeks.length, widget.ticks);
          void point(Offset position) {
            final i = frame.indexAt(position.dx);
            final next = widget.values[i] == null ? null : i;
            if (next != _at) setState(() => _at = next);
          }

          void leave() {
            if (_at != null) setState(() => _at = null);
          }

          void lift(PointerEvent event) {
            if (event.kind == PointerDeviceKind.touch) leave();
          }

          final at = _at;
          return MouseRegion(
            onHover: (event) => point(event.localPosition),
            onExit: (_) => leave(),
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) => point(event.localPosition),
              onPointerMove: (event) => point(event.localPosition),
              onPointerUp: lift,
              onPointerCancel: lift,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_draw, _glide]),
                      builder: (context, _) => CustomPaint(
                        painter: WeekChartPainter(
                          values: _between(_from, widget.values),
                          texts: widget.values,
                          weeks: widget.weeks,
                          ticks: widget.ticks,
                          colors: c,
                          scaler: scaler,
                          drawn: _draw.value,
                          pointer: at,
                        ),
                      ),
                    ),
                  ),
                  if (at != null && widget.values[at] != null)
                    Positioned(
                      left: frame.x(at).clamp(
                          math.min(62, box.maxWidth / 2),
                          math.max(box.maxWidth - 62, box.maxWidth / 2)),
                      top: frame.y(widget.values[at]!) - 14,
                      child: FractionalTranslation(
                        translation: const Offset(-.5, -1),
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: c.ink,
                              borderRadius: BorderRadius.circular(NsRadius.s),
                            ),
                            child: Text(widget.tip(at),
                                softWrap: false,
                                style: nsText(14, 550, height: 1.5)
                                    .copyWith(color: c.bg)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Where a week and a value lie in a chart of [size].
class _Frame {
  _Frame(this.size, this.weeks, this.ticks);

  final Size size;
  final int weeks;
  final List<double> ticks;

  static const left = 34.0, right = 22.0, top = 20.0, bottom = 30.0;

  double get _step =>
      (size.width - left - right - 14) / math.max(1, weeks - 1);
  double x(int i) => left + 14 + i * _step;
  double y(double value) =>
      top +
      (ticks.last - value) /
          (ticks.last - ticks.first) *
          (size.height - top - bottom);
  int indexAt(double dx) =>
      ((dx - x(0)) / _step).round().clamp(0, weeks - 1);
}

class WeekChartPainter extends CustomPainter {
  WeekChartPainter({
    required this.values,
    required this.texts,
    required this.weeks,
    required this.ticks,
    required this.colors,
    required this.scaler,
    required this.drawn,
    required this.pointer,
  });

  /// Where the points are now; [texts] are the figures written at the ends.
  final List<double?> values, texts;
  final List<String> weeks;
  final List<double> ticks;
  final NsColors colors;
  final TextScaler scaler;

  /// How much of the line is drawn, 0 to 1.
  final double drawn;
  final int? pointer;

  /// The weeks named where all do not fit.
  static const _narrowWeeks = {0, 2, 5, 7};

  static String figure(double value) => '${value.round()}';

  /// Text with its baseline at [at], starting or centred there.
  void _write(Canvas canvas, String text, Offset at,
      {bool centred = true, bool strong = false}) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: nsText(strong ? 15 : 13, strong ? 650 : 400).copyWith(
          color: strong ? colors.ink : colors.ink2,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final ascent =
        painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    painter.paint(
        canvas,
        Offset(centred ? at.dx - painter.width / 2 : at.dx, at.dy - ascent));
    painter.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final frame = _Frame(size, weeks.length, ticks);
    Paint stroke(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    for (final tick in ticks) {
      final y = frame.y(tick);
      canvas.drawLine(Offset(_Frame.left, y),
          Offset(size.width - _Frame.right, y), stroke(colors.line, 1)
            ..strokeCap = StrokeCap.butt);
      _write(canvas, figure(tick), Offset(0, y + 4), centred: false);
    }
    for (final (i, week) in weeks.indexed) {
      if (size.width < NsWidth.chartAllWeeks && !_narrowWeeks.contains(i)) {
        continue;
      }
      _write(canvas, week, Offset(frame.x(i), size.height - 4));
    }

    final at = [
      for (final (i, value) in values.indexed)
        value == null ? null : Offset(frame.x(i), frame.y(value)),
    ];
    final path = Path();
    for (var i = 0; i < at.length; i++) {
      final point = at[i];
      if (point == null) continue;
      if (i > 0 && at[i - 1] != null) {
        path.lineTo(point.dx, point.dy);
      } else {
        path.moveTo(point.dx, point.dy);
      }
    }
    var left = path
            .computeMetrics()
            .fold<double>(0, (sum, metric) => sum + metric.length) *
        NsCurve.out.transform(drawn);
    final line = stroke(colors.accent, 3);
    for (final metric in path.computeMetrics()) {
      if (left <= 0) break;
      canvas.drawPath(
          metric.extractPath(0, math.min(left, metric.length)), line);
      left -= metric.length;
    }

    if (pointer != null) {
      final x = frame.x(pointer!);
      canvas.drawLine(Offset(x, _Frame.top),
          Offset(x, size.height - _Frame.bottom), stroke(colors.outline, 1)
            ..strokeCap = StrokeCap.butt);
    }

    // Each dot fades in a little after the one before it.
    final elapsed = drawn * NsDuration.lineDraw.inMilliseconds;
    for (final (i, point) in at.indexed) {
      if (point == null) continue;
      final alpha = drawn >= 1
          ? 1.0
          : NsCurve.out.transform(
              ((elapsed - 120 - i * 70) / NsDuration.pointFade.inMilliseconds)
                  .clamp(0.0, 1.0));
      if (alpha == 0) continue;
      canvas
        ..drawCircle(
            point, 5, Paint()..color = colors.surface.withValues(alpha: alpha))
        ..drawCircle(point, 5,
            stroke(colors.accent.withValues(alpha: alpha), 2.5));
    }

    final first = texts.indexWhere((v) => v != null);
    final last = texts.lastIndexWhere((v) => v != null);
    for (final i in {first, last}) {
      if (i < 0 || at[i] == null) continue;
      _write(canvas, figure(texts[i]!), at[i]! - const Offset(0, 14),
          strong: true);
    }
  }

  @override
  bool shouldRepaint(WeekChartPainter old) => true;
}
