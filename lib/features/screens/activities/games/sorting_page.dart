// Sorting: put each card under the target card it matches by a rule that
// changes during the game.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../demo/clock.dart' as app_clock;
import '../../../../domain/activity_registry.dart';
import '../../../../qa/qa.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/icons.dart';
import '../../../../widgets/toast.dart';
import 'game_frame.dart';
import 'sorting_engine.dart';

const _colors = {
  'Vermell': '#E76F51',
  'Turquesa': '#2A9D8F',
  'Blau': '#457B9D',
  'Groc': '#F4A261',
};

const _shapes = {
  'Triangle': '<path d="M12 3L22 21H2z"/>',
  'Quadrat': '<path d="M3 3h18v18H3z"/>',
  'Cercle': '<circle cx="12" cy="12" r="9.5"/>',
  'Estrella':
      '<path d="M12 1.5l3.2 6.9 7.3.9-5.4 5.1 1.4 7.4L12 18.1l-6.5 3.7 1.4-7.4L1.5 9.3l7.3-.9z"/>',
};

String _cardName(SortingCard card) =>
    '${card.shape}, ${card.color.toLowerCase()}, ${card.count} '
    '${card.count == 1 ? 'símbol' : 'símbols'}';

String _decimal(double value) => value.toStringAsFixed(1).replaceAll('.', ',');

String _minutes(int seconds) => '${'${seconds ~/ 60}'.padLeft(2, '0')}:'
    '${'${seconds % 60}'.padLeft(2, '0')}';

/// The moments of the design's QA pictures. The seeds of qa.dart give other
/// numbers and no rule, history or deck.
const _moments = {
  'mid': (card: 6, hits: 5, errors: 1, changes: 1, seconds: 52),
  'won': (card: 17, hits: 15, errors: 3, changes: 3, seconds: 168),
  'timeout': (card: 21, hits: 16, errors: 5, changes: 3, seconds: 120),
};

/// The design's fixed deck, for the same pictures.
List<SortingCard> _designDeck(int size) => [
      for (var i = 0; i < size; i++)
        SortingCard(
          id: 'qa_$i',
          color: sortingColors[(i * 7 + 2) % 4],
          shape: sortingShapes[(i * 5 + 1 + (i >> 2)) % 4],
          count: (i * 3 + (i >> 1)) % 4 + 1,
        ),
    ];

class SortingPage extends StatefulWidget {
  const SortingPage({
    super.key,
    this.level,
    this.now = app_clock.now,
    this.random,
  });

  /// `guided` (also when unknown), `std` or `flex`.
  final String? level;
  final DateTime Function() now;

  /// Shuffles the deck and draws the rules; tests pass a seeded one.
  final Random? random;

  @override
  State<SortingPage> createState() => _SortingPageState();
}

class _SortingPageState extends State<SortingPage> {
  late final _key =
      sortingEntries.containsKey(widget.level) ? widget.level! : 'guided';
  SortingEngine? _engine;

