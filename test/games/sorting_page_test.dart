import 'dart:convert';
import 'dart:math';

import 'package:bitsxlamarato_frontend_2025/domain/activity_registry.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/sorting_engine.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/sorting_page.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/ns_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

const _names = [
  'Triangle, vermell, 1 símbol',
  'Quadrat, turquesa, 2 símbols',
  'Cercle, blau, 3 símbols',
  'Estrella, groc, 4 símbols',
];
const _warning = 'Atenció! La regla canviarà després del proper encert.';
const _note = 'Resultats enviats automàticament.';

var _time = DateTime(2025, 12, 22, 12);

Widget _page([String level = 'guided']) =>
    SortingPage(level: level, now: () => _time, random: Random(1));

/// The same game without a screen: it knows the right target of each card.
SortingEngine _shadow(String level) {
  final entry = sortingEntries[level]!;
  final engine = SortingEngine(
      id: entry.id,
      difficulty: entry.difficulty,
      random: Random(1),
      now: () => _time)
    ..start();
  addTearDown(engine.dispose);
  return engine;
}

int _right(SortingEngine e) => sortingReferences.indexWhere(
    (r) => sortingMatches(e.currentCard, r, e.currentRule));

Future<void> _show(WidgetTester tester,
    {String level = 'guided', Size size = const Size(1440, 900)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: nsTheme(Brightness.dark),
    navigatorKey: NavigationService.navigatorKey,
    routes: {'/activities': (_) => const Text('catalogue')},
    home: _page(level),
  ));
  await tester.pumpAndSettle();
}

Future<void> _begin(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Comença'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Comença'));
  await tester.pumpAndSettle();
}

Finder _target(int i) => find
    .byWidgetPredicate((w) => w is NsPressable && w.label == _names[i]);

Future<void> _tap(WidgetTester tester, SortingEngine shadow) async {
  final target = _right(shadow);
  await tester.tap(_target(target));
  shadow.select(target);
  await tester.pumpAndSettle();
}

/// Lets the toasts go and ends the tree.
Future<void> _end(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpWidget(const SizedBox());
}

/// What the frame's live region says.
Finder _said(Pattern text) => find.byWidgetPredicate((w) =>
    w is Semantics &&
    (w.properties.liveRegion ?? false) &&
    (w.properties.label?.startsWith(text) ?? false));

Future<List<Map<String, dynamic>>> _server() async {
  final sent = <Map<String, dynamic>>[];
  await SessionManager.saveToken('token');
  ApiService.configure(
    baseUrl: 'http://api.test',
    client: MockClient((request) async {
      expect(request.url.path, endsWith('/activity/complete'));
      sent.add(json.decode(request.body) as Map<String, dynamic>);
      return http.Response('{}', 200);
    }),
  );
  return sent;
}

