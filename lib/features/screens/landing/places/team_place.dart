// The last place: who built NeuroSight, and the way into the demo once more.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;

import '../../../../l10n/landing_strings.dart';
import '../../../../theme/motion.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/icons.dart';
import '../thread_painter.dart';
import 'entrance.dart';
import 'entry_buttons.dart';
import 'landing_text.dart';

/// Names, roles and texts are in the string table under [key]; `linkedin` and
/// `github` are the profile names.
typedef TeamMember = ({String key, String linkedin, String github});

const teamMembers = <TeamMember>[
  (key: 'erik', linkedin: 'erikbatisteviader', github: 'Ki-re'),
  (key: 'oriol', linkedin: 'oriol-orbea-suari', github: 'oorbea'),
  (key: 'ernest', linkedin: 'ernest-rull-turigas', github: 'Yearsuck'),
  (key: 'kaleb', linkedin: 'kaleb-grove', github: 'kalebgrove'),
];

/// The diameter of a portrait.
double teamPictureSize(Size window) => window.shortNarrow
    ? 56
    : window.shortWide
        ? 76
        : window.narrow
            ? 72
            : 96;

/// The faces come in from right to left.
const _delays = [420, 320, 200, 100];

class TeamPlace extends StatelessWidget {
  const TeamPlace({
    super.key,
    required this.lang,
    required this.heading,
    required this.thread,
    required this.onMember,
    required this.onPatient,
    required this.onDoctor,
    required this.onTechnologies,
    required this.onSignIn,
  });

  final String lang;
  final FocusNode heading;
  final ThreadKeys thread;
  final ValueChanged<TeamMember> onMember;
  final VoidCallback onPatient, onDoctor, onTechnologies, onSignIn;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final compact = size.shortNarrow;
    final narrow = size.narrow;

    final columns = narrow ? 2 : 4;
    final between = narrow ? 16.0 : 24.0;
    final rowGap = compact
        ? 10.0
        : narrow
            ? 12.0
            : 22.0;
    final faces = Column(
      key: thread.faces,
      children: [
        for (var row = 0; row * columns < teamMembers.length; row++) ...[
          if (row > 0) SizedBox(height: rowGap),
          Row(
            key: thread.faceRows[row],
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = row * columns; i < (row + 1) * columns; i++) ...[
                if (i > row * columns) SizedBox(width: between),
                Expanded(child: _member(i)),
              ],
            ],
          ),
        ],
      ],
    );

    final entry = EntryButtons(
      key: thread.end,
      patientKey: thread.endFirst,
      lang: lang,
      place: NsEntryPlace.team,
      onPatient: onPatient,
      onDoctor: onDoctor,
    );
    final note = Text(
      landingText('privacy', lang),
      style: nsText(16, 400, height: 1.5).copyWith(color: c.ink2),
    );

    final linkSize = compact ? 14.0 : 15.0;
    Widget link(String text, VoidCallback onPressed) => NsPressable(
          onPressed: onPressed,
          radius: NsRadius.s,
          pressScale: 1,
          builder: (context, hovered) => Container(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                text,
                style: nsText(linkSize, 400, height: 1.5).copyWith(
                  color: c.accent,
                  decoration: TextDecoration.underline,
                  decorationColor: c.accent,
                ),
              ),
            ),
          ),
        );

    final place = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LandingHeading(
          focus: heading,
          child: Reveal(
            delay: 0,
            fade: false,
            child: BalancedText(
              landingText('teamTitle', lang),
              style: nsText(landingTitleSize(size), 670,
                      height: 1.08, tracking: -.03)
                  .copyWith(color: c.ink),
            ),
          ),
        ),
        SizedBox(
            height: compact
                ? 8
                : size.shortWide
                    ? 10
                    : narrow
                        ? 12
                        : 18),
        Reveal(
          delay: 60,
          child: LandingLead(
            landingText('teamLead', lang),
            size: compact
                ? 16
                : narrow || size.shortWide
                    ? 17
                    : 19,
          ),
        ),
        SizedBox(
            height: compact
                ? 16
                : size.shortWide
                    ? 20
                    : narrow
                        ? 18
                        : (size.height * .05).clamp(20.0, 56.0)),
        faces,
        SizedBox(
            height: compact
                ? 14
                : size.shortWide
                    ? 20
                    : narrow
                        ? 18
                        : (size.height * .06).clamp(20.0, 64.0)),
        Reveal(
          delay: 450,
          fade: false,
          child: size.width >= 1000
              ? Row(children: [
                  SizedBox(width: 520, child: entry),
                  const SizedBox(width: 64),
                  Expanded(child: _measured(context, note)),
                ])
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    entry,
                    if (!narrow) ...[
                      const SizedBox(height: 14),
                      _measured(context, note),
                    ],
                  ],
                ),
        ),
        SizedBox(
            height: compact
                ? 0
                : narrow
                    ? 2
                    : 8),
        Reveal(
          delay: 500,
          child: Wrap(
            spacing: compact
                ? 16
                : narrow
                    ? 18
                    : 24,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              link(landingText('technologies', lang), onTechnologies),
              link(landingText('signIn', lang), onSignIn),
              if (!compact)
                Text('© 2025 LMLG',
                    style: nsText(linkSize, 400, height: 1.5)
                        .copyWith(color: c.ink2)),
            ],
          ),
        ),
      ],
    );
    if (!compact) return place;
    // As in the first place, the buttons of a short phone may not wrap.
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

  /// At most 52 characters wide, as the design's `52ch`.
  Widget _measured(BuildContext context, Text note) {
    final zero = TextPainter(
      text: TextSpan(text: '0', style: note.style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = zero.width * 52;
    zero.dispose();
    return Align(
      alignment: Alignment.centerLeft,
      heightFactor: 1,
      child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width), child: note),
    );
  }

  Widget _member(int i) => Entering(
        builder: (context, ms, child) => Opacity(
          opacity: entered(ms, _delays[i], 500),
          alwaysIncludeSemantics: true,
          child: Transform.scale(
              scale: .92 + .08 * entered(ms, _delays[i], 600), child: child),
        ),
        child: Align(
          alignment: Alignment.topLeft,
          child: _Face(
              lang: lang,
              member: teamMembers[i],
              onPressed: () => onMember(teamMembers[i])),
        ),
      );
}

