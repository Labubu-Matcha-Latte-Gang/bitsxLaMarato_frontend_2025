// The first place: what NeuroSight is, and the way into the demo.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;

import '../../../../l10n/landing_strings.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/icons.dart';
import 'entrance.dart';
import 'landing_text.dart';

class StartPlace extends StatelessWidget {
  const StartPlace({
    super.key,
    required this.lang,
    required this.heading,
    required this.onPatient,
    required this.onDoctor,
  });

  final String lang;
  final FocusNode heading;
  final VoidCallback onPatient, onDoctor;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final title = landingDisplaySize(size);
    final style = nsText(title, 680, height: 1.02, tracking: -.045)
        .copyWith(color: c.ink);
    final slot = size.shortNarrow
        ? 60.0
        : size.shortWide
            ? size.height * .12
            : (size.height * .15).clamp(84.0, 136.0);
    final gutter = (size.width * .084).clamp(26.0, 124.0);

    // The headline lines only move; they are never invisible.
    Widget line(String key, int delay) => Entering(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: title * .06),
            child: BalancedText(landingText(key, lang), style: style),
          ),
          builder: (context, ms, child) => Transform.translate(
            offset: Offset(0, 22 * (1 - entered(ms, delay, 900))),
            child: child,
          ),
        );

    final text = Reveal(
      delay: 600,
      child: LandingLead(
        landingText('heroText', lang),
        size: size.shortNarrow
            ? 16
            : size.width < NsWidth.tablet
                ? 17
                : 19,
      ),
    );

    final patient = NsEntryButton(
      landingText('ctaPatient', lang),
      place: NsEntryPlace.start,
      icon: NsIcon.mic,
      onPressed: onPatient,
    );
    final doctor = NsEntryButton(
      landingText('ctaDoctor', lang),
      place: NsEntryPlace.start,
      icon: NsIcon.steth,
      kind: NsButtonKind.tonal,
      onPressed: onDoctor,
    );
    final two = size.width >= NsWidth.entryTwoColumns || size.shortNarrow;
    final gap = size.shortNarrow
        ? 8.0
        : size.width < NsWidth.entryTwoColumns
            ? 10.0
            : 12.0;
    final needPatient = _need(context, landingText('ctaPatient', lang));
    final needDoctor = _need(context, landingText('ctaDoctor', lang));
    final entry = Reveal(
      delay: 680,
      fade: false,
      child: two
          ? LayoutBuilder(builder: (context, box) {
              // Equal halves, unless one name needs more than its half.
              // Only a short phone lets them grow: see below.
              final half =
                  size.shortNarrow ? (box.maxWidth - gap) / 2 : double.infinity;
              Widget column(double need, double other, Widget button) =>
                  need > half
                      ? SizedBox(width: need, child: button)
                      : other > half
                          ? SizedBox(
                              width: box.maxWidth - gap - other, child: button)
                          : Expanded(child: button);
              return Row(children: [
                column(needPatient, needDoctor, patient),
                SizedBox(width: gap),
                column(needDoctor, needPatient, doctor),
              ]);
            })
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [patient, SizedBox(height: gap), doctor],
            ),
    );

    final top = size.shortNarrow
        ? 8.0
        : size.shortWide
            ? 10.0
            : (size.height * .034).clamp(18.0, 40.0);

    final place = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LandingHeading(
          focus: heading,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              line('heroA', 0),
              // The voice runs through here, with a pause in the middle.
              SizedBox(
                height: slot,
                width: double.infinity,
                child: ExcludeSemantics(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: size.width * .495 - gutter,
                        top: slot / 2 + 10,
                        child: FractionalTranslation(
                          translation: const Offset(-.5, 0),
                          child: Text(
                            landingText('heroPause', lang),
                            style: nsText(16, 500, height: 1.2)
                                .copyWith(color: c.ink2),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              line('heroB', 350),
            ],
          ),
        ),
        SizedBox(height: top),
        if (size.width >= 1000)
          Row(
            children: [
              Expanded(child: text),
              const SizedBox(width: 64),
              SizedBox(width: 520, child: entry),
            ],
          )
        else ...[
          text,
          SizedBox(height: size.shortNarrow ? 14 : 26),
          entry,
        ],
      ],
    );
    if (!size.shortNarrow) return place;
    // In short phones the buttons may not wrap: as in the design, the whole
    // place grows past its right margin when they need more.
    return LayoutBuilder(builder: (context, box) {
      final width = math.max(box.maxWidth, needPatient + gap + needDoctor);
      return OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: width,
        maxWidth: width,
        fit: OverflowBoxFit.deferToChild,
        child: place,
      );
    });
  }

  /// The width of a short phone's demo button with its name in one line:
  /// sides of 8, icon of 24, gap of 6 and the border.
  static double _need(BuildContext context, String text) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: nsText(16, 600, height: 1.5)),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    // Below 360 px the buttons have no icon.
    final icon = MediaQuery.sizeOf(context).width < 360 ? 0 : 30;
    final width = painter.width.ceilToDouble() + 18 + icon;
    painter.dispose();
    return width;
  }
}
