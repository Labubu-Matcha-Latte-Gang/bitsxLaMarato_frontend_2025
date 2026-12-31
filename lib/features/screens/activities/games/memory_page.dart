// The memory game: turn two cards a move until every pair lies open.
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../demo/clock.dart' as app_clock;
import '../../../../domain/scoring.dart';
import '../../../../qa/qa.dart';
import '../../../../theme/motion.dart';
import '../../../../theme/tokens.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/card_fan.dart';
import '../../../../widgets/icons.dart';
import 'game_clock.dart';
import 'game_frame.dart';
import 'memory_sets.dart';

class MemoryPage extends StatefulWidget {
  const MemoryPage({
    super.key,
    required this.set,
    this.now = app_clock.now,
    this.random,
  });

  final MemorySet set;
  final DateTime Function() now;

  /// Shuffles the deck; tests pass a seeded one.
  final Random? random;

  @override
  State<MemoryPage> createState() => _MemoryPageState();
}

class _MemoryPageState extends State<MemoryPage> {
  GameClock? _clock;
  late final Random _random = widget.random ?? gameRandom();
  late List<String> _deck;
  final _done = <int>{};
  final _open = <int>[];
  int _moves = 0;
  int _game = 0;
  String _said = '';

  /// Turns a wrong pair back, or shows the result of a won game.
  Timer? _timer;

  int get _pairs => widget.set.cards.length;

