import 'package:bitsxlamarato_frontend_2025/domain/activity_registry.dart';
import 'package:bitsxlamarato_frontend_2025/models/activity_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all catalogue games and tests resolve with design wording and routes', () {
    const expectedGames = {
      'Memory Animals': ('Memòria', '/activities/memory-animals', true),
      'Memory Monuments': ('Memòria', '/activities/memory-monuments', true),
      'Wordle Fàcil': ('Paraules', '/activities/wordle?level=easy', true),
      'Wordle (mitjà)': ('Paraules', '/activities/wordle?level=med', true),
      'Wordle (difícil)': ('Paraules', '/activities/wordle?level=hard', true),
      'Sorting': ('Lògica', '/activities/sorting?level=guided', true),
      'WCST: Pràctica Estàndard': ('Lògica', '/activities/sorting?level=std', true),
      'WCST: Desafiament de Flexibilitat': (
        'Lògica',
        '/activities/sorting?level=flex',
        true,
      ),
      'Sudoku (fàcil)': ('Lògica', '/activities/sudoku?level=easy', true),
      'Sudoku (mitjà)': ('Lògica', '/activities/sudoku?level=med', true),
      'Sudoku (difícil)': ('Lògica', '/activities/sudoku?level=hard', true),
      'Stroop Test': ('Concentració', '/tests/stroop', true),
      'Memoritzar seqüències': ('Concentració', null, false),
      'Suma ràpida': ('Velocitat', null, false),
      'Fluïdesa alternant': ('Paraules', null, false),
      'Troba l’intrús': ('Concentració', null, false),
      'Planifica la ruta': ('Planificació', null, false),
    };

    for (final entry in expectedGames.entries) {
      final meta = lookupActivity(entry.key);
      expect(meta, isNotNull, reason: entry.key);
      expect(meta!.displayName, entry.key);
      expect(meta.category, entry.value.$1, reason: entry.key);
      expect(meta.route, entry.value.$2, reason: entry.key);
      expect(meta.available, entry.value.$3, reason: entry.key);
      expect(meta.description, isNotEmpty, reason: entry.key);
    }
  });

  test('WCST sorting levels resolve to their routes with sortingNames and no other entry has WCST', () {
    expect(sortingNames, {
      'guided': 'WCST: Iniciació Guiada',
      'std': 'WCST: Pràctica Estàndard',
      'flex': 'WCST: Desafiament de Flexibilitat',
    });

    final guided = lookupActivity('WCST: Iniciació Guiada');
    final std = lookupActivity('WCST: Pràctica Estàndard');
    final flex = lookupActivity('WCST: Desafiament de Flexibilitat');
    expect(guided?.route, '/activities/sorting?level=guided');
    expect(guided?.displayName, sortingNames['guided']);
    expect(std?.route, '/activities/sorting?level=std');
    expect(std?.displayName, sortingNames['std']);
    expect(flex?.route, '/activities/sorting?level=flex');
    expect(flex?.displayName, sortingNames['flex']);

    // Shared ID falls back to guided level, while "Sorting" title keeps its name.
    final sortingByList = lookupActivity(
      'Sorting',
      id: 'ed1f215e-69e8-48cb-bcf8-6eed7e1052e0',
    );
    expect(sortingByList?.displayName, 'Sorting');
    expect(sortingByList?.route, '/activities/sorting?level=guided');

    final byIds = {
      'ed1f215e-69e8-48cb-bcf8-6eed7e1052e0': sortingNames['guided']!,
      '963361f5-7ea8-45e4-ace7-b9d6bb567998': sortingNames['std']!,
      '1083340c-2a65-4a35-b292-c0f92829006d': sortingNames['flex']!,
    };
    for (final entry in byIds.entries) {
      final resolved = lookupActivity('', id: entry.key);
      expect(resolved?.displayName, entry.value);
    }

    final wcstEntries = allRegisteredActivities
        .where((e) => e.displayName.contains('WCST'))
        .map((e) => e.displayName)
        .toSet();
    expect(wcstEntries, sortingNames.values.toSet());
  });

  test('both title spellings resolve and API description overrides empty catalogue fallback', () {
    expect(lookupActivity('Wordle (fàcil)')?.route, '/activities/wordle?level=easy');
    expect(lookupActivity('Wordle Mitjà')?.route, '/activities/wordle?level=med');
    expect(lookupActivity('Wordle Difícil')?.route, '/activities/wordle?level=hard');
    expect(lookupActivity('Sudoku Fàcil')?.route, '/activities/sudoku?level=easy');
    expect(lookupActivity('Sudoku Mitjà')?.route, '/activities/sudoku?level=med');
    expect(lookupActivity('Sudoku Difícil')?.route, '/activities/sudoku?level=hard');
    expect(lookupActivity('Memory (Animals)')?.route, '/activities/memory-animals');
    expect(lookupActivity('Memory dels Monuments')?.route, '/activities/memory-monuments');
    expect(lookupActivity('Test de Stroop')?.route, '/tests/stroop');
    expect(lookupActivity('Test - Stroop Test')?.route, '/tests/stroop');
    expect(lookupActivity("Troba l'intrús")?.displayName, 'Troba l’intrús');
    expect(lookupActivity('Iniciació Guiada')?.displayName, sortingNames['guided']);

    final withApiDesc = Activity(
      id: 'act-1',
      title: 'Memory Animals',
      description: 'Descripció pròpia de la API.',
      activityType: 'multitasking',
      difficulty: 2,
    );
    expect(resolveActivityDescription(withApiDesc), 'Descripció pròpia de la API.');

    final emptyDesc = Activity(
      id: 'act-1',
      title: 'Memory Animals',
      description: '   ',
      activityType: 'multitasking',
      difficulty: 2,
    );
    expect(
      resolveActivityDescription(emptyDesc),
      'Troba les parelles d’animals girant les cartes.',
    );

    final unknown = Activity(
      id: 'unknown-id',
      title: 'Activitat Desconeguda',
      description: '',
      activityType: 'other',
      difficulty: 1,
    );
    expect(lookupActivity(unknown.title, id: unknown.id), isNull);
    expect(resolveActivityTitle(unknown), 'Activitat Desconeguda');
    expect(resolveActivityDescription(unknown), '');
  });
}
