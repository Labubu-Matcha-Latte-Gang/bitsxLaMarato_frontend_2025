// What joins two screens (the names that fly, the place that sinks back) and,
// over every route of the app, that nothing keeps moving.
import 'dart:ui' as ui;

import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/demo/demo_data.dart';
import 'package:bitsxlamarato_frontend_2025/demo/demo_http_client.dart';
import 'package:bitsxlamarato_frontend_2025/domain/activity_registry.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/activity_row.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/activities/games/game_frame.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/landing_screen.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/landing_scroll.dart';
import 'package:bitsxlamarato_frontend_2025/main.dart';
import 'package:bitsxlamarato_frontend_2025/routing/page_transition.dart';
import 'package:bitsxlamarato_frontend_2025/routing/patient_key.dart';
import 'package:bitsxlamarato_frontend_2025/routing/routes.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/motion.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/widgets/buttons.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/doctor.dart';
import 'utils/test_secure_storage.dart';

/// What an address needs beside its path.
final _queries = {
  '/doctor/patient': '?p=${patientKey(DemoData.demoPatientEmail)}',
};

NavigatorState get _navigator => NavigationService.navigatorKey.currentState!;

void _window(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void _calm(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// The demo that [path] needs, answering at once, or no session.
Future<void> _session(String path) async {
  SharedPreferences.setMockInitialValues({});
  SessionManager.configure(secureStore: InMemorySecureStore());
  ApiService.reset();
  await DemoMode.deactivate();
  await SessionManager.logout();
  final role = path.startsWith('/doctor')
      ? 'doctor'
      : resolveRoute(path, SessionKind.none, respondedToday: false) ==
                  '/auth' &&
              !path.startsWith('/auth')
          ? 'patient'
          : null;
  if (role == null) return;
  await DemoMode.activate(role: role);
  ApiService.setDemoClient(DemoHttpClient(role: role, delay: Duration.zero));
}

/// Lets answers and files arrive without moving the clock on.
Future<void> _arrive(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(Duration.zero);
  }
}

final _shot = GlobalKey();

Future<Uint8List> _pixels(WidgetTester tester) async {
  final boundary =
      _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return data!.buffer.asUint8List();
  }))!;
}

Future<AppState> _open(WidgetTester tester, String address) async {
  final state = AppState();
  addTearDown(state.dispose);
  await tester.pumpWidget(RepaintBoundary(
    key: _shot,
    child: MyApp(appState: state, initialRoute: address),
  ));
  return state;
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
}

/// The screen asked for, with its data: not the sign-in, not an error box.
void _expectScreen(WidgetTester tester, String path) {
  final titles = tester.widgetList<Title>(find.byType(Title));
  expect(titles.map((t) => t.title), contains(routeTitle(path)), reason: path);
  expect(find.text('Torna-ho a provar'), findsNothing, reason: path);
  expect(find.textContaining('carregant'), findsNothing, reason: path);
  if (path == '/doctor/patient') {
    expect(find.text('Demo Pacient'), findsWidgets);
  }
}

