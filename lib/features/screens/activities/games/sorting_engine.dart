// The rules of the card sorting game, without a screen.
import 'dart:math';

import '../../../../demo/clock.dart' as app_clock;
import '../../../../domain/scoring.dart';
import 'game_clock.dart';

/// The three variants of the backend, by the key of their level.
const sortingEntries = {
  'guided': (id: 'ed1f215e-69e8-48cb-bcf8-6eed7e1052e0', difficulty: 1.5),
  'std': (id: '963361f5-7ea8-45e4-ace7-b9d6bb567998', difficulty: 3.0),
  'flex': (id: '1083340c-2a65-4a35-b292-c0f92829006d', difficulty: 4.8),
};

class SortingConfig {
  const SortingConfig({
    required this.level,
    required this.showHints,
    required this.warnBeforeRuleChange,
    required this.resetRuleOnError,
    required this.penalizeSlowResponses,
    required this.slowThreshold,
    required this.slowPenaltyWeight,
    required this.errorPenaltyWeight,
    required this.difficulty,
    required this.totalTimeLimit,
    required this.deckSize,
    required this.correctAnswersToChangeRule,
  });

  /// A known [id] has its own difficulty; else [difficulty] decides.
  factory SortingConfig.resolve(String id, double difficulty) {
    for (final entry in sortingEntries.values) {
      if (entry.id == id) difficulty = entry.difficulty;
    }
    if (difficulty <= 2) {
      return SortingConfig(
        level: 'guided',
        showHints: true,
        warnBeforeRuleChange: true,
        resetRuleOnError: false,
        penalizeSlowResponses: false,
        slowThreshold: const Duration(seconds: 6),
        slowPenaltyWeight: 0,
        errorPenaltyWeight: 0.3,
        difficulty: difficulty,
        totalTimeLimit: null,
        deckSize: 18,
        correctAnswersToChangeRule: 4,
      );
    } else if (difficulty < 4) {
      return SortingConfig(
        level: 'std',
        showHints: false,
        warnBeforeRuleChange: false,
        resetRuleOnError: false,
        penalizeSlowResponses: false,
        slowThreshold: const Duration(seconds: 5),
        slowPenaltyWeight: 0,
        errorPenaltyWeight: 0.45,
        difficulty: difficulty,
        totalTimeLimit: null,
        deckSize: 24,
        correctAnswersToChangeRule: 5,
      );
    }
    return SortingConfig(
      level: 'flex',
      showHints: false,
      warnBeforeRuleChange: false,
      resetRuleOnError: false,
      penalizeSlowResponses: true,
      slowThreshold: const Duration(seconds: 3),
      slowPenaltyWeight: 0.4,
      errorPenaltyWeight: 0.5,
      difficulty: difficulty,
      totalTimeLimit: const Duration(minutes: 2),
      deckSize: 28,
      correctAnswersToChangeRule: 4,
    );
  }

  /// `guided`, `std` or `flex`: the key of the level's name.
  final String level;
  final bool showHints;
  final bool warnBeforeRuleChange;
  final bool resetRuleOnError;
  final bool penalizeSlowResponses;
  final Duration slowThreshold;
  final double slowPenaltyWeight;
  final double errorPenaltyWeight;
  final double difficulty;
  final Duration? totalTimeLimit;
  final int deckSize;
  final int correctAnswersToChangeRule;
}

enum SortingRule {
  color('Color'),
  shape('Forma'),
  number('Nombre');

  const SortingRule(this.label);

  final String label;
}

const sortingColors = ['Vermell', 'Turquesa', 'Blau', 'Groc'];
const sortingShapes = ['Triangle', 'Quadrat', 'Cercle', 'Estrella'];

class SortingCard {
  const SortingCard({
    required this.id,
    required this.color,
    required this.shape,
    required this.count,
  });

  final String id;

  /// One of [sortingColors].
  final String color;

  /// One of [sortingShapes].
  final String shape;
  final int count;
}

/// The four cards a card is sorted under.
const sortingReferences = [
  SortingCard(
      id: 'ref_red_triangle_1',
      color: 'Vermell',
      shape: 'Triangle',
      count: 1),
  SortingCard(
      id: 'ref_teal_square_2', color: 'Turquesa', shape: 'Quadrat', count: 2),
  SortingCard(
      id: 'ref_blue_circle_3', color: 'Blau', shape: 'Cercle', count: 3),
  SortingCard(
      id: 'ref_yellow_star_4', color: 'Groc', shape: 'Estrella', count: 4),
];

