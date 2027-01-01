/// Registry of games and cognitive tests mapped from API titles and IDs to
/// routes, categories, picture keys and catalogue wording (Plan 3.8, D804, D842).
library;

import '../models/activity_models.dart';

/// Display names for the three WCST / Sorting levels (D842; sorting.dart:1886-1902).
const Map<String, String> sortingNames = {
  'guided': 'WCST: Iniciació Guiada',
  'std': 'WCST: Pràctica Estàndard',
  'flex': 'WCST: Desafiament de Flexibilitat',
};

class ActivityEntry {
  const ActivityEntry({
    required this.displayName,
    required this.description,
    required this.category,
    required this.pictureKey,
    required this.difficulty,
    this.route,
    this.isTest = false,
    this.available = true,
  });

  final String displayName;
  final String description;
  final String category;
  final String pictureKey;
  final double difficulty;
  final String? route;
  final bool isTest;
  final bool available;
}

const _memoryAnimals = ActivityEntry(
  displayName: 'Memory Animals',
  description: 'Troba les parelles d’animals girant les cartes.',
  category: 'Memòria',
  pictureKey: 'memory_animals',
  difficulty: 2.0,
  route: '/activities/memory-animals',
);

const _memoryMonuments = ActivityEntry(
  displayName: 'Memory Monuments',
  description: 'Troba les parelles de monuments històrics.',
  category: 'Memòria',
  pictureKey: 'memory_monuments',
  difficulty: 3.0,
  route: '/activities/memory-monuments',
);

const _wordleEasy = ActivityEntry(
  displayName: 'Wordle Fàcil',
  description: 'Endevina la paraula de 5 lletres en 6 intents.',
  category: 'Paraules',
  pictureKey: 'wordle_easy',
  difficulty: 1.0,
  route: '/activities/wordle?level=easy',
);

const _wordleMed = ActivityEntry(
  displayName: 'Wordle (mitjà)',
  description: 'Endevina la paraula de 5 lletres en 6 intents.',
  category: 'Paraules',
  pictureKey: 'wordle_med',
  difficulty: 3.0,
  route: '/activities/wordle?level=med',
);

const _wordleHard = ActivityEntry(
  displayName: 'Wordle (difícil)',
  description: 'Endevina la paraula de 5 lletres en 6 intents.',
  category: 'Paraules',
  pictureKey: 'wordle_hard',
  difficulty: 5.0,
  route: '/activities/wordle?level=hard',
);

const _sortingList = ActivityEntry(
  displayName: 'Sorting',
  description: 'Ordena les cartes seguint patrons lògics.',
  category: 'Lògica',
  pictureKey: 'sorting_guided',
  difficulty: 2.0,
  route: '/activities/sorting?level=guided',
);

final ActivityEntry _wcstGuided = ActivityEntry(
  displayName: sortingNames['guided']!,
  description: 'Ordena les cartes seguint patrons lògics.',
  category: 'Lògica',
  pictureKey: 'sorting_guided',
  difficulty: 1.5,
  route: '/activities/sorting?level=guided',
);

final ActivityEntry _wcstStd = ActivityEntry(
  displayName: sortingNames['std']!,
  description: 'Dedueix la regla amb els encerts i els errors. 24 cartes.',
  category: 'Lògica',
  pictureKey: 'sorting_std',
  difficulty: 3.0,
  route: '/activities/sorting?level=std',
);

final ActivityEntry _wcstFlex = ActivityEntry(
  displayName: sortingNames['flex']!,
  description: 'La regla canvia sovint i tens 2 minuts. 28 cartes.',
  category: 'Lògica',
  pictureKey: 'sorting_flex',
  difficulty: 4.8,
  route: '/activities/sorting?level=flex',
);

const _sudokuEasy = ActivityEntry(
  displayName: 'Sudoku (fàcil)',
  description: 'Resol el trencaclosques numèric 9x9.',
  category: 'Lògica',
  pictureKey: 'sudoku_easy',
  difficulty: 1.0,
  route: '/activities/sudoku?level=easy',
);

const _sudokuMed = ActivityEntry(
  displayName: 'Sudoku (mitjà)',
  description: 'Resol el trencaclosques numèric 9x9.',
  category: 'Lògica',
  pictureKey: 'sudoku_med',
  difficulty: 3.0,
  route: '/activities/sudoku?level=med',
);

const _sudokuHard = ActivityEntry(
  displayName: 'Sudoku (difícil)',
  description: 'Resol el trencaclosques numèric 9x9.',
  category: 'Lògica',
  pictureKey: 'sudoku_hard',
  difficulty: 5.0,
  route: '/activities/sudoku?level=hard',
);

const _stroop = ActivityEntry(
  displayName: 'Stroop Test',
  description: 'Test d’interferència de colors per avaluar la concentració.',
  category: 'Concentració',
  pictureKey: 'stroop',
  difficulty: 3.0,
  route: '/tests/stroop',
  isTest: true,
);

const _memSeq = ActivityEntry(
  displayName: 'Memoritzar seqüències',
  description: 'Recorda l’ordre dels colors que apareixen a la pantalla.',
  category: 'Concentració',
  pictureKey: 'memoritzar_sequencies',
  difficulty: 2.0,
  isTest: true,
  available: false,
);

const _quickSum = ActivityEntry(
  displayName: 'Suma ràpida',
  description: 'Respon sumes senzilles en menys de 5 segons.',
  category: 'Velocitat',
  pictureKey: 'suma_rapida',
  difficulty: 2.0,
  isTest: true,
  available: false,
);

const _altFluency = ActivityEntry(
  displayName: 'Fluïdesa alternant',
  description:
      'Digues en veu alta un animal i una fruita, per torns, durant un minut.',
  category: 'Paraules',
  pictureKey: 'fluidesa_alternant',
  difficulty: 3.0,
  isTest: true,
  available: false,
);

