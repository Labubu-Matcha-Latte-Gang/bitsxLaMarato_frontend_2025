// The third place: an example sentence and three of the things measured in it.
import 'package:flutter/material.dart';

import '../../../../l10n/landing_strings.dart';
import '../../../../theme/motion.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/chips.dart';
import '../../../../widgets/icons.dart';
import '../thread_painter.dart';
import 'entrance.dart';
import 'landing_text.dart';

/// The words of the sentence and the metric each one belongs to. The sentence
/// is Catalan in both languages. `pau` is the hesitation.
const speechWords = <(String, String)>[
  ('Ahir', ''),
  ('vaig', ''),
  ('sortir', 'idea'),
  ('a', ''),
  ('comprar,', 'idea'),
  ('com', ''),
  ('se’n', ''),
  ('diu…', 'pau'),
  ('allò', 'ratio'),
  ('per', ''),
  ('fer', ''),
  ('cafè.', 'idea'),
];

/// Metric keys in chip order; `syn` is about the whole sentence.
const _metrics = ['ratio', 'idea', 'syn'];

class SpeechPlace extends StatefulWidget {
  const SpeechPlace({
    super.key,
    required this.lang,
    required this.heading,
    required this.thread,
    required this.onMore,
  });

  final String lang;
  final FocusNode heading;
  final ThreadKeys thread;
  final VoidCallback onMore;

  @override
  State<SpeechPlace> createState() => _SpeechPlaceState();
}

class _SpeechPlaceState extends State<SpeechPlace> {
  String _metric = _metrics.first;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final lang = widget.lang;
    final compact = size.shortNarrow;
    final low = size.narrow && size.height <= NsHeight.shortPhoneCompactMax;