class _Face extends StatelessWidget {
  const _Face(
      {required this.lang, required this.member, required this.onPressed});

  final String lang;
  final TeamMember member;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final compact = size.shortNarrow;
    final picture = teamPictureSize(size);
    // The ring: a gap of the ground's colour, then the accent.
    final (gap, ring) = compact ? (4.0, 6.0) : (6.0, 9.0);
    final still = calm(context);
    final move = still ? Duration.zero : NsDuration.hoverMove;
    return NsPressable(
      onPressed: onPressed,
      radius: NsRadius.m,
      pressScale: 1,
      builder: (context, hovered) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedScale(
            scale: hovered && !still ? 1.05 : 1,
            duration: still ? Duration.zero : NsDuration.nextArrow,
            curve: NsCurve.out,
            child: Container(
              width: picture,
              height: picture,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: c.accent, spreadRadius: ring),
                  BoxShadow(color: c.place5, spreadRadius: gap),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/team/${member.key}.webp',
                  width: picture,
                  height: picture,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
          SizedBox(height: compact || size.narrow ? 8 : 12),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  landingText('${member.key}Name', lang),
                  style: nsText(
                          compact
                              ? 16
                              : size.narrow
                                  ? 17
                                  : 20,
                          700,
                          height: 1.25)
                      .copyWith(color: c.ink),
                ),
              ),
              const SizedBox(width: 4),
              AnimatedSlide(
                // 3 px of the icon's 20.
                offset: Offset(hovered && !still ? .15 : 0, 0),
                duration: move,
                curve: NsCurve.out,
                child: NsIconView(NsIcon.chev, size: 20, color: c.accent),
              ),
            ],
          ),
          if (!compact) const SizedBox(height: 2),
          Text(
            landingText('${member.key}Role', lang),
            style: nsText(
                    compact
                        ? 14
                        : size.narrow
                            ? 15
                            : 16,
                    400,
                    height: 1.5)
                .copyWith(color: c.ink2),
          ),
        ],
      ),
    );
  }
}
