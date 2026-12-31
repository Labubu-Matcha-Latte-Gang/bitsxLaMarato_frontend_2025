import 'dart:convert';
import 'dart:math';

import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/memory_page.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/memory_sets.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/card_fan.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

const _board = ValueKey('board');

// The deck a page shuffles with `Random(1)`.
List<String> _deck(MemorySet set) =>
    [...set.cards, ...set.cards]..shuffle(Random(1));

Widget _page([MemorySet? set]) =>
    MemoryPage(set: set ?? memoryAnimals, random: Random(1));

Future<void> _show(WidgetTester tester, {Size size = const Size(1440, 900)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(MaterialApp(
    theme: nsTheme(Brightness.dark),
    navigatorKey: NavigationService.navigatorKey,
    routes: {'/activities': (_) => const Text('catalogue')},
    home: _page(),
  ));
}

Finder _card(int i) => find.byWidgetPredicate((widget) =>
    widget is NsPressable &&
    (widget.label?.startsWith('Carta ${i + 1},') ?? false));

Future<void> _tap(WidgetTester tester, int i) async {
  await tester.tap(_card(i));
  await tester.pump(const Duration(milliseconds: 500));
}

// What a screen reader is told about the card.
String _label(WidgetTester tester, int i) =>
    tester.getSemantics(_card(i)).getSemanticsData().label;

/// Every label of the semantics tree under [node].
Iterable<String> _labels(SemanticsNode node) {
  final labels = [node.getSemanticsData().label];
  node.visitChildren((child) {
    labels.addAll(_labels(child));
    return true;
  });
  return labels;
}

/// Turns every pair up, one after the other.
Future<void> _win(WidgetTester tester) async {
  final deck = _deck(memoryAnimals);
  for (final name in memoryAnimals.cards) {
    await _tap(tester, deck.indexOf(name));
    await _tap(tester, deck.lastIndexOf(name));
  }
}

void main() {
  setUpAll(() async {
    // The real widths of Inter: they decide how the statistics wrap.
    final font = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await font.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    ApiService.reset(closeExistingClient: true);
  });

  tearDown(() => ApiService.reset(closeExistingClient: true));

  test('each set has 15 named faces and a back', () {
    for (final set in [memoryAnimals, memoryMonuments]) {
      expect(set.cards, hasLength(15));
      expect(cardBacks, contains(set.back));
    }
    expect(memoryAnimals.cards.last, 'vaca');
    expect(memoryMonuments.cards.first, 'angkor-wat');
  });

  testWidgets('a matching pair stays open, with one move', (tester) async {
    final semantics = tester.ensureSemantics();
    await _show(tester);
    final deck = _deck(memoryAnimals);
    final name = cardNames[deck[0]]!;

    await _tap(tester, 0);
    expect(_label(tester, 0), 'Carta 1, $name');
    await _tap(tester, deck.lastIndexOf(deck[0]));

    expect(_label(tester, 0), 'Carta 1, $name, parella trobada');
    expect(find.text('1 de 15'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.bySemanticsLabel('$name, parella trobada'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(_label(tester, 0), 'Carta 1, $name, parella trobada');
    semantics.dispose();
  });

  testWidgets('a wrong pair locks the board and turns back after 900 ms',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _show(tester);
    final deck = _deck(memoryAnimals);
    final other = deck.indexWhere((name) => name != deck[0]);
    final third =
        List.generate(30, (i) => i).firstWhere((i) => i != 0 && i != other);

    await tester.tap(_card(0));
    await tester.tap(_card(other));
    await tester.pump(const Duration(milliseconds: 899));
    expect(find.bySemanticsLabel('${cardNames[deck[other]]}, no coincideixen'),
        findsOneWidget);
    await tester.tap(_card(third));
    await tester.pump();
    expect(_label(tester, third), 'Carta ${third + 1}, tapada');
    expect(_label(tester, 0), isNot('Carta 1, tapada'));

    await tester.pump(const Duration(milliseconds: 2));
    expect(_label(tester, 0), 'Carta 1, tapada');
    expect(_label(tester, other), 'Carta ${other + 1}, tapada');
    expect(find.text('1'), findsOneWidget);
    expect(find.text('0 de 15'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('labels do not reveal a covered card', (tester) async {
    final semantics = tester.ensureSemantics();
    await _show(tester);
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 30; i++) {
      expect(_label(tester, i), 'Carta ${i + 1}, tapada');
    }
    final said = _labels(tester.binding.pipelineOwner.semanticsOwner!
            .rootSemanticsNode!)
        .join('|');
    expect(said, contains('Carta 30, tapada'));
    for (final name in cardNames.values) {
      expect(said, isNot(contains(name)));
    }
    semantics.dispose();
  });

  testWidgets('winning shows the result and sends the score of T02',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final completions = <Map<String, dynamic>>[];
    await SessionManager.saveToken('token');
    ApiService.configure(client: MockClient((request) async {
      if (request.url.path.endsWith('/activity')) {
        expect(request.url.queryParameters, {'title': 'Memory Animals'});
        return http.Response(
            '[{"id":"act-1","title":"Memory Animals"}]', 200);
      }
      completions.add(json.decode(request.body) as Map<String, dynamic>);
      return http.Response('{}', 500);
    }));
    await _show(tester);
    final deck = _deck(memoryAnimals);
    // One wrong move first: 16 moves for 15 pairs score 9.6.
    await _tap(tester, 0);
    await _tap(tester, deck.indexWhere((name) => name != deck[0]));
    await tester.pump(const Duration(seconds: 1));
    await _win(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Joc completat!'), findsOneWidget);
    expect(find.text('Has trobat les 15 parelles.'), findsOneWidget);
    expect(find.text('Juga de nou'), findsOneWidget);
    expect(completions, isEmpty);
    await tester.tap(find.text('Envia els resultats'));
    await tester.pumpAndSettle();
    expect(completions.single['id'], 'act-1');
    expect(completions.single['score'], 9.6);

    await tester.tap(find.text('Juga de nou'));
    await tester.pumpAndSettle();
    expect(find.text('Joc completat!'), findsNothing);
    expect(find.text('0 de 15'), findsOneWidget);
    expect(_label(tester, 0), 'Carta 1, tapada');
    semantics.dispose();
  });

  // The widths measured in the design (plan T26), without the demo strip.
  const least = [
    (Size(1440, 900), 1120.0),
    (Size(1366, 650), 828.0),
    (Size(768, 1024), 464.0),
    (Size(390, 844), 350.0),
    (Size(360, 740), 292.0),
    (Size(844, 390), 270.0),
  ];

  testWidgets('the board is as wide as the design and scrolls only when low',
      (tester) async {
    for (final (size, width) in least) {
      await tester.pumpWidget(const SizedBox());
      await _show(tester, size: size);
      await tester.pumpAndSettle();
      final board = tester.getSize(find.byKey(_board)).width;
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .maxScrollExtent;
      debugPrint('board ${size.width.toInt()}x${size.height.toInt()}: '
          '$board, scrolls $scroll');
      if (size.height == 390) {
        expect(board, width);
        expect(scroll, greaterThan(0));
      } else {
        expect(board, greaterThanOrEqualTo(width), reason: '$size');
        expect(scroll, 0, reason: '$size');
      }
    }
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('both games fit every size at text scale $scale',
        (tester) async {
      for (final set in [memoryAnimals, memoryMonuments]) {
        await pumpAtSizes(tester, () => _page(set), textScale: scale);
      }
    });
  }
}
