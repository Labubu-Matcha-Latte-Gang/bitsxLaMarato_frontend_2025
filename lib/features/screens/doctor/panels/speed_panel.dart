import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../domain/activity_registry.dart';
import '../../../../domain/dates.dart';
import '../../../../domain/patient_summary.dart';
import '../../../../models/user_models.dart';
import '../../../../widgets/week_chart.dart';
import 'scores_panel.dart';

/// Mean seconds of the finished runs of one area in each of the summary's
/// weekly windows, and the names of those activities.
({List<double?> weekly, List<String> names}) speedOf(
    List<ScoreSummary> scores, String area, PatientSummary summary) {
  DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  final count = summary.windowEnds.length;
  final sums = List<double>.filled(count, 0);
  final runs = List<int>.filled(count, 0);
  final names = <String>{};
  for (final score in scores) {
    if (scoreArea(score) != area || score.secondsToFinish <= 0) continue;
    final at = parseBackendDate(score.completedAt);
    if (at == null) continue;
    final ago = day(summary.today).difference(day(at)).inDays;
    if (ago < 0 || ago >= count * 7) continue;
    final i = count - 1 - ago ~/ 7;
    sums[i] += score.secondsToFinish;
    runs[i]++;
    names.add(lookupActivity(score.activityTitle, id: score.activityId)
            ?.displayName ??
        score.activityTitle);
  }
  return (
    weekly: [
      for (var i = 0; i < count; i++)
        runs[i] == 0 ? null : (sums[i] / runs[i]).roundToDouble(),
    ],
    names: names.toList(),
  );
}

/// From 0 to the next full minute above the highest value, in minutes (or in
/// a few of them, for very long runs).
List<double> speedTicks(List<double?> values) {
  final top = values.whereType<double>().fold<double>(0, math.max);
  final minutes = top ~/ 60 + 1;
  final step = (minutes / 5).ceil();
  return [
    for (var m = 0; m < minutes + step; m += step) m * 60,
  ];
}

/// Seconds to complete, by area.
class SpeedPanel extends StatefulWidget {
  const SpeedPanel({super.key, required this.scores, required this.summary});

  final List<ScoreSummary> scores;
  final PatientSummary summary;

  @override
  State<SpeedPanel> createState() => _SpeedPanelState();
}

class _SpeedPanelState extends State<SpeedPanel> {
  int _selected = 0;
  bool _table = false;

  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    final series = [
      for (final area in summaryAreas) speedOf(widget.scores, area, summary),
    ];
    final weeks = [for (final end in summary.windowEnds) formatShortDay(end)];
    final values = series[_selected].weekly;
    final names = series[_selected].names;
    final activity =
        names.isEmpty ? summaryAreas[_selected] : names.join(', ');

    return ChartPanel(
      title: 'Evolució de velocitat',
      intro: 'Canvis en el temps de resolució; valors decreixents suggereixen '
          'més agilitat i confiança.',
      seriesLabel: 'Àmbit de velocitat',
      series: summaryAreas,
      selected: _selected,
      onSelected: (i) => setState(() => _selected = i),
      caption: '$activity. Segons per completar (menys és millor)',
      table: _table,
      onTable: () => setState(() => _table = !_table),
      chart: WeekChart(
        values: values,
        weeks: weeks,
        ticks: speedTicks(values),
        label: chartSentence(activity, values, summary.windowEnds, 'segons'),
        tip: (i) => '${weeks[i]}: ${values[i]!.round()} segons',
      ),
      tableLabel: 'Segons per completar, per setmana',
      header: const ['Setmana', ...summaryAreas],
      rows: [
        for (final (i, week) in weeks.indexed)
          [
            week,
            for (final s in series)
              s.weekly[i] == null ? '—' : '${s.weekly[i]!.round()} s',
          ],
      ],
    );
  }
}
