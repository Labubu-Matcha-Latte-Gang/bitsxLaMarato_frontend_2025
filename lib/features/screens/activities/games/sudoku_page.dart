// Sudoku: fill the 9 by 9 grid and ask for it to be checked.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../demo/clock.dart' as app_clock;
import '../../../../domain/scoring.dart';
import '../../../../qa/qa.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/announce.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/focus_ring.dart';
import '../../../../widgets/icons.dart';
import 'game_clock.dart';
import 'game_frame.dart';
import 'sudoku_puzzles.dart';

class SudokuPage extends StatefulWidget {
  const SudokuPage({super.key, this.level, this.now = app_clock.now});

  /// `easy` (also when unknown), `med` or `hard`.
  final String? level;
  final DateTime Function() now;

  @override
  State<SudokuPage> createState() => _SudokuPageState();
}

class _SudokuPageState extends State<SudokuPage> {
  late final _puzzle = sudokuPuzzles[widget.level] ?? sudokuPuzzles['easy']!;
  late final List<int> _givens = _digits(_puzzle.puzzle);
  late final List<int> _solution = _digits(_puzzle.solution);
  late List<int> _board;
  late int _selected;
  final _cells = List.generate(81, (_) => FocusNode());
  GameClock? _clock;

  /// Wrong values of every check of this game, added up.
  int _wrong = 0;
  bool _won = false;

  static List<int> _digits(String grid) => [
        for (var i = 0; i < grid.length; i++) int.parse(grid[i]),
      ];

  @override
  void initState() {
    super.initState();
    _newBoard();
  }

