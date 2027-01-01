// Wordle: the three levels, their word lists and how a guess is marked.
import 'dart:convert';

import 'package:flutter/services.dart';

class WordleLevel {
  const WordleLevel({
    required this.title,
    required this.level,
    required this.difficulty,
    required this.words,
  });

  /// The title the activity id is looked up by.
  final String title;

  /// The level line of the header.
  final String level;
  final double difficulty;

  /// Asset with the words the secret is drawn from.
  final String words;
}

const _folder = 'lib/features/screens/activities/dictionary';

/// Every word a guess may be, besides those of the level. It keeps this
/// address: a page opened before a deploy still asks for it.
const wordleDictionary = '$_folder/words_sorted.json';

/// By the `level` of the route.
const wordleLevels = <String, WordleLevel>{
  'easy': WordleLevel(
    title: 'Wordle Fàcil',
    level: 'Nivell fàcil',
    difficulty: 1.5,
    words: '$_folder/easy_words.json',
  ),
  'med': WordleLevel(
    title: 'Wordle (mitjà)',
    level: 'Nivell mitjà',
    difficulty: 3.0,
    words: '$_folder/med_words.json',
  ),
  'hard': WordleLevel(
    title: 'Wordle (difícil)',
    level: 'Nivell difícil',
    difficulty: 4.5,
    words: '$_folder/hard_words.json',
  ),
};

/// The words of [asset] in capitals; none when it cannot be read.
Future<List<String>> loadWordList(String asset) async {
  try {
    // Not loadString: it decodes the dictionary in another isolate.
    final data = await rootBundle.load(asset);
    final words = json.decode(utf8.decode(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)));
    return [for (final word in words as List) '$word'.toUpperCase()];
  } catch (_) {
    return const [];
  }
}

/// How a letter of a guess did; a later value is better.
enum LetterMark { absent, present, correct }

/// Marks [guess] against [secret]. A letter is marked at most as often as the
/// secret has it, the right places first.
List<LetterMark> markGuess(String guess, String secret) {
  final marks = List.filled(guess.length, LetterMark.absent);
  final left = <String, int>{};
  for (var i = 0; i < secret.length; i++) {
    if (guess[i] == secret[i]) {
      marks[i] = LetterMark.correct;
    } else {
      left[secret[i]] = (left[secret[i]] ?? 0) + 1;
    }
  }
  for (var i = 0; i < guess.length; i++) {
    final count = left[guess[i]] ?? 0;
    if (marks[i] != LetterMark.correct && count > 0) {
      marks[i] = LetterMark.present;
      left[guess[i]] = count - 1;
    }
  }
  return marks;
}