  List<String> get _cards => [...widget.set.cards, ...widget.set.cards];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_clock != null) return;
    final state = kQa ? qaState(ModalRoute.of(context)?.settings) : null;
    final seed = kQa ? qaMemorySeed(state) : null;
    _deck = _cards..shuffle(_random);
    _clock = GameClock(
      now: widget.now,
      start: Duration(seconds: seed?.elapsedSeconds ?? 0),
    )..start();
    if (kQa && seed != null) {
      _seed(seed);
    }
  }

  // The deck and the found pairs of the design's seeded states (D852).
  void _seed(MemorySeed seed) {
    final deck = _cards;
    var r = 7;
    for (var i = deck.length - 1; i > 0; i--) {
      r = (r * 73 + 41) % 997;
      final j = r % (i + 1);
      final card = deck[i];
      deck[i] = deck[j];
      deck[j] = card;
    }
    _deck = deck;
    _moves = seed.moves;
    if (seed.pairsFound == _pairs) {
      _done.addAll(List.generate(deck.length, (i) => i));
      _clock!.stop();
      WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
    } else {
      final found = widget.set.cards.skip(2).take(seed.pairsFound).toSet();
      for (var i = 0; i < deck.length; i++) {
        if (found.contains(deck[i])) _done.add(i);
      }
      if (seed.openCardIndex != null) {
        _open.add(deck.indexOf(widget.set.cards[8]));
      }
    }
  }

  void _flip(int i) {
    if (_open.length == 2 || _done.contains(i) || _open.contains(i)) return;
    setState(() {
      _open.add(i);
      final name = cardNames[_deck[i]]!;
      if (_open.length < 2) {
        _said = name;
        return;
      }
      _moves++;
      if (_deck[_open[0]] == _deck[_open[1]]) {
        _done.addAll(_open);
        _open.clear();
        _said = '$name, parella trobada';
        if (_done.length == _deck.length) {
          _clock!.stop();
          _timer = Timer(const Duration(milliseconds: 600), _showResult);
        }
      } else {
        _said = '$name, no coincideixen';
        _timer = Timer(const Duration(milliseconds: 900),
            () => setState(_open.clear));
      }
    });
  }

  void _restart() {
    _timer?.cancel();
    setState(() {
      _game++;
      _deck = _cards..shuffle(_random);
      _done.clear();
      _open.clear();
      _moves = 0;
      _said = '';
    });
    _clock!.restart();
  }

  String get _time {
    final seconds = _clock!.elapsed.inSeconds;
    String two(int n) => '$n'.padLeft(2, '0');
    return '${two(seconds ~/ 60)}:${two(seconds % 60)}';
  }

  void _showResult() {
    if (!mounted) return;
    showGameResult(
      context,
      kind: GameResultKind.button,
      activity: widget.set.title,
      score: memoryScore(_moves, _pairs),
      seconds: _clock!.elapsed.inSeconds.toDouble(),
      title: 'Joc completat!',
      message: 'Has trobat les $_pairs parelles.',
      stats: [('Temps', _time), ('Moviments', '$_moves')],
      sendLabel: 'Envia els resultats',
      againLabel: 'Juga de nou',
      onAgain: _restart,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clock?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameFrame(
        title: widget.set.title,
        level: '$_pairs parelles',
        onRestart: _restart,
        clock: _clock,
        stats: () => [
          ('Parelles', '${_done.length ~/ 2} de $_pairs'),
          ('Moviments', '$_moves'),
          ('Temps', _time),
        ],
        announcement: _said,
        builder: _board,
      );

  // Five columns, ten from 1000 px. The width follows the height that is left
  // (D287-288, D551); below a least width the page scrolls instead.
  Widget _board(BuildContext context, Size room) {
    final window = MediaQuery.sizeOf(context);
    final phone = window.width < NsWidth.tablet;
    final wide = window.width >= 1000;
    final columns = wide ? 10 : 5;
    final rows = _deck.length ~/ columns;
    final gap = wide ? 10.0 : 6.0;
    final low = window.height <= 840;
    final least = wide
        ? (low ? 0.0 : 700.0)
        // ponytail: phones have no least width in the design; 200 only keeps
        // huge text from shrinking the cards to nothing.
        : phone
            ? 200.0
            : (window.width >= NsWidth.twoColumns && low ? 0.0 : 270.0);
    final byHeight = phone
        ? room.height * .607 + 6
        : room.height * (wide ? 2.3 : .6);
    // The width at which the rows fill the height exactly.
    final exact =
        (room.height - (rows - 1) * gap) / rows * 300 / 412 * columns +
            (columns - 1) * gap;
    final width =
        max(least, min(room.width, min(byHeight, exact).floorToDouble()));
    final cardWidth = (width - (columns - 1) * gap) / columns;
    final cardHeight = cardWidth * 412 / 300;
    final pixels = cardWidth * MediaQuery.devicePixelRatioOf(context);

    return Center(
      child: SizedBox(
        key: const ValueKey('board'),
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var row = 0; row < rows; row++) ...[
              if (row > 0) SizedBox(height: gap),
              Row(
                children: [
                  for (var col = 0; col < columns; col++) ...[
                    if (col > 0) SizedBox(width: gap),
                    SizedBox(
                      width: cardWidth,
                      height: cardHeight,
                      child: _card(context, row * columns + col, pixels),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, int i, double pixels) {
    final found = _done.contains(i);
    final up = found || _open.contains(i);
    final name = cardNames[_deck[i]]!;
    final face = !up
        ? 'tapada'
        : found
            ? '$name, parella trobada'
            : name;
    final still = calm(context);
    // Dealt one after the other, ever closer together.
    final left = 1 - i / _deck.length;
    final delay = 400 * (1 - left * left);
    final deal = delay + NsDuration.cardDeal.inMilliseconds;

    return TweenAnimationBuilder<double>(
      key: ValueKey((_game, i)),
      tween: Tween(begin: 0, end: 1),
      duration: still ? Duration.zero : Duration(milliseconds: deal.round()),
      curve: Interval(delay / deal, 1, curve: NsCurve.out),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
            offset: Offset(0, 14 * (1 - t)), child: child),
      ),
      child: NsPressable(
        label: 'Carta ${i + 1}, $face',
        radius: _radius,
        pressScale: 1,
        onPressed: () => _flip(i),
        builder: (context, hovered) => AnimatedContainer(
          duration: still ? Duration.zero : NsDuration.cardTurn,
          curve: NsCurve.turn,
          transform: Matrix4.translationValues(
              0, hovered && !up && !still ? -3 : 0, 0),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: up ? 1 : 0),
            duration: still ? Duration.zero : NsDuration.cardTurn,
            curve: NsCurve.turn,
            builder: (context, turn, _) =>
                _turned(context, i, turn, found, pixels),
          ),
        ),
      ),
    );
  }

  static const _radius = 8.0;

  // [turn] goes from the back (0) to the face (1); past half the face shows.
  Widget _turned(
      BuildContext context, int i, double turn, bool found, double pixels) {
    final c = NsColors.of(context);
    final front = turn > .5;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 1 / 1400)
        ..rotateY((front ? turn - 1 : turn) * pi),
      child: ExcludeSemantics(
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_radius),
                boxShadow: [
                  if (found) BoxShadow(color: c.accent, spreadRadius: 3),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(_radius),
                child: Image.asset(
                  cardAsset(front ? _deck[i] : widget.set.back, pixels),
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                  gaplessPlayback: true,
                ),
              ),
            ),
            if (found && front)
              // The design says left, but turns the badge with its card: it
              // shows at the right.
              Positioned(
                right: 4,
                top: 4,
                width: 26,
                height: 26,
                child: DecoratedBox(
                  decoration:
                      BoxDecoration(shape: BoxShape.circle, color: c.accent),
                  child: Center(
                    child: SvgPicture.string(
                      // The design draws this tick heavier than other icons.
                      NsIcon.tick.svg.replaceFirst(
                          'stroke-width="1.9"', 'stroke-width="3"'),
                      width: 18,
                      height: 18,
                      colorFilter:
                          ColorFilter.mode(c.onAccent, BlendMode.srcIn),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
