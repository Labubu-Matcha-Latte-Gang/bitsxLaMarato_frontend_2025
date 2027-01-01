// The thread: its path through given boxes, its gaps, and that it rests.
import 'dart:math' as math;

import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/landing_screen.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/places/speech_place.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/thread_painter.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/thread_path.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/test_secure_storage.dart';

/// Boxes of each kind, one place of 800 px after the other.
List<ThreadRun> _runs(double width) {
  Rect box(double top, double height) =>
      Rect.fromLTWH(width * .1, top, width * .8, height);
  return [
    ThreadRun(ThreadKind.voice, 0, box(300, 100)),
    ThreadRun(ThreadKind.flat, 1, box(880, 6)),
    ThreadRun(ThreadKind.words, 2, box(1900, 60),
        parts: [
          Rect.fromLTWH(width * .1, 1900, width * .2, 40),
          Rect.fromLTWH(width * .3, 1901, width * .2, 40),
          Rect.fromLTWH(width * .1, 1960, width * .3, 40),
        ],
        hesitation: 1),
    ThreadRun(ThreadKind.nodes, 3, box(2600, 90)),
    ThreadRun(ThreadKind.faces, 4, box(3500, 200), parts: [
      box(3500, 96),
      box(3620, 96),
    ]),
    ThreadRun(ThreadKind.end, 4, box(3800, 60),
        parts: [Rect.fromLTWH(width * .1, 3800, 150, 60)]),
  ];
}

/// The points of [path] every 2 px.
Iterable<Offset> _points(Path path) sync* {
  for (final metric in path.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += 2) {
      yield metric.getTangentForOffset(at)!.position;
    }
  }
}

void main() {
  for (final width in [360.0, 768.0, 1440.0]) {
    test('the path at $width crosses from side to side inside the width', () {
      final woven = weave(_runs(width), width);
      final lane = threadLane(width);
      expect(lane, width < 700 ? 10 : (width < 1100 ? 26 : 46));
      // Each visit of a lane is one turn down the page: every row but the
      // first is reached by one, and the lines are seven.
      var turns = 0;
      var inLane = false;
      for (final p in _points(woven.path)) {
        expect(p.dx, inInclusiveRange(-.01, width + .01));
        final side =
            (p.dx - lane).abs() < .6 || (p.dx - (width - lane)).abs() < .6;
        if (side && !inLane) turns++;
        inLane = side;
      }
      // The voice starts at the edge and passes the left lane on its way.
      expect(turns, inInclusiveRange(8, 9));
      expect(woven.marks, hasLength(5));
      for (var i = 1; i < 5; i++) {
        expect(woven.marks[i], greaterThan(woven.marks[i - 1]));
      }
      expect(woven.marks.last, woven.length);
      // It stops inside the last buttons.
      final end = _points(woven.path).last;
      expect(end.dy, closeTo(3830, 1));
    });

    test('at $width the line stops at the hesitation word and runs flat', () {
      final woven = weave(_runs(width), width);
      final word = _runs(width)[2].parts[1];
      final gap =
          Rect.fromLTWH(word.left, word.bottom - 3 - 9, word.width - 6, 18);
      // The voice's pause, then the word.
      expect(woven.gaps, hasLength(2));
      expect(woven.gaps.first.left, closeTo(width * .42, .01));
      expect(woven.gaps.last.left, gap.left);
      expect(woven.gaps.last.width, gap.width);
      final y = _runs(width)[2].parts[0].bottom - 3;
      var under = 0.0, elsewhere = 0.0;
      for (final p in _points(woven.path)) {
        if ((p.dy - y).abs() > 5 || p.dx < width * .1) continue;
        final off = (p.dy - y).abs();
        if (p.dx > gap.left && p.dx < gap.right) {
          under = math.max(under, off);
        } else if (p.dx < gap.left - 8) {
          elsewhere = math.max(elsewhere, off);
        }
      }
      expect(under, lessThan(.1));
      expect(elsewhere, greaterThan(2));
    });
  }

  test('the solid part follows the page between the places', () {
    const marks = [100.0, 300.0, 700.0];
    const tops = [0.0, 800.0, 1600.0];
    expect(threadGoal(marks, tops, 0), 100);
    expect(threadGoal(marks, tops, 400), 200);
    expect(threadGoal(marks, tops, 800), 300);
    expect(threadGoal(marks, tops, 1200), 500);
    expect(threadGoal(marks, tops, 1600), 700);
    expect(threadGoal(marks, tops, 2000), 700);
  });

  group('on the landing', () {
    late AppState state;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SessionManager.configure(secureStore: InMemorySecureStore());
      state = AppState();
    });

    tearDown(() => state.dispose());

    Future<void> pump(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(AppScope(
        state: state,
        child: MaterialApp(
          theme: nsTheme(Brightness.dark),
          home: ListenableBuilder(
            listenable: state,
            builder: (_, __) => const LandingScreen(),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    LandingThread thread(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<ThreadPainter>()
        .first
        .thread;

    for (final lang in ['ca', 'en']) {
      for (final size in const [Size(1440, 900), Size(390, 844)]) {
        testWidgets('it has its boxes from all five places, $size in $lang',
            (tester) async {
          await state.setLanguage(lang);
          await pump(tester, size);
          final runs = thread(tester).runs;
          expect(runs, hasLength(6));
          expect(
              runs.map((run) => run.kind).toSet(), ThreadKind.values.toSet());
          expect(runs.map((run) => run.place).toSet(), {0, 1, 2, 3, 4});
          expect(runs[2].parts, hasLength(speechWords.length));
          // Every box lies inside its own place.
          final tops = thread(tester).tops;
          for (final run in runs) {
            expect(run.box.top, greaterThan(tops[run.place]));
            if (run.place < 4) {
              expect(run.box.bottom, lessThan(tops[run.place + 1]));
            }
          }
        });
      }
    }

    testWidgets('no ticker runs while nothing moves', (tester) async {
      await pump(tester, const Size(1440, 2000));
      expect(thread(tester).moving, isFalse);
      expect(tester.binding.transientCallbackCount, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(thread(tester).moving, isTrue);
      await tester.pumpAndSettle();
      expect(thread(tester).moving, isFalse);
      expect(tester.binding.transientCallbackCount, 0);
      final woven = thread(tester).woven!;
      expect(thread(tester).drawn, closeTo(woven.marks[1], 1));
    });

    testWidgets('the boxes are where the entrance leaves them', (tester) async {
      await pump(tester, const Size(1440, 2000));
      // The last place has not entered yet: its boxes are taken as laid out.
      final before = [for (final run in thread(tester).runs) run.box];
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect([for (final run in thread(tester).runs) run.box], before);
    });
  });
}
