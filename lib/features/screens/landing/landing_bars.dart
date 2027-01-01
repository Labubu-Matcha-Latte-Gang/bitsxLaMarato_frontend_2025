// The two bars over the landing: logo, language and theme above, the dock of
// places and the next button below.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;

import '../../../app_state.dart';
import '../../../l10n/landing_strings.dart';
import '../../../theme/motion.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../widgets/buttons.dart';
import '../../../widgets/icons.dart';

/// Names of the five places in the dock, in order.
const landingSections = [
  'secStart',
  'secFog',
  'secSpeech',
  'secHow',
  'secTeam',
];

bool _narrow(Size s) => s.width < NsWidth.twoColumns;

double _barPadding(Size s) => _narrow(s) && s.height <= NsHeight.shortNarrowMax
    ? 4
    : !_narrow(s) && s.height <= NsHeight.shortWideMax
        ? 6
        : 10;

double _gutter(Size s) => (s.width * .084).clamp(26.0, 124.0);

/// The ground a bar takes on while it covers what passes under it.
class _Ground extends StatelessWidget {
  const _Ground(
      {required this.color, required this.tight, required this.child});

  final Color? color;
  final bool tight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ground = color ?? NsColors.of(context).bg.withValues(alpha: 0);
    return AnimatedContainer(
      duration: calm(context)
          ? Duration.zero
          : tight
              ? NsDuration.barGroundTight
              : NsDuration.barGround,
      color: ground,
      child: child,
    );
  }
}

class LandingHeader extends StatelessWidget {
  const LandingHeader({
    super.key,
    required this.lang,
    required this.ground,
    required this.tight,
    required this.onLogo,
  });

  final String lang;

  /// Null while it floats over the page.
  final Color? ground;
  final bool tight;
  final VoidCallback onLogo;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final app = AppScope.maybeOf(context);
    final dark =
        app?.isDark ?? (Theme.of(context).brightness == Brightness.dark);
    final side = size.width < 360 ? 12.0 : _gutter(size);
    final padding = _barPadding(size);
    return _Ground(
      color: ground,
      tight: tight,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            side, padding + MediaQuery.paddingOf(context).top, side, padding),
        child: Row(
          children: [
            // Its own expanded place, so that the buttons stay at the end.
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: NsPressable(
                  onPressed: onLogo,
                  radius: NsRadius.s,
                  pressScale: 1,
                  // The design's link is 44 px high (`a{min-height:44px}`).
                  builder: (context, hovered) => ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const NsMark(),
                        const SizedBox(width: 10),
                        // Large text shrinks to the room: the name is
                        // never cut.
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('NeuroSight',
                                style: nsText(19, 700,
                                        height: 1.5, tracking: -.02)
                                    .copyWith(color: c.ink)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            NsButton(
              landingText('langButton', lang),
              kind: NsButtonKind.text,
              icon: NsIcon.globe,
              semanticLabel: landingText('langName', lang),
              onPressed: () => app?.setLanguage(lang == 'en' ? 'ca' : 'en'),
            ),
            const SizedBox(width: 4),
            NsIconButton(
              icon: dark ? NsIcon.sun : NsIcon.moon,
              label: landingText('theme', lang),
              onPressed: () => app?.setDark(!dark),
            ),
          ],
        ),
      ),
    );
  }
}

class LandingDock extends StatelessWidget {
  const LandingDock({
    super.key,
    required this.lang,
    required this.ground,
    required this.tight,
    required this.at,
    required this.onSection,
  });

  final String lang;
  final Color? ground;
  final bool tight;

