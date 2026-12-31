import 'dart:async';
import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/game_clock.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/game_frame.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/result_sender.dart';
import 'package:bitsxlamarato_frontend_2025/models/patient_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/icons.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/ns_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/sizes.dart';
import '../utils/test_secure_storage.dart';

const _recorded = 'Els resultats s’han registrat correctament.';
const _automatic = 'Resultats enviats automàticament.';
const _sending = 'S’estan enviant els resultats…';
const _retry = 'Torna-ho a provar';

/// A token as the backend makes them, as far as the app reads it.
String _token(String account, [int issue = 0]) {
  final claims = json.encode({'sub': account, 'n': issue});
  return 'h.${base64Url.encode(utf8.encode(claims))}.s';
}

Map<String, dynamic> _profile(String account) => {
      'email': '$account@exemple.test',
      'user_type': 'patient',
    };

Future<void> _signIn(String account) => SessionManager.saveSession(
    accessToken: _token(account), userData: _profile(account));

/// A server that records what it is asked.
class _Api {
  _Api();

  /// Whom `/user/login` signs in.
  final account = 'b';
  final requests = <http.Request>[];

  /// While set, the answers wait for it.
  Completer<void>? lookup, completion;
  int status = 200;

  List<http.Request> get completions => requests
      .where((r) => r.url.path.endsWith('/activity/complete'))
      .toList();

