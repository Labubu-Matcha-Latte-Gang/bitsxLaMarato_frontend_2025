import 'package:flutter/material.dart';

import '../../../../domain/dates.dart';
import '../../../../models/user_models.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/transcript.dart';
import 'panel_parts.dart';

const _metricNames = {
  'sentiment': 'Sentiment',
  'coherence': 'Coherència',
  'vocabulary_richness': 'Riquesa de vocabulari',
  ...speechMetrics,
};

/// The newest answer to a daily question and to the diary's (D968). Only the
/// diary has a type of its own: every other question can be the day's.
({QuestionAnswerWithAnalysis? daily, QuestionAnswerWithAnalysis? diary})
    newestAnswers(List<QuestionAnswerWithAnalysis> answers) {
  QuestionAnswerWithAnalysis? newest(bool diary) {
    QuestionAnswerWithAnalysis? best;
    DateTime? bestAt;
    for (final answer in answers) {
      if ((answer.question.questionType == 'diary') != diary) continue;
      final at = parseBackendDate(answer.answeredAt) ?? DateTime(0);
      if (bestAt == null || at.isAfter(bestAt)) {
        best = answer;
        bestAt = at;
      }
    }
    return best;
  }

  return (daily: newest(false), diary: newest(true));
}

/// Two columns from 900 px, else one under the other (D479, D521). The results
/// use it too.
class TwoSections extends StatelessWidget {
  const TwoSections({super.key, required this.first, required this.second});

  final Widget first, second;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final shortPhone = size.width < NsWidth.tablet &&
        size.height <= NsHeight.shortNarrowMax;
    return PanelScroll(
      child: Padding(
        padding: EdgeInsets.only(top: (size.height * .024).clamp(4, 28)),
        child: size.width >= NsWidth.twoColumns
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: first),
                  const SizedBox(width: 72),
                  Expanded(child: second),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  first,
                  SizedBox(height: shortPhone ? 16 : 28),
                  second,
                ],
              ),
      ),
    );
  }
}

class AnswersPanel extends StatelessWidget {
  const AnswersPanel({super.key, required this.data, required this.now});

  final PatientDataResponse data;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final (:daily, :diary) = newestAnswers(data.questions);
    return TwoSections(
      first: _section(context, 'Respostes de preguntes', daily, time: true),
      second: _section(context, 'Respostes del diari', diary, time: false),
    );
  }

  Widget _section(
      BuildContext context, String title, QuestionAnswerWithAnalysis? answer,
      {required bool time}) {
    final c = NsColors.of(context);
    final wide = MediaQuery.sizeOf(context).width >= NsWidth.twoColumns;
    final text = nsText(16, 400, height: 1.5).copyWith(color: c.ink);
    final at = parseBackendDate(answer?.answeredAt);
    final date = at == null ? null : formatSessionDate(at, now: now);
    final said = [answer?.transcription, answer?.answerText]
        .map((t) => t?.trim() ?? '')
        .firstWhere((t) => t.isNotEmpty, orElse: () => '');
    final facts = [
      for (final MapEntry(:key, value: name) in _metricNames.entries)
        if (answer?.analysis[key] case final value?)
          (name, formatMetric(value)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 20,
          runSpacing: 8,
          children: [
            PanelHeading(title),
            // The diary shows the day alone.
            if (date != null)
              Text(time ? date : date.split(',').first,
                  style: panelSmall(context)),
          ],
        ),
        const SizedBox(height: 14),
        if (answer == null)
          Text('—', style: text)
        else ...[
          if (answer.question.text.isNotEmpty)
            Text(answer.question.text, style: text.copyWith(color: c.ink2)),
          const SizedBox(height: 14),
          if (said.isEmpty)
            Text('—', style: text)
          else
            Transcript(said, size: wide ? 22 : 18),
        ],
        if (facts.isNotEmpty) ...[
          const SizedBox(height: 24),
          Wrap(
            spacing: 28,
            runSpacing: 4,
            children: [
              for (final (name, value) in facts)
                Semantics(
                  container: true,
                  label: '$name: $value',
                  excludeSemantics: true,
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: name, style: TextStyle(color: c.ink2)),
                    const WidgetSpan(child: SizedBox(width: 7)),
                    TextSpan(
                        text: value,
                        style: nsText(16, 600, height: 1.5)
                            .copyWith(color: c.ink)),
                  ]), style: text),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