  /// The place under the middle of the window.
  final int at;
  final ValueChanged<int> onSection;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final narrow = _narrow(size);
    final side =
        narrow ? (_gutter(size) - 8).clamp(12.0, 124.0) : _gutter(size);
    final padding = _barPadding(size);
    final safe = MediaQuery.paddingOf(context).bottom;
    final gap = narrow ? 0.0 : (size.width * .01).clamp(2.0, 14.0);
    final last = at == landingSections.length - 1;
    final next = last
        ? landingText('backToStart', lang)
        : landingText(landingSections[at + 1], lang);
    final hideNext = size.width < 390;
    final segments = Semantics(
      container: true,
      explicitChildNodes: true,
      label: landingText('sections', lang),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, key) in landingSections.indexed) ...[
            if (i > 0) SizedBox(width: gap),
            _fit(
                narrow,
                _Segment(
                  label: landingText(key, lang),
                  state: lang == 'en' ? 'current page' : 'pàgina actual',
                  current: i == at,
                  past: i <= at,
                  narrow: narrow,
                  onPressed: () => onSection(i),
                )),
          ],
        ],
      ),
    );
    final nextButton = NsPressable(
      label: next,
      onPressed: () => onSection(last ? 0 : at + 1),
      builder: (context, hovered) => Container(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        padding: hideNext
            ? EdgeInsets.zero
            : EdgeInsets.only(left: narrow ? 8 : 14, right: narrow ? 0 : 14),
        decoration: BoxDecoration(
          color: hovered ? c.accentSoft : null,
          borderRadius: BorderRadius.circular(NsRadius.full),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!hideNext) ...[
              Flexible(
                child: ExcludeSemantics(
                  child: Text(next,
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: nsText(16, 600, height: 1.5)
                          .copyWith(color: c.accent)),
                ),
              ),
              const SizedBox(width: 10),
            ],
            // Down, and up once there is nothing further. Under the pointer
            // it dips 3 px, on the way down only.
            AnimatedContainer(
              duration: calm(context) ? Duration.zero : NsDuration.nextArrow,
              curve: NsCurve.out,
              transform: Matrix4.translationValues(
                  0, hovered && !last && !calm(context) ? 3 : 0, 0),
              child: AnimatedRotation(
                turns: last ? .75 : .25,
                duration: calm(context) ? Duration.zero : NsDuration.nextArrow,
                curve: NsCurve.out,
                child: NsIconView(NsIcon.chev, color: c.accent),
              ),
            ),
          ],
        ),
      ),
    );
    return _Ground(
      color: ground,
      tight: tight,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            side, padding, side, safe > padding ? safe : padding),
        child: Row(
          children: narrow
              ? [
                  segments,
                  Expanded(
                    // As in the design, a name too long for the room left
                    // runs into the margin instead of being cut off.
                    child: LayoutBuilder(
                      builder: (context, box) => OverflowBox(
                        alignment: Alignment.centerLeft,
                        minWidth: box.maxWidth,
                        maxWidth: box.maxWidth + side,
                        fit: OverflowBoxFit.deferToChild,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [Flexible(child: nextButton)],
                        ),
                      ),
                    ),
                  ),
                ]
              : [
                  Expanded(
                    child: Align(
                        alignment: Alignment.centerLeft,
                        heightFactor: 1,
                        child: segments),
                  ),
                  ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: size.width * .35),
                      child: nextButton),
                ],
        ),
      ),
    );
  }

  /// In a wide window the names give way before they overflow.
  static Widget _fit(bool narrow, Widget segment) =>
      narrow ? segment : Flexible(child: segment);
}

/// One place in the dock: a dotted line that turns solid once it is reached.
/// Its name shows only in wide windows.
class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.state,
    required this.current,
    required this.past,
    required this.narrow,
    required this.onPressed,
  });

  final String label, state;
  final bool current, past, narrow;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final ink = current ? c.ink : c.ink2;
    final still = calm(context);
    return NsPressable(
      label: narrow ? label : null,
      current: (on: current, name: label, state: state),
      onPressed: onPressed,
      radius: NsRadius.s,
      pressScale: 1,
      builder: (context, hovered) => TweenAnimationBuilder<double>(
        tween: Tween(end: past ? 1 : 0),
        duration: still ? Duration.zero : NsDuration.dock,
        curve: NsCurve.inOut,
        builder: (context, solid, child) => CustomPaint(
          painter: _SegmentLine(
            dots: ink.withValues(alpha: .55),
            line: c.accent,
            solid: solid,
            inset: narrow ? 3 : 0,
          ),
          child: child,
        ),
        // 48 px, and taller when large text needs it.
        child: Container(
          width: narrow ? 44 : null,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 14),
          // The factors keep a wide segment as large as its name.
          child: Align(
            alignment: Alignment.bottomLeft,
            widthFactor: 1,
            heightFactor: 1,
            child: narrow
                ? null
                : Text(label,
                    // A second line only for enlarged text.
                    maxLines: MediaQuery.textScalerOf(context).scale(10) > 10
                        ? 2
                        : 1,
                    overflow: TextOverflow.ellipsis,
                    style: nsText(15, 600, height: 1.5).copyWith(color: ink)),
          ),
        ),
      ),
    );
  }
}

class _SegmentLine extends CustomPainter {
  _SegmentLine(
      {required this.dots,
      required this.line,
      required this.solid,
      required this.inset});

  final Color dots, line;
  final double solid, inset;

  @override
  void paint(Canvas canvas, Size size) {
    // 3 px thick, 4 px above the bottom edge.
    final y = size.height - 5.5;
    final from = inset, to = size.width - inset;
    final dot = Paint()..color = dots;
    // Squares about 6 px apart that reach both ends, on whole pixels.
    final run = to - from - 3;
    final gaps = (run / 6).round();
    for (var i = 0; i <= gaps; i++) {
      final x = (from + run * i / gaps).roundToDouble();
      canvas.drawRect(Rect.fromLTWH(x, y - 1.5, 3, 3), dot);
    }
    if (solid > 0) {
      canvas.drawRect(Rect.fromLTWH(from, y - 1.5, (to - from) * solid, 3),
          Paint()..color = line);
    }
  }

  @override
  bool shouldRepaint(_SegmentLine old) =>
      old.dots != dots ||
      old.line != line ||
      old.solid != solid ||
      old.inset != inset;
}
