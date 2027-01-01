// Stroop: name the colour a word is written in, not the colour it says.
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../demo/clock.dart' as app_clock;
import '../../../../domain/scoring.dart';
import '../../../../qa/qa.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/buttons.dart';
import 'game_clock.dart';
import 'game_frame.dart';

@visibleForTesting
const stroopColours = [
  ('Vermell', Color(0xFFFF6B6B)),
  ('Blau', Color(0xFF5C9DFF)),
  ('Verd', Color(0xFF46CF78)),
  ('Groc', Color(0xFFFFD53D)),
  ('Morat', Color(0xFFCB8CFF)),
  ('Cian', Color(0xFF35D9EA)),
];

const _items = 20;
const _limit = 45;
const _id = 'dacad4aa-fedd-420a-b381-b1f78877f22e';

/// For screen readers: the word is read, its colour is not.
const _colorNote = 'Aquest test necessita distingir colors. El lector de '
    'pantalla llegeix la paraula, però no el seu color.';

/// The word shown and the colour it is written in, as places in [stroopColours].
typedef _Item = ({int word, int ink});

/// The moments of the design's QA pictures: answered items and seconds.
const _moments = {
  'mid': (item: 8, seconds: 19),
  'won': (item: 20, seconds: 41),
  'timeout': (item: 8, seconds: _limit),
};

/// The design's fixed deck, for the same pictures.
final _designDeck = <_Item>[
  for (var i = 0; i < _items; i++)
    (word: (i * 5 + 3) % 6, ink: (i * 7 + 1 + (i >> 2)) % 6),
];

bool _phone(Size window) => window.width < NsWidth.tablet;

bool _shortPhone(Size window) =>
    _phone(window) && window.height <= NsHeight.shortNarrowMax;

class StroopPage extends StatefulWidget {
  const StroopPage({super.key, this.now = app_clock.now, this.random});

  final DateTime Function() now;

  /// Draws the items; tests pass a seeded one.
  final Random? random;

  @override
  State<StroopPage> createState() => _StroopPageState();
}

class _StroopPageState extends State<StroopPage> {
  late final _random = widget.random ?? gameRandom();
  GameClock? _clock;

  /// Empty during the introduction.
  List<_Item> _deck = const [];
  int _answered = 0, _errors = 0;
  bool _done = false, _timedOut = false;

