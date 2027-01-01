// The rule by which the landing moves: one place for each gesture, and a place
// taller than the window scrolls inside its limits first.
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/landing_scroll.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// A window of 900: the second place is taller than it.
const _heights = [900.0, 1500.0, 900.0];

void main() {
  test('resting ranges and the nearest place', () {
    final ranges = restRanges(_heights, 900);
    expect(ranges, [(0.0, 0.0), (900.0, 1500.0), (2400.0, 2400.0)]);
    expect(placeNear(ranges, 440), 0);
    expect(placeNear(ranges, 460), 1);
    expect(placeNear(ranges, 1200), 1);
  });

  test('a released drag', () {
    final ranges = restRanges(_heights, 900);
    double rest(double from, double pixels, [double velocity = 0]) =>
        landingRest(
            ranges: ranges,
            viewport: 900,
            from: from,
            pixels: pixels,
            velocity: velocity);
    expect(rest(0, 71), 0, reason: 'under 8%');
    expect(rest(0, 73), 900, reason: 'over 8%');
    expect(rest(0, 30, 500), 900, reason: 'the speed passes the limit');
    expect(rest(0, 250, -2000), 0, reason: 'flicked back');
    expect(rest(900, 860), 900);
    expect(rest(900, 650), 0, reason: 'backwards');
    expect(rest(2400, 2150), 1500,
        reason: 'back into the bottom of the tall one');
    expect(rest(900, 1200), 1200, reason: 'free inside the tall place');
    expect(rest(1400, 1500, 4000), 1500, reason: 'a fling stops at its edge');
    expect(rest(1500, 1600), 2400, reason: 'from its edge, on');
    expect(dragLimits(ranges, 0), (0.0, 900.0));
    expect(dragLimits(ranges, 1200), (900.0, 1500.0));
    expect(dragLimits(ranges, 900), (0.0, 1500.0));
  });

  group('on screen', () {
    late LandingScroll scroll;

    Future<void> pump(WidgetTester tester, {bool calm = false}) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      scroll = LandingScroll(heights: () => _heights)..isCalm = calm;
      addTearDown(scroll.dispose);
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(1440, 900)),
          child: LandingWheel(
            scroll: scroll,
            child: SingleChildScrollView(
              controller: scroll.controller,
              physics:
                  LandingPhysics(scroll, parent: const ClampingScrollPhysics()),
              child: Column(children: [
                for (final h in _heights) SizedBox(height: h, width: 1440),
              ]),
            ),
          ),
        ),
      ));
    }

    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    var clock = Duration.zero;

    /// One wheel gesture: [events] of [delta], 16 ms apart, after a pause.
    Future<void> wheel(WidgetTester tester, double delta,
        {int events = 1, bool settle = true}) async {
      clock += const Duration(seconds: 1);
      mouse.hover(const Offset(700, 450));
      for (var i = 0; i < events; i++) {
        clock += const Duration(milliseconds: 16);
        await tester.sendEventToBinding(
            mouse.scroll(Offset(0, delta), timeStamp: clock));
        await tester.pump(const Duration(milliseconds: 16));
      }
      if (settle) await tester.pumpAndSettle();
    }

    double pixels() => scroll.controller.position.pixels;

    testWidgets('wheel 120 and wheel 600 each move one place', (tester) async {
      await pump(tester);
      await wheel(tester, 120);
      expect(pixels(), 900);
      await wheel(tester, -600);
      expect(pixels(), 0);
      await wheel(tester, 600);
      expect(pixels(), 900);
    });

    testWidgets('a long gesture, outlasting the move, is one place',
        (tester) async {
      await pump(tester);
      await wheel(tester, 5, events: 120);
      expect(pixels(), 900);
    });

    testWidgets('a small one is nothing', (tester) async {
      await pump(tester);
      await wheel(tester, 30, events: 2);
      expect(pixels(), 0);
    });

    testWidgets('the taller place scrolls freely and only then moves on',
        (tester) async {
      await pump(tester);
      await wheel(tester, 120);
      await wheel(tester, 250);
      expect(pixels(), 1150);
      await wheel(tester, 100, events: 8);
      expect(pixels(), 1500, reason: 'stops at the edge');
      await wheel(tester, 120);
      expect(pixels(), 2400);
      await wheel(tester, -120);
      expect(pixels(), 1500, reason: 'back to the bottom of the tall one');
      await wheel(tester, -250);
      expect(pixels(), 1250);
      await wheel(tester, -900);
      expect(pixels(), 900, reason: 'stops at its top');
      await wheel(tester, -120);
      expect(pixels(), 0);
    });

    testWidgets('a swipe of 250 moves one place, both ways', (tester) async {
      await pump(tester);
      final view = find.byType(SingleChildScrollView);
      Future<void> swipe(double dy,
          [Duration time = const Duration(seconds: 1)]) async {
        await tester.timedDrag(view, Offset(0, -dy), time);
        await tester.pumpAndSettle();
      }

      await swipe(250);
      expect(pixels(), 900);
      await swipe(-250);
      expect(pixels(), 0);
      await swipe(40);
      expect(pixels(), 0);
      await swipe(300, const Duration(milliseconds: 80));
      expect(pixels(), 900, reason: 'a hard fling is still one place');
      await swipe(300);
      expect(pixels(), inInclusiveRange(1200, 1400),
          reason: 'free in the tall place, with its momentum');
    });

    testWidgets('keys step through the taller place', (tester) async {
      await pump(tester);
      scroll.step(1);
      await tester.pumpAndSettle();
      expect(pixels(), 900);
      scroll.step(1);
      await tester.pumpAndSettle();
      expect(pixels(), 1500, reason: '70% of the window, clamped');
      scroll.step(1);
      await tester.pumpAndSettle();
      expect(pixels(), 2400);
      scroll.step(-1);
      await tester.pumpAndSettle();
      expect(pixels(), 1500);
    });

    testWidgets('calm: there at once', (tester) async {
      await pump(tester, calm: true);
      await wheel(tester, 120, settle: false);
      expect(pixels(), 900);
      await tester.timedDrag(find.byType(SingleChildScrollView),
          const Offset(0, 250), const Duration(seconds: 1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(pixels(), 0);
    });
  });
}
