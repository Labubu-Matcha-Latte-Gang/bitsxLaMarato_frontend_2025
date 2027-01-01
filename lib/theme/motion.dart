// Curves and durations of the design's animations.
import 'package:flutter/widgets.dart';

import '../app_state.dart';
import '../platform/platform.dart';

/// Whether animations must show their last frame at once. Flutter web does not
/// report the browser's reduced-motion preference, so it is asked directly.
bool calm(BuildContext context) {
  // Rebuilds the caller when the preference changes while the app runs.
  AppScope.maybeOf(context);
  return MediaQuery.disableAnimationsOf(context) || reducedMotion;
}

abstract final class NsCurve {
  static const out = Cubic(.23, 1, .32, 1); // entering
  static const inOut = Cubic(.77, 0, .175, 1); // moving, turning
  static const turn = Cubic(.2, .8, .2, 1); // cards
}

abstract final class NsDuration {
  static const press = Duration(milliseconds: 160);
  static const hoverFill = Duration(milliseconds: 150);
  static const hoverMove = Duration(milliseconds: 200);
  static const nextArrow = Duration(milliseconds: 250);
  static const micHover = Duration(milliseconds: 150);
  static const navPill = Duration(milliseconds: 200);
  static const tileArtHover = Duration(milliseconds: 350);

  // Landing.
  static const dock = Duration(milliseconds: 500);
  static const barGround = Duration(milliseconds: 150);
  static const barGroundTight = Duration(milliseconds: 200);
  static const reveal = Duration(milliseconds: 600);
  static const revealMove = Duration(milliseconds: 700);
  static const headline = Duration(milliseconds: 900);
  static const fog = Duration(milliseconds: 900);
  static const person = Duration(milliseconds: 500);
  static const personMove = Duration(milliseconds: 600);
  static const personFill = Duration(milliseconds: 400);
  static const figureLabel = Duration(milliseconds: 400);
  static const spokenWord = Duration(milliseconds: 350);
  static const stepNode = Duration(milliseconds: 450);
  static const metricHighlight = Duration(milliseconds: 250);
  static const stepPanelFade = Duration(milliseconds: 250);
  static const stepPanelIn = Duration(milliseconds: 350);
  static const stepPanelOut = Duration(milliseconds: 120);
  static const stepDot = Duration(milliseconds: 250);
  static const stepDotFade = Duration(milliseconds: 150);
  static const demoCardFlip = Duration(milliseconds: 550);

  // Between screens and tabs.
  static const pageOut = Duration(milliseconds: 140);
  static const pageIn = Duration(milliseconds: 320);
  static const sharedName = Duration(milliseconds: 360);
  static const tabIndicator = Duration(milliseconds: 320);
  static const tabContent = Duration(milliseconds: 260);

  // Content.
  static const listItem = Duration(milliseconds: 360);
  static const recorderStatus = Duration(milliseconds: 320);
  static const lineDraw = Duration(milliseconds: 800);
  static const pointFade = Duration(milliseconds: 250);
  static const areaBar = Duration(milliseconds: 700);
  static const countUp = Duration(milliseconds: 650);
  static const seriesChange = Duration(milliseconds: 360);

  // Games.
  static const cardDeal = Duration(milliseconds: 320);
  static const cardTurn = Duration(milliseconds: 420);
  static const wordleReveal = Duration(milliseconds: 400);
  static const cardFan = Duration(milliseconds: 500);
  static const progressBar = Duration(milliseconds: 300);
  static const flipCard = Duration(milliseconds: 500);

  // Overlays.
  static const dialogIn = Duration(milliseconds: 300);
  static const sheetIn = Duration(milliseconds: 380);
  static const dialogOut = Duration(milliseconds: 160);
  static const backdrop = Duration(milliseconds: 200);
  static const toast = Duration(milliseconds: 300);
  static const skeleton = Duration(milliseconds: 1400);
  static const chevron = Duration(milliseconds: 200);
}
