import 'dart:math';

import 'package:flutter/widgets.dart';

/// Whether the build was compiled with `--dart-define=QA=true`.
/// Kept `const` so production JS builds tree-shake every branch and table.
const bool kQa = bool.fromEnvironment('QA');

const _qaMarker = 'ns-qa-marker';

class MemorySeed {
  const MemorySeed({
    required this.pairsFound,
    required this.openCardIndex,
    required this.moves,
    required this.elapsedSeconds,
  });

  final int pairsFound;
  final int? openCardIndex;
  final int moves;
  final int elapsedSeconds;
}

class SudokuSeed {
  const SudokuSeed({
    required this.elapsedSeconds,
    required this.wrongCount,
    required this.completed,
  });

  final int elapsedSeconds;
  final int wrongCount;
  final bool completed;
}

class WordleSeed {
  const WordleSeed({
    required this.guesses,
    required this.currentInput,
    required this.elapsedSeconds,
    required this.target,
  });

  final List<String> guesses;
  final String currentInput;
  final int elapsedSeconds;
  final String target;
}

class SortingSeed {
  const SortingSeed({
    required this.cardIndex,
    required this.okCount,
    required this.errorCount,
    required this.score,
    required this.elapsedSeconds,
    this.timedOut = false,
  });

  final int cardIndex;
  final int okCount;
  final int errorCount;
  final double score;
  final int elapsedSeconds;
  final bool timedOut;
}

class StroopSeed {
  const StroopSeed({
    required this.itemIndex,
    required this.remainingSeconds,
  });

  final int itemIndex;
  final int remainingSeconds;
}

const Map<String, Object> _qaTables = {
  'marker': _qaMarker,
  'memory': <String, MemorySeed>{
    'mid': MemorySeed(pairsFound: 5, openCardIndex: 1, moves: 9, elapsedSeconds: 74),
    'won': MemorySeed(pairsFound: 15, openCardIndex: null, moves: 24, elapsedSeconds: 192),
  },
  'sudoku': <String, SudokuSeed>{
    'mid': SudokuSeed(elapsedSeconds: 318, wrongCount: 0, completed: false),
    'won': SudokuSeed(elapsedSeconds: 742, wrongCount: 0, completed: true),
    'check': SudokuSeed(elapsedSeconds: 318, wrongCount: 2, completed: false),
  },
  'wordle': <String, Map<String, WordleSeed>>{
    'easy': <String, WordleSeed>{
      'mid': WordleSeed(
        guesses: ['PAPER', 'RELAT'],
        currentInput: 'POR',
        elapsedSeconds: 96,
        target: 'PORTA',
      ),
      'won': WordleSeed(
        guesses: ['PAPER', 'RELAT', 'PLUJA', 'PORTA'],
        currentInput: '',
        elapsedSeconds: 96,
        target: 'PORTA',
      ),
      'lost': WordleSeed(
        guesses: ['PAPER', 'RELAT', 'BANDA', 'COLLA', 'PLUJA', 'DANSA'],
        currentInput: '',
        elapsedSeconds: 96,
        target: 'PORTA',
      ),
    },
    'med': <String, WordleSeed>{
      'mid': WordleSeed(
        guesses: ['CAUSA', 'GIRAT', 'CALAT'],
        currentInput: 'FL',
        elapsedSeconds: 96,
        target: 'PORTA',
      ),
    },
    'hard': <String, WordleSeed>{
      'mid': WordleSeed(
        guesses: ['GRIOT', 'GONGS'],
        currentInput: 'BR',
        elapsedSeconds: 96,
        target: 'PORTA',
      ),
    },
  },
  'sorting': <String, SortingSeed>{
    'mid': SortingSeed(
      cardIndex: 6,
      okCount: 5,
      errorCount: 1,
      score: 2.5,
      elapsedSeconds: 70,
    ),
    'won': SortingSeed(
      cardIndex: 20,
      okCount: 16,
      errorCount: 4,
      score: 7.3,
      elapsedSeconds: 168,
    ),
    'timeout': SortingSeed(
      cardIndex: 12,
      okCount: 9,
      errorCount: 3,
      score: 5.5,
      elapsedSeconds: 120,
      timedOut: true,
    ),
  },
  'stroop': <String, StroopSeed>{
    'mid': StroopSeed(itemIndex: 9, remainingSeconds: 26),
  },
};

/// Returns the marker inside the seed tables when [kQa] is true.
String? qaMarker() {
  if (!kQa) return null;
  return _qaTables['marker'] as String?;
}

/// Extracts `?qa=<state>` from [settings] only in QA builds.
String? qaState(RouteSettings? settings) {
  if (!kQa) return null;
  final name = settings?.name;
  if (name == null || name.isEmpty) return null;
  final qa = Uri.tryParse(name)?.queryParameters['qa'];
  if (qa == null || qa.isEmpty) return null;
  return qa;
}

/// Deterministic RNG (`Random(7)`) in QA builds; unseeded otherwise.
Random gameRandom() => kQa ? Random(7) : Random();

MemorySeed? qaMemorySeed(String? state) {
  if (!kQa || state == null) return null;
  return (_qaTables['memory'] as Map<String, MemorySeed>)[state];
}

SudokuSeed? qaSudokuSeed(String? state) {
  if (!kQa || state == null) return null;
  return (_qaTables['sudoku'] as Map<String, SudokuSeed>)[state];
}

WordleSeed? qaWordleSeed(String? state, {String level = 'easy'}) {
  if (!kQa || state == null) return null;
  final levels = _qaTables['wordle'] as Map<String, Map<String, WordleSeed>>;
  return levels[level]?[state] ?? levels['easy']?[state];
}

SortingSeed? qaSortingSeed(String? state) {
  if (!kQa || state == null) return null;
  return (_qaTables['sorting'] as Map<String, SortingSeed>)[state];
}

StroopSeed? qaStroopSeed(String? state) {
  if (!kQa || state == null) return null;
  return (_qaTables['stroop'] as Map<String, StroopSeed>)[state];
}