class SortingAttempt {
  const SortingAttempt({
    required this.card,
    required this.isCorrect,
    required this.ruleEvaluated,
    required this.reactionTime,
    required this.wasSlow,
  });

  final SortingCard card;
  final bool isCorrect;
  final SortingRule? ruleEvaluated;
  final Duration reactionTime;
  final bool wasSlow;
}

bool sortingMatches(SortingCard card, SortingCard reference, SortingRule rule) =>
    switch (rule) {
      SortingRule.color => card.color == reference.color,
      SortingRule.shape => card.shape == reference.shape,
      SortingRule.number => card.count == reference.count,
    };

/// What the page has to tell the player.
enum SortingEvent {
  /// The rule changed and the player sees it: [SortingEngine.currentRule].
  ruleHint,

  /// The next hit changes the rule.
  changeWarning,

  /// The deck is used up or the time is over.
  finished,
}

/// One game. [clock] is the only source of time: holding it (a dialog over the
/// game) stops the play time and the reaction time alike.
class SortingEngine {
  SortingEngine({
    required String id,
    required double difficulty,
    Random? random,
    DateTime Function() now = app_clock.now,
    Duration start = Duration.zero,
    this.onEvent,
  })  : config = SortingConfig.resolve(id, difficulty),
        _random = random ?? Random(),
        clock = GameClock(now: now, start: start) {
    _bootstrap();
    clock.addListener(tick);
  }

  final SortingConfig config;
  final Random _random;
  final GameClock clock;
  final void Function(SortingEvent)? onEvent;

  late List<SortingCard> deck;
  late SortingRule currentRule;
  late SortingCard currentCard;
  int currentIndex = 0;

  int correct = 0;
  int errors = 0;
  int errorsWhileExploring = 0;
  int errorsAfterLearning = 0;
  int errorsDuringRuleChange = 0;
  int ruleChanges = 0;
  int slowPenalties = 0;
  int streak = 0;
  bool ruleLearned = false;
  bool _postChangeGrace = false;
  bool _hasWarnedAboutChange = false;
  bool started = false;
  bool finished = false;
  bool timedOut = false;

  /// The last five answers, the latest first.
  final List<SortingAttempt> recentAttempts = [];

  /// When [currentCard] was shown, on [clock].
  Duration _shownAt = Duration.zero;

  /// How long the current card has been in front of the player.
  Duration get reaction => clock.elapsed - _shownAt;

  double get score => sortingScore(
        correct: correct,
        errorsWhileExploring: errorsWhileExploring,
        errorsAfterLearning: errorsAfterLearning,
        errorsDuringRuleChange: errorsDuringRuleChange,
        ruleChanges: ruleChanges,
        slowPenalties: slowPenalties,
        deckLength: deck.length,
        correctAnswersToChangeRule: config.correctAnswersToChangeRule,
        showHints: config.showHints,
        errorPenaltyWeight: config.errorPenaltyWeight,
        slowPenaltyWeight: config.slowPenaltyWeight,
        difficulty: config.difficulty,
      );

  void _bootstrap() {
    deck = _buildDeck();
    currentIndex = 0;
    currentCard = deck.first;
    correct = 0;
    errors = 0;
    errorsWhileExploring = 0;
    errorsAfterLearning = 0;
    errorsDuringRuleChange = 0;
    ruleChanges = 0;
    streak = 0;
    slowPenalties = 0;
    ruleLearned = false;
    _postChangeGrace = false;
    finished = false;
    timedOut = false;
    _hasWarnedAboutChange = false;
    recentAttempts.clear();

    currentRule =
        SortingRule.values[_random.nextInt(SortingRule.values.length)];
    started = false;
  }

  /// A new deck and rule, waiting for [start].
  void reset() {
    clock
      ..restart()
      ..stop();
    _shownAt = Duration.zero;
    _bootstrap();
  }

  void start() {
    if (started) return;
    started = true;
    _shownAt = Duration.zero;
    clock.restart();
  }

  void pause() => clock.held = true;

  void resume() => clock.held = false;

  /// Ends a game with a time limit. Runs on every tick of [clock].
  void tick() {
    final limit = config.totalTimeLimit;
    if (!started || finished || limit == null || clock.elapsed < limit) return;
    timedOut = true;
    _finish();
  }

