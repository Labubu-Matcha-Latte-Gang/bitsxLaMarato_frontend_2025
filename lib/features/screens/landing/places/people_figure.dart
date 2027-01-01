// Twenty people: 3 of them affected, up to 7 more, 10 not. Only the caption is
// read aloud; it says the same as the drawing.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../l10n/landing_strings.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import 'entrance.dart';
import 'landing_text.dart';

/// How one person is drawn.
enum PersonKind { affected, perhaps, not }

class PeopleFigure extends StatelessWidget {
  const PeopleFigure({super.key, required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final narrow = size.narrow, short = size.shortNarrow;
    final tiny = narrow && size.height <= NsHeight.shortPhoneCompactMax;
    final person = tiny
        ? 32.0
        : short
            ? (size.height * .064).clamp(32.0, 50.0)
            : narrow
                ? (size.height * .076).clamp(44.0, 72.0)
                : size.shortWide
                    ? size.height * .115
                    : (size.height * .126).clamp(72.0, 118.0);
    final labelSize = short
        ? 15.0
        : narrow
            ? 16.0
            : 19.0;

    Widget label(
      String key, {
      String? share,
      Color? bracket,
      int delay = 750,
      bool right = false,
      bool strong = true,
      double inset = 0,
    }) {
      final rest = bracket == null;
      final small = size.width < 360 && rest;
      final text = Text.rich(
        TextSpan(children: [
          TextSpan(
              text: landingText(key, lang),
              style: nsText(small ? 14 : labelSize, strong ? 650 : 500,
                  height: 1.2)),
          if (share != null) ...[
            WidgetSpan(child: SizedBox(width: narrow ? 6 : 10)),
            TextSpan(text: share, style: TextStyle(color: c.ink2)),
          ],
        ]),
        style: nsText(labelSize, 400, height: 1.2)
            .copyWith(color: rest ? c.ink2 : c.ink),
        textAlign: right ? TextAlign.right : TextAlign.left,
        // Large text wraps: one line would run off the screen.
        softWrap: small || MediaQuery.textScalerOf(context).scale(10) > 10,
        overflow: TextOverflow.visible,
      );
      return Entering(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            text,
            if (bracket != null) ...[
              SizedBox(
                  height: short
                      ? 2
                      : narrow
                          ? 4
                          : 6),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: inset),
                child: SizedBox(
                  // The design's 9 px (7 when short) and its 3 px border.
                  height: short ? 10 : 12,
                  child: CustomPaint(painter: _Bracket(bracket)),
                ),
              ),
            ],
          ],
        ),
        builder: (context, ms, child) =>
            Opacity(opacity: entered(ms, delay, 400), child: child),
      );
    }

    Widget row(PersonKind Function(int) kind) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < 10; i++)
              Expanded(child: _Person(i, kind(i), height: person)),
          ],
        );

    final between = short
        ? (5.0, 4.0)
        : narrow
            ? (8.0, 6.0)
            : (10.0, 8.0);
    final restGap = tiny
        ? (12.0, 4.0)
        : short
            ? (18.0, 5.0)
            : narrow || size.shortWide
                ? (28.0, 8.0)
                : (40.0, 12.0);

    return Align(
      alignment: Alignment.topLeft,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BalancedText(
              landingText('fogCaption', lang),
              style: nsText(
                      short
                          ? 16
                          : narrow
                              ? 17
                              : size.shortWide
                                  ? 18
                                  : 20,
                      600,
                      height: 1.35)
                  .copyWith(color: c.ink),
            ),
            SizedBox(
                height: tiny
                    ? 6
                    : short
                        ? 8
                        : narrow || size.shortWide
                            ? 12
                            : 18),
            ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  label('fogTop', share: '50%', bracket: c.accent, delay: 1500),
                  SizedBox(height: between.$1),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                          flex: 3,
                          child: label('fogThree',
                              share: '15%', bracket: c.accent, inset: 4)),
                      Expanded(
                          flex: 7,
                          child: label('fogSeven',
                              bracket: c.accent.withValues(alpha: .8),
                              delay: 1500,
                              right: true,
                              strong: false,
                              inset: 4)),
                    ],
                  ),
                  SizedBox(height: between.$2),
                  row((i) => i < 3 ? PersonKind.affected : PersonKind.perhaps),
                  SizedBox(height: restGap.$1),
                  label('fogRest', delay: 2300, strong: false),
                  SizedBox(height: restGap.$2),
                  row((_) => PersonKind.not),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A line over a group, with short ends that turn down.
class _Bracket extends CustomPainter {
  _Bracket(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // The middle of a 3 px line that lies inside the box.
    const r = Radius.circular(NsRadius.bracket - 1.5);
    final right = size.width - 1.5;
    canvas.drawPath(
      Path()
        ..moveTo(1.5, size.height)
        ..lineTo(1.5, 3)
        ..arcToPoint(const Offset(3, 1.5), radius: r)
        ..lineTo(size.width - 3, 1.5)
        ..arcToPoint(Offset(right, 3), radius: r)
        ..lineTo(right, size.height),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_Bracket old) => old.color != color;
}

/// One person, at most half as wide as high. It drops in as an outline and then
/// takes its colour.
class _Person extends StatelessWidget {
  const _Person(this.index, this.kind, {required this.height});

  final int index;
  final PersonKind kind;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final (fill, line) = switch (kind) {
      PersonKind.affected => (c.accent, c.accent),
      PersonKind.perhaps => (c.accent.withValues(alpha: .34), c.accent),
      PersonKind.not => (c.accent.withValues(alpha: 0), c.ink2),
    };
    final colourAt =
        kind == PersonKind.perhaps ? 1300 + index * 60 : 750 + index * 90;
    return LayoutBuilder(builder: (context, box) {
      final width = math.min(box.maxWidth, height / 2);
      return Center(
        heightFactor: 1,
        child: Entering(
          builder: (context, ms, _) {
            final drop = 100 + index * 25;
            final colour = entered(ms, colourAt, 400);
            return Transform.translate(
              offset: Offset(0, -14 * (1 - entered(ms, drop, 600))),
              child: Opacity(
                opacity: entered(ms, drop, 500),
                child: CustomPaint(
                  size: Size(width, width * 2),
                  painter: PersonPainter(
                    Color.lerp(fill.withValues(alpha: 0), fill, colour)!,
                    Color.lerp(c.ink2, line, colour)!,
                  ),
                ),
              ),
            );
          },
        ),
      );
    });
  }
}

/// The design's figure, drawn in its 24 x 48 units.
class PersonPainter extends CustomPainter {
  PersonPainter(this.fill, this.line);

  final Color fill, line;

  static final _shape = Path()
    ..addOval(Rect.fromCircle(center: const Offset(12, 6.5), radius: 5))
    ..moveTo(12, 14)
    ..relativeCubicTo(-4.7, 0, -7.5, 2.7, -7.5, 7)
    ..relativeLineTo(0, 9.5)
    ..relativeLineTo(3, 0)
    ..lineTo(7.5, 45)
    ..relativeLineTo(9, 0)
    ..lineTo(16.5, 30.5)
    ..relativeLineTo(3, 0)
    ..lineTo(19.5, 21)
    ..relativeCubicTo(0, -4.3, -2.8, -7, -7.5, -7)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(_shape, Paint()..color = fill);
    canvas.drawPath(
      _shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeJoin = StrokeJoin.round
        ..color = line,
    );
  }

  @override
  bool shouldRepaint(PersonPainter oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.line != line;
}
