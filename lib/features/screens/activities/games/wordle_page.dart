// Wordle: find the secret word of five letters in six guesses.
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../demo/clock.dart' as app_clock;
import '../../../../domain/scoring.dart';
import '../../../../qa/qa.dart';
import '../../../../theme/motion.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/announce.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/icons.dart';
import '../../../../widgets/toast.dart';
import 'game_clock.dart';
import 'game_frame.dart';
import 'wordle_words.dart';

const _rows = 6, _letters = 5;

const _markNames = {
  LetterMark.correct: 'al seu lloc',
  LetterMark.present: 'en un altre lloc',
  LetterMark.absent: 'no hi és',
};

class WordlePage extends StatefulWidget {
  const WordlePage({
    super.key,
    this.level,
    this.now = app_clock.now,
    this.random,
  });

  /// `easy` (also when unknown), `med` or `hard`.
  final String? level;
  final DateTime Function() now;

  /// Draws the secret; tests pass a seeded one.
  final Random? random;

  @override
  State<WordlePage> createState() => _WordlePageState();
}

class _WordlePageState extends State<WordlePage> {
  late final _key = wordleLevels.containsKey(widget.level)
      ? widget.level!
      : wordleLevels.keys.first;
  late final _level = wordleLevels[_key]!;
  late final Random _random = widget.random ?? gameRandom();
  final _focus = FocusNode(debugLabel: 'wordle', skipTraversal: true);
  GameClock? _clock;

  /// The words the secret is drawn from, and those a guess may be. An empty set
  /// lets every guess through: the dictionary could not be read.
  List<String>? _pool;
  Set<String> _valid = const {};
  String? _secret;

  bool _playing = false;
  final _guesses = <String>[];
  String _current = '';
  int _invalid = 0;
  int _game = 0;

  /// Rows that were there before the player: they do not turn over.
  int _seeded = 0;
  String _said = '';

  /// Waits for the last row to turn before the result.
  Timer? _timer;

