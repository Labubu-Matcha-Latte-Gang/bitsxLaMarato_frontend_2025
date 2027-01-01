import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../domain/dates.dart';
import '../../../../models/user_models.dart';
import '../../../../theme/motion.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import 'panel_parts.dart';

/// The metrics of the last eight spoken sessions, oldest first; without any, of
/// the last eight answers that carry one.
List<Map<String, double>> speechEntries(PatientDataResponse data) {
  List<Map<String, double>> last(
      Iterable<(String, Map<String, double>)> entries) {
    final known = [
      for (final (at, metrics) in entries)
        if (metrics.keys.any(speechMetrics.containsKey))
          (parseBackendDate(at) ?? DateTime(0), metrics),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return [
      for (final (_, metrics)
          in known.skip(known.length > 8 ? known.length - 8 : 0))
        metrics,
    ];
  }

  final sessions = last(data.sessions.map((s) => (s.createdAt, s.metrics)));
  return sessions.isNotEmpty
      ? sessions
      : last(data.questions.map((q) => (q.answeredAt, q.analysis)));
}

/// The nine speech metrics: latest value and line (D949, D957, D967).
class SpeechPanel extends StatelessWidget {
  const SpeechPanel({super.key, required this.data});

  final PatientDataResponse data;

  @override
  Widget build(BuildContext context) {
    final entries = speechEntries(data);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= NsWidth.twoColumns;
    final phone = size.width < NsWidth.tablet;
    final shortPhone = phone && size.height <= NsHeight.shortNarrowMax;
    final shortWide = wide && size.height <= NsHeight.shortWideMax;
    final cells = [
      for (final MapEntry(:key, value: name) in speechMetrics.entries)
        _Metric(
          name: name,
          values: [for (final entry in entries) entry[key]],
          wide: wide,
          textSize: shortPhone ? 15 : 16,
          lineHeight: wide
              ? (shortWide ? 44 : 72)
              : phone
                  ? 28
                  : 32,
          padding: wide
              ? 0
              : shortPhone
                  ? 2
                  : phone
                      ? 4
                      : 8,
        ),
    ];

    final Widget grid = wide
        ? Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (var row = 0; row < 3; row++)
                Padding(
                  padding: EdgeInsets.only(
                      top: row == 0
                          ? 0
                          : shortWide
                              ? 2
                              : 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < 3; i++) ...[
                        if (i > 0) const SizedBox(width: 56),
                        Expanded(child: cells[row * 3 + i]),
                      ],
                    ],
                  ),
                ),
            ],
          )
        : Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: cells,
          );

    return PanelScroll(
      fill: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PanelHeading('Evolució de les mètriques de la parla'),
          if (entries.isNotEmpty)
            Text(
                '${entries.length == 1 ? 'Darrera resposta.' : 'Darreres ${entries.length} respostes.'} El número és el darrer valor.',
                style: panelSmall(context)),
          Expanded(child: grid),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.name,
    required this.values,
    required this.wide,
    required this.textSize,
    required this.lineHeight,
    required this.padding,
  });

  final String name;
  final List<double?> values;
  final bool wide;
  final double textSize, lineHeight, padding;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final latest = values.whereType<double>().lastOrNull;
    final shown = latest == null ? '—' : formatMetric(latest);
    final label = Text(name,
        style: nsText(textSize, 400, height: 1.5).copyWith(color: c.ink));
    // With a value, the line's words say it; the number alone would repeat it.
    final value = ExcludeSemantics(
        excluding: latest != null,
        child: Text(shown,
            textAlign: TextAlign.right,
            style: nsText(wide ? 22 : textSize, 650, height: 1.5).copyWith(
                color: c.ink,
                fontFeatures: const [FontFeature.tabularFigures()])));
    Widget line(double drawn) => CustomPaint(
          size: Size(double.infinity, lineHeight),
          painter: _LinePainter(
              values,
              c.accent,
              c.bg,
              drawn,
              // The picture the design draws, before it is fitted in.
              wide ? const Size(0, 72) : const Size(84, 36)),
        );
    // The line in words: where it starts and where it ends.
    final first = values.whereType<double>().firstOrNull;
    final picture = Semantics(
      label: latest == null
          ? null
          : 'primer valor ${formatMetric(first!)}, darrer valor $shown',
      child: SizedBox(
        height: lineHeight,
        width: double.infinity,
        child: calm(context)
            ? line(1)
            : TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 800),
                curve: NsCurve.out,
                builder: (_, drawn, __) => line(drawn),
              ),
      ),
    );
    return MergeSemantics(
      child: wide
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: label),
                    const SizedBox(width: 14),
                    value,
                  ],
                ),
                const SizedBox(height: 4),
                picture,
              ],
            )
          : Container(
              padding: EdgeInsets.symmetric(vertical: padding),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.line)),
              ),
              child: Row(
                children: [
                  Expanded(child: label),
                  const SizedBox(width: 14),
                  SizedBox(width: 84, child: picture),
                  const SizedBox(width: 14),
                  SizedBox(
                      width: MediaQuery.textScalerOf(context).scale(48),
                      child: value),
                ],
              ),
            ),
    );
  }
}

/// From the lowest to the highest value, with a dot at the last one (D957's
/// line). A session without the metric is a gap.
class _LinePainter extends CustomPainter {
  _LinePainter(
      this.values, this.color, this.ground, this.drawn, this.picture);

  final List<double?> values;
  final Color color, ground;
  final double drawn;

  /// The size of the design's picture; no width means the box's own.
  final Size picture;

  @override
  void paint(Canvas canvas, Size box) {
    final size =
        Size(picture.width == 0 ? box.width : picture.width, picture.height);
    // Scaled down whole and centred, as an SVG is fitted into its box.
    final scale = math.min(box.width / size.width, box.height / size.height);
    canvas
      ..translate((box.width - size.width * scale) / 2,
          (box.height - size.height * scale) / 2)
      ..scale(scale);
    final known = values.whereType<double>();
    if (known.isEmpty) return;
    var low = known.first, high = known.first;
    for (final v in known) {
      if (v < low) low = v;
      if (v > high) high = v;
    }
    final span = high == low ? 1.0 : high - low;
    Offset at(int i) => Offset(5 + i * (size.width - 12) / 7,
        size.height - 5 - (values[i]! - low) / span * (size.height - 10));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      if (values[i] == null) continue;
      final p = at(i);
      if (i > 0 && values[i - 1] != null) {
        path.lineTo(p.dx, p.dy);
      } else {
        path.moveTo(p.dx, p.dy);
        // A value alone between two gaps.
        if (i + 1 >= values.length || values[i + 1] == null) {
          canvas.drawCircle(p, 2, Paint()..color = color);
        }
      }
    }
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * drawn), line);
    }
    final end = at(values.lastIndexWhere((v) => v != null));
    canvas
      ..drawCircle(end, 4, Paint()..color = ground.withValues(alpha: drawn))
      ..drawCircle(end, 4,
          line..strokeWidth = 2.5..color = color.withValues(alpha: drawn));
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.drawn != drawn ||
      old.values != values ||
      old.picture != picture ||
      old.color != color ||
      old.ground != ground;
}
