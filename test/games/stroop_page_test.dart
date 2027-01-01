import 'dart:convert';
import 'dart:math';

import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/stroop_page.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

const _words = ['VERMELL', 'BLAU', 'VERD', 'GROC', 'MORAT', 'CIAN'];
const _names = ['Vermell', 'Blau', 'Verd', 'Groc', 'Morat', 'Cian'];
const _inks = [
  Color(0xFFFF6B6B),
  Color(0xFF5C9DFF),
  Color(0xFF46CF78),
  Color(0xFFFFD53D),
  Color(0xFFCB8CFF),
  Color(0xFF35D9EA),
];
const _question = 'De quin color és la lletra?';

var _time = DateTime(2025, 12, 22, 12);

Widget _page() => StroopPage(now: () => _time, random: Random(1));

/// The same draws as the page's: the word, then the ink, for each item.
List<(int, int)> _deck() {
  final random = Random(1);
  return [
    for (var i = 0; i < 20; i++) (random.nextInt(6), random.nextInt(6)),
  ];
}

Future<void> _show(WidgetTester tester,
    {Size size = const Size(1440, 900)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: nsTheme(Brightness.dark),
    navigatorKey: NavigationService.navigatorKey,
    routes: {'/tests': (_) => const Text('tests')},
    home: _page(),
  ));
  await tester.pumpAndSettle();
}