  late final client = MockClient((request) async {
    requests.add(request);
    final path = request.url.path;
    http.Response reply(Object body, [int code = 200]) =>
        http.Response(json.encode(body), code);
    if (path.endsWith('/activity/complete')) {
      await completion?.future;
      return reply(const <String, dynamic>{}, status);
    }
    if (path.endsWith('/activity')) {
      await lookup?.future;
      return reply([
        {'id': 'act-1', 'title': 'Memory Animals'}
      ]);
    }
    if (path.endsWith('/user/login')) {
      return reply({'access_token': _token(account)});
    }
    return reply({
      'email': '$account@exemple.test',
      'name': 'B',
      'surname': 'B',
      'role': <String, dynamic>{},
    });
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Lets a toast run out, so that no timer is left.
Future<void> _end(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpWidget(const SizedBox());
}

Future<void> _blankApp(WidgetTester tester) => tester.pumpWidget(MaterialApp(
      theme: nsTheme(Brightness.dark),
      navigatorKey: NavigationService.navigatorKey,
      home: const SizedBox(),
    ));

ResultSender _memoryResult() => ResultSender(
    title: 'Memory Animals', score: 8, seconds: 61, sentMessage: _recorded);

void _expectNoToast() {
  expect(find.text(_recorded), findsNothing);
  expect(find.text(resultFailedMessage), findsNothing);
}

/// A game page as T26 to T30 write it: it owns the clock and asks for the
/// result with its own context, which stands above the frame.
class _Game extends StatefulWidget {
  const _Game({required this.kind, required this.clock, this.onAgain});

  final GameResultKind kind;
  final GameClock clock;
  final VoidCallback? onAgain;

  @override
  State<_Game> createState() => _GameState();
}

class _GameState extends State<_Game> {
  @override
  Widget build(BuildContext context) => GameFrame(
        title: 'Memory Animals',
        level: '15 parelles',
        clock: widget.clock,
        onRestart: widget.clock.restart,
        stats: () => [('Temps', '${widget.clock.elapsed.inSeconds} s')],
        builder: (_, room) => Column(children: [
          NsButton(
            'Acaba',
            onPressed: () => showGameResult(
              context,
              kind: widget.kind,
              activity: 'Memory Animals',
              score: 8,
              seconds: 61,
              title: 'Joc completat!',
              message: 'Has trobat les 15 parelles.',
              stats: const [('Temps', '01:01'), ('Moviments', '24')],
              sendLabel: 'Envia els resultats',
              againLabel: 'Juga de nou',
              onAgain: widget.onAgain,
            ),
          ),
        ]),
      );
}

Widget _gameApp(Widget game) => MaterialApp(
      theme: nsTheme(Brightness.dark),
      navigatorKey: NavigationService.navigatorKey,
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => switch (settings.name) {
          '/activities' => const Text('CATALOGUE'),
          '/tests' => const Text('TESTS'),
          _ => game,
        },
      ),
    );

Finder _button(String label) => find.widgetWithText(NsButton, label);

void main() {
  late _Api api;
  late DateTime time;
  GameClock clock({Duration start = Duration.zero}) {
    final clock = GameClock(now: () => time, start: start);
    addTearDown(clock.dispose);
    return clock;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    ApiService.reset();
    api = _Api();
    ApiService.configure(client: api.client, baseUrl: 'http://api.test');
    await _signIn('a');
    time = DateTime(2025, 12, 22, 12);
  });

  tearDown(() async {
    await DemoMode.deactivate();
    await SessionManager.logout();
    ApiService.reset();
  });

  group('late lookup', () {
    testWidgets('left the demo: no completion on either client, no toast',
        (tester) async {
      await _blankApp(tester);
      final demo = _Api()..lookup = Completer();
      ApiService.setDemoClient(demo.client);
      SessionManager.enterDemo(_profile('demo'));
      final sender = _memoryResult();
      await _settle(tester);
      expect(demo.requests, hasLength(1));

      await DemoMode.deactivate();
      demo.lookup!.complete();
      await _settle(tester);

      expect(demo.completions, isEmpty);
      expect(api.requests, isEmpty);
      expect(sender.value, SendState.failed);
      _expectNoToast();
      await sender.retry();
      expect(api.requests, isEmpty);
      await _end(tester);
    });

    testWidgets('a second patient signs in without a sign-out', (tester) async {
      await _blankApp(tester);
      api.lookup = Completer();
      final sender = _memoryResult();
      await _settle(tester);

      await ApiService.loginUser(
          LoginRequest(email: 'b@exemple.test', password: 'x'));
      expect(SessionManager.kind.value, SessionKind.patient);
      expect(await SessionManager.getToken(), _token('b'));
      api.lookup!.complete();
      await _settle(tester);

      expect(api.completions, isEmpty);
      expect(sender.value, SendState.failed);
      _expectNoToast();
      await _end(tester);
    });

    testWidgets('the second token is stored, its profile not yet',
        (tester) async {
      await _blankApp(tester);
      api.lookup = Completer();
      _memoryResult();
      await _settle(tester);

      await SessionManager.saveToken(_token('b'));
      api.lookup!.complete();
      await _settle(tester);

      expect(api.completions, isEmpty);
      _expectNoToast();
      await _end(tester);
    });

    testWidgets('the same account signs out and in again', (tester) async {
      await _blankApp(tester);
      api.lookup = Completer();
      _memoryResult();
      await _settle(tester);

      await SessionManager.logout();
      await _signIn('a');
      api.lookup!.complete();
      await _settle(tester);

      expect(api.completions, isEmpty);
      _expectNoToast();
      await _end(tester);
    });

    testWidgets('a retry after another account signed in sends nothing',
        (tester) async {
      await _blankApp(tester);
      api.status = 500;
      final sender = _memoryResult();
      await _settle(tester);
      expect(api.requests, hasLength(2));

      await _signIn('b');
      await sender.retry();
      await _settle(tester);
      expect(api.requests, hasLength(2));
      await _end(tester);
    });

    testWidgets('a refreshed token of the same account still sends',
        (tester) async {
      await _blankApp(tester);
      api.lookup = Completer();
      final sender = _memoryResult();
      await _settle(tester);

      await SessionManager.saveToken(_token('a', 1));
      api.lookup!.complete();
      await _settle(tester);

      expect(api.completions.single.headers['Authorization'],
          'Bearer ${_token('a', 1)}');
      expect(sender.value, SendState.sent);
      await _end(tester);
    });
  });

  testWidgets('a retry sends the same values, without a second lookup',
      (tester) async {
    await _blankApp(tester);
    api.status = 500;
    final sender = _memoryResult();
    await _settle(tester);
    expect(sender.value, SendState.failed);
    expect(find.text(resultFailedMessage), findsOneWidget);

    api.status = 200;
    await sender.retry();
    await _settle(tester);
    expect(sender.value, SendState.sent);
    expect(api.requests, hasLength(3));
    expect(api.completions.map((r) => r.body).toSet(), hasLength(1));
    expect(json.decode(api.completions.last.body),
        {'id': 'act-1', 'score': 8.0, 'seconds_to_finish': 61.0});
    await sender.retry();
    expect(api.requests, hasLength(3));
    await _end(tester);
  });

  group('clock', () {
    testWidgets('starts from its start value and follows now', (tester) async {
      final c = clock(start: const Duration(seconds: 19));
      var ticks = 0;
      c.addListener(() => ticks++);
      time = time.add(const Duration(seconds: 5));
      expect(c.elapsed.inSeconds, 19);

      c.start();
      expect(c.elapsed.inSeconds, 19);
      // The ticks only redraw: with a standing now nothing moves.
      await tester.pump(const Duration(seconds: 3));
      expect(ticks, 3);
      expect(c.elapsed.inSeconds, 19);
      time = time.add(const Duration(seconds: 3));
      expect(c.elapsed.inSeconds, 22);

      c.stop();
      time = time.add(const Duration(seconds: 3));
      expect(c.elapsed.inSeconds, 22);
      await tester.pump(const Duration(seconds: 3));
      expect(ticks, 3);
      c.restart();
      time = time.add(const Duration(seconds: 2));
      expect(c.elapsed.inSeconds, 2);
      c.stop();
    });

    testWidgets('advances when calm and stops in dialogs', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final c = clock()..start();
      await tester.pumpWidget(
          _gameApp(_Game(kind: GameResultKind.button, clock: c)));
      time = time.add(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('5 s'), findsOneWidget);

      unawaited(showGameDialog<void>(tester.element(find.text('Acaba')),
          builder: (_) => const GameDialog(title: 'Encara no', buttons: [])));
      await _settle(tester);
      time = time.add(const Duration(seconds: 10));
      expect(c.elapsed.inSeconds, 5);

      NavigationService.navigatorKey.currentState!.pop();
      await _settle(tester);
      time = time.add(const Duration(seconds: 2));
      expect(c.elapsed.inSeconds, 7);
      c.stop();
      await _end(tester);
    });
  });

