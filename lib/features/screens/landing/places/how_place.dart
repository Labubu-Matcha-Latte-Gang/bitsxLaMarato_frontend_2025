// The fourth place: the four steps from the patient's voice to the doctor.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../demo/demo_data.dart';
import '../../../../l10n/landing_strings.dart';
import '../../../../theme/motion.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/transcript.dart';
import '../../../../widgets/week_chart.dart';
import '../thread_painter.dart';
import 'entrance.dart';
import 'landing_text.dart';

/// The examples are Catalan in both languages, their pauses not shown.
const _question = 'Com et sents avui?';
const _answer = 'Avui em sento força bé. He dormit bé i tinc energia per fer '
    'les activitats cognitives.';
const _diaryDay = 'Diumenge';
const _diaryEntry = 'Vam dinar tots junts. Em vaig perdre una mica quan '
    'parlaven alhora.';

/// The week endings of the sample data.
const _weeks = [
  '3 nov',
  '10 nov',
  '17 nov',
  '24 nov',
  '1 des',
  '8 des',
  '15 des',
  '22 des'
];

/// The four demo cards; the first and third are face up.
const _cards = ['leon', 'loro', 'leon', 'aguila'];

class HowPlace extends StatefulWidget {
  const HowPlace(
      {super.key,
      required this.lang,
      required this.heading,
      required this.thread});

  final String lang;
  final FocusNode heading;
  final ThreadKeys thread;

  @override
  State<HowPlace> createState() => _HowPlaceState();
}

class _HowPlaceState extends State<HowPlace> {
  int _step = 0;
  final _nodes = List.generate(4, (_) => FocusNode());

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  /// Arrows wrap, and the tab they reach is selected at once.
  void _move(int by) {
    final at = _nodes.indexWhere((node) => node.hasFocus);
    if (at < 0) return;
    final next = (at + by) % _nodes.length;
    _nodes[next].requestFocus();
    setState(() => _step = next);
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final lang = widget.lang;
    final compact = size.shortNarrow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LandingHeading(
          focus: widget.heading,
          child: Reveal(
            delay: 0,
            fade: false,
            child: BalancedText(
              landingText('howTitle', lang),
              style: nsText(landingTitleSize(size), 670,
                      height: 1.08, tracking: -.03)
                  .copyWith(color: c.ink),
            ),
          ),
        ),
        SizedBox(
            height: compact
                ? 16
                : size.shortWide
                    ? 24
                    : (size.height * .05).clamp(20.0, 56.0)),
        Semantics(
          key: widget.thread.nodes,
          container: true,
          explicitChildNodes: true,
          label: landingText('howTitle', lang),
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                  _move(1),
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  _move(1),
              const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                  _move(-1),
              const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                  _move(-1),
            },
            // All four as tall as the longest name needs.
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < 4; i++) Expanded(child: _tab(i, c, size)),
                ],
              ),
            ),
          ),
        ),
        SizedBox(
            height: compact
                ? 4
                : size.shortWide
                    ? 8
                    : (size.height * .036).clamp(14.0, 36.0)),
        Reveal(
          delay: 500,
          // All four lie on each other: the place has the height of the
          // tallest, whichever is shown.
          child: Stack(
            children: [
              for (var i = 0; i < 4; i++)
                _Panel(
                  active: i == _step,
                  builder: (context, mounted) => _content(i, c, size, mounted),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tab(int i, NsColors c, Size size) {
    final selected = i == _step;
    final compact = size.shortNarrow;
    final node = _nodes[i]..skipTraversal = !selected;
    final still = calm(context);
    return NsPressable(
      focusNode: node,
      current: (
        on: selected,
        name: landingText('step${i + 1}Name', widget.lang),
        state: widget.lang == 'en' ? 'selected tab' : 'pestanya seleccionada',
      ),
      onPressed: () => setState(() => _step = i),
      radius: NsRadius.s,
      pressScale: 1,
      builder: (context, hovered) => Container(
        constraints: BoxConstraints(
            minHeight: compact
                ? 80
                : size.shortWide
                    ? 76
                    : 88),
        padding: EdgeInsets.only(right: size.narrow ? 6 : 12, bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Entering(
              builder: (context, ms, child) => Transform.scale(
                  scale: .5 + .5 * entered(ms, 150 + i * 120, 450),
                  child: child),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.place4,
                  border: Border.all(color: c.accent, width: 3),
                ),
                alignment: Alignment.center,
                child: AnimatedOpacity(
                  opacity: selected ? 1 : 0,
                  duration: still ? Duration.zero : NsDuration.stepDotFade,
                  child: AnimatedScale(
                    scale: selected ? 1 : .4,
                    duration: still ? Duration.zero : NsDuration.stepDot,
                    curve: NsCurve.out,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle, color: c.accent),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: compact ? 8 : 14),
            Text(
              landingText('step${i + 1}Name', widget.lang),
              style: nsText(size.narrow ? 14 : 19, 600, height: 1.25)
                  .copyWith(color: selected || hovered ? c.ink : c.ink2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(int i, NsColors c, Size size, bool shown) {
    final compact = size.shortNarrow;
    final lang = widget.lang;
    final style =
        nsText(compact ? 16 : 19, 400, height: 1.5).copyWith(color: c.ink2);
    final zero = TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final measure = zero.width * 40;
    zero.dispose();
    final text = Align(
      alignment: Alignment.centerLeft,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: measure),
        child: Text(landingText('step${i + 1}Text', lang), style: style),
      ),
    );
    final height = compact
        ? 146.0
        : size.shortWide
            ? math.min(size.height * .3, 200.0)
            : (size.height * .3).clamp(170.0, 264.0);
    final content = switch (i) {
      0 => const _Said(question: _question, text: _answer),
      1 => Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [_DemoCards(turned: shown)],
        ),
      2 => const _Said(question: _diaryDay, text: _diaryEntry),
      _ => _chart(c, size, shown),
    };
    // The chart fills the height; words and cards grow past it when they must.
    final figure = i == 3
        ? SizedBox(height: height, child: content)
        : ConstrainedBox(
            constraints: BoxConstraints(minHeight: height), child: content);
    if (size.narrow) {
      // As in the design, a panel with less text than the longest one spreads
      // what is left over around its two parts.
      return LayoutBuilder(builder: (context, box) {
        double measured(int step) {
          final painter = TextPainter(
            text: TextSpan(
                text: landingText('step${step}Text', lang), style: style),
            textDirection: TextDirection.ltr,
            textScaler: MediaQuery.textScalerOf(context),
          )..layout(maxWidth: math.min(measure, box.maxWidth));
          final height = painter.height;
          painter.dispose();
          return height;
        }

        final spare =
            [1, 2, 3, 4].map(measured).reduce(math.max) - measured(i + 1);
        return Padding(
          padding: EdgeInsets.symmetric(vertical: spare / 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              text,
              SizedBox(height: (compact ? 8 : 20) + spare / 2),
              figure,
            ],
          ),
        );
      });
    }
    return Row(
      children: [
        Expanded(flex: 5, child: text),
        const SizedBox(width: 64),
        Expanded(flex: 7, child: figure),
      ],
    );
  }

  /// The demo patient's weekly global score. It is drawn anew each time the
  /// step is opened.
  Widget _chart(NsColors c, Size size, bool shown) {
    final lang = widget.lang;
    final values = [
      for (final v in DemoData.patients.first.weeklyGlobal) v.toDouble()
    ];
    final unit = landingText('chartUnit', lang);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(landingText('chartTitle', lang),
            style: nsText(16, 400, height: 1.5).copyWith(color: c.ink2)),
        SizedBox(height: size.shortNarrow ? 6 : 14),
        Expanded(
          child: !shown
              ? const SizedBox()
              : WeekChart(
                  values: values,
                  weeks: _weeks,
                  ticks: const [60, 80, 100],
                  label: landingText('chartName', lang),
                  tip: (i) => '${_weeks[i]}: ${values[i].round()} $unit',
                ),
        ),
      ],
    );
  }
}

/// A question, or a day, and what was said, with the wave under the words.
class _Said extends StatelessWidget {
  const _Said({required this.question, required this.text});

  final String question, text;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(question,
            style: nsText(16, 400, height: 1.5).copyWith(color: c.ink2)),
        SizedBox(height: size.shortNarrow ? 6 : 14),
        Transcript(text, size: stepTranscriptSize(size), weight: 550),
      ],
    );
  }
}

