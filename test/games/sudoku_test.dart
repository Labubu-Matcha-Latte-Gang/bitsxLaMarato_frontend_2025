import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/sudoku_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/sudoku_puzzles.dart';
import 'package:bitsxlamarato_frontend_2025/routing/routes.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/theme/tokens.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

const _board = ValueKey('board');
final _easy = sudokuPuzzles['easy']!;

var _time = DateTime(2025, 12, 22, 12);

Widget _page([String level = 'easy']) =>
    SudokuPage(level: level, now: () => _time);

Future<void> _show(WidgetTester tester,
    {String level = 'easy', Size size = const Size(1440, 900)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(MaterialApp(
    theme: nsTheme(Brightness.dark),
    navigatorKey: NavigationService.navigatorKey,
    routes: {'/activities': (_) => const Text('catalogue')},
    home: _page(level),
  ));
}

Finder _cell(int i) => find.byWidgetPredicate((widget) =>
    widget is NsPressable &&
    (widget.label
            ?.startsWith('Fila ${i ~/ 9 + 1}, columna ${i % 9 + 1},') ??
        false));

String _label(WidgetTester tester, int i) =>
    tester.widget<NsPressable>(_cell(i)).label!;

bool _selected(WidgetTester tester, int i) => tester
    .widgetList<Semantics>(
        find.ancestor(of: _cell(i), matching: find.byType(Semantics)))
    .first
    .properties
    .selected!;

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

/// The digit keys of the keypad, by their text.
Finder _digit(int n) => find.descendant(
    of: find.byWidgetPredicate((w) => w is NsPressable && w.label == null),
    matching: find.text('$n'));

Future<void> _fill(WidgetTester tester, int i, int n) async {
  await tester.tap(_cell(i));
  await tester.pump();
  await tester.tap(_digit(n));
  await tester.pump();
}

Future<void> _solve(WidgetTester tester, SudokuPuzzle puzzle,
    {int except = -1}) async {
  for (var i = 0; i < 81; i++) {
    if (puzzle.puzzle[i] == '0' && i != except) {
      await _fill(tester, i, int.parse(puzzle.solution[i]));
    }
  }
}

Future<void> _check(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Comprova'));
  await tester.pump();
  await tester.tap(find.text('Comprova'));
  await tester.pumpAndSettle();
}

Future<void> _continue(WidgetTester tester) async {
  await tester.tap(find.text('Continua'));
  await tester.pumpAndSettle();
}

/// Records what "Accepta" sends.
Future<List<Map<String, dynamic>>> _server() async {
  final sent = <Map<String, dynamic>>[];
  await SessionManager.saveToken('token');
  ApiService.configure(
    baseUrl: 'http://api.test',
    client: MockClient((request) async {
      if (request.url.path.endsWith('/activity/complete')) {
        sent.add(json.decode(request.body) as Map<String, dynamic>);
        return http.Response('{}', 500);
      }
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

Future<void> _accept(WidgetTester tester) async {
  await tester.tap(find.text('Accepta'));
  await tester.pumpAndSettle();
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

  test('every solution is a sudoku that keeps the givens', () {
    for (final puzzle in sudokuPuzzles.values) {
      for (var i = 0; i < 81; i++) {
        if (puzzle.puzzle[i] != '0') {
          expect(puzzle.solution[i], puzzle.puzzle[i]);
        }
      }
      for (var n = 0; n < 9; n++) {
        for (final group in [
          [for (var i = 0; i < 9; i++) n * 9 + i],
          [for (var i = 0; i < 9; i++) i * 9 + n],
          [for (var i = 0; i < 9; i++) n ~/ 3 * 27 + n % 3 * 3 + i ~/ 3 * 9 + i % 3],
        ]) {
          expect({for (final i in group) puzzle.solution[i]}, hasLength(9));
        }
      }
    }
  });

  testWidgets('arrows move, digits enter and erase, givens stay',
      (tester) async {
    await _show(tester);
    // The first empty cell is selected.
    expect(_selected(tester, 2), isTrue);
    List<String> said() =>
        [for (final a in tester.takeAnnouncements()) a.message];
    await _key(tester, LogicalKeyboardKey.digit5);
    expect(_label(tester, 2), 'Fila 1, columna 3, 5');
    expect(said(), ['5, fila 1, columna 3']);
    await _key(tester, LogicalKeyboardKey.backspace);
    expect(_label(tester, 2), 'Fila 1, columna 3, buida');
    expect(said(), ['Buida, fila 1, columna 3']);
    await _key(tester, LogicalKeyboardKey.numpad4);
    await _key(tester, LogicalKeyboardKey.delete);
    expect(_label(tester, 2), 'Fila 1, columna 3, buida');

    await _key(tester, LogicalKeyboardKey.arrowLeft);
    expect(_selected(tester, 1), isTrue);
    said();
    await _key(tester, LogicalKeyboardKey.digit1);
    await _key(tester, LogicalKeyboardKey.digit1);
    expect(_label(tester, 1), 'Fila 1, columna 2, 9, fixa');
    // Said both times.
    expect(said(), ['Aquesta casella és fixa', 'Aquesta casella és fixa']);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expect(_selected(tester, 0), isTrue, reason: 'clamped');
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_selected(tester, 9), isTrue);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_selected(tester, 11), isTrue);

    // The keypad does the same.
    await tester.tap(_digit(7));
    await tester.pump();
    expect(_label(tester, 11), 'Fila 2, columna 3, 7');
    await tester.tap(find.byWidgetPredicate(
        (w) => w is NsPressable && w.label == 'Esborra la casella'));
    await tester.pump();
    expect(_label(tester, 11), 'Fila 2, columna 3, buida');
  });

  testWidgets('a check names what is wrong and adds the wrong values up',
      (tester) async {
    final sent = await _server();
    await _show(tester);
    await _check(tester);
    expect(find.text('Encara no'), findsOneWidget);
    expect(find.text('Hi ha algunes cel·les buides.'), findsOneWidget);
    await _continue(tester);

    await _fill(tester, 2, 5);
    await _check(tester);
    expect(find.text('Hi ha 1 valor incorrecte.'), findsOneWidget);
    await _continue(tester);
    await _fill(tester, 5, 4);
    await _check(tester);
    expect(find.text('Hi ha 2 valors incorrectes.'), findsOneWidget);
    await _continue(tester);

    await _solve(tester, _easy);
    await _check(tester);
    expect(find.text('Genial!'), findsOneWidget);
    expect(find.text('Has completat el Sudoku!'), findsOneWidget);
    await _accept(tester);
    // 10 * (42 - 3) / 42
    expect(sent.single['score'], closeTo(9.2857, .001));
  });

  for (final (level, score) in [
    ('easy', 10 * 41 / 42),
    // The difficulty bonus of the other two outweighs one mistake.
    ('med', 10.0),
    ('hard', 10.0),
  ]) {
    testWidgets('$level: the time and the score of one mistake',
        (tester) async {
      final puzzle = sudokuPuzzles[level]!;
      final sent = await _server();
      await _show(tester, level: level);
      final first = puzzle.puzzle.indexOf('0');
      await _fill(tester, first, int.parse(puzzle.solution[first]) % 9 + 1);
      await _check(tester);
      // The clock stands while the dialog is open.
      _time = _time.add(const Duration(seconds: 100));
      await _continue(tester);
      _time = _time.add(const Duration(seconds: 3));
      await _solve(tester, puzzle);
      await _check(tester);
      await _accept(tester);
      expect(sent.single['seconds_to_finish'], 3);
      expect(sent.single['score'], closeTo(score, .001));
    });
  }

  testWidgets('a restart starts a new game', (tester) async {
    final sent = await _server();
    await _show(tester);
    await _fill(tester, 2, 5);
    await _check(tester);
    await _continue(tester);
    _time = _time.add(const Duration(seconds: 40));
    await tester.tap(find.text('Reinicia'));
    await tester.pump();
    expect(_label(tester, 2), 'Fila 1, columna 3, buida');

    _time = _time.add(const Duration(seconds: 7));
    await _solve(tester, _easy);
    await _check(tester);
    await _accept(tester);
    expect(sent.single['seconds_to_finish'], 7);
    expect(sent.single['score'], 10);
  });

  testWidgets('the board is at least as large as measured', (tester) async {
    // Plan T27, at the sizes of nsSizes.
    const least = [600.0, 360.0, 520.0, 390.0, 360.0, 350.0];
    await pumpAtSizes(tester, _page, check: (size) {
      final board = tester.getSize(find.byKey(_board));
      debugPrint('board ${size.width.toInt()}x${size.height.toInt()}: '
          '${board.width}');
      expect(board.width, board.height);
      expect(board.width, greaterThanOrEqualTo(least[nsSizes.indexOf(size)]),
          reason: '$size');
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      if (size.height == 390) {
        expect(board.width, 350);
        expect(scroll.maxScrollExtent, greaterThan(0));
      } else {
        expect(scroll.maxScrollExtent, 0, reason: '$size');
      }
    });
  });

  for (final size in const [Size(390, 844), Size(360, 740)]) {
    testWidgets('the board of a phone takes the whole width of $size, taps too',
        (tester) async {
      await _show(tester, size: size);
      final board = tester.getRect(find.byKey(_board));
      expect((board.left, board.width), (0, size.width));
      // The outermost columns, 3 px inside the window.
      final row = tester.getCenter(_cell(0)).dy;
      await tester.tapAt(Offset(size.width - 3, row));
      await tester.pump();
      expect(_selected(tester, 8), isTrue);
      await tester.tapAt(Offset(3, row));
      await tester.pump();
      expect(_selected(tester, 0), isTrue);
      expect(
          tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position
              .maxScrollExtent,
          0);
    });
  }

  testWidgets('keeps its layout at twice the text size', (tester) async {
    await pumpAtSizes(tester, _page, textScale: 2);
  });

  testWidgets('the check dialog fits every size', (tester) async {
    await pumpAtSizes(tester, _page,
        act: () => _check(tester),
        check: (_) => expect(find.text('Encara no'), findsOneWidget));
  });

  testWidgets('after a page change the heading has the focus and keys work',
      (tester) async {
    final observer = NsRouteObserver();
    addTearDown(observer.dispose);
    await tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      navigatorKey: NavigationService.navigatorKey,
      navigatorObservers: [observer],
      home: const Text('catalogue'),
    ));
    await tester.pump();
    NavigationService.navigatorKey.currentState!
        .push(MaterialPageRoute<void>(builder: (_) => _page()));
    await tester.pumpAndSettle();
    final heading = Focus.of(tester.element(find.text('Sudoku')));
    expect(heading.hasPrimaryFocus, isTrue);
    await _key(tester, LogicalKeyboardKey.digit5);
    expect(_label(tester, 2), 'Fila 1, columna 3, 5');
  });

  testWidgets('the selected cell wears the accent', (tester) async {
    await _show(tester);
    final ground = tester
        .widget<DecoratedBox>(find
            .descendant(of: _cell(2), matching: find.byType(DecoratedBox))
            .first)
        .decoration as BoxDecoration;
    expect(ground.color, NsColors.dark.accent);
  });
}
