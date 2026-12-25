/// Score formulas of the games, all from 0 to 10 except where noted.
/// Copied from the screens unchanged: tests pin them, so a redesign cannot
/// change a score by accident.
library;

import 'dart:math';

double memoryScore(int moves, int pairs) {
  const double k = 0.6;

  if (moves <= 0 || moves <= pairs) return 10.0;

  final ratio = pairs / moves;
  final double score10 = (10 * pow(ratio, k)).toDouble();
  final double clamped = score10.clamp(0.0, 10.0);
  // Kept to one decimal.
  return (clamped * 10).round() / 10.0;
}

/// Has no upper limit: above difficulty 1.5 a perfect game exceeds 10.
double sudokuScore(int empty, int wrong, double difficulty) {
  return max(0.0, 10 * (empty - wrong) / empty + (difficulty - 1.5) * 0.25);
}

double wordleScore(
    bool won, int guesses, int invalidWords, double difficulty) {
  const int rows = 6;
  if (!won) return 0.0;

  // Fewer guesses, more points.
  final guessesUsed = guesses.clamp(1, rows);
  final base = ((rows - (guessesUsed - 1)) / rows) * 10.0;

  final invalidPenalty = invalidWords * 0.5;
  final difficultyBonus = (difficulty - 1.5).clamp(0.0, 2.0) * 0.2;

  var score = base - invalidPenalty + difficultyBonus;
  if (score.isNaN) score = 0.0;
  score = score.clamp(0.0, 10.0);
  return score;
}

double sortingScore({
  required int correct,
  required int errorsWhileExploring,
  required int errorsAfterLearning,
  required int errorsDuringRuleChange,
  required int ruleChanges,
  required int slowPenalties,
  required int deckLength,
  required int correctAnswersToChangeRule,
  required bool showHints,
  required double errorPenaltyWeight,
  required double slowPenaltyWeight,
  required double difficulty,
}) {
  final bool hiddenCriteria = !showHints;
  final totalAttemptsForAccuracy = hiddenCriteria
      ? max(1, correct + errorsAfterLearning)
      : max(1, deckLength - errorsDuringRuleChange);
  final accuracy = correct / totalAttemptsForAccuracy;
  final streakBonus = min(
    ruleChanges / (deckLength / correctAnswersToChangeRule + 0.01),
    1.0,
  );
  final normalizedDifficulty =
      (difficulty.clamp(0.0, 5.0) / 5.0).clamp(0.0, 1.0);
  final double searchPenaltyWeight =
      hiddenCriteria ? 0 : errorPenaltyWeight * 0.35;
  final double masteryPenaltyWeight =
      hiddenCriteria ? errorPenaltyWeight * 0.5 : errorPenaltyWeight;

  final effectiveExplorationErrors =
      max(0, errorsWhileExploring - errorsDuringRuleChange);
  final adjustedErrorPenalty =
      effectiveExplorationErrors * searchPenaltyWeight +
          errorsAfterLearning * masteryPenaltyWeight;
  final adjustedSlowPenalty = slowPenalties *
      slowPenaltyWeight *
      (1 - 0.25 * normalizedDifficulty);

  final masteryBonus = hiddenCriteria && errorsAfterLearning == 0 ? 0.6 : 0.0;

  final baseScore = (accuracy * 0.65 +
          streakBonus * 0.3 +
          normalizedDifficulty * 0.05) *
      10;
  final rawScore =
      baseScore - adjustedErrorPenalty - adjustedSlowPenalty + masteryBonus;
  return rawScore.clamp(0, 10);
}

double stroopScore(int errors, bool timedOut) {
  // Running out of time scores nothing; otherwise precision only.
  if (timedOut) {
    return 0;
  }
  final double precisionScore = (10 - (errors * 0.5)).clamp(0, 10);
  return precisionScore;
}
