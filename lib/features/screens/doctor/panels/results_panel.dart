import 'package:flutter/material.dart';

import '../../../../domain/activity_registry.dart';
import '../../../../domain/dates.dart';
import '../../../../domain/patient_summary.dart';
import '../../../../models/user_models.dart';
import '../../../../theme/motion.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/count_up.dart';
import 'answers_panel.dart';
import 'panel_parts.dart';

/// The areas in the order the design lists them here.
const resultAreas = ['Paraules', 'Memòria', 'Concentració'];

/// The latest weekly score of [area], or null.
int? latestOfArea(PatientSummary summary, String area) =>
    summary.areaWeekly[area]!.whereType<int>().lastOrNull;

/// The newest first.
List<ScoreSummary> newestScores(List<ScoreSummary> scores) {
  DateTime at(ScoreSummary s) => parseBackendDate(s.completedAt) ?? DateTime(0);
  return [...scores]..sort((a, b) => at(b).compareTo(at(a)));
}

String activityName(ScoreSummary score) =>
    lookupActivity(score.activityTitle, id: score.activityId)?.displayName ??
    score.activityTitle;

/// Score per area and the last ten scores (D969).
class ResultsPanel extends StatelessWidget {
  const ResultsPanel({super.key, required this.data, required this.summary});

  final PatientDataResponse data;
  final PatientSummary summary;

  @override
  Widget build(BuildContext context) => TwoSections(
        first: _areas(context),
        second: _recent(context),
      );

  /// Counts up when the tab is picked (D969, `data-cu`).
  Widget _score(int? value, TextStyle style) => value == null
      ? Text('—', style: style)
      : NsCountUp(value, style: style);

  Widget _areas(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final shortPhone = size.width < NsWidth.tablet &&
        size.height <= NsHeight.shortNarrowMax;
    final gap = shortPhone
        ? 10.0
        : size.width >= NsWidth.twoColumns &&
                size.height <= NsHeight.shortWideMax
            ? 14.0
            : 22.0;
    final text = nsText(16, 400, height: 1.5).copyWith(color: c.ink);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelHeading('Puntuació mitjana per àmbit'),
        SizedBox(height: shortPhone ? 8 : 16),
        for (final (i, area) in resultAreas.indexed) ...[
          if (i > 0) SizedBox(height: gap),
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(child: Text(area, style: text)),
                  _score(
                      latestOfArea(summary, area),
                      nsText(16, 700, height: 1.5).copyWith(
                          color: c.ink,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ]),
                const SizedBox(height: 5),
                ExcludeSemantics(
                  child: _Bar(share: (latestOfArea(summary, area) ?? 0) / 100),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _recent(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final padding = size.width < NsWidth.tablet &&
            size.height <= NsHeight.shortNarrowMax
        ? 6.0
        : size.width >= NsWidth.twoColumns &&
                size.height <= NsHeight.shortWideMax
            ? 8.0
            : 12.0;
    final scores = newestScores(data.scores).take(10).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelHeading('Puntuacions recents'),
        if (scores.isEmpty)
          Text('—', style: nsText(16, 400, height: 1.5).copyWith(color: c.ink)),
        for (final (i, score) in scores.indexed)
          MergeSemantics(
            child: Container(
              padding: EdgeInsets.symmetric(vertical: padding),
              decoration: BoxDecoration(
                border: i == scores.length - 1
                    ? null
                    : Border(bottom: BorderSide(color: c.line)),
              ),
              // The score's line is the higher one; the date starts below it.
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(activityName(score),
                            style: nsText(16, 600, height: 1.5)
                                .copyWith(color: c.ink)),
                      ),
                      const SizedBox(width: 12),
                      _score(
                          (score.score * 10).round(),
                          nsText(20, 650, height: 1.5).copyWith(
                              color: c.ink,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ])),
                    ],
                  ),
                  Text(_when(score), style: panelSmall(context)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  String _when(ScoreSummary score) {
    final at = parseBackendDate(score.completedAt);
    return [
      if (at != null) formatShortDay(at),
      if (score.secondsToFinish > 0) formatDuration(score.secondsToFinish),
    ].join(', ');
  }
}

/// Grows from the left once (D484).
class _Bar extends StatelessWidget {
  const _Bar({required this.share});

  final double share;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    const round = BorderRadius.horizontal(right: Radius.circular(NsRadius.bar));
    Widget bar(double grown) => Container(
          height: 10,
          clipBehavior: Clip.antiAlias,
          decoration:
              BoxDecoration(color: c.surface2, borderRadius: round),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: (share * grown).clamp(0, 1),
            heightFactor: 1,
            child: DecoratedBox(
              decoration:
                  BoxDecoration(color: c.accent, borderRadius: round),
            ),
          ),
        );
    return calm(context)
        ? bar(1)
        : TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: NsCurve.out,
            builder: (_, grown, __) => bar(grown),
          );
  }
}
