import 'package:bitsxlamarato_frontend_2025/domain/scoring.dart';
import 'package:flutter_test/flutter_test.dart';

// The literals were worked out from the formulas the game screens had, not
// from the functions under test.
void main() {
  Matcher near(double value) => closeTo(value, 1e-5);

  test('memory', () {
    expect(memoryScore(0, 15), 10.0); // no moves
    expect(memoryScore(15, 15), 10.0);
    expect(memoryScore(20, 15), 8.4);
    expect(memoryScore(30, 15), 6.6);
    expect(memoryScore(45, 15), 5.2);
    expect(memoryScore(150, 15), 2.5);
  });

  test('sudoku', () {
    // A perfect game is above 10 from difficulty 1.5 up.
    expect(sudokuScore(40, 0, 1.5), 10.0);
    expect(sudokuScore(40, 0, 3.0), 10.375);
    expect(sudokuScore(40, 0, 4.5), 10.75);
    expect(sudokuScore(40, 10, 1.5), 7.5);
    expect(sudokuScore(40, 10, 3.0), 7.875);
    expect(sudokuScore(40, 81, 1.5), 0.0); // never negative
    expect(sudokuScore(40, 50, 4.5), 0.0);
  });

  test('wordle', () {
    expect(wordleScore(false, 6, 0, 4.5), 0.0);
    expect(wordleScore(true, 1, 0, 1.5), 10.0);
    expect(wordleScore(true, 0, 0, 1.5), 10.0); // counted as one guess
    expect(wordleScore(true, 1, 0, 3.0), 10.0); // capped
    expect(wordleScore(true, 3, 0, 1.5), near(6.666667));
    expect(wordleScore(true, 3, 0, 3.0), near(6.966667));
    expect(wordleScore(true, 3, 2, 1.5), near(5.666667));
    expect(wordleScore(true, 6, 0, 4.5), near(2.066667));
    expect(wordleScore(true, 6, 10, 1.5), 0.0);
  });

  group('sorting', () {
    double guided({
      int correct = 0,
      int exploring = 0,
      int after = 0,
      int duringChange = 0,
      int changes = 0,
      int deck = 18,
      int toChange = 4,
    }) =>
        sortingScore(
          correct: correct,
          errorsWhileExploring: exploring,
          errorsAfterLearning: after,
          errorsDuringRuleChange: duringChange,
          ruleChanges: changes,
          slowPenalties: 0,
          deckLength: deck,
          correctAnswersToChangeRule: toChange,
          showHints: true,
          errorPenaltyWeight: 0.3,
          slowPenaltyWeight: 0,
          difficulty: 1.5,
        );

    double timed({
      int correct = 0,
      int exploring = 0,
      int after = 0,
      int duringChange = 0,
      int changes = 0,
      int slow = 0,
    }) =>
        sortingScore(
          correct: correct,
          errorsWhileExploring: exploring,
          errorsAfterLearning: after,
          errorsDuringRuleChange: duringChange,
          ruleChanges: changes,
          slowPenalties: slow,
          deckLength: 28,
          correctAnswersToChangeRule: 4,
          showHints: false,
          errorPenaltyWeight: 0.5,
          slowPenaltyWeight: 0.4,
          difficulty: 4.8,
        );

    test('guided level', () {
      expect(guided(correct: 18, changes: 4), near(9.310754));
      expect(
        guided(
            correct: 14, exploring: 2, after: 1, duringChange: 1, changes: 3),
        near(7.093507),
      );
      expect(guided(exploring: 18), 0.0); // never negative
    });

    test('hidden rule', () {
      expect(
        sortingScore(
          correct: 18,
          errorsWhileExploring: 0,
          errorsAfterLearning: 0,
          errorsDuringRuleChange: 0,
          ruleChanges: 3,
          slowPenalties: 0,
          deckLength: 24,
          correctAnswersToChangeRule: 5,
          showHints: false,
          errorPenaltyWeight: 0.45,
          slowPenaltyWeight: 0,
          difficulty: 3,
        ),
        near(9.271102),
      );
      expect(
        timed(
            correct: 20,
            exploring: 5,
            after: 2,
            duringChange: 1,
            changes: 5,
            slow: 3),
        near(7.116890),
      );
      expect(timed(correct: 28, changes: 7), 10.0); // capped
    });

    test('division by zero', () {
      // No attempts: the divisor is held at 1.
      expect(timed(), near(1.08));
      expect(guided(deck: 0), near(0.15));
      // Every card lost to rule changes.
      expect(guided(duringChange: 18), near(0.15));
      // A rule that never changes: infinite divisor, no streak bonus.
      expect(guided(correct: 18, changes: 4, toChange: 0), near(6.65));
    });
  });

  test('stroop', () {
    expect(stroopScore(0, false), 10.0);
    expect(stroopScore(1, false), 9.5);
    expect(stroopScore(7, false), 6.5);
    expect(stroopScore(20, false), 0.0);
    expect(stroopScore(25, false), 0.0);
    expect(stroopScore(0, true), 0.0); // timeout
    expect(stroopScore(3, true), 0.0);
  });
}