  SortingEngine get _game => _engine!;
  String get _name => sortingNames[_key]!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_engine != null) return;
    final state = kQa ? qaState(ModalRoute.of(context)?.settings) : null;
    final moment = kQa ? _moments[state] : null;
    // The third level stands 5 s earlier in the design.
    final seconds = moment == null
        ? 0
        : state == 'mid' && _key == 'flex'
            ? 47
            : moment.seconds;
    final entry = sortingEntries[_key]!;
    _engine = SortingEngine(
      id: entry.id,
      difficulty: entry.difficulty,
      random: widget.random ?? gameRandom(),
      now: widget.now,
      start: Duration(seconds: seconds),
      onEvent: _onEvent,
    );
    if (kQa && moment != null) {
      _game.seed(
        deck: _designDeck(_game.config.deckSize),
        cardIndex: min(moment.card, _game.config.deckSize - 1),
        rule: SortingRule.shape,
        correct: moment.hits,
        errors: moment.errors,
        ruleChanges: moment.changes,
        streak: 1,
        slowPenalties: _game.config.penalizeSlowResponses ? 2 : 0,
        recent: const [true, false, true, true, true],
        reaction: const Duration(milliseconds: 1800),
        finished: state != 'mid',
        timedOut: state == 'timeout',
      );
      if (_game.finished) _onEvent(SortingEvent.finished);
    }
  }

  void _onEvent(SortingEvent event) {
    switch (event) {
      case SortingEvent.ruleHint:
        showNsToast('Nova regla: ${_game.currentRule.label}');
      case SortingEvent.changeWarning:
        showNsToast('Atenció! La regla canviarà després del proper encert.');
      case SortingEvent.finished:
        // After the frame that shows the last card.
        WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
        setState(() {});
    }
  }

  /// "Comença" and "Reinicia".
  void _start() => setState(() {
        if (_game.finished) _game.reset();
        _game.start();
      });

  void _select(int target) => setState(() => _game.select(target));

  void _showResult() {
    if (!mounted) return;
    final seconds = _game.clock.elapsed.inSeconds;
    showGameResult(
      context,
      kind: GameResultKind.sorting,
      activity: _name,
      activityId: sortingEntries[_key]!.id,
      score: _game.score,
      seconds: seconds.toDouble(),
      title: _game.timedOut ? 'Temps esgotat' : 'Activitat completada!',
      message: _name,
      stats: [
        ('Puntuació', _decimal(_game.score)),
        ('Temps', _minutes(seconds)),
        ('Encerts', '${_game.correct}'),
        ('Errors', '${_game.errors}'),
        if (_game.config.totalTimeLimit != null)
          ('Lents', '${_game.slowPenalties}'),
        ('Canvis', '${_game.ruleChanges}'),
      ],
      againLabel: 'Reinicia',
      onAgain: _start,
    );
  }

  List<GameStat> _stats() {
    final size = _game.deck.length;
    final limit = _game.config.totalTimeLimit;
    return [
      ('Cartes', '${min(size, _game.currentIndex + 1)} de $size'),
      ('Puntuació', _decimal(_game.score)),
      (
        'Reacció',
        '${_decimal(_game.reaction.inMilliseconds / 1000).replaceAll(',0', '')}'
            ' s'
      ),
      if (limit != null)
        (
          'Temps restant',
          _minutes(max(0, limit.inSeconds - _game.clock.elapsed.inSeconds))
        ),
    ];
  }

  double _progress() =>
      _game.finished && _game.config.totalTimeLimit == null
          ? 1
          : _game.currentIndex / _game.deck.length;

  String get _feedback {
    final last = _game.recentAttempts.firstOrNull;
    return last == null
        ? 'Toca la carta objectiu que hi correspon.'
        : last.isCorrect
            ? 'Correcte'
            : 'Error. Prova una altra regla.';
  }

  @override
  void dispose() {
    _engine?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playing = _game.started;
    return GameFrame(
      title: 'Sorting',
      level: _name,
      clock: _game.clock,
      stats: playing ? _stats : null,
      progress: playing ? _progress : null,
      // With the new card: two equal answers in a row are both read out.
      announcement: !playing || _game.recentAttempts.isEmpty
          ? ''
          : '$_feedback La teva carta: ${_cardName(_game.currentCard)}.',
      builder: (context, room) => playing ? _board(context) : _intro(),
    );
  }

  Widget _intro() => GameIntro(
        steps: [
          'Posa la carta sota la carta objectiu que li correspon.',
          if (_game.config.showHints) ...const [
            'Veus la pista de la regla actual: color, forma o nombre.',
            'T’avisarem abans de canviar la regla.',
          ] else ...const [
            'No veuràs la regla: dedueix-la a partir dels encerts i els errors.',
            'La regla pot canviar sense avís.',
          ],
          _game.config.penalizeSlowResponses
              ? 'Tens 2 minuts i les respostes lentes es penalitzen.'
              : 'No hi ha penalització per temps.',
        ],
        onStart: _start,
        example: const [_Targets()],
      );

  // Targets above, the player's card below. From 900 px of width and at most
  // 840 of height they stand side by side (D557).
  Widget _board(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    final wide = window.width >= NsWidth.twoColumns;
    final columns = wide && window.height <= NsHeight.sortingColumnsMax;

    final targets = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Heading('Cartes objectiu'),
        const SizedBox(height: 10),
        _Targets(onSelect: _select),
      ],
    );
    final own = _own(context, columns);

    final board = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: columns
                ? 1060
                : wide
                    ? 630
                    : double.infinity),
        child: columns
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 10, child: targets),
                  const SizedBox(width: 56),
                  Expanded(flex: 9, child: own),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [targets, own],
              ),
      ),
    );
    return DigitKeys(
      count: sortingReferences.length,
      onKey: (target) {
        if (!_game.finished) _select(target);
      },
      child: board,
    );
  }

  /// The player's card with the hint, the last answer and the history.
  Widget _own(BuildContext context, bool columns) {
    final c = NsColors.of(context);
    final window = MediaQuery.sizeOf(context);
    final phone = window.width < NsWidth.tablet;
    final short = phone && window.height <= NsHeight.shortNarrowMax;
    final card = _game.currentCard;
    final big = columns
        ? 124.0
        : short
            ? 104.0
            : (window.width * .16).clamp(130.0, 170.0);
    final between = short ? 6.0 : 14.0;
    final last = _game.recentAttempts.firstOrNull;

    final hint = Row(children: [
      NsIconView(NsIcon.clip, color: c.accent),
      const SizedBox(width: 10),
      Expanded(
        child: _game.config.showHints
            ? Text.rich(TextSpan(
                text: 'Pista: classifica segons ',
                children: [
                  TextSpan(
                    text: _game.currentRule.label.toLowerCase(),
                    style: nsText(18, 700, height: 1.5),
                  ),
                  const TextSpan(text: '.'),
                ],
              ))
            : const Text('Dedueix la regla amb els encerts i els errors.'),
      ),
    ]);

    final wrong = last != null && !last.isCorrect;
    final feedback = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: Row(children: [
        if (last != null) ...[
          NsIconView(wrong ? NsIcon.close : NsIcon.check,
              color: wrong ? c.error : c.accent),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Text(_feedback,
              style: nsText(18, 600, height: 1.5)
                  .copyWith(color: wrong ? c.error : c.ink)),
        ),
      ]),
    );

    final history = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Historial recent',
              style: nsText(16, 650, height: 1.2, tracking: -.018)),
        ),
        const SizedBox(height: 8),
        if (_game.recentAttempts.isEmpty)
          Text('Encara no hi ha respostes.',
              style: TextStyle(color: c.ink2))
        else
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final attempt in _game.recentAttempts)
              _Answer(attempt.isCorrect),
          ]),
      ],
    );

    return Padding(
      padding: EdgeInsets.only(
          top: columns
              ? 0
              : short
                  ? 14
                  : 26),
      child: Row(
        crossAxisAlignment:
            columns ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Heading('La teva carta'),
              const SizedBox(height: 10),
              Semantics(
                container: true,
                image: true,
                label: _cardName(card),
                child: _CardFace(card, width: big),
              ),
            ],
          ),
          SizedBox(
              width: phone
                  ? 16
                  : columns
                      ? 24
                      : 40),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                hint,
                SizedBox(height: between),
                feedback,
                SizedBox(height: between),
                history,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(text, style: nsText(18, 650, height: 1.2, tracking: -.018)),
      );
}