  bool get _won => _guesses.isNotEmpty && _guesses.last == _secret;
  bool get _over => _won || _guesses.length == _rows;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final own = await loadWordList(_level.words);
    final dictionary = await loadWordList(wordleDictionary);
    if (!mounted) return;
    _pool = own.isNotEmpty
        ? own
        : dictionary.isNotEmpty
            ? dictionary
            : const ['PORTA'];
    _valid = dictionary.isEmpty ? const {} : {...dictionary, ...own};
    if (_playing) _secret ??= _draw();
  }

  String _draw() => _pool![_random.nextInt(_pool!.length)];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_clock != null) return;
    final state = kQa ? qaState(ModalRoute.of(context)?.settings) : null;
    final seed = kQa ? qaWordleSeed(state, level: _key) : null;
    _clock = GameClock(
      now: widget.now,
      start: Duration(seconds: seed?.elapsedSeconds ?? 0),
    );
    if (kQa && seed != null) {
      _playing = true;
      // The design's words of the other two levels; the seeds name one only.
      _secret = const {'med': 'FLAMA', 'hard': 'BROST'}[_key] ?? seed.target;
      _guesses.addAll(seed.guesses);
      _seeded = _guesses.length;
      _current = seed.currentInput;
      if (_over) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
      } else {
        _clock!.start();
      }
    }
  }

  /// "Comença" and "Reinicia".
  void _start() {
    _timer?.cancel();
    setState(() {
      _playing = true;
      _game++;
      _guesses.clear();
      _seeded = 0;
      _current = '';
      _invalid = 0;
      _said = '';
      _secret = _pool == null ? null : _draw();
    });
    _clock!.restart();
    _focus.requestFocus();
  }

  void _type(String letter) {
    if (_over || _current.length == _letters) return;
    setState(() => _current += letter);
    nsAnnounce(letter);
  }

  void _erase() {
    if (_over || _current.isEmpty) return;
    setState(() => _current = _current.substring(0, _current.length - 1));
    nsAnnounce('Lletra esborrada');
  }

  void _submit() {
    final secret = _secret;
    if (secret == null || _over) return;
    if (_current.length < _letters) {
      showNsToast('Escriu una paraula de 5 lletres.');
      return;
    }
    if (_valid.isNotEmpty && !_valid.contains(_current)) {
      _invalid++;
      showNsToast('Aquesta paraula no és al diccionari.');
      return;
    }
    final guess = _current;
    final marks = markGuess(guess, secret);
    setState(() {
      _guesses.add(guess);
      _current = '';
      _said = '$guess: ${_spoken(guess, marks)}';
    });
    if (_over) {
      _clock!.stop();
      _timer = Timer(const Duration(milliseconds: 1300), _showResult);
    }
  }

  static String _spoken(String word, List<LetterMark> marks) => [
        for (var i = 0; i < word.length; i++)
          '${word[i]} ${_markNames[marks[i]]}',
      ].join(', ');

  void _showResult() {
    if (!mounted) return;
    showGameResult(
      context,
      kind: GameResultKind.button,
      activity: _level.title,
      score: wordleScore(_won, _guesses.length, _invalid, _level.difficulty),
      seconds: _clock!.elapsed.inSeconds.toDouble(),
      title: _won ? 'Has guanyat!' : 'Final',
      message: _won
          ? 'Ho has aconseguit en ${_guesses.length} intents.'
          : 'No has encertat. La paraula era $_secret.',
    );
  }

  // Letters, Backspace and Enter of a real keyboard (D910). Enter on a focused
  // button presses that button.
  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (!_playing ||
        event is KeyUpEvent ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.backspace) {
      _erase();
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused?.findAncestorWidgetOfExactType<NsPressable>() != null) {
        return KeyEventResult.ignored;
      }
      if (event is KeyDownEvent) _submit();
    } else if (RegExp(r'^[A-Z]$').hasMatch(key.keyLabel)) {
      _type(key.keyLabel);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clock?.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: GameFrame(
          title: 'Wordle',
          level: _level.level,
          onRestart: _playing ? _start : null,
          clock: _clock,
          announcement: _said,
          fullWidth: true,
          builder: (context, room) =>
              _playing ? _board(context, room) : _intro(context, room),
        ),
      );

  Widget _intro(BuildContext context, Size room) => Center(
        child: SizedBox(
          width: room.width,
          child: GameIntro(
            steps: const [
              'Endevina la paraula secreta de 5 lletres en 6 intents.',
              'Després de cada intent, les caselles et diuen com de prop ets.',
              'Només valen paraules del català.',
            ],
            onStart: _start,
            example: const [_Legend(intro: true)],
          ),
        ),
      );

  // From 900 px the keyboard stands beside the grid, else under it (D303). The
  // keyboard of a phone reaches 16 px over each margin (D410).
  Widget _board(BuildContext context, Size room) {
    final window = MediaQuery.sizeOf(context);
    final phone = window.width < NsWidth.tablet;
    final wide = window.width >= NsWidth.twoColumns;
    final gap = phone ? 5.0 : 6.0;

    final double tile;
    if (phone) {
      // Under the tiles: their gaps, the legend (at most two lines), 10 px and
      // the keyboard.
      final legend = 10 + 2 * MediaQuery.textScalerOf(context).scale(23) + 4;
      final below = (_rows - 1) * gap + legend + 10 + 4 * 46 + 3 * 5;
      tile = min((room.height - below) / _rows, (room.width - 4 * gap) / 5)
          .clamp(26.0, 58.0);
    } else {
      tile = min(window.height * .072, window.width * .13).clamp(46.0, 68.0);
    }
    final grid = 5 * tile + 4 * gap;

    final tiles = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < _rows; row++) ...[
          if (row > 0) SizedBox(height: gap),
          _row(context, row, tile, gap),
        ],
        SizedBox(height: phone ? 10 : 14),
        const _Legend(),
      ],
    );

    if (wide) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: max(grid, 400)),
            child: tiles,
          ),
          const SizedBox(width: 64),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: _keyboard(context),
            ),
          ),
        ],
      );
    }
    // Above a phone the design's keyboard is as wide as the wider of the tiles
    // and the legend in one row.
    final keys = phone
        ? room.width + 32
        : min(max(grid, _Legend.rowWidth(context)), min(room.width, 500.0));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(child: SizedBox(width: room.width, child: tiles)),
        SizedBox(height: phone ? 10 : 18),
        Center(child: SizedBox(width: keys, child: _keyboard(context))),
      ],
    );
  }

  Widget _row(BuildContext context, int row, double tile, double gap) {
    final c = NsColors.of(context);
    final window = MediaQuery.sizeOf(context);
    final guess = row < _guesses.length ? _guesses[row] : null;
    final marks = guess == null ? null : markGuess(guess, _secret ?? '');
    final active = row == _guesses.length;
    final text = guess ?? (row == _guesses.length ? _current : '');
    final size = window.width < NsWidth.tablet
        ? (window.height * .026).clamp(16.0, 22.0)
        : 26.0;

    Widget cell(int i) {
      final letter = i < text.length ? text[i] : '';
      final mark = marks?[i];
      final face = _Face(
        mark: mark,
        width: tile,
        height: tile,
        radius: NsRadius.s,
        border: active && i == text.length
            ? c.accent
            : letter.isEmpty
                ? c.line
                : c.ink2,
        borderWidth: 2,
        child: Text(
          letter,
          // The tile does not grow, so neither does its letter.
          textScaler: TextScaler.noScaling,
          style: nsText(size, 700, height: 1).copyWith(color: _ink(c, mark)),
        ),
      );
      if (mark == null || row < _seeded) return face;
      final delay = 90.0 * i;
      final total = delay + NsDuration.wordleReveal.inMilliseconds;
      return TweenAnimationBuilder<double>(
        key: ValueKey((_game, row, i)),
        tween: Tween(begin: 0, end: 1),
        duration: calm(context)
            ? Duration.zero
            : Duration(milliseconds: total.round()),
        curve: Interval(delay / total, 1, curve: NsCurve.out),
        builder: (context, t, child) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.rotationX((1 - t) * pi / 2),
          child: child,
        ),
        child: face,
      );
    }

    return Semantics(
      container: true,
      image: true,
      label: 'Intent ${row + 1}: '
          '${marks != null ? _spoken(guess!, marks) : text.isEmpty ? 'buit' : text}',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < _letters; i++) ...[
              if (i > 0) SizedBox(width: gap),
              cell(i),
            ],
          ],
        ),
      ),
    );
  }

  Widget _keyboard(BuildContext context) {
    final c = NsColors.of(context);
    final phone = MediaQuery.sizeOf(context).width < NsWidth.tablet;
    final gap = phone ? 3.0 : 4.0;
    final rowGap = phone ? 5.0 : 8.0;
    final height = phone ? 46.0 : 52.0;

    // The best mark every guessed letter has had.
    final best = <String, LetterMark>{};
    for (final guess in _guesses) {
      final marks = markGuess(guess, _secret ?? '');
      for (var i = 0; i < guess.length; i++) {
        final old = best[guess[i]];
        if (old == null || marks[i].index > old.index) {
          best[guess[i]] = marks[i];
        }
      }
    }

    Widget letter(String key, double width) {
      final mark = best[key];
      return NsPressable(
        label: mark == null ? key : '$key, ${_markNames[mark]}',
        radius: 6,
        onPressed: () => _type(key),
        builder: (context, hovered) => _Face(
          mark: mark,
          width: width,
          height: height,
          radius: 6,
          fill: c.surface,
          border: hovered ? c.accent : c.outline,
          borderWidth: 1,
          child: ExcludeSemantics(
            child: Text(key,
                textScaler: TextScaler.noScaling,
                style: nsText(18, 650, height: 1).copyWith(color: _ink(c, mark))),
          ),
        ),
      );
    }

    Widget action(String text, VoidCallback onPressed,
            {NsIcon? icon, bool filled = false}) =>
        Expanded(
          child: NsPressable(
            radius: 6,
            onPressed: onPressed,
            builder: (context, hovered) => Container(
              constraints: BoxConstraints(minHeight: height),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: filled ? c.accent : c.surface,
                border: Border.all(
                    color: filled || hovered ? c.accent : c.outline),
                borderRadius: BorderRadius.circular(6),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      NsIconView(icon),
                      const SizedBox(width: 8),
                    ],
                    Text(text,
                        style: nsText(18, 650).copyWith(
                            color: filled ? c.onAccent : c.ink)),
                  ],
                ),
              ),
            ),
          ),
        );

    return LayoutBuilder(builder: (context, box) {
      // Each row on its own (`.kb button{flex:0 1 46px}`): its keys share the
      // width and stop at 46 px, so the shorter rows have wider ones.
      double width(int keys) =>
          min(46.0, (box.maxWidth - (keys - 1) * gap) / keys);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final keys in const ['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM']) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < keys.length; i++) ...[
                  if (i > 0) SizedBox(width: gap),
                  letter(keys[i], width(keys.length)),
                ],
              ],
            ),
            SizedBox(height: rowGap),
          ],
          Row(children: [
            action('Esborra', _erase, icon: NsIcon.erase),
            SizedBox(width: gap),
            action('Envia', _submit, filled: true),
          ]),
        ],
      );
    });
  }
}

