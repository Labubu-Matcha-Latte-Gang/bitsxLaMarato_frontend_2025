// Design tokens: colours, radii and the widths and heights the layout changes at.
import 'package:flutter/material.dart';

/// Every colour of the design. Inside the royal area use [dark] in both themes.
@immutable
class NsColors extends ThemeExtension<NsColors> {
  const NsColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.line,
    required this.outline,
    required this.ink,
    required this.ink2,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.warn,
    required this.error,
    required this.royal,
    required this.onRoyal,
    required this.onRoyalMuted,
    required this.royalTonal,
    required this.place2,
    required this.place4,
    required this.place5,
    required this.mark,
    required this.peerCell,
    required this.stage,
    required this.cardFace,
    required this.cardEdge,
    required this.backdrop,
  });

  final Color bg, surface, surface2, line, outline, ink, ink2;
  final Color accent, onAccent, accentSoft, warn, error;
  final Color royal, onRoyal, onRoyalMuted, royalTonal;

  /// Grounds of the second, fourth and fifth place of the landing.
  final Color place2, place4, place5;
  final Color mark, peerCell, stage, cardFace, cardEdge, backdrop;

  static const dark = NsColors(
    bg: Color(0xFF1E2124),
    surface: Color(0xFF282C32),
    surface2: Color(0xFF353B44),
    line: Color(0xFF4A515C),
    outline: Color(0xFF8E99AA),
    ink: Color(0xFFF1F5FB),
    ink2: Color(0xFFBEC8D6),
    accent: Color(0xFFBBDCFF),
    onAccent: Color(0xFF0B2A57),
    accentSoft: Color(0xFF2C405E),
    warn: Color(0xFFF2C078),
    error: Color(0xFFFFB4A9),
    royal: Color(0xFF143C85),
    onRoyal: Color(0xFFD3E1F7),
    onRoyalMuted: Color(0xFFB5CBEF),
    royalTonal: Color(0xFF0E2E68),
    place2: Color(0xFF363D48),
    place4: Color(0xFF131619),
    place5: Color(0xFF263A5A),
    mark: Color(0xFFC4E0FF),
    peerCell: Color(0xFF30373F),
    stage: Color(0xFF14171B),
    cardFace: Color(0xFFFBFAF5),
    cardEdge: Color(0xFFC9CCD2),
    backdrop: Color.fromRGBO(8, 12, 20, .66),
  );

  static const light = NsColors(
    bg: Color(0xFFF3F6FB),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFE4ECF7),
    line: Color(0xFFCBD5E4),
    outline: Color(0xFF66758C),
    ink: Color(0xFF0F172A),
    ink2: Color(0xFF42506A),
    accent: Color(0xFF1C54B2),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFDCE8FB),
    warn: Color(0xFF8A5200),
    error: Color(0xFFA8281C),
    royal: Color(0xFF143C85),
    onRoyal: Color(0xFFD3E1F7),
    onRoyalMuted: Color(0xFFB5CBEF),
    royalTonal: Color(0xFF0E2E68),
    place2: Color(0xFFD3DEEC),
    place4: Color(0xFFFFFFFF),
    place5: Color(0xFFDCE8FB),
    mark: Color(0xFF1C54B2),
    peerCell: Color(0xFFEDF3FC),
    stage: Color(0xFF14171B),
    cardFace: Color(0xFFFBFAF5),
    cardEdge: Color(0xFFC9CCD2),
    backdrop: Color.fromRGBO(8, 12, 20, .66),
  );

  static NsColors of(BuildContext context) =>
      Theme.of(context).extension<NsColors>()!;

  @override
  NsColors copyWith() => this;

  @override
  NsColors lerp(NsColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return NsColors(
      bg: mix(bg, other.bg),
      surface: mix(surface, other.surface),
      surface2: mix(surface2, other.surface2),
      line: mix(line, other.line),
      outline: mix(outline, other.outline),
      ink: mix(ink, other.ink),
      ink2: mix(ink2, other.ink2),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      accentSoft: mix(accentSoft, other.accentSoft),
      warn: mix(warn, other.warn),
      error: mix(error, other.error),
      royal: mix(royal, other.royal),
      onRoyal: mix(onRoyal, other.onRoyal),
      onRoyalMuted: mix(onRoyalMuted, other.onRoyalMuted),
      royalTonal: mix(royalTonal, other.royalTonal),
      place2: mix(place2, other.place2),
      place4: mix(place4, other.place4),
      place5: mix(place5, other.place5),
      mark: mix(mark, other.mark),
      peerCell: mix(peerCell, other.peerCell),
      stage: mix(stage, other.stage),
      cardFace: mix(cardFace, other.cardFace),
      cardEdge: mix(cardEdge, other.cardEdge),
      backdrop: mix(backdrop, other.backdrop),
    );
  }
}

/// Corner radii.
abstract final class NsRadius {
  static const s = 8.0; // inputs, chips, toast
  static const m = 16.0; // tiles, role cards
  static const l = 28.0; // panels, dialogs, stage
  static const full = 999.0; // buttons, search, segmented control
  static const familyTile = 20.0;
  static const smallPictureBlock = 14.0;
  static const tabFocus = 12.0;
  static const memoryCard = 10.0;
  static const gameCard = 8.0; // also the Sudoku frame and Wordle pictures
  static const key = 6.0;
  static const smallTile = 5.0;
  static const bar = 4.0;
  static const bracket = 3.0; // over the people of the landing
  static const regularity = 2.0;
}

/// Widths the layout changes at, with the numbers of the design's media
/// queries. A name ending in `Max` applies when `width <= value`, every other
/// one when `width >= value` (its narrow side is `width < value`).
abstract final class NsWidth {
  static const stroopSmallMax = 359.0;
  static const doctorRowWrapMax = 374.0;
  static const navSmallTextMax = 379.0;
  static const nextLabelHiddenMax = 389.0;
  static const entryTwoColumns = 480.0;
  static const dialogActionsStackedMax = 480.0;
  static const chartAllWeeks = 560.0;
  static const tablet = 600.0; // below: phone, dialogs become bottom sheets
  static const demoStripCompactMax = 600.0;
  static const listLevelUnderTextMax = 640.0;
  static const speechRowWide = 680.0;
  static const threadMiddleLane = 700.0;
  static const landscapePhone = 740.0; // with NsHeight.landscapePhoneMax
  // Also the metric dialogs, the recommendation fan and the Stroop columns.
  static const activitiesHeaderWide = 760.0;
  // Only the design's notes screen, which does not ship.
  static const notesColumns = 800.0;
  static const sidebar = 840.0; // below: bottom bar
  static const twoColumns = 900.0;
  static const familyArt = 1000.0;
  static const doctorTable = 1080.0;
  static const threadWideLane = 1100.0;
  static const recorderHistory = 1180.0;
  static const familyArtNarrowMax = 1199.0;
}

/// Heights the layout changes at; each applies when `height <= value`.
abstract final class NsHeight {
  static const landscapePhoneMax = 500.0;
  static const snapProximityMax = 620.0;
  static const shortWideTightMax = 640.0; // also the tightest sidebar
  static const shortPhoneCompactMax = 700.0;
  static const recoFanHiddenMax = 710.0;
  static const shortWideMax = 760.0;
  static const shortNarrowMax = 770.0;
  static const sidebarShortMax = 830.0;
  static const sortingColumnsMax = 840.0;
}
