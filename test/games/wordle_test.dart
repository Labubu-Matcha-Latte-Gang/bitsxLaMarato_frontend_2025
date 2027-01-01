import 'dart:convert';
import 'dart:math';

import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/wordle_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/wordle_words.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

/// Always draws the word at [index].
class _Pick implements Random {
  _Pick(this.index);

  final int index;

  @override
  int nextInt(int max) => index;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0;
}

/// Where the easy list has "porta".
const _porta = 22;

var _time = DateTime(2025, 12, 22, 12);

Widget _page([String level = 'easy', int word = _porta]) =>
    WordlePage(level: level, now: () => _time, random: _Pick(word));

Future<void> _show(WidgetTester tester,
    {String level = 'easy',
    int word = _porta,
    Size size = const Size(1440, 900)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: nsTheme(Brightness.dark),
    navigatorKey: NavigationService.navigatorKey,
    routes: {'/activities': (_) => const Text('catalogue')},
    home: _page(level, word),
  ));
  await tester.pumpAndSettle();
}

Future<void> _begin(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Comença'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Comença'));
  await tester.pumpAndSettle();
}

/// An on-screen letter key, whatever its mark.
Finder _key(String letter) => find.byWidgetPredicate((w) =>
    w is NsPressable &&
    (w.label == letter || (w.label?.startsWith('$letter, ') ?? false)));

/// The restart button of the header.
final _restart = find.byWidgetPredicate(
    (w) => w is NsIconButton && w.icon == NsIcon.redo);

String _keyLabel(WidgetTester tester, String letter) =>
    tester.widget<NsPressable>(_key(letter)).label!;

Finder _rowOf(int n) => find.byWidgetPredicate((w) =>
    w is Semantics &&
    (w.properties.label?.startsWith('Intent $n: ') ?? false));

String _row(WidgetTester tester, int n) =>
    tester.widget<Semantics>(_rowOf(n)).properties.label!.split(': ')[1];

Future<void> _guess(WidgetTester tester, String word) async {
  for (final letter in word.split('')) {
    await tester.tap(_key(letter));
  }
  await tester.tap(find.text('Envia'));
  await tester.pumpAndSettle();
}

/// The result opens a moment after the last row.
Future<void> _result(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 1300));
  await tester.pumpAndSettle();
}

/// Lets the toasts go.
Future<void> _toastsOff(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpAndSettle();
}