  void _newBoard() {
    _board = [..._givens];
    _selected = _givens.indexOf(0);
    _wrong = 0;
    _won = false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_clock != null) return;
    final state = kQa ? qaState(ModalRoute.of(context)?.settings) : null;
    final seed = kQa ? qaSudokuSeed(state) : null;
    _clock = GameClock(
      now: widget.now,
      start: Duration(seconds: seed?.elapsedSeconds ?? 0),
    )..start();
    if (kQa && seed != null) _seed(seed);
  }

  // The filled cells of the design's seeded states (D863).
  void _seed(SudokuSeed seed) {
    var empty = 0;
    for (var i = 0; i < 81; i++) {
      if (_givens[i] == 0 && (seed.completed || (empty++ % 5 < 2 && i < 62))) {
        _board[i] = _solution[i];
      }
    }
    if (seed.completed) {
      _selected = -1;
      _won = true;
      _clock!.stop();
      WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
      return;
    }
    _selected = _board.indexOf(0, 30);
    if (seed.wrongCount > 0) {
      final filled = [
        for (var i = 0; i < 81; i++)
          if (_givens[i] == 0 && _board[i] != 0) i,
      ];
      for (final i in [filled[3], filled[8]]) {
        _board[i] = _board[i] % 9 + 1;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    }
  }

  void _select(int i) => setState(() => _selected = i);

  // 0 erases.
  void _enter(int number) {
    if (_won || _selected < 0) return;
    if (_givens[_selected] != 0) return nsAnnounce('Aquesta casella és fixa');
    setState(() => _board[_selected] = number);
    nsAnnounce('${number == 0 ? 'Buida' : number}, '
        'fila ${_selected ~/ 9 + 1}, columna ${_selected % 9 + 1}');
  }

  void _check() {
    if (!mounted || _won) return;
    var wrong = 0;
    for (var i = 0; i < 81; i++) {
      if (_board[i] != 0 && _board[i] != _solution[i]) wrong++;
    }
    _wrong += wrong;
    if (wrong == 0 && !_board.contains(0)) {
      _won = true;
      _clock!.stop();
      _showResult();
      return;
    }
    final message = switch (wrong) {
      0 => 'Hi ha algunes cel·les buides.',
      1 => 'Hi ha 1 valor incorrecte.',
      _ => 'Hi ha $wrong valors incorrectes.',
    };
    showGameDialog<void>(
      context,
      builder: (dialog) => GameDialog(
        title: 'Encara no',
        buttons: [
          NsButton('Continua',
              big: true,
              autofocus: true,
              onPressed: () => Navigator.of(dialog).pop()),
        ],
        children: [Text(message)],
      ),
    );
  }

  void _showResult() {
    if (!mounted) return;
    showGameResult(
      context,
      kind: GameResultKind.button,
      activity: _puzzle.title,
      score:
          sudokuScore(81 - _puzzle.filled, _wrong, _puzzle.difficulty),
      seconds: _clock!.elapsed.inSeconds.toDouble(),
      title: 'Genial!',
      message: 'Has completat el Sudoku!',
    );
  }

  void _restart() {
    setState(_newBoard);
    _clock!.restart();
  }

  // Arrows move, digits enter, Backspace and Delete erase (D909).
  KeyEventResult _key(FocusNode _, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is KeyUpEvent ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final move = key == LogicalKeyboardKey.arrowUp
        ? -9
        : key == LogicalKeyboardKey.arrowDown
            ? 9
            : key == LogicalKeyboardKey.arrowLeft
                ? -1
                : key == LogicalKeyboardKey.arrowRight
                    ? 1
                    : 0;
    if (move != 0) {
      _select((_selected + move).clamp(0, 80));
      _cells[_selected].requestFocus();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace ||
        key == LogicalKeyboardKey.delete) {
      _enter(0);
      return KeyEventResult.handled;
    }
    final digit =
        RegExp(r'^(?:Numpad )?([1-9])$').firstMatch(key.keyLabel)?.group(1);
    if (digit == null) return KeyEventResult.ignored;
    _enter(int.parse(digit));
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    for (final cell in _cells) {
      cell.dispose();
    }
    _clock?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
        autofocus: true,
        skipTraversal: true,
        onKeyEvent: _key,
        child: GameFrame(
          title: 'Sudoku',
          level: _puzzle.level,
          clock: _clock,
          fullWidth: true,
          builder: _game,
        ),
      );

  // From 900 px the keypad stands beside the board, else below it (D293-295,
  // D554). The board takes the height that is left, down to its least size;
  // below that the page scrolls.
  Widget _game(BuildContext context, Size room) {
    final window = MediaQuery.sizeOf(context);
    final phone = window.width < NsWidth.tablet;
    final least = min(room.width, 350.0);

    if (window.width >= NsWidth.twoColumns) {
      final side = room.height
          .floorToDouble()
          .clamp(least, max(least, min(600.0, room.width - 356)))
          .toDouble();
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _grid(context, side),
          const SizedBox(width: 56),
          SizedBox(width: 300, child: _pad(context)),
        ],
      );
    }

    final gap = phone ? 12.0 : 20.0;
    final column = phone ? room.width : min(room.width, 520.0);
    // The board of a phone reaches 20 px over each margin.
    final widest = phone ? room.width + 40 : column;
    final actions = max(phone ? 44.0 : 48.0,
        MediaQuery.textScalerOf(context).scale(27) + 20);
    final below = gap +
        2 * _keyHeight(window) +
        (phone ? 6 : 8) +
        (phone ? 8 : 14) +
        actions;
    // ponytail: phones have no least size in the design; 200 only keeps huge
    // text from shrinking the board to nothing.
    final floor = phone ? min(column, 200.0) : least;
    final side = (room.height - below)
        .floorToDouble()
        .clamp(floor, max(floor, widest))
        .toDouble();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(child: _grid(context, side)),
        SizedBox(height: gap),
        Center(child: SizedBox(width: column, child: _pad(context))),
      ],
    );
  }

  static double _keyHeight(Size window) => window.width < NsWidth.tablet
      ? (window.height * .064).clamp(44.0, 54.0)
      : 54;

  Widget _grid(BuildContext context, double side) {
    final c = NsColors.of(context);
    final radius = MediaQuery.sizeOf(context).width < NsWidth.tablet
        ? 4.0
        : NsRadius.gameCard;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Tauler de Sudoku',
      child: Container(
        key: const ValueKey('board'),
        width: side,
        height: side,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(radius),
        ),
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: c.ink, width: 2),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius - 2),
          child: Column(
            children: [
              for (var row = 0; row < 9; row++)
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var col = 0; col < 9; col++)
                        Expanded(child: _cell(context, row, col)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, int row, int col) {
    final c = NsColors.of(context);
    final i = row * 9 + col;
    final value = _board[i];
    final fixed = _givens[i] != 0;
    final selected = i == _selected;
    final s = _selected;
    final peer = s >= 0 &&
        (row == s ~/ 9 ||
            col == s % 9 ||
            (row ~/ 3 == s ~/ 27 && col ~/ 3 == s % 9 ~/ 3));
    final same = !selected && s >= 0 && value != 0 && value == _board[s];
    final ground = selected
        ? c.accent
        : same
            ? c.accentSoft
            : peer
                ? c.peerCell
                : null;
    // The thicker lines close the 3 by 3 boxes.
    BorderSide line(int at) => at == 8
        ? BorderSide.none
        : BorderSide(
            color: at % 3 == 2 ? c.ink : c.line, width: at % 3 == 2 ? 2 : 1);
    final size = (12.8 + MediaQuery.sizeOf(context).width * .012)
        .clamp(18.0, 26.0);
    // One cell is a tab stop: the selected one, or the first.
    final node = _cells[i]..skipTraversal = i != max(0, s);

    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: NsPressable(
          label: 'Fila ${row + 1}, columna ${col + 1}, '
              '${value == 0 ? 'buida' : value}${fixed ? ', fixa' : ''}',
          focusNode: node,
          radius: 0,
          ringOffset: -3,
          pressScale: 1,
          onPressed: () => _select(i),
          builder: (context, hovered) => ListenableBuilder(
            listenable: node,
            // The accent ring does not show on the selected cell.
            builder: (context, digit) => FocusRing(
              show: selected &&
                  node.hasFocus &&
                  FocusManager.instance.highlightMode ==
                      FocusHighlightMode.traditional,
              radius: 0,
              offset: -5,
              width: 2,
              color: c.onAccent,
              child: digit!,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: ground,
                border: Border(right: line(col), bottom: line(row)),
              ),
              child: Center(
                child: ExcludeSemantics(
                  child: Text(
                    value == 0 ? '' : '$value',
                    // The cell does not grow, so neither does its digit.
                    textScaler: TextScaler.noScaling,
                    style: nsText(size, fixed ? 700 : 500, height: 1).copyWith(
                      color: selected
                          ? c.onAccent
                          : fixed
                              ? c.ink
                              : c.accent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Digits and erase, three to a row beside the board and five below it, with
  // the two actions under them.
  Widget _pad(BuildContext context) {
    final c = NsColors.of(context);
    final window = MediaQuery.sizeOf(context);
    final phone = window.width < NsWidth.tablet;
    final wide = window.width >= NsWidth.twoColumns;
    final gap = phone ? 6.0 : 8.0;
    final columns = wide ? 3 : 5;

    Widget key(int number) => NsPressable(
          label: number == 0 ? 'Esborra la casella' : null,
          radius: NsRadius.s,
          onPressed: () => _enter(number),
          builder: (context, hovered) => Container(
            constraints: BoxConstraints(minHeight: _keyHeight(window)),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: hovered ? c.accentSoft : c.surface,
              border: Border.all(color: c.outline),
              borderRadius: BorderRadius.circular(NsRadius.s),
            ),
            child: number == 0
                ? const NsIconView(NsIcon.erase)
                : Text('$number', style: nsText(24, 650, height: 1.5)),
          ),
        );

    // Erase takes a whole row beside the board and one place below it.
    final numbers = [1, 2, 3, 4, 5, 6, 7, 8, 9, if (!wide) 0];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var start = 0; start < numbers.length; start += columns) ...[
          if (start > 0) SizedBox(height: gap),
          Row(
            children: [
              for (var i = start; i < start + columns; i++) ...[
                if (i > start) SizedBox(width: gap),
                Expanded(child: key(numbers[i])),
              ],
            ],
          ),
        ],
        if (wide) ...[SizedBox(height: gap), key(0)],
        SizedBox(height: phone ? 8 : 14),
        Row(
          children: [
            Expanded(
              child: NsButton('Reinicia',
                  kind: NsButtonKind.line,
                  minHeight: phone ? 44 : null,
                  onPressed: _restart),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: NsButton('Comprova',
                  minHeight: phone ? 44 : null, onPressed: _check),
            ),
          ],
        ),
      ],
    );
  }
}
