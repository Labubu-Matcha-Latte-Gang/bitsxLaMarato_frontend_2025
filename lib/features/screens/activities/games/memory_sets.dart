// The two card sets of the memory game.
import '../../../../widgets/card_fan.dart';

/// One memory game: its title, the back of its cards and their faces.
class MemorySet {
  const MemorySet(
      {required this.title, required this.back, required this.cards});

  /// Shown in the header; the activity is also looked up by it.
  final String title;

  /// One of [cardBacks].
  final String back;

  /// Names of [cardNames], one for each pair.
  final List<String> cards;
}

// [cardNames] lists the 15 animals first, then the 15 monuments.
final memoryAnimals = MemorySet(
  title: 'Memory Animals',
  back: 'reverso-animales',
  cards: List.unmodifiable(cardNames.keys.take(15)),
);

final memoryMonuments = MemorySet(
  title: 'Memory Monuments',
  back: 'reverso',
  cards: List.unmodifiable(cardNames.keys.skip(15)),
);