  bool get _playing => _deck.isNotEmpty;
  int get _seconds => min(_limit, _clock!.elapsed.inSeconds);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_clock != null) return;
    final state = kQa ? qaState(ModalRoute.of(context)?.settings) : null;
    final moment = kQa ? _moments[state] : null;
    _clock = GameClock(
      now: widget.now,
      start: Duration(seconds: moment?.seconds ?? 0),
    )..addListener(_checkTime);
    if (kQa && moment != null) {
      _deck = _designDeck;
      _answered = moment.item;
      if (state == 'mid') {
        _clock!.start();
      } else {
        _finish(timedOut: state == 'timeout');
      }
    }
  }

  void _start() => setState(() {
        _deck = [
          for (var i = 0; i < _items; i++)
            (
              word: _random.nextInt(stroopColours.length),
              ink: _random.nextInt(stroopColours.length),
            ),
        ];
        _clock!.start();
      });

  void _checkTime() {
    if (!_done && _seconds >= _limit) _finish(timedOut: true);
  }

  void _pick(int color) {
    if (_done) return;
    // Between two ticks the time can be over already.
    if (_seconds >= _limit) return _finish(timedOut: true);
    setState(() {
      if (color != _deck[_answered].ink) _errors++;
      _answered++;
    });
    if (_answered == _items) _finish(timedOut: false);
  }

  void _finish({required bool timedOut}) {
    _done = true;
    _timedOut = timedOut;
    _clock!.stop();
    // After the frame that shows the last item.
    WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
    if (mounted) setState(() {});
  }

  void _showResult() {
    if (!mounted) return;
    showGameResult(
      context,
      kind: GameResultKind.stroop,
      activity: 'Stroop Test',
      activityId: _id,
      score: stroopScore(_errors, _timedOut),
      seconds: _seconds.toDouble(),
      title: 'Test completat!',
      message: 'Has completat el Test de Stroop.',
    );
  }

  @override
  void dispose() {
    _clock?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameFrame(
        title: 'Test de Stroop',
        level: '$_items ítems en $_limit segons',
        exitRoute: '/tests',
        clock: _clock,
        stats: _playing
            ? () => [
                  ('Paraula', '${min(_items, _answered + 1)} de $_items'),
                  ('Temps restant', '${_limit - _seconds} s'),
                ]
            : null,
        progress: _playing ? () => _answered / _items : null,
        // With the number: two equal words in a row are both read out.
        announcement: !_playing || _done
            ? ''
            : 'Paraula ${_answered + 1} de $_items: '
                '${stroopColours[_deck[_answered].word].$1.toUpperCase()}',
        builder: (context, room) =>
            _playing ? _board(context, room) : _intro(context),
      );

  Widget _intro(BuildContext context) {
    final c = NsColors.of(context);
    final window = MediaQuery.sizeOf(context);
    final short = _shortPhone(window);
    final shortest =
        _phone(window) && window.height <= NsHeight.recoFanHiddenMax;
    return GameIntro(
      exitRoute: '/tests',
      onStart: _start,
      steps: const [
        'Veuràs paraules de colors escrites en diferents colors.',
        'Selecciona el color en què està escrita la paraula, no el que diu la paraula.',
        'Tens 45 segons per completar 20 ítems. Respon tan ràpid i precís com puguis.',
      ],
      example: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Stack(children: [
            _Stage(
              'VERMELL',
              color: stroopColours[1].$2,
              minHeight: shortest
                  ? 56
                  : short
                      ? 76
                      : _phone(window)
                          ? 96
                          : 150,
              size: shortest
                  ? 28
                  : short
                      ? 36
                      : 52,
            ),
            Semantics(
              container: true,
              label: _colorNote,
              child: const SizedBox(width: 1, height: 1),
            ),
          ]),
        ),
        Text.rich(TextSpan(
          text: 'Aquí has de seleccionar ',
          children: [
            TextSpan(
                text: 'Blau', style: nsText(short ? 17 : 18, 700, height: 1.5)),
            const TextSpan(text: '.'),
          ],
        )),
        Text('Un cop comenci, el test no es pot posar en pausa.',
            style: nsText(short ? 15 : 18, 400, height: 1.5)
                .copyWith(color: c.ink2)),
      ],
    );
  }

  Widget _board(BuildContext context, Size room) {
    final c = NsColors.of(context);
    final window = MediaQuery.sizeOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final phone = _phone(window);
    final short = _shortPhone(window);
    final small = window.width <= NsWidth.stroopSmallMax;
    final low = window.width >= NsWidth.twoColumns &&
        window.height <= NsHeight.sortingColumnsMax;
    final columns = window.width >= NsWidth.activitiesHeaderWide ? 3 : 2;
    final rows = stroopColours.length ~/ columns;

    final gap = short || small ? 8.0 : 12.0;
    final buttonHeight = short
        ? 54.0
        : low
            ? 60.0
            : 72.0;
    final padding = EdgeInsets.symmetric(
        horizontal: small ? 10 : 16, vertical: short ? 4 : 8);
    final textSize = small ? 18.0 : 20.0;
    final questionSize = short ? 19.0 : 22.0;
    final above = short
        ? 10.0
        : low
            ? 14.0
            : 22.0;
    final below = short
        ? 8.0
        : low
            ? 10.0
            : 14.0;

    // The stage takes what the question and the buttons leave, and is at least
    // what the design gives it for this window.
    final button = max(buttonHeight,
        scaler.scale(textSize) * 1.5 + padding.vertical + 2);
    final left = room.height -
        above -
        scaler.scale(questionSize) * 1.2 -
        below -
        rows * button -
        (rows - 1) * gap;
    final designed = window.height -
        (!phone
            ? 470
            : short
                ? 512
                : 570);
    final stage =
        max(left, designed).clamp(84.0, short ? 260.0 : 300.0).floorToDouble();

    final item = _deck[min(_items - 1, _answered)];

    Widget answer(int i) {
      final (name, color) = stroopColours[i];
      return NsPressable(
        onPressed: () => _pick(i),
        radius: NsRadius.m,
        builder: (context, hovered) => Container(
          constraints: BoxConstraints(minHeight: buttonHeight),
          padding: padding,
          decoration: BoxDecoration(
            color: hovered ? c.accentSoft : c.surface,
            border: Border.all(color: c.outline),
            borderRadius: BorderRadius.circular(NsRadius.m),
          ),
          child: Row(children: [
            Container(
              width: small ? 30 : 40,
              height: small ? 30 : 40,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: c.stage, width: 2),
              ),
            ),
            SizedBox(width: small ? 10 : 14),
            Expanded(
              child: Text(name, style: nsText(textSize, 650, height: 1.5)),
            ),
            if (KeyHint.shown(context)) KeyHint(i),
          ]),
        ),
      );
    }

    return DigitKeys(
      count: stroopColours.length,
      onKey: _pick,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Stage(
            stroopColours[item.word].$1.toUpperCase(),
            color: stroopColours[item.ink].$2,
            height: stage,
            size: stroopWordSize(window),
          ),
          Padding(
            padding: EdgeInsets.only(top: above, bottom: below),
            child: Semantics(
              header: true,
              child: Text('De quin color és la lletra?',
                  style:
                      nsText(questionSize, 650, height: 1.2, tracking: -.018)),
            ),
          ),
          // Equal columns, but one grows before its word breaks, as the grid
          // of the design does: a Table with a column of its own for each gap.
          Table(
            defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
            columnWidths: {
              for (var i = 1; i < columns * 2 - 1; i += 2)
                i: FixedColumnWidth(gap),
            },
            children: [
              for (var row = 0; row < rows; row++)
                TableRow(children: [
                  for (var i = 0; i < columns * 2 - 1; i++)
                    Padding(
                      padding: EdgeInsets.only(top: row == 0 ? 0 : gap),
                      child: i.isOdd
                          ? const SizedBox()
                          : answer(row * columns + i ~/ 2),
                    ),
                ]),
            ],
          ),
        ],
      ),
    );
  }
}

/// The dark field with the word. It is not animated.
class _Stage extends StatelessWidget {
  const _Stage(
    this.text, {
    required this.color,
    required this.size,
    this.height,
    this.minHeight = 0,
  });

  final String text;
  final Color color;
  final double size, minHeight;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    return Container(
      width: double.infinity,
      height: height,
      constraints: BoxConstraints(minHeight: minHeight),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.stage,
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(NsRadius.l),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text,
            style: nsText(size, 800, height: 1, tracking: -.02)
                .copyWith(color: color)),
      ),
    );
  }
}