Finder _hint(String digit) => find.byWidgetPredicate(
    (w) => w is Text && w.data == digit && w.key == const ValueKey('key-hint'));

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

  for (final level in ['guided', 'std', 'flex']) {
    testWidgets('keys 1 to 4 choose the pile, with a hint when wide',
      (tester) async {
    await _show(tester);
    await _begin(tester);
    expect(_hint('4'), findsOneWidget);
    final shadow = _shadow('guided');
    for (var i = 0; i < 3; i++) {
      final target = _right(shadow);
      await tester.sendKeyEvent(LogicalKeyboardKey(
          LogicalKeyboardKey.digit1.keyId + target));
      shadow.select(target);
      await tester.pumpAndSettle();
    }
    expect(find.text('Correcte'), findsWidgets);
    expect(find.text('Error. Prova una altra regla.'), findsNothing);
    expect(find.textContaining('4 de '), findsOneWidget);
    shadow.clock.stop();
    await _end(tester);

    await _show(tester, size: const Size(390, 844));
    await _begin(tester);
    expect(find.text('Cartes objectiu'), findsOneWidget);
    expect(_hint('4'), findsNothing);
    await _end(tester);
  });

  testWidgets('$level shows its name and rules', (tester) async {
      await _show(tester, level: level);
      expect(find.text(sortingNames[level]!), findsOneWidget);
      expect(find.text('Veus la pista de la regla actual: color, forma o nombre.'),
          level == 'guided' ? findsOneWidget : findsNothing);
      expect(
          find.text('Tens 2 minuts i les respostes lentes es penalitzen.'),
          level == 'flex' ? findsOneWidget : findsNothing);
      await _begin(tester);
      expect(find.text(sortingNames[level]!), findsOneWidget);
      expect(find.textContaining('Pista: classifica segons'),
          level == 'guided' ? findsOneWidget : findsNothing);
      expect(find.text('Temps restant'),
          level == 'flex' ? findsOneWidget : findsNothing);
      await _end(tester);
    });
  }

  testWidgets('an unknown level is the guided one', (tester) async {
    await _show(tester, level: 'x');
    expect(find.text(sortingNames['guided']!), findsOneWidget);
    await _end(tester);
  });

  testWidgets('a whole guided game by taps: warning, hint, result, again',
      (tester) async {
    final sent = await _server();
    await _show(tester);
    await _begin(tester);
    final shadow = _shadow('guided');
    expect(find.text('1 de 18'), findsOneWidget);
    expect(find.text('Encara no hi ha respostes.'), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      _time = _time.add(const Duration(seconds: 2));
      await _tap(tester, shadow);
    }
    expect(find.text(_warning), findsOneWidget);
    expect(_said('Correcte La teva carta:'), findsOneWidget);
    await _tap(tester, shadow);
    expect(find.text('Nova regla: ${shadow.currentRule.label}'),
        findsOneWidget);
    expect(find.text(_warning), findsNothing);

    // One miss: said in words and in the history.
    final wrong = (_right(shadow) + 1) % 4;
    await tester.tap(_target(wrong));
    shadow.select(wrong);
    await tester.pumpAndSettle();
    expect(find.text('Error. Prova una altra regla.'), findsOneWidget);
    expect(_said('Error.'), findsOneWidget);

    while (!shadow.finished) {
      await _tap(tester, shadow);
    }
    await tester.pumpAndSettle();
    expect(find.byType(NsDialog), findsOneWidget);
    expect(find.text('Activitat completada!'), findsOneWidget);
    expect(find.text(_note), findsOneWidget);
    expect(find.text('Lents'), findsNothing);
    // In the header behind the dialog and in the dialog.
    expect(find.text(sortingNames['guided']!), findsNWidgets(2));
    expect(sent, [
      {
        'id': sortingEntries['guided']!.id,
        'score': shadow.score,
        'seconds_to_finish': 6,
      }
    ]);

    await tester.tap(find.text('Reinicia'));
    await tester.pumpAndSettle();
    expect(find.byType(NsDialog), findsNothing);
    expect(find.text('1 de 18'), findsOneWidget);
    expect(find.text('Encara no hi ha respostes.'), findsOneWidget);
    expect(find.text('Comença'), findsNothing);
    await _end(tester);
  });

  testWidgets('a whole guided game by keyboard', (tester) async {
    final sent = await _server();
    await _show(tester);
    await _begin(tester);
    final shadow = _shadow('guided');

    Future<void> press(int target) async {
      String? focused() => FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<NsPressable>()
          ?.label;
      for (var i = 0; i < 20 && focused() != _names[target]; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(focused(), _names[target]);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
    }

    while (!shadow.finished) {
      final target = _right(shadow);
      await press(target);
      shadow.select(target);
    }
    await tester.pumpAndSettle();
    expect(find.text('Activitat completada!'), findsOneWidget);
    expect(sent.single['score'], shadow.score);
    await _end(tester);
  });

  testWidgets('the third level ends after 120 s and counts slow answers',
      (tester) async {
    final sent = await _server();
    await _show(tester, level: 'flex');
    await _begin(tester);
    final shadow = _shadow('flex');
    _time = _time.add(const Duration(seconds: 4));
    await _tap(tester, shadow);
    expect(find.text(_warning), findsNothing);
    _time = _time.add(const Duration(seconds: 116));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Temps esgotat'), findsOneWidget);
    expect(find.text('Lents'), findsOneWidget);
    expect(find.text('02:00'), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget);
    expect(find.text(_note), findsOneWidget);
    expect(sent.single['seconds_to_finish'], 120);

    await tester.tap(find.text('Tanca'));
    await tester.pumpAndSettle();
    expect(find.text('catalogue'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('targets and own card stand side by side only when short and wide',
      (tester) async {
    for (final size in nsSizes) {
      await _show(tester, size: size);
      await _begin(tester);
      final targets = tester.getTopLeft(find.text('Cartes objectiu'));
      final own = tester.getTopLeft(find.text('La teva carta'));
      final beside = size.width >= 900 && size.height <= 840;
      expect(own.dy == targets.dy, beside, reason: '$size');
      expect(own.dx > targets.dx, beside, reason: '$size');
      await tester.pumpWidget(const SizedBox());
    }
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('introduction, game and result fit at text scale $scale',
        (tester) async {
      await _server();
      await pumpAtSizes(tester, _page, textScale: scale);
      for (final level in ['guided', 'flex']) {
        await pumpAtSizes(tester, () => _page(level),
            textScale: scale, act: () => _begin(tester));
      }
      await pumpAtSizes(tester, () => _page('flex'), textScale: scale,
          act: () async {
        await _begin(tester);
        _time = _time.add(const Duration(seconds: 120));
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(find.byType(NsDialog), findsOneWidget);
      });
    });
  }
}