/// Four memory cards; two of them turn face up when the step is shown.
class _DemoCards extends StatelessWidget {
  const _DemoCards({required this.turned});

  final bool turned;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final gap = (size.width * .014).clamp(8.0, 18.0);
    final still = calm(context);
    return ExcludeSemantics(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: size.shortNarrow ? 300 : 560),
        child: Row(
          children: [
            for (final (i, name) in _cards.indexed) ...[
              if (i > 0) SizedBox(width: gap),
              Expanded(
                child: AspectRatio(
                  aspectRatio: 300 / 412,
                  child: _card(name, i, still),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _card(String name, int i, bool still) {
    final delay = 250 + i * 200;
    final total =
        Duration(milliseconds: delay + NsDuration.demoCardFlip.inMilliseconds);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: turned && i.isEven ? 1 : 0),
      duration: still ? Duration.zero : total,
      curve: Interval(delay / total.inMilliseconds, 1, curve: NsCurve.inOut),
      builder: (context, t, _) {
        final front = t >= .5;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 1 / 800)
            ..rotateY(math.pi * (front ? t - 1 : t)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(NsRadius.memoryCard),
            child: Image.asset(
              'assets/cards/${front ? name : 'reverso-animales'}.webp',
              fit: BoxFit.cover,
            ),
          ),
        );
      },
    );
  }
}

/// One of the stacked step panels. The hidden ones keep their place but get no
/// pointer, focus or screen reader. [builder] is told whether the panel can be
/// seen.
class _Panel extends StatefulWidget {
  const _Panel({required this.active, required this.builder});

  final bool active;
  final Widget Function(BuildContext context, bool shown) builder;

  @override
  State<_Panel> createState() => _PanelState();
}

class _PanelState extends State<_Panel> with SingleTickerProviderStateMixin {
  late final _move = AnimationController(
    vsync: this,
    duration: NsDuration.stepPanelIn,
    reverseDuration: NsDuration.stepPanelOut,
    value: widget.active ? 1 : 0,
  );

  @override
  void didUpdateWidget(_Panel old) {
    super.didUpdateWidget(old);
    if (old.active == widget.active) return;
    if (calm(context)) {
      _move.value = widget.active ? 1 : 0;
    } else if (widget.active) {
      _move.forward(from: 0);
    } else {
      _move.reverse();
    }
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.active;
    return IgnorePointer(
      ignoring: !active,
      child: ExcludeFocus(
        excluding: !active,
        child: ExcludeSemantics(
          excluding: !active,
          child: AnimatedBuilder(
            animation: _move,
            builder: (context, _) {
              final t = _move.value;
              final fade = NsDuration.stepPanelFade.inMilliseconds /
                  NsDuration.stepPanelIn.inMilliseconds;
              return Opacity(
                opacity:
                    active ? NsCurve.out.transform(math.min(1, t / fade)) : t,
                child: Transform.translate(
                  offset: Offset(
                      active ? 24 * (1 - NsCurve.out.transform(t)) : 0, 0),
                  child: widget.builder(context, active || t > 0),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
