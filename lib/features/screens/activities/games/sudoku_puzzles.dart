// The three Sudoku puzzles: today's grids, difficulties and lookup titles.

class SudokuPuzzle {
  const SudokuPuzzle({
    required this.title,
    required this.level,
    required this.difficulty,
    required this.filled,
    required this.puzzle,
    required this.solution,
  });

  /// The title the activity id is looked up by.
  final String title;

  /// The level line of the header.
  final String level;
  final double difficulty;

  /// The givens as the score counts them. Kept as the old screens had them:
  /// the easy grid shows 38, not 39.
  final int filled;

  /// 81 digits, row by row; 0 is an empty cell.
  final String puzzle, solution;
}

/// By the `level` of the route.
const sudokuPuzzles = <String, SudokuPuzzle>{
  'easy': SudokuPuzzle(
    title: 'Sudoku (fàcil)',
    level: 'Nivell fàcil',
    difficulty: 1.5,
    filled: 39,
    puzzle:
        '690170000350040100802360704000000908940000005000590630260050087081006490073082010',
    solution:
        '694175823357248169812369754135627948946813275728594631269451387581736492473982516',
  ),
  'med': SudokuPuzzle(
    title: 'Sudoku (mitjà)',
    level: 'Nivell mitjà',
    difficulty: 3.0,
    filled: 27,
    puzzle:
        '500000800020070040870500010080100600300200001001006090010005028050060030002000006',
    solution:
        '594321867123678549876594213985143672367259481241786395619435728758962134432817956',
  ),
  'hard': SudokuPuzzle(
    title: 'Sudoku (difícil)',
    level: 'Nivell difícil',
    difficulty: 4.5,
    filled: 24,
    puzzle:
        '100000030002000000080000401004100005800007903050002100200500070000040000030010608',
    solution:
        '195684732342971586786325491974136825821457963653892147219568374568743219437219658',
  ),
};
