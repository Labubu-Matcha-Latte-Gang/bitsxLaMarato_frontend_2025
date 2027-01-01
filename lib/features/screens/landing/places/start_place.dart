// The first place: what NeuroSight is, and the way into the demo.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;

import '../../../../l10n/landing_strings.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/buttons.dart';
import '../thread_painter.dart';
import 'entrance.dart';
import 'entry_buttons.dart';
import 'landing_text.dart';

class StartPlace extends StatelessWidget {
  const StartPlace({
    super.key,
    required this.lang,
    required this.heading,
    required this.thread,
    required this.onPatient,
    required this.onDoctor,
  });

  final String lang;
  final FocusNode heading;
  final ThreadKeys thread;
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

    final entry = Reveal(
      delay: 680,
      fade: false,
      child: EntryButtons(
        lang: lang,
        place: NsEntryPlace.start,
        onPatient: onPatient,
        onDoctor: onDoctor,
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
                key: thread.voice,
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
      final width = math.max(box.maxWidth, EntryButtons.needed(context, lang));
      return OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: width,
        maxWidth: width,
        fit: OverflowBoxFit.deferToChild,
        child: place,
      );
    });
  }
}