    final note = nsText(compact ? 15 : 16, 400, height: low ? 1.3 : 1.5)
        .copyWith(color: c.onRoyal);
    final explanation =
        nsText(compact ? 15 : 16, 400, height: 1.5).copyWith(color: c.onRoyal);
    final zero = TextPainter(
      text: TextSpan(text: '0', style: explanation),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final measure = zero.width * 56;
    zero.dispose();

    final chips = Semantics(
      container: true,
      explicitChildNodes: true,
      label: landingText('chipsName', lang),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final key in _metrics)
            NsChip(
              landingText('${key}Name', lang),
              onRoyal: true,
              pressed: key == _metric,
              onPressed: () => setState(() => _metric = key),
            ),
        ],
      ),
    );
    final text = Semantics(
      container: true,
      liveRegion: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(
            minHeight:
                MediaQuery.textScalerOf(context).scale(explanation.fontSize!) *
                    (compact ? 4.5 : 3),
            maxWidth: measure),
        child: Align(
          alignment: Alignment.topLeft,
          widthFactor: 1,
          heightFactor: 1,
          child: Text(landingText('${_metric}Text', lang), style: explanation),
        ),
      ),
    );

    final (top, bottom) = compact
        ? low
            ? (6.0, 8.0)
            : (16.0, 14.0)
        : size.shortWide
            ? (22.0, 20.0)
            : (
                (size.height * .05).clamp(26.0, 54.0),
                (size.height * .04).clamp(24.0, 44.0)
              );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LandingHeading(
          focus: widget.heading,
          child: Reveal(
            delay: 0,
            fade: false,
            child: BalancedText(
              landingText('speechTitle', lang),
              style: nsText(landingTitleSize(size), 670,
                      height: 1.08, tracking: -.03)
                  .copyWith(color: c.ink),
            ),
          ),
        ),
        SizedBox(
            height: low
                ? 0
                : compact || size.shortWide
                    ? 8
                    : 14),
        Reveal(
          delay: 0,
          child: Text(
            low
                ? landingText('speechNote', lang)
                : '${landingText('speechNote', lang)} '
                    '${landingText('speechHint', lang)}',
            style: note,
          ),
        ),
        SizedBox(height: top),
        _Sentence(metric: _metric, keys: widget.thread.words),
        SizedBox(height: bottom),
        Reveal(
          delay: 1100,
          child: size.width >= 1000
              ? Row(children: [
                  chips,
                  const SizedBox(width: 48),
                  Expanded(
                      child:
                          Align(alignment: Alignment.centerLeft, child: text)),
                ])
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    chips,
                    SizedBox(height: compact ? 10 : 18),
                    text,
                  ],
                ),
        ),
        SizedBox(height: compact ? 0 : 10),
        Align(
          alignment: Alignment.centerLeft,
          child: Reveal(
            delay: 1200,
            // The text of the button lines up with the text above it.
            child: Transform.translate(
              offset: const Offset(-14, 0),
              child: NsPressable(
                onPressed: widget.onMore,
                builder: (context, hovered) => Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
                  decoration: BoxDecoration(
                    color: hovered ? c.accentSoft : null,
                    borderRadius: BorderRadius.circular(NsRadius.full),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          landingText('moreMetrics', lang),
                          style: nsText(16, 600, height: 1.5)
                              .copyWith(color: c.accent),
                        ),
                      ),
                      const SizedBox(width: 10),
                      NsIconView(NsIcon.chev, color: c.accent),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The sentence, word by word as it was spoken, with the chosen metric's words
/// marked.
class _Sentence extends StatelessWidget {
  const _Sentence({required this.metric, required this.keys});

  final String metric;

  /// One for each word.
  final List<GlobalKey> keys;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final font = spokenSentenceSize(size);
    final em = MediaQuery.textScalerOf(context).scale(font);
    // The design halves the space above and below the letters.
    final style = nsText(font, 600, height: 1, tracking: -.03)
        .copyWith(leadingDistribution: TextLeadingDistribution.even);
    final duration = calm(context) ? Duration.zero : NsDuration.metricHighlight;
    final all = metric == 'syn';
    var spoken = 300.0;
    final words = <Widget>[];
    for (final (i, (word, kind)) in speechWords.indexed) {
      final delay = spoken.round();
      spoken += kind == 'pau' ? 500 : 55;
      final on = !all && kind == metric;
      words.add(Entering(
        builder: (context, ms, child) => Opacity(
          opacity: entered(ms, delay, 350),
          alwaysIncludeSemantics: true,
          child: child,
        ),
        child: Padding(
          key: keys[i],
          padding: EdgeInsets.only(top: .14 * em, bottom: .34 * em),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<Color?>(
                duration: duration,
                tween: ColorTween(
                    end: on ? c.accent : c.accent.withValues(alpha: 0)),
                builder: (context, ground, child) =>
                    CustomPaint(painter: _Mark(ground!, em), child: child),
                child: AnimatedDefaultTextStyle(
                  duration: duration,
                  style: style.copyWith(
                      color: all
                          ? Colors.white
                          : on
                              ? c.onAccent
                              : c.onRoyalMuted),
                  child: Text(word),
                ),
              ),
              // The space is part of the word, as in the design.
              Text(' ', style: style),
            ],
          ),
        ),
      ));
    }
    final sentence = Semantics(
      label: speechWords.map((w) => w.$1).join(' '),
      child: ExcludeSemantics(
        child: Wrap(
          runSpacing: (size.shortNarrow ? .5 : .62) * em,
          children: words,
        ),
      ),
    );
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: size.shortWide ? double.infinity : 20 * em),
        child: sentence,
      ),
    );
  }
}

/// The ground of a marked word: the height of the letters, a little wider.
class _Mark extends CustomPainter {
  const _Mark(this.color, this.em);

  final Color color;
  final double em;

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a == 0) return;
    canvas.drawRRect(
      RRect.fromLTRBR(-.1 * em, -.17 * em, size.width + .1 * em,
          size.height + .17 * em, Radius.circular(.16 * em)),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Mark old) => old.color != color || old.em != em;
}