  List<SortingCard> _buildDeck() {
    final cards = <SortingCard>[];
    for (final color in sortingColors) {
      for (final shape in sortingShapes) {
        for (var count = 1; count <= 4; count++) {
          cards.add(SortingCard(
            id: 'card_${color}_${shape}_${count}_${cards.length}',
            color: color,
            shape: shape,
            count: count,
          ));
        }
      }
    }
    cards.shuffle(_random);
    return cards.take(config.deckSize).toList();
  }

  /// The player puts the card under the reference card [targetIndex].
  void select(int targetIndex) {
    if (!started || finished) return;
    if (targetIndex < 0 || targetIndex >= sortingReferences.length) return;

    final target = sortingReferences[targetIndex];
    final card = currentCard;
    final reaction = this.reaction;
    _shownAt = clock.elapsed;

    final isCorrect = sortingMatches(card, target, currentRule);
    final slowResponse =
        config.penalizeSlowResponses && reaction > config.slowThreshold;

    recentAttempts.insert(
      0,
      SortingAttempt(
        card: card,
        isCorrect: isCorrect,
        ruleEvaluated: config.showHints ? currentRule : null,
        reactionTime: reaction,
        wasSlow: slowResponse,
      ),
    );
    if (recentAttempts.length > 5) recentAttempts.removeLast();

    if (isCorrect) {
      correct += 1;
      streak += 1;
      ruleLearned = true;
      if (config.warnBeforeRuleChange &&
          !_hasWarnedAboutChange &&
          streak == config.correctAnswersToChangeRule - 1) {
        _hasWarnedAboutChange = true;
        onEvent?.call(SortingEvent.changeWarning);
      }
    } else {
      errors += 1;
      streak = 0;
      if (_postChangeGrace) {
        errorsDuringRuleChange += 1;
      } else if (ruleLearned) {
        errorsAfterLearning += 1;
      } else {
        errorsWhileExploring += 1;
      }
      _hasWarnedAboutChange = false;
      if (config.resetRuleOnError) _changeRule(forceRandom: true);
    }

    if (slowResponse) slowPenalties += 1;

    if (isCorrect &&
        streak >= config.correctAnswersToChangeRule &&
        !timedOut) {
      _changeRule();
    }

    _advanceDeck();
    // Moved as it was: this also clears the grace [_changeRule] has just set,
    // so [errorsDuringRuleChange] never rises.
    _postChangeGrace = false;
  }

  void _advanceDeck() {
    currentIndex += 1;
    if (currentIndex >= deck.length) {
      _finish();
      return;
    }
    currentCard = deck[currentIndex];
  }

  void _changeRule({bool forceRandom = false}) {
    final availableRules = SortingRule.values
        .where((rule) => forceRandom ? true : rule != currentRule)
        .toList();
    availableRules.shuffle(_random);
    currentRule = availableRules.first;
    ruleChanges += 1;
    streak = 0;
    _hasWarnedAboutChange = false;
    ruleLearned = false;
    _postChangeGrace = true;
    if (config.showHints) onEvent?.call(SortingEvent.ruleHint);
  }

  void _finish() {
    if (finished) return;
    finished = true;
    clock.stop();
    onEvent?.call(SortingEvent.finished);
  }

  /// Puts the game into a given moment, for the QA pictures. The time played
  /// is the constructor's `start`.
  void seed({
    required List<SortingCard> deck,
    required int cardIndex,
    required SortingRule rule,
    required int correct,
    required int errors,
    required int ruleChanges,
    required int streak,
    int slowPenalties = 0,
    List<bool> recent = const [],
    Duration reaction = Duration.zero,
    bool finished = false,
    bool timedOut = false,
  }) {
    this.deck = deck;
    currentIndex = cardIndex;
    currentCard = deck[cardIndex];
    currentRule = rule;
    this.correct = correct;
    this.errors = errors;
    errorsAfterLearning = errors;
    this.ruleChanges = ruleChanges;
    this.streak = streak;
    this.slowPenalties = slowPenalties;
    ruleLearned = correct > 0;
    recentAttempts
      ..clear()
      ..addAll([
        for (final hit in recent)
          SortingAttempt(
            card: currentCard,
            isCorrect: hit,
            ruleEvaluated: config.showHints ? rule : null,
            reactionTime: reaction,
            wasSlow: false,
          ),
      ]);
    _shownAt = clock.elapsed - reaction;
    started = true;
    this.finished = finished;
    this.timedOut = timedOut;
    if (!finished) clock.start();
  }

  void dispose() => clock.dispose();
}