Future<void> _steps(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

TextStyle _styleOf(WidgetTester tester, Finder text) => tester
    .renderObject<RenderParagraph>(
        find.descendant(of: text, matching: find.byType(RichText)))
    .text
    .style!;

/// Whether [finder]'s text can be seen: not a name's empty place.
bool _seen(WidgetTester tester, Finder finder) => tester
    .widgetList<Opacity>(
        find.ancestor(of: finder, matching: find.byType(Opacity)))
    .every((o) => o.opacity > 0);

/// The texts of the names in flight: those no screen reader reads.
Finder _flying(String name) => find.descendant(
    of: find.byType(ExcludeSemantics),
    matching:
        find.descendant(of: find.byType(FittedBox), matching: find.text(name)));

void main() {
  tearDown(() async {
    await DemoMode.deactivate();
    await SessionManager.logout();
    ApiService.reset();
    NavigationService.takeMessage();
  });

  for (final path in routePaths) {
    final address = '$path${_queries[path] ?? ''}';

    testWidgets('calm: $path shows its last frame at once', (tester) async {
      _window(tester, const Size(1440, 900));
      _calm(tester);
      await _session(path);
      await _open(tester, address);
      await _arrive(tester);
      _expectScreen(tester, path);
      expect(tester.binding.transientCallbackCount, 0);
      final first = await _pixels(tester);
      await _steps(tester, 30);
      expect(tester.binding.transientCallbackCount, 0);
      final last = await _pixels(tester);
      expect(listEquals(first, last), isTrue);
      await _close(tester);
    });

    testWidgets('$path: nothing runs 3 seconds after opening', (tester) async {
      _window(tester, const Size(1440, 900));
      await _session(path);
      await _open(tester, address);
      await _arrive(tester);
      await _steps(tester, 30);
      _expectScreen(tester, path);
      expect(tester.binding.transientCallbackCount, 0, reason: path);
      expect(tester.binding.hasScheduledFrame, isFalse, reason: path);
      await _close(tester);
    });
  }

  group('a patient’s name', () {
    const long = 'Maria de la Concepció Exemple i Mostra';
    setUp(signInDoctor);
    tearDown(signOut);

    Future<void> list(WidgetTester tester,
        {Size size = const Size(1440, 900), double textScale = 1}) async {
      _window(tester, size);
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      FakeBackend(
        people: {
          'one': ('Anna', 'Prova'),
          'two': ('Anna', 'Prova'),
          'long': ('Maria de la Concepció', 'Exemple i Mostra'),
        },
        mine: ['one', 'two', 'long'],
        activity: {},
      );
      await _open(tester, '/doctor');
      await _steps(tester, 10);
    }

    Future<void> openLong(WidgetTester tester) async {
      await tester.ensureVisible(find.text(long));
      await tester.pump();
      await tester.tap(find.text(long));
      await tester.pump();
      await tester.pump();
    }

    for (final (size, scale) in [
      (const Size(1440, 900), 1.0),
      (const Size(768, 1024), 1.0),
      (const Size(390, 844), 2.0),
      (const Size(360, 740), 1.0),
    ]) {
      testWidgets('flies there and back at ${size.width.toInt()}, text $scale',
          (tester) async {
        final semantics = tester.ensureSemantics();
        await list(tester, size: size, textScale: scale);
        final start = tester.getRect(find.text(long));
        await openLong(tester);
        // The shuttle starts where the row's name stood.
        expect(tester.getRect(_flying(long)).topLeft.dx,
            closeTo(start.left, 1));
        // One text, the page title's, not two cross-fading ones.
        final flown = _styleOf(tester, _flying(long));
        // The heading keeps its name for a screen reader all along.
        expect(find.bySemanticsLabel(long), findsWidgets);
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 30));
          expect(tester.takeException(), isNull);
        }
        await _steps(tester, 10);
        expect(_flying(long), findsNothing);
        expect(find.text(long), findsOneWidget);
        expect(_seen(tester, find.text(long)), isTrue);
        expect(flown, _styleOf(tester, find.text(long)));

        _navigator.pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(_flying(long), findsOneWidget);
        expect(_styleOf(tester, _flying(long)), flown);
        await _steps(tester, 10);
        expect(_flying(long), findsNothing);
        expect(_seen(tester, find.text(long)), isTrue);
        expect(tester.takeException(), isNull);
        semantics.dispose();
        await _close(tester);
      });
    }

    testWidgets('two patients of one name, and Back during the flight',
        (tester) async {
      await list(tester);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Anna Prova').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        _navigator.pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        // And at once the other one.
        await tester.tap(find.text('Anna Prova').last, warnIfMissed: false);
        await tester.pump();
        await _steps(tester, 10);
        expect(tester.takeException(), isNull);
        _navigator.popUntil((route) => route.isFirst);
        await _steps(tester, 10);
      }
      expect(find.text('Anna Prova'), findsNWidgets(2));
      for (var i = 0; i < 2; i++) {
        expect(_seen(tester, find.text('Anna Prova').at(i)), isTrue);
      }
      await _close(tester);
    });

    testWidgets('is gone the moment the session ends in flight',
        (tester) async {
      await list(tester);
      await openLong(tester);
      await tester.pump(const Duration(milliseconds: 100));
      expect(_flying(long), findsOneWidget);
      await tester.runAsync(SessionManager.logout);
      await tester.pump();
      expect(find.text(long), findsNothing);
      await _steps(tester, 10);
      expect(find.text(long), findsNothing);
      expect(tester.takeException(), isNull);
      await _close(tester);
    });

    testWidgets('does not fly under reduced motion, nor from an address',
        (tester) async {
      _calm(tester);
      await list(tester);
      await openLong(tester);
      expect(find.byType(Hero), findsNothing);
      expect(find.text(long), findsOneWidget);
      await _close(tester);

      // Opened by its address, as after a reload: no flight, Back works.
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      await _open(
          tester, '/doctor/patient?p=${patientKey('long@exemple.test')}');
      await _steps(tester, 10);
      expect(_flying(long), findsNothing);
      expect(_seen(tester, find.text(long)), isTrue);
      _navigator.pop();
      await _steps(tester, 10);
      expect(_seen(tester, find.text(long)), isTrue);
      expect(tester.takeException(), isNull);
      await _close(tester);
    });
  });

  group('a game’s title', () {
    testWidgets('flies from the opened row, and Back flies it home',
        (tester) async {
      _window(tester, const Size(390, 844));
      await _session('/activities');
      await _open(tester, '/activities');
      await _arrive(tester);
      await tester.enterText(find.byType(TextField), 'memory');
      await _steps(tester, 10);
      await tester.tap(find.byType(ActivityRow).first);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final title = tester.widget<GameFrame>(find.byType(GameFrame)).title;
      expect(_flying(title), findsOneWidget);
      await _steps(tester, 10);
      expect(find.text(title), findsOneWidget);
      expect(tester.takeException(), isNull);
      _navigator.pop();
      await _steps(tester, 10);
      expect(_seen(tester, find.text(title)), isTrue);
      expect(tester.takeException(), isNull);
      await _close(tester);
    });

    testWidgets('flies from the Stroop tile, and back to it', (tester) async {
      _window(tester, const Size(1440, 900));
      await _session('/tests');
      await _open(tester, '/tests');
      await _arrive(tester);
      await _steps(tester, 10);
      await tester.tap(find.text('Stroop Test'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final title = tester.widget<GameFrame>(find.byType(GameFrame)).title;
      expect(_flying(title), findsOneWidget);
      await _steps(tester, 10);
      _navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(_flying(title), findsOneWidget);
      await _steps(tester, 10);
      expect(_seen(tester, find.text('Stroop Test')), isTrue);
      expect(tester.takeException(), isNull);
      await _close(tester);
    });

    testWidgets('flies from the recommended card', (tester) async {
      _window(tester, const Size(1440, 900));
      await _session('/recommended');
      await _open(tester, '/recommended');
      await _arrive(tester);
      await tester.tap(find.text('Comença l’activitat'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final title = tester.widget<GameFrame>(find.byType(GameFrame)).title;
      expect(_flying(title), findsWidgets);
      await _steps(tester, 10);
      expect(tester.takeException(), isNull);
      await _close(tester);
    });

    testWidgets('a screen with one game twice still flies one of them',
        (tester) async {
      _window(tester, const Size(1440, 900));
      final twice = [
        for (final title in ['Sorting', 'Iniciació Guiada'])
          CatalogueItem.fromEntry(lookupActivity(title)!),
      ];
      expect(twice.first.route, twice.last.route);
      await tester.pumpWidget(MaterialApp(
        theme: nsTheme(Brightness.dark),
        navigatorKey: NavigationService.navigatorKey,
        home: Material(
          child: Builder(
            builder: (context) => Column(children: [
              for (final item in twice)
                ActivityRow(
                  item: item,
                  demo: true,
                  onPressed: () => _navigator.push(MaterialPageRoute<void>(
                    builder: (_) => Center(
                      child: SharedName(
                          tag: gameTitleTag(item.route),
                          child: const Text('Joc')),
                    ),
                  )),
                ),
            ]),
          ),
        ),
      ));
      for (final i in [0, 1]) {
        await tester.tap(find.byType(ActivityRow).at(i));
        await _steps(tester, 10);
        expect(tester.takeException(), isNull);
        _navigator.pop();
        await _steps(tester, 10);
        expect(tester.takeException(), isNull);
      }
    });
  });

  testWidgets('the mic, the nav pill and the family tiles move as Spec 3.2',
      (tester) async {
    _window(tester, const Size(390, 844));
    await _session('/patient');
    await _open(tester, '/patient');
    await _arrive(tester);
    final mic = tester
        .widgetList<AnimatedScale>(find.byType(AnimatedScale))
        .where((w) => w.duration == NsDuration.micHover);
    expect(mic.single.curve, NsCurve.out);
    expect(
        tester
            .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
            .where((w) => w.duration == NsDuration.navPill),
        isNotEmpty);
    _navigator.pushNamed('/activities');
    await _steps(tester, 10);
    await _arrive(tester);
    await _steps(tester, 10);
    final tile = find.ancestor(
        of: find.text('Memory'), matching: find.byType(NsPressable));
    expect(tester.widget<NsPressable>(tile.first).pressScale, .985);
    await _close(tester);
  });

  group('the place that is left', () {
    test('is whole at every rest and gone back after 80% of the way', () {
      // A place as tall as the window, one taller, and the last.
      const heights = [900.0, 1200.0, 900.0];
      final ranges = restRanges(heights, 900);
      for (final (i, (lo, hi)) in ranges.indexed) {
        for (final rest in [0.0, lo, hi]) {
          if (rest > hi) continue;
          expect(leaveProgress(ranges[i], heights[i], 900, rest), 0);
        }
        expect(leaveProgress(ranges[i], heights[i], 900, hi + 360), .5);
        expect(leaveProgress(ranges[i], heights[i], 900, hi + 720), 1);
        // Out of the window.
        expect(leaveProgress(ranges[i], heights[i], 900, lo + heights[i]), 0);
      }
    });

    for (final size in [const Size(1440, 900), const Size(844, 390)]) {
      for (final still in [false, true]) {
        testWidgets(
            'on the landing at ${size.width.toInt()}'
            '${still ? ', calm' : ''}', (tester) async {
          _window(tester, size);
          if (still) _calm(tester);
          await tester.pumpWidget(MaterialApp(
            theme: nsTheme(Brightness.dark),
            home: const LandingScreen(),
          ));
          await _steps(tester, 30);
          final scroll = tester
              .widget<LandingLeave>(find.byType(LandingLeave).first)
              .scroll;
          double opacity(int i) => tester
              .widget<Opacity>(find
                  .descendant(
                      of: find.byType(LandingLeave).at(i),
                      matching: find.byType(Opacity))
                  .first)
              .opacity;

          for (final (i, (lo, hi)) in scroll.ranges.indexed) {
            for (final rest in [lo, hi]) {
              scroll.controller.jumpTo(
                  rest.clamp(0, scroll.controller.position.maxScrollExtent));
              await tester.pump();
              expect(opacity(i), 1, reason: 'place $i at $rest');
            }
          }

          final hi = scroll.ranges.first.$2;
          // Half of the 80%, whatever room the bars leave.
          scroll.controller
              .jumpTo(hi + scroll.controller.position.viewportDimension * .4);
          await tester.pump();
          expect(opacity(0), still ? 1 : closeTo(.575, .001));
          expect(opacity(1), 1);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });
}