Color _ink(NsColors c, LetterMark? mark) => switch (mark) {
      LetterMark.correct => c.onAccent,
      LetterMark.absent => c.ink2,
      _ => c.ink,
    };

/// A tile or a key. A mark overrides [fill] and [border], and differs in its
/// border too: colour is never the only sign.
class _Face extends StatelessWidget {
  const _Face({
    required this.mark,
    required this.width,
    required this.height,
    required this.radius,
    required this.border,
    required this.borderWidth,
    required this.child,
    this.fill,
    this.dash = 3,
  });

  final LetterMark? mark;
  final double width, height, radius, borderWidth;
  final Color border;
  final Color? fill;

  /// Width of the dashed border of a letter that stands elsewhere.
  final double dash;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final present = mark == LetterMark.present;
    return CustomPaint(
      foregroundPainter:
          present ? _DashedBorder(c.accent, dash, radius) : null,
      child: Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: switch (mark) {
            LetterMark.correct => c.accent,
            LetterMark.present => c.accentSoft,
            LetterMark.absent => c.surface2,
            null => fill,
          },
          border: present
              ? null
              : Border.all(
                  color: switch (mark) {
                    LetterMark.correct => c.accent,
                    LetterMark.absent => c.surface2,
                    _ => border,
                  },
                  width: borderWidth),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: child,
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder(this.color, this.width, this.radius);

  final Color color;
  final double width, radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
              Offset.zero & size, Radius.circular(radius))
          .deflate(width / 2));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color;
    for (final line in path.computeMetrics()) {
      // Whole dashes of about twice the width, so the ends meet.
      final count = max(1, (line.length / (3 * width)).round());
      final step = line.length / count;
      for (var i = 0; i < count; i++) {
        canvas.drawPath(
            line.extractPath(i * step, i * step + step * 2 / 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) =>
      old.color != color || old.width != width || old.radius != radius;
}

/// What the marks mean: under the grid, and larger as the [intro]'s example.
class _Legend extends StatelessWidget {
  const _Legend({this.intro = false});

  final bool intro;

  static const _texts = ['Al seu lloc', 'En un altre lloc', 'No hi és'];

  /// The width of the legend under the grid when it stands in one row.
  static double rowWidth(BuildContext context) {
    var width = 2 * 18.0;
    for (final text in _texts) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: nsText(15, 400, height: 1.5)),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      width += 30 + 8 + painter.width;
      painter.dispose();
    }
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final window = MediaQuery.sizeOf(context);
    final phone = window.width < NsWidth.tablet;
    // The intro of a short phone lays the three in a smaller row.
    final short = intro && phone && window.height <= NsHeight.shortNarrowMax;
    final column = intro && !short;
    final small = phone && !intro;
    final tile = column
        ? 52.0
        : short
            ? 34.0
            : small
                ? 22.0
                : 30.0;
    final letter = column
        ? 24.0
        : short
            ? 17.0
            : small
                ? 13.0
                : 16.0;
    final size = column
        ? 18.0
        : short
            ? 14.0
            : 15.0;

    Widget item(LetterMark mark, String text) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: _Face(
                mark: mark,
                width: tile,
                height: tile,
                radius: small ? 5 : NsRadius.s,
                border: c.line,
                borderWidth: 2,
                dash: column ? 3 : 2,
                child: Text('A',
                    textScaler: TextScaler.noScaling,
                    style: nsText(letter, 700, height: 1)
                        .copyWith(color: _ink(c, mark))),
              ),
            ),
            SizedBox(width: small ? 5 : 8),
            Flexible(child: Text(text, style: nsText(size, 400, height: 1.5))),
          ],
        );

    final items = [
      item(LetterMark.correct, _texts[0]),
      item(LetterMark.present, _texts[1]),
      item(LetterMark.absent, _texts[2]),
    ];
    if (!intro) {
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: small ? 10 : 18,
        runSpacing: small ? 4 : 6,
        children: items,
      );
    }
    // The intro keeps the legend's 14 px above it. On a short phone the three
    // share one row and their names wrap.
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: column
          ? IntrinsicWidth(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, one) in items.indexed) ...[
                    if (i > 0) const SizedBox(height: 14),
                    one,
                  ],
                ],
              ),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final (i, one) in items.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Flexible(child: one),
                ],
              ],
            ),
    );
  }
}