Future<List<Map<String, dynamic>>> _server(List<String?> titles) async {
  final sent = <Map<String, dynamic>>[];
  await SessionManager.saveToken('token');
  ApiService.configure(
    baseUrl: 'http://api.test',
    client: MockClient((request) async {
      if (request.url.path.endsWith('/activity/complete')) {
        sent.add(json.decode(request.body) as Map<String, dynamic>);
        return http.Response('{}', 500);
      }
      titles.add(request.url.queryParameters['title']);
      return http.Response(
          json.encode([
            {'id': 'an-id', 'title': request.url.queryParameters['title']},
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }),
  );
  return sent;
}

void main() {
  setUpAll(() async {
    final font = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await font.load();
  });

  setUp(() {
    _time = DateTime(2025, 12, 22, 12);
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    ApiService.reset(closeExistingClient: true);
  });

  tearDown(() => ApiService.reset(closeExistingClient: true));

  test('a letter is marked no more often than the secret has it', () {
    String marks(String guess, String secret) =>
        markGuess(guess, secret).map((m) => m.name[0]).join();
    // c correct, p present, a absent.
    expect(marks('PORTA', 'PORTA'), 'ccccc');
    expect(marks('PAPER', 'PORTA'), 'cpaap');
    // One A: the one in its place takes it, the earlier one gets nothing.
    expect(marks('CASAL', 'PEDAL'), 'aaacc');
    // Two A in the guess, one elsewhere in the secret: only the first.
    expect(marks('CAMAS', 'PORTA'), 'apaaa');
    // Two L in the secret, two in the guess, both elsewhere.
    expect(marks('LLAMP', 'BALLA'), 'pppaa');
  });

  testWidgets('every level has its own list of five-letter words',
      (tester) async {
    for (final level in wordleLevels.values) {
      final words = await loadWordList(level.words);
      expect(words, hasLength(25), reason: level.words);
      expect(words.every(RegExp(r'^[A-Z]{5}$').hasMatch), isTrue);
    }
    expect(await loadWordList(wordleDictionary), contains('PORTA'));
  });

  testWidgets('a shorter row of the keyboard has wider keys, 46 px at most',
      (tester) async {
    await _show(tester);
    tester.view.physicalSize = const Size(768, 1024);
    await tester.pump();
    await _begin(tester);
    double width(String key) => tester.getSize(_key(key)).width;
    expect(width('Q'), lessThan(width('A')));
    expect(width('A'), lessThan(width('Z')));
    expect(width('Z'), 46);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('"Comença" starts, keys type and erase, the toasts speak',
      (tester) async {
    await _show(tester);
    expect(find.text('Com es juga'), findsOneWidget);
    expect(_restart, findsNothing);
    expect(_key('A'), findsNothing);
    await _begin(tester);

    await tester.tap(_key('P'));
    await tester.tap(_key('A'));
    await tester.pump();
    expect(_row(tester, 1), 'PA');
    expect([for (final a in tester.takeAnnouncements()) a.message], ['P', 'A']);
    await tester.tap(find.text('Envia'));
    await tester.pump();
    expect(find.text('Escriu una paraula de 5 lletres.'), findsOneWidget);
    await tester.tap(find.text('Esborra'));
    await tester.pump();
    expect(_row(tester, 1), 'P');
    expect([for (final a in tester.takeAnnouncements()) a.message],
        ['Lletra esborrada']);
    await _toastsOff(tester);

    // A real keyboard does the same; a sixth letter is dropped.
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    for (final key in [
      LogicalKeyboardKey.keyQ,
      LogicalKeyboardKey.keyQ,
      LogicalKeyboardKey.keyQ,
      LogicalKeyboardKey.keyQ,
      LogicalKeyboardKey.keyQ,
      LogicalKeyboardKey.keyZ,
    ]) {
      await tester.sendKeyEvent(key);
    }
    await tester.pump();
    expect(_row(tester, 1), 'QQQQQ');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.text('Aquesta paraula no és al diccionari.'), findsOneWidget);
    expect(_row(tester, 1), 'QQQQQ', reason: 'the guess stays');
    for (var i = 0; i < 5; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    }
    for (final key in [
      LogicalKeyboardKey.keyP,
      LogicalKeyboardKey.keyA,
      LogicalKeyboardKey.keyP,
      LogicalKeyboardKey.keyE,
      LogicalKeyboardKey.keyR,
      LogicalKeyboardKey.enter,
    ]) {
      await tester.sendKeyEvent(key);
    }
    await tester.pumpAndSettle();
    expect(_row(tester, 1),
        'P al seu lloc, A en un altre lloc, P no hi és, E no hi és, R en un altre lloc');
    expect(_row(tester, 2), 'buit');
    await _toastsOff(tester);
  });

  testWidgets('Enter on a focused key presses it and does not submit',
      (tester) async {
    await _show(tester);
    await _begin(tester);
    Focus.of(tester.element(find.descendant(
            of: _key('A'), matching: find.byType(GestureDetector))))
        .requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(_row(tester, 1), 'A');
    expect(find.text('Escriu una paraula de 5 lletres.'), findsNothing);
  });

  testWidgets('a key keeps the best mark its letter had', (tester) async {
    await _show(tester);
    await _begin(tester);
    expect(_keyLabel(tester, 'A'), 'A');
    await _guess(tester, 'PAPER');
    // The second P is absent; the first is not forgotten.
    expect(_keyLabel(tester, 'P'), 'P, al seu lloc');
    expect(_keyLabel(tester, 'A'), 'A, en un altre lloc');
    expect(_keyLabel(tester, 'E'), 'E, no hi és');
    await _guess(tester, 'DANSA');
    expect(_keyLabel(tester, 'A'), 'A, al seu lloc');
    await _guess(tester, 'RELAT');
    expect(_keyLabel(tester, 'A'), 'A, al seu lloc');
  });

  for (final (level, title, score) in [
    // Second guess, one unknown word, the level's bonus.
    ('easy', 'Wordle Fàcil', 10 * 5 / 6 - .5),
    ('med', 'Wordle (mitjà)', 10 * 5 / 6 - .5 + .3),
    ('hard', 'Wordle (difícil)', 10 * 5 / 6 - .5 + .4),
  ]) {
    testWidgets('$level: a win sends its score and time', (tester) async {
      final titles = <String?>[];
      final sent = await _server(titles);
      final words = await loadWordList(wordleLevels[level]!.words);
      await _show(tester, level: level, word: 0);
      await _begin(tester);
      _time = _time.add(const Duration(seconds: 40));
      await _guess(tester, 'QQQQQ');
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.text('Esborra'));
      }
      await _guess(tester, words[1]);
      _time = _time.add(const Duration(seconds: 2));
      await _guess(tester, words[0]);
      // The clock stopped with the last guess.
      _time = _time.add(const Duration(seconds: 100));
      expect(find.text('Has guanyat!'), findsNothing);
      await _result(tester);
      expect(find.text('Has guanyat!'), findsOneWidget);
      expect(find.text('Ho has aconseguit en 2 intents.'), findsOneWidget);
      await tester.tap(find.text('Accepta'));
      await tester.pumpAndSettle();
      expect(titles, [title]);
      expect(sent.single['score'], closeTo(score, .001));
      expect(sent.single['seconds_to_finish'], 42);
      await _toastsOff(tester);
    });
  }

  testWidgets('six misses lose, and only then is the word named',
      (tester) async {
    final titles = <String?>[];
    final sent = await _server(titles);
    final printed = <String?>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => printed.add(message);
    addTearDown(() => debugPrint = print);
    Finder named() => find.byWidgetPredicate((w) =>
        (w is Semantics &&
            (w.properties.label?.contains('PORTA') ?? false)) ||
        (w is Text && (w.data?.contains('PORTA') ?? false)));

    await _show(tester);
    await _begin(tester);
    for (final word in ['PAPER', 'RELAT', 'BANDA', 'COLLA', 'PLUJA']) {
      await _guess(tester, word);
      expect(named(), findsNothing);
    }
    await _guess(tester, 'DANSA');
    expect(named(), findsNothing);
    await _result(tester);
    expect(find.text('Final'), findsOneWidget);
    expect(find.text('No has encertat. La paraula era PORTA.'), findsOneWidget);
    await tester.tap(find.text('Accepta'));
    await tester.pumpAndSettle();
    expect(sent.single['score'], 0);
    expect(printed.where((m) => m?.contains('PORTA') ?? false), isEmpty);
    debugPrint = print;
    await _toastsOff(tester);
  });

  testWidgets('a word of the level counts, dictionary or not', (tester) async {
    final words = await loadWordList(wordleLevels['hard']!.words);
    await _show(tester, level: 'hard', word: 0);
    await _begin(tester);
    await _guess(tester, words[words.indexOf('JAPAS')]);
    expect(find.text('Aquesta paraula no és al diccionari.'), findsNothing);
    expect(_row(tester, 2), 'buit');
    expect(_row(tester, 1), startsWith('J '));
  });

  testWidgets('a restart starts a new game at once', (tester) async {
    final sent = await _server([]);
    await _show(tester);
    await _begin(tester);
    await _guess(tester, 'QQQQQ');
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.text('Esborra'));
    }
    await _guess(tester, 'PAPER');
    _time = _time.add(const Duration(seconds: 40));
    await tester.tap(_restart);
    await tester.pumpAndSettle();
    expect(_row(tester, 1), 'buit');
    expect(_keyLabel(tester, 'P'), 'P');
    _time = _time.add(const Duration(seconds: 7));
    await _guess(tester, 'PORTA');
    await _result(tester);
    await tester.tap(find.text('Accepta'));
    await tester.pumpAndSettle();
    expect(sent.single['score'], 10);
    expect(sent.single['seconds_to_finish'], 7);
    await _toastsOff(tester);
  });

  testWidgets('a restart before the result opens drops it', (tester) async {
    await _show(tester);
    await _begin(tester);
    await _guess(tester, 'PORTA');
    await tester.tap(_restart);
    await _result(tester);
    // Neither the win nor a result of the empty new game.
    expect(find.text('Accepta'), findsNothing);
  });

  testWidgets('the tiles are at least as large as measured', (tester) async {
    // Plan T28, at the sizes of nsSizes.
    const least = [64.8, 46.8, 68.0, 58.0, 43.0, 46.0];
    await pumpAtSizes(tester, _page, act: () => _begin(tester), check: (size) {
      final row = tester.getSize(_rowOf(1));
      final tile = row.height;
      debugPrint('tile ${size.width.toInt()}x${size.height.toInt()}: $tile');
      expect(row.width, closeTo(5 * tile + 4 * (size.width < 600 ? 5 : 6), .01));
      expect(tile, greaterThanOrEqualTo(least[nsSizes.indexOf(size)] - .01),
          reason: '$size');
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      if (size.height == 390) {
        expect(tile, 46);
        expect(scroll.maxScrollExtent, greaterThan(0));
      } else {
        expect(scroll.maxScrollExtent, 0, reason: '$size');
      }
    });
  });

  for (final size in const [Size(390, 844), Size(360, 740)]) {
    testWidgets('the keyboard of a phone reaches 16 px over each side, $size',
        (tester) async {
      await _show(tester, size: size);
      await _begin(tester);
      expect(tester.getTopLeft(_key('Q')).dx, closeTo(4, .01));
      expect(tester.getTopRight(_key('P')).dx, closeTo(size.width - 4, .01));
      expect(tester.getSize(_key('Q')),
          Size((size.width - 8 - 27) / 10, 46));
      await tester.tapAt(tester.getCenter(_key('Q')).translate(-12, 0));
      await tester.pump();
      expect(_row(tester, 1), 'Q');
    });
  }

  testWidgets('from 600 to 899 px the keyboard is as wide as the legend',
      (tester) async {
    await _show(tester, size: const Size(768, 1024));
    await _begin(tester);
    final width =
        tester.getTopRight(_key('P')).dx - tester.getTopLeft(_key('Q')).dx;
    // The design measures 384.
    expect(width, closeTo(384, 4));
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('introduction, game and result fit at text scale $scale',
        (tester) async {
      await pumpAtSizes(tester, _page, textScale: scale);
      await pumpAtSizes(tester, _page,
          textScale: scale, act: () => _begin(tester));
    });
  }
}
