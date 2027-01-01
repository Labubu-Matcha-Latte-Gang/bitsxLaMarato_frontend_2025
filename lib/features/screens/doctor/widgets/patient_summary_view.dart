import 'package:flutter/material.dart';

import '../../../../domain/dates.dart';
import '../../../../domain/patient_summary.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/icons.dart';
import 'sparkline.dart';

/// One sentence about what changed and three facts (D356, D579, D974-975).
class PatientSummaryView extends StatelessWidget {
  const PatientSummaryView(
      {super.key, required this.summary, required this.now});

  final PatientSummary summary;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final phone = size.width < NsWidth.tablet;
    final shortWide = size.width >= NsWidth.twoColumns &&
        size.height <= NsHeight.shortWideMax;
    final landscape = size.width >= NsWidth.landscapePhone &&
        size.width < NsWidth.twoColumns &&
        size.height <= NsHeight.landscapePhoneMax;
    // The design's later rules win over its short wide ones, so a short wide
    // window keeps the large sentence and the wide gaps (L405-407).
    final sentenceSize = phone || landscape
            ? 16.0
            : 19.0;
    final last = summary.lastActivity;

    final sentence = ConstrainedBox(
      // 92 characters of the design.
      constraints: BoxConstraints(maxWidth: 92 * sentenceSize * .62),
      child: Text.rich(
        TextSpan(children: [
          if (summary.needsReview) ...[
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                NsIconView(NsIcon.flag, size: 20, color: c.warn),
                const SizedBox(width: 8),
                Flexible(
                  child: Text('Per revisar',
                      style: nsText(sentenceSize, 550, height: 1.4)
                          .copyWith(color: c.warn)),
                ),
              ]),
            ),
            const WidgetSpan(child: SizedBox(width: 12)),
          ],
          TextSpan(text: summary.sentence),
        ]),
        style: nsText(sentenceSize, 550, height: 1.4).copyWith(color: c.ink),
      ),
    );

    final facts = [
      _fact(context, 'Puntuació global', _scoreLabel(), _score(context)),
      _fact(
        context,
        'Darrera sessió',
        last == null ? 'Sense respostes' : formatSessionDate(last, now: now),
        null,
      ),
      _fact(
        context,
        'Regularitat, últims 14 dies',
        '${summary.activeDays14} dies',
        _strip(context),
      ),
    ];

    final Widget body;
    if (shortWide) {
      body = LayoutBuilder(
        builder: (context, box) => Row(children: [
          Expanded(child: sentence),
          const SizedBox(width: 40),
          // As wide as the facts, and never so wide that no sentence fits.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * .65),
            child: Wrap(spacing: 48, runSpacing: 10, children: facts),
          ),
        ]),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          sentence,
          SizedBox(height: landscape ? 4 : 10),
          if (phone) ...[
            // The score has a row of its own, the other two share one.
            facts[0],
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 6,
              children: [facts[1], facts[2]],
            ),
          ] else
            Wrap(spacing: 48, runSpacing: 10, children: facts),
        ],
      );
    }
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Resum',
      child: Container(
        padding: phone
                ? const EdgeInsets.fromLTRB(0, 8, 0, 10)
                : landscape
                    ? const EdgeInsets.symmetric(vertical: 6)
                    : const EdgeInsets.fromLTRB(0, 12, 0, 14),
        decoration:
            BoxDecoration(border: Border(top: BorderSide(color: c.line))),
        child: body,
      ),
    );
  }

  /// A name over its value; on phones the score's stand side by side.
  Widget _fact(
      BuildContext context, String name, String value, Widget? picture) {
    final c = NsColors.of(context);
    final phone = MediaQuery.sizeOf(context).width < NsWidth.tablet;
    final score = name == 'Puntuació global';
    final title = Text(name,
        style: nsText(14, 400, height: 1.5).copyWith(color: c.ink2));
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (!score) ...[
          Flexible(
            child: Text(value,
                style: nsText(16, 600, height: 1.5).copyWith(color: c.ink)),
          ),
          if (picture != null) SizedBox(width: phone ? 8 : 12),
        ],
        if (picture != null) picture,
      ]),
    );
    return Semantics(
      container: true,
      label: '$name: $value',
      excludeSemantics: true,
      child: phone && score
          ? SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [title, body],
              ),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [title, body],
            ),
    );
  }

  String _scoreLabel() {
    final score = summary.latestScore;
    if (score == null) return 'Sense puntuacions';
    final change = summary.change4Weeks;
    return [
      '$score',
      if (change != null)
        '${formatSignedDelta(change)} punts en 4 setmanes',
    ].join(', ');
  }

  Widget _score(BuildContext context) {
    final c = NsColors.of(context);
    final score = summary.latestScore;
    const tabular = [FontFeature.tabularFigures()];
    if (score == null) {
      return Text('Sense puntuacions',
          style: nsText(16, 400, height: 1.5).copyWith(color: c.ink2));
    }
    final change = summary.change4Weeks;
    final phone = MediaQuery.sizeOf(context).width < NsWidth.tablet;
    final gap = SizedBox(width: phone ? 8 : 12);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 30),
        child: Text('$score',
            style: nsText(20, 650, height: 1.5)
                .copyWith(color: c.ink, fontFeatures: tabular)),
      ),
      gap,
      // The row's picture, scaled into 36 of its 44 px.
      SizedBox(
        width: 96,
        height: 36,
        child: Transform.scale(
          scale: 36 / 44,
          child: Sparkline(values: summary.globalWeekly, width: 96),
        ),
      ),
      if (change != null) ...[
        gap,
        NsIconView(
          switch (trendFromChange(change)) {
            SummaryTrend.down => NsIcon.down,
            SummaryTrend.up => NsIcon.upr,
            SummaryTrend.flat => NsIcon.flat,
          },
          size: 18,
          color: c.ink,
        ),
        const SizedBox(width: 5),
        Text(formatSignedDelta(change),
            style: nsText(15, 550, height: 1.5)
                .copyWith(color: c.ink, fontFeatures: tabular)),
      ],
    ]);
  }

  Widget _strip(BuildContext context) {
    final c = NsColors.of(context);
    final phone = MediaQuery.sizeOf(context).width < NsWidth.tablet;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final (i, on) in summary.active14Bits.indexed) ...[
        if (i > 0) const SizedBox(width: 3),
        Container(
          width: phone ? 5 : 7,
          height: 18,
          decoration: BoxDecoration(
            color: on ? c.accent : null,
            border: Border.all(
                color: on ? c.accent : c.outline, width: 1.5),
            borderRadius: BorderRadius.circular(NsRadius.regularity),
          ),
        ),
      ],
    ]);
  }
}