Future<void> _press(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

/// The word on the stage and the colour it is written in.
(String, Color) _shown(WidgetTester tester) {
  final text = tester.widget<Text>(find.byWidgetPredicate(
      (w) => w is Text && _words.contains(w.data) && w.style?.color != null));
  return (text.data!, text.style!.color!);
}

Finder get _stage => find
    .ancestor(
        of: find.byWidgetPredicate(
            (w) => w is Text && _words.contains(w.data)),
        matching: find.byType(Container))
    .first;

Future<List<Map<String, dynamic>>> _server([int status = 200]) async {
  final sent = <Map<String, dynamic>>[];
  await SessionManager.saveToken('token');
  ApiService.configure(
    baseUrl: 'http://api.test',
    client: MockClient((request) async {
      expect(request.url.path, endsWith('/activity/complete'));
      sent.add(json.decode(request.body) as Map<String, dynamic>);
      return http.Response('{}', status);
    }),
  );
  return sent;
}

/// Lets the toasts go and ends the tree.
Future<void> _end(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpWidget(const SizedBox());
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
    ApiService.reset();
  });

  tearDown(() async {
    await SessionManager.logout();
    ApiService.reset();
  });

  testWidgets('keys 1 to 6 answer, once a press, with a hint when wide',
      (tester) async {
    await _show(tester);
    await _press(tester, 'Comença');
    expect(find.text('6'), findsOneWidget);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyEvent(LogicalKeyboardKey.numpad6);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit7);
    await tester.pumpAndSettle();
    expect(find.text('3 de 20'), findsOneWidget);
    await _end(tester);

    await _show(tester, size: const Size(390, 844));
    await _press(tester, 'Comença');
    expect(find.text('6'), findsNothing);
    await _end(tester);
  });

  testWidgets('a whole game follows the draws and is scored by the ink',
      (tester) async {
    final sent = await _server();
    final semantics = tester.ensureSemantics();
    await _show(tester);
    expect(find.text('20 ítems en 45 segons'), findsOneWidget);
    expect(
        find.bySemanticsLabel(RegExp('necessita distingir colors')),
        findsOneWidget);
    await _press(tester, 'Comença');

    final deck = _deck();
    final match = deck.indexWhere((i) => i.$1 == i.$2);
    final mismatch = deck.indexWhere((i) => i.$1 != i.$2);
    expect(match, isNonNegative);
    expect(mismatch, isNonNegative);

    var errors = 0;
    _time = _time.add(const Duration(seconds: 12));
    for (final (i, (word, ink)) in deck.indexed) {
      expect(find.text('${i + 1} de 20'), findsOneWidget);
      expect(_shown(tester), (_words[word], _inks[ink]));
      // Read out: the word, never its colour.
      expect(find.bySemanticsLabel(_words[word]), findsOneWidget);
      if (i == mismatch) {
        expect(find.bySemanticsLabel(RegExp('escrita')), findsNothing);
        expect(
            tester.getSemantics(find.text(_words[word])).label, _words[word]);
      }
      // One wrong answer: the word of a mismatch, not its ink.
      final answer = i == mismatch ? word : ink;
      if (answer != ink) errors++;
      await _press(tester, _names[answer]);
    }
    expect(errors, 1);
    expect(find.text('Test completat!'), findsOneWidget);
    expect(find.text('Has completat el Test de Stroop.'), findsOneWidget);
    expect(sent.single, {
      'id': 'dacad4aa-fedd-420a-b381-b1f78877f22e',
      'score': 9.5,
      'seconds_to_finish': 12.0,
    });
    await _press(tester, 'Torna als tests');
    expect(find.text('tests'), findsOneWidget);
    semantics.dispose();
    await _end(tester);
  });

  testWidgets('time over scores 0, and a failed send is shown', (tester) async {
    final sent = await _server(500);
    await _show(tester);
    await _press(tester, 'Comença');
    expect(find.text('45 s'), findsOneWidget);
    _time = _time.add(const Duration(seconds: 44));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1 s'), findsOneWidget);
    expect(sent, isEmpty);
    _time = _time.add(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Test completat!'), findsOneWidget);
    expect(find.text('0 s'), findsOneWidget);
    expect(sent.single['score'], 0);
    expect(sent.single['seconds_to_finish'], 45);
    expect(find.text('No s’han pogut enviar els resultats.'), findsOneWidget);
    expect(find.text('Torna-ho a provar'), findsOneWidget);
    await _press(tester, 'Torna als tests');
    expect(find.text('tests'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('an answer after 45 s ends the game', (tester) async {
    final sent = await _server();
    await _show(tester);
    await _press(tester, 'Comença');
    _time = _time.add(const Duration(seconds: 45));
    await tester.tap(find.text('Vermell'));
    await tester.pumpAndSettle();
    expect(sent.single['score'], 0);
    await _end(tester);
  });

  testWidgets('the stage is as high as the design at least, without scrolling',
      (tester) async {
    addTearDown(tester.view.reset);
    const heights = [300.0, 180.0, 300.0, 274.0, 228.0, 84.0];
    for (final (i, size) in nsSizes.indexed) {
      await tester.pumpWidget(const SizedBox());
      await _show(tester, size: size);
      await _press(tester, 'Comença');
      final height = tester.getSize(_stage).height;
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position
          .maxScrollExtent;
      debugPrint('stage $size: $height');
      if (size.height == 390) {
        expect(height, heights[i], reason: '$size');
        expect(scroll, greaterThan(0), reason: '$size');
      } else {
        expect(height, greaterThanOrEqualTo(heights[i]), reason: '$size');
        expect(scroll, 0, reason: '$size');
      }
      expect(find.text(_question), findsOneWidget);
      expect(find.byType(NsPressable), findsWidgets);
    }
    await _end(tester);
  });

  testWidgets('no colour name breaks at 360 px', (tester) async {
    await _show(tester, size: const Size(360, 740));
    await _press(tester, 'Comença');
    final line = tester.getSize(find.text('Blau')).height;
    for (final name in _names) {
      expect(tester.getSize(find.text(name)).height, line, reason: name);
    }
    await _end(tester);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('introduction and game fit at text scale $scale',
        (tester) async {
      await pumpAtSizes(tester, _page, textScale: scale);
      await pumpAtSizes(tester, _page, textScale: scale, act: () async {
        await _press(tester, 'Comença');
      });
      await tester.pump(const Duration(seconds: 6));
    });
  }
}