  group('result', () {
    Future<void> finish(WidgetTester tester, GameResultKind kind,
        {VoidCallback? onAgain}) async {
      await tester.pumpWidget(
          _gameApp(_Game(kind: kind, clock: clock(), onAgain: onAgain)));
      await tester.tap(_button('Acaba'));
      await _settle(tester);
    }

    for (final size in const [Size(1440, 900), Size(390, 844)]) {
      testWidgets('18 px, full-width buttons in order at $size',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await finish(tester, GameResultKind.button);

        final text = tester.widget<RichText>(find.descendant(
            of: find.text('Has trobat les 15 parelles.'),
            matching: find.byType(RichText)));
        expect(text.text.style!.fontSize, 18);
        final width = tester.getSize(find.byType(NsDialog)).width;
        expect(width, size.width < 600 ? size.width - 40 : 440 - 56);
        final send = _button('Envia els resultats'),
            again = _button('Juga de nou');
        expect(tester.getSize(send).width, width);
        expect(tester.getSize(again).width, width);
        expect(tester.getSize(send).height, greaterThanOrEqualTo(60));
        expect(tester.getSize(again).height, 60);
        expect(tester.getTopLeft(again).dy - tester.getBottomLeft(send).dy, 10);
        await _end(tester);
      });
    }

    testWidgets('on the button: one request, then activities and the toast',
        (tester) async {
      api.completion = Completer();
      await finish(tester, GameResultKind.button);
      expect(api.requests, isEmpty);

      await tester.tap(_button('Envia els resultats'));
      await tester.tap(_button('Envia els resultats'));
      await _settle(tester);
      await tester.tap(_button(_sending), warnIfMissed: false);
      await _settle(tester);
      expect(api.completions, hasLength(1));

      api.completion!.complete();
      await _settle(tester);
      expect(find.text('CATALOGUE'), findsOneWidget);
      expect(find.byType(NsDialog), findsNothing);
      expect(find.text(_recorded), findsOneWidget);
      await _end(tester);
    });

    testWidgets('on the button: a failure keeps the dialog', (tester) async {
      api.status = 500;
      await finish(tester, GameResultKind.button);
      await tester.tap(_button('Envia els resultats'));
      await _settle(tester);
      expect(find.byType(NsDialog), findsOneWidget);
      expect(find.text(resultFailedMessage), findsOneWidget);

      api.status = 200;
      await tester.tap(_button(_retry));
      await _settle(tester);
      expect(find.text('CATALOGUE'), findsOneWidget);
      expect(find.text(_recorded), findsOneWidget);
      expect(api.completions, hasLength(2));
      await _end(tester);
    });

    testWidgets('on the button: "Tanca" only after a failure, sends nothing',
        (tester) async {
      api
        ..completion = Completer()
        ..status = 500;
      await finish(tester, GameResultKind.button);
      expect(_button('Tanca'), findsNothing);

      await tester.tap(_button('Envia els resultats'));
      await _settle(tester);
      expect(_button(_sending), findsOneWidget);
      expect(_button('Tanca'), findsNothing);

      api.completion!.complete();
      await _settle(tester);
      expect(_button(_retry), findsOneWidget);
      expect(_button('Juga de nou'), findsOneWidget);
      expect(tester.widget<NsButton>(_button('Tanca')).kind, NsButtonKind.line);
      expect(tester.getTopLeft(_button('Tanca')).dy,
          greaterThan(tester.getTopLeft(_button(_retry)).dy));
      await tester.binding.handlePopRoute();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _settle(tester);
      expect(find.byType(NsDialog), findsOneWidget);

      final requests = api.requests.length;
      await tester.tap(_button('Tanca'));
      await _settle(tester);
      expect(find.text('CATALOGUE'), findsOneWidget);
      expect(find.byType(NsDialog), findsNothing);
      expect(api.requests, hasLength(requests));
      await _end(tester);
    });

    testWidgets('sorting: sent on opening, noted, closed to activities',
        (tester) async {
      await finish(tester, GameResultKind.sorting);
      expect(api.completions, hasLength(1));
      expect(find.text(_automatic), findsOneWidget);
      await tester.tap(_button('Tanca'));
      await _settle(tester);
      expect(find.text('CATALOGUE'), findsOneWidget);
      expect(find.text(_automatic), findsNothing);
      await _end(tester);
    });

    testWidgets('stroop: sent on opening, no note, back to the tests',
        (tester) async {
      await finish(tester, GameResultKind.stroop);
      expect(api.completions, hasLength(1));
      expect(find.text(_automatic), findsNothing);
      expect(find.text(_sending), findsNothing);
      await tester.tap(_button('Torna als tests'));
      await _settle(tester);
      expect(find.text('TESTS'), findsOneWidget);
      await _end(tester);
    });

    for (final kind in [GameResultKind.sorting, GameResultKind.stroop]) {
      testWidgets('${kind.name}: a failure can be repeated', (tester) async {
        api.status = 500;
        await finish(tester, kind);
        expect(find.text(resultFailedMessage), findsOneWidget);
        expect(find.text(_automatic), findsNothing);

        api.status = 200;
        await tester.tap(_button(_retry));
        await _settle(tester);
        expect(api.completions, hasLength(2));
        expect(find.byType(NsDialog), findsOneWidget);
        expect(find.text(resultFailedMessage), findsNothing);
        expect(find.text(_automatic),
            kind == GameResultKind.sorting ? findsOneWidget : findsNothing);
        await _end(tester);
      });
    }

    for (final (kind, button, status, toast) in [
      (GameResultKind.sorting, 'Tanca', 500, resultFailedMessage),
      (GameResultKind.stroop, 'Torna als tests', 500, resultFailedMessage),
      (GameResultKind.sorting, 'Tanca', 200, _automatic),
    ]) {
      testWidgets('${kind.name} left while sending, $status: a toast',
          (tester) async {
        api
          ..completion = Completer()
          ..status = status;
        await finish(tester, kind);
        await tester.tap(_button(button));
        await _settle(tester);
        expect(find.byType(NsDialog), findsNothing);
        expect(find.text(toast), findsNothing);

        api.completion!.complete();
        await _settle(tester);
        expect(find.text(toast), findsOneWidget);
        await _end(tester);
      });
    }

    for (final (name, close) in [
      (
        'Escape',
        (WidgetTester tester) =>
            tester.sendKeyEvent(LogicalKeyboardKey.escape)
      ),
      ('back', (WidgetTester tester) => tester.binding.handlePopRoute()),
    ]) {
      for (final kind in GameResultKind.values) {
        final stays = kind == GameResultKind.button;
        testWidgets('${kind.name}: $name ${stays ? 'keeps' : 'closes'} it',
            (tester) async {
          await finish(tester, kind);
          await close(tester);
          await _settle(tester);
          expect(find.byType(NsDialog), stays ? findsOneWidget : findsNothing);
          if (stays) {
            // The result is still there to be sent.
            await tester.tap(_button('Envia els resultats'));
            await _settle(tester);
            expect(api.completions, hasLength(1));
          }
          await _end(tester);
        });
      }
    }

    testWidgets('playing again drops the dialog and calls back',
        (tester) async {
      var again = 0;
      await finish(tester, GameResultKind.button, onAgain: () => again++);
      await tester.tap(_button('Juga de nou'));
      await _settle(tester);
      expect(again, 1);
      expect(find.byType(NsDialog), findsNothing);
      expect(api.requests, isEmpty);
      await _end(tester);
    });
  });

  group('frame', () {
    Widget intro() => GameFrame(
          title: 'Memory Monuments',
          level: '20 ítems en 45 segons',
          builder: (_, __) => GameIntro(
            steps: const [
              'Veuràs paraules de colors escrites en diferents colors.',
              'Selecciona el color en què està escrita la paraula.',
            ],
            onStart: () {},
            example: const [SizedBox(height: 150), Text('Aquí')],
          ),
        );

    Widget playing([String cards = '22 de 28']) => GameFrame(
          title: 'Memory Monuments',
          level: '15 parelles',
          onRestart: () {},
          stats: () => [
            ('Cartes', cards),
            ('Puntuació', '5,5'),
            ('Reacció', '1,8 s'),
            ('Temps restant', '01:13'),
          ],
          progress: () => .4,
          announcement: 'Correcte.',
          builder: (_, room) => SizedBox(height: room.height),
        );

    testWidgets('the heading of the introduction follows the window',
        (tester) async {
      final sizes = <Size, double>{
        const Size(1440, 900): 36,
        const Size(768, 1024): 33.152,
        const Size(360, 740): 28,
      };
      addTearDown(tester.view.reset);
      for (final MapEntry(key: size, value: px) in sizes.entries) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(_gameApp(intro()));
        await _settle(tester);
        expect(tester.widget<Text>(find.text('Com es juga')).style!.fontSize,
            closeTo(px, .001));
      }
    });

    testWidgets('the room of the board ends at the foot of the page',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      double? height;
      await tester.pumpWidget(_gameApp(GameFrame(
        title: 'T',
        level: 'L',
        stats: () => const [('Temps', '1')],
        builder: (_, room) {
          height = room.height;
          return SizedBox(key: const Key('board'), height: room.height);
        },
      )));
      expect(tester.getBottomLeft(find.byKey(const Key('board'))).dy, 900 - 16);
      expect(tester.getSize(find.byKey(const Key('board'))).width, 1120);
      expect(height, greaterThan(700));
      expect(
          tester.state<ScrollableState>(find.byType(Scrollable)).position
              .maxScrollExtent,
          0);
    });

    testWidgets('the gap under the statistics', (tester) async {
      addTearDown(tester.view.reset);
      for (final (size, gap) in const [
        (Size(1440, 900), 18.0),
        (Size(1366, 650), 8.0),
        (Size(360, 740), 10.0),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_gameApp(GameFrame(
          title: 'T',
          level: 'L',
          stats: () => const [('Temps', '1')],
          builder: (_, __) => const SizedBox(key: Key('board'), height: 1000),
        )));
        expect(
            tester.getTopLeft(find.byKey(const Key('board'))).dy -
                tester.getBottomLeft(find.byType(GameStats)).dy,
            gap,
            reason: '$size');
      }
    });

    testWidgets('the content keeps the margins of the design', (tester) async {
      addTearDown(tester.view.reset);
      // Window, then left edge, top and width of the content.
      const margins = [
        (Size(1440, 900), 160.0, 16.0, 1120.0),
        (Size(844, 390), 48.0, 16.0, 748.0),
        (Size(768, 1024), 20.0, 12.0, 728.0),
        (Size(360, 740), 20.0, 8.0, 320.0),
      ];
      for (final (size, x, y, width) in margins) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_gameApp(playing()));
        await _settle(tester);
        final back = find.byWidgetPredicate(
            (w) => w is NsIconButton && w.icon == NsIcon.back);
        expect(tester.getTopLeft(back), Offset(x, y), reason: '$size');
        expect(tester.getSize(find.byType(GameStats)).width, width,
            reason: '$size');
      }
    });

    testWidgets('four statistics keep one line at 390 px', (tester) async {
      final font = FontLoader('Inter')
        ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
      await font.load();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Future<Set<double>> lines(double scale,
          [String cards = '22 de 28']) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(MediaQuery(
          data: MediaQueryData(
              size: const Size(390, 844),
              textScaler: TextScaler.linear(scale)),
          child: _gameApp(playing(cards)),
        ));
        await _settle(tester);
        expect(tester.takeException(), isNull);
        return {
          for (final name in [
            'Cartes',
            'Puntuació',
            'Reacció',
            'Temps restant'
          ])
            tester.getTopLeft(find.text(name)).dy,
        };
      }

      double gap(String cards) =>
          tester.getTopLeft(find.text('Puntuació')).dx -
          tester.getTopRight(find.text(cards)).dx;
      expect(await lines(1), hasLength(1));
      expect(gap('22 de 28'), inExclusiveRange(7.9, 16));
      // A line that fits as it was is left as it was.
      expect(await lines(1, '7 de 28'), hasLength(1));
      expect(gap('7 de 28'), closeTo(16, .5));
      expect(await lines(1.5), hasLength(greaterThan(1)));
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('introduction fits every size at text scale $scale',
          (tester) async {
        await pumpAtSizes(tester, intro, textScale: scale);
      });

      testWidgets('header and statistics fit at text scale $scale',
          (tester) async {
        await pumpAtSizes(tester, playing, textScale: scale);
      });

      testWidgets('result dialog fits at text scale $scale', (tester) async {
        final c = clock();
        await pumpAtSizes(
          tester,
          () => _Game(kind: GameResultKind.button, clock: c),
          textScale: scale,
          act: () async {
            await tester.ensureVisible(_button('Acaba'));
            await tester.tap(_button('Acaba'));
            await _settle(tester);
          },
        );
      });
    }
  });
}
