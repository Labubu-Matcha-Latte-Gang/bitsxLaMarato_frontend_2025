// The second place: how common brain fog is, told with twenty people.
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../l10n/landing_strings.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../thread_painter.dart';
import 'entrance.dart';
import 'landing_text.dart';
import 'people_figure.dart';

class FogPlace extends StatelessWidget {
  const FogPlace(
      {super.key,
      required this.lang,
      required this.heading,
      required this.thread});

  final String lang;
  final FocusNode heading;
  final ThreadKeys thread;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LandingHeading(
          focus: heading,
          // It comes out of the fog.
          child: Entering(
            child: BalancedText(
              landingText('fogTitle', lang),
              style: nsText(landingTitleSize(size), 670,
                      height: 1.08, tracking: -.03)
                  .copyWith(color: c.ink),
            ),
            builder: (context, ms, child) {
              final blur = 3 * (1 - entered(ms, 0, 900));
              return ImageFiltered(
                enabled: blur > 0,
                imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: child,
              );
            },
          ),
        ),
        SizedBox(
            height: size.shortNarrow
                ? 8
                : size.shortWide
                    ? 10
                    : size.narrow
                        ? 12
                        : 18),
        Reveal(
          delay: 250,
          child: LandingLead(
            landingText('fogLead', lang),
            size: size.shortNarrow
                ? 16
                : size.narrow || size.shortWide
                    ? 17
                    : 19,
          ),
        ),
      ],
    );
    final figure = PeopleFigure(lang: lang);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The thread runs flat through here.
        SizedBox(key: thread.fogBar, height: 6),
        if (!size.narrow)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: Padding(
                  padding: EdgeInsets.only(top: size.shortWide ? 28 : 56),
                  child: words,
                ),
              ),
              const SizedBox(width: 72),
              Expanded(
                flex: 7,
                child: Padding(
                  padding: EdgeInsets.only(top: size.shortWide ? 20 : 44),
                  child: figure,
                ),
              ),
            ],
          )
        else ...[
          SizedBox(height: size.shortNarrow ? 8 : 16),
          figure,
          SizedBox(
              height: !size.shortNarrow
                  ? 20
                  : size.height <= NsHeight.shortPhoneCompactMax
                      ? 8
                      : 12),
          words,
        ],
      ],
    );
  }
}