/// The four target cards: buttons on the board, a picture in the introduction.
class _Targets extends StatelessWidget {
  const _Targets({this.onSelect});

  final void Function(int)? onSelect;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final wide = MediaQuery.sizeOf(context).width >= NsWidth.twoColumns;
    return LayoutBuilder(builder: (context, box) {
      final width = (min(box.maxWidth, wide ? 630.0 : 640.0) - 30) / 4;
      Widget target(int i) {
        final card = sortingReferences[i];
        final select = onSelect;
        if (select == null) return _CardFace(card, width: width);
        final button = NsPressable(
          label: _cardName(card),
          radius: NsRadius.m,
          onPressed: () => select(i),
          builder: (context, hovered) => DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(NsRadius.m),
              boxShadow: [
                if (hovered) BoxShadow(color: c.accent, spreadRadius: 3),
              ],
            ),
            child: _CardFace(card, width: width),
          ),
        );
        if (!KeyHint.shown(context)) return button;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [button, const SizedBox(height: 4), KeyHint(i)],
        );
      }

      final row = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < sortingReferences.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            target(i),
          ],
        ],
      );
      // The introduction's picture is not read out.
      return onSelect == null ? ExcludeSemantics(child: row) : row;
    });
  }
}

/// A card: its symbol [SortingCard.count] times, two in a row.
class _CardFace extends StatelessWidget {
  const _CardFace(this.card, {required this.width});

  final SortingCard card;
  final double width;

  @override
  Widget build(BuildContext context) {
    final inner = width - 2;
    final side = inner * .34;
    final symbol = SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" '
      'fill="${_colors[card.color]}" stroke="#1E2124" stroke-width="1.5" '
      'stroke-linejoin="round">${_shapes[card.shape]}</svg>',
      width: side,
      height: side,
      excludeFromSemantics: true,
    );
    return Container(
      width: width,
      height: width * 4 / 3,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFFBFAF5),
        border: Border.all(color: const Color(0xFFC9CCD2)),
        borderRadius: BorderRadius.circular(NsRadius.m),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var row = 0; row < card.count; row += 2) ...[
            // The design's `gap: 6%` of rows counts from the height.
            if (row > 0) SizedBox(height: (width * 4 / 3 - 2) * .06),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                symbol,
                if (row + 1 < card.count) ...[
                  SizedBox(width: inner * .06),
                  symbol,
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One answer of the history: a tick or a cross, never colour alone.
class _Answer extends StatelessWidget {
  const _Answer(this.hit);

  final bool hit;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    return Semantics(
      container: true,
      image: true,
      label: hit ? 'Correcte' : 'Error',
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: hit ? c.accent : null,
          border: Border.all(color: hit ? c.accent : c.error, width: 2),
        ),
        child: NsIconView(hit ? NsIcon.tick : NsIcon.close,
            size: 20, color: hit ? c.onAccent : c.error),
      ),
    );
  }
}