const _oddOne = ActivityEntry(
  displayName: 'Troba l’intrús',
  description: 'Toca la figura que és diferent de les altres.',
  category: 'Concentració',
  pictureKey: 'troba_intrus',
  difficulty: 2.0,
  isTest: true,
  available: false,
);

const _planRoute = ActivityEntry(
  displayName: 'Planifica la ruta',
  description: 'Troba el camí més curt que passa per tots els punts.',
  category: 'Planificació',
  pictureKey: 'planifica_ruta',
  difficulty: 3.0,
  isTest: true,
  available: false,
);

/// All canonical entries in the registry (including all three Sorting levels).
final List<ActivityEntry> allRegisteredActivities = List.unmodifiable([
  _memoryAnimals,
  _memoryMonuments,
  _wordleEasy,
  _wordleMed,
  _wordleHard,
  _sortingList,
  _wcstGuided,
  _wcstStd,
  _wcstFlex,
  _sudokuEasy,
  _sudokuMed,
  _sudokuHard,
  _stroop,
  _memSeq,
  _quickSum,
  _altFluency,
  _oddOne,
  _planRoute,
]);

/// Folds accents, case, punctuation wrappers and `wcst:` / `test -` prefixes
/// for lookup only; never used for display.
String foldActivityTitle(String title) {
  const from = 'àáâäèéêëìíîïòóôöùúûüçñ·’()';
  const to = 'aaaaeeeeiiiioooouuuucn \'  ';
  final lower = title.toLowerCase();
  final buf = StringBuffer();
  for (final code in lower.runes) {
    final ch = String.fromCharCode(code);
    final idx = from.indexOf(ch);
    buf.write(idx >= 0 ? to[idx] : ch);
  }
  var s = buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  if (s.startsWith('activitat - ')) s = s.substring(12).trim();
  if (s.startsWith('wcst:')) {
    s = s.substring(5).trim();
  } else if (s.startsWith('test -')) {
    s = s.substring(6).trim();
  }
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

final Map<String, ActivityEntry> _byFoldedTitle = {
  'memory animals': _memoryAnimals,
  'memory dels animals': _memoryAnimals,
  'memory monuments': _memoryMonuments,
  'memory dels monuments': _memoryMonuments,
  'wordle facil': _wordleEasy,
  'wordle mitja': _wordleMed,
  'wordle dificil': _wordleHard,
  'sorting': _sortingList,
  'iniciacio guiada': _wcstGuided,
  'practica estandard': _wcstStd,
  'desafiament de flexibilitat': _wcstFlex,
  'sudoku facil': _sudokuEasy,
  'sudoku mitja': _sudokuMed,
  'sudoku dificil': _sudokuHard,
  'stroop test': _stroop,
  'test de stroop': _stroop,
  'stroop': _stroop,
  'memoritzar sequencies': _memSeq,
  'suma rapida': _quickSum,
  'fluidesa alternant': _altFluency,
  "troba l'intrus": _oddOne,
  'troba lintrus': _oddOne,
  'planifica la ruta': _planRoute,
};

final Map<String, ActivityEntry> _byId = {
  'ed1f215e-69e8-48cb-bcf8-6eed7e1052e0': _wcstGuided,
  '963361f5-7ea8-45e4-ace7-b9d6bb567998': _wcstStd,
  '1083340c-2a65-4a35-b292-c0f92829006d': _wcstFlex,
  'dacad4aa-fedd-420a-b381-b1f78877f22e': _stroop,
};

/// Finds a registry entry by [title] first (so "Sorting" stays "Sorting" even
/// though it shares its ID with guided WCST), then falls back to [id].
ActivityEntry? lookupActivity(String title, {String? id}) {
  final folded = foldActivityTitle(title);
  if (folded.isNotEmpty) {
    final byTitle = _byFoldedTitle[folded];
    if (byTitle != null) return byTitle;
  }
  if (id != null && id.isNotEmpty) {
    return _byId[id];
  }
  return null;
}

/// The game [activity] opens, or null when there is none. Titles the registry
/// does not know open by the words in them, as the previous version did.
String? activityRoute(Activity activity) {
  final entry = lookupActivity(activity.title, id: activity.id);
  if (entry != null) return entry.route;

  final type = activity.activityType.toLowerCase();
  final title = activity.title.toLowerCase();
  bool has(String word) => type.contains(word) || title.contains(word);
  String? levelled(String game) {
    final level = title.contains('fàcil')
        ? 'easy'
        : title.contains('mitjà')
            ? 'med'
            : title.contains('difícil')
                ? 'hard'
                : null;
    return level == null ? null : '/activities/$game?level=$level';
  }

  if (has('stroop')) return _stroop.route;
  if (has('sudoku')) return levelled('sudoku');
  if (has('wordle')) return levelled('wordle');
  if (has('memory')) {
    return title.contains('monument') && !title.contains('animal')
        ? _memoryMonuments.route
        : _memoryAnimals.route;
  }
  if (type.contains('sorting')) {
    return activity.difficulty <= 2
        ? _wcstGuided.route
        : activity.difficulty < 4
            ? _wcstStd.route
            : _wcstFlex.route;
  }
  return null;
}

/// Resolves description: non-empty API text wins over the catalogue fallback.
String resolveActivityDescription(Activity activity) {
  final apiDesc = activity.description.trim();
  if (apiDesc.isNotEmpty) return activity.description;
  return lookupActivity(activity.title, id: activity.id)?.description ?? '';
}

/// Resolves display title: known entries use registry wording, unknown stay as sent.
String resolveActivityTitle(Activity activity) =>
    lookupActivity(activity.title, id: activity.id)?.displayName ??
    activity.title;
