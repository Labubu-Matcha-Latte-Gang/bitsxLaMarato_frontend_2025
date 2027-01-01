import 'dart:math';

import 'package:bitsxlamarato_frontend_2025/domain/scoring.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/sorting_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime time;
  late List<SortingEvent> events;

  setUp(() {
    time = DateTime(2025, 12, 22, 12);
    events = [];
  });

  void wait(int ms) => time = time.add(Duration(milliseconds: ms));

  SortingEngine engine(String level, {int seed = 1, bool start = true}) {
    final entry = sortingEntries[level]!;
    final engine = SortingEngine(
      id: entry.id,
      difficulty: entry.difficulty,
      random: Random(seed),
      now: () => time,
      onEvent: events.add,
    );
    addTearDown(engine.dispose);
    if (start) engine.start();
    return engine;
  }

  int right(SortingEngine e) => sortingReferences.indexWhere(
      (r) => sortingMatches(e.currentCard, r, e.currentRule));
  void hit(SortingEngine e) => e.select(right(e));
  void miss(SortingEngine e) {
    // A reference that matches by no rule of the current one.
    e.select((right(e) + 1) % 4);
  }

  test('decks of 18, 24 and 28 different cards', () {
    for (final (level, size) in [('guided', 18), ('std', 24), ('flex', 28)]) {
      final e = engine(level);
      expect(e.config.level, level);
      expect(e.deck, hasLength(size));
      expect({for (final c in e.deck) '${c.color}${c.shape}${c.count}'},
          hasLength(size));
    }
  });

  test('an unknown id falls back by difficulty, a known id keeps its own', () {
    for (final (difficulty, level) in [
      (0.0, 'guided'),
      (2.0, 'guided'),
      (2.1, 'std'),
      (3.9, 'std'),
      (4.0, 'flex'),
    ]) {
      final config = SortingConfig.resolve('unknown', difficulty);
      expect(config.level, level, reason: '$difficulty');
      expect(config.difficulty, difficulty);
    }
    final known = SortingConfig.resolve(sortingEntries['flex']!.id, 1);
    expect((known.level, known.difficulty), ('flex', 4.8));
  });

  test('nothing counts before the start or outside the four cards', () {
    final e = engine('guided', start: false)..select(0);
    expect((e.currentIndex, e.errors, e.correct), (0, 0, 0));
    e
      ..start()
      ..select(-1)
      ..select(4);
    expect((e.currentIndex, e.errors, e.correct), (0, 0, 0));
  });

  test('the rule changes after 4 or 5 hits; only guided warns and hints', () {
    for (final (level, streak) in [('guided', 4), ('std', 5), ('flex', 4)]) {
      events.clear();
      final e = engine(level);
      final first = e.currentRule;
      for (var i = 0; i < streak - 1; i++) {
        hit(e);
      }
      expect(e.currentRule, first, reason: level);
      expect(events,
          level == 'guided' ? [SortingEvent.changeWarning] : isEmpty);
      hit(e);
      expect(e.currentRule, isNot(first), reason: level);
      expect((e.ruleChanges, e.streak, e.ruleLearned), (1, 0, false));
      expect(
          events,
          level == 'guided'
              ? [SortingEvent.changeWarning, SortingEvent.ruleHint]
              : isEmpty);
    }
  });

  test('a miss breaks the streak and the warning comes again', () {
    final e = engine('guided');
    hit(e);
    hit(e);
    hit(e);
    miss(e);
    expect((e.streak, e.errors, e.ruleChanges), (0, 1, 0));
    hit(e);
    hit(e);
    hit(e);
    expect(events, [SortingEvent.changeWarning, SortingEvent.changeWarning]);
  });

  test('every counter', () {
    final e = engine('std');
    miss(e);
    expect((e.errorsWhileExploring, e.errorsAfterLearning), (1, 0));
    hit(e);
    miss(e);
    expect((e.errorsWhileExploring, e.errorsAfterLearning), (1, 1));
    expect((e.correct, e.errors, e.streak, e.currentIndex), (1, 2, 0, 3));
    expect(e.ruleLearned, isTrue);
    for (var i = 0; i < 4; i++) {
      hit(e);
    }
    expect(e.recentAttempts, hasLength(5));
    expect(e.recentAttempts.map((a) => a.isCorrect),
        [true, true, true, true, false]);
    expect(e.recentAttempts.first.ruleEvaluated, isNull);
    expect(e.currentCard, e.deck[7]);
  });

  test('an error right after a rule change counts as exploring', () {
    final e = engine('guided');
    for (var i = 0; i < 4; i++) {
      hit(e);
    }
    expect(e.ruleChanges, 1);
    miss(e);
    // As the old page: the counter of such errors never rises.
    expect(e.errorsDuringRuleChange, 0);
    expect(e.errorsWhileExploring, 1);
  });

  test('slow answers count only in the third level, over 3 s', () {
    for (final (level, slow) in [('guided', 0), ('std', 0), ('flex', 1)]) {
      final e = engine(level);
      wait(3000);
      hit(e);
      expect(e.slowPenalties, 0);
      wait(3001);
      hit(e);
      expect(e.slowPenalties, slow, reason: level);
      expect(e.recentAttempts.first.wasSlow, slow == 1);
      expect(e.recentAttempts.first.reactionTime,
          const Duration(milliseconds: 3001));
      wait(7000);
      hit(e);
      expect(e.slowPenalties, slow * 2, reason: level);
    }
  });

  test('120 s end the third level only', () {
    for (final level in ['guided', 'std', 'flex']) {
      events.clear();
      final e = engine(level);
      wait(119999);
      e.tick();
      expect(e.finished, isFalse);
      wait(1);
      e.tick();
      expect((e.finished, e.timedOut), (level == 'flex', level == 'flex'));
      expect(events, level == 'flex' ? [SortingEvent.finished] : isEmpty);
      e.tick();
      hit(e);
      expect(events.length, level == 'flex' ? 1 : 0);
      expect(e.currentIndex, level == 'flex' ? 0 : 1);
    }
  });

  test('the deck ends the game and the time stands', () {
    final e = engine('guided');
    while (!e.finished) {
      wait(1000);
      hit(e);
    }
    expect((e.currentIndex, e.correct, e.timedOut), (18, 18, false));
    expect(events.where((v) => v == SortingEvent.finished), hasLength(1));
    wait(5000);
    expect(e.clock.elapsed, const Duration(seconds: 18));
  });

  test('the score is sortingScore with the counters', () {
    for (final level in ['guided', 'std', 'flex']) {
      final e = engine(level);
      for (var i = 0; i < 10; i++) {
        wait(i.isEven ? 500 : 4000);
        i % 3 == 0 ? miss(e) : hit(e);
      }
      expect(
          e.score,
          sortingScore(
            correct: e.correct,
            errorsWhileExploring: e.errorsWhileExploring,
            errorsAfterLearning: e.errorsAfterLearning,
            errorsDuringRuleChange: e.errorsDuringRuleChange,
            ruleChanges: e.ruleChanges,
            slowPenalties: e.slowPenalties,
            deckLength: e.deck.length,
            correctAnswersToChangeRule: e.config.correctAnswersToChangeRule,
            showHints: e.config.showHints,
            errorPenaltyWeight: e.config.errorPenaltyWeight,
            slowPenaltyWeight: e.config.slowPenaltyWeight,
            difficulty: e.config.difficulty,
          ));
    }
  });

  test('paused time is neither played nor reaction', () {
    final e = engine('flex');
    wait(1000);
    e.pause();
    wait(600000);
    e.tick();
    expect(e.finished, isFalse);
    e.resume();
    wait(1500);
    expect(e.clock.elapsed, const Duration(milliseconds: 2500));
    expect(e.reaction, const Duration(milliseconds: 2500));
    hit(e);
    expect(e.slowPenalties, 0);
    expect(e.reaction, Duration.zero);
  });

  test('a reset gives a fresh game that waits for its start', () {
    final e = engine('guided');
    wait(2000);
    miss(e);
    e.reset();
    expect((e.started, e.errors, e.currentIndex), (false, 0, 0));
    expect(e.recentAttempts, isEmpty);
    wait(9000);
    expect(e.clock.elapsed, Duration.zero);
    e.start();
    wait(1000);
    expect(e.clock.elapsed, const Duration(seconds: 1));
    expect(e.reaction, const Duration(seconds: 1));
  });

  test('the same seed gives the same game', () {
    final a = engine('std', seed: 7), b = engine('std', seed: 7);
    expect(a.deck.map((c) => c.id), b.deck.map((c) => c.id));
    expect(a.currentRule, b.currentRule);
  });
}
