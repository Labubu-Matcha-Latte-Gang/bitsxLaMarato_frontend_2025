// The two demo buttons of the first and the last place.
import 'package:flutter/material.dart';

import '../../../../l10n/landing_strings.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/icons.dart';
import 'landing_text.dart';

/// One column below 480 px, else two; always two in short phones.
class EntryButtons extends StatelessWidget {
  const EntryButtons({
    super.key,
    required this.lang,
    required this.place,
    required this.onPatient,
    required this.onDoctor,
    this.patientKey,
  });

  final String lang;
  final NsEntryPlace place;
  final VoidCallback onPatient, onDoctor;
  final Key? patientKey;

  static double gap(Size size) => size.shortNarrow
      ? 8.0
      : size.width < NsWidth.entryTwoColumns
          ? 10.0
          : 12.0;

  /// The width both need side by side in a short phone, with their names in
  /// one line.
  static double needed(BuildContext context, String lang) =>
      _need(context, landingText('ctaPatient', lang)) +
      gap(MediaQuery.sizeOf(context)) +
      _need(context, landingText('ctaDoctor', lang));

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final patient = NsEntryButton(
      landingText('ctaPatient', lang),
      key: patientKey,
      place: place,
      icon: NsIcon.mic,
      onPressed: onPatient,
    );
    final doctor = NsEntryButton(
      landingText('ctaDoctor', lang),
      place: place,
      icon: NsIcon.steth,
      kind: NsButtonKind.tonal,
      onPressed: onDoctor,
    );
    final two = size.width >= NsWidth.entryTwoColumns || size.shortNarrow;
    final between = gap(size);
    if (!two) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [patient, SizedBox(height: between), doctor],
      );
    }
    final needPatient = _need(context, landingText('ctaPatient', lang));
    final needDoctor = _need(context, landingText('ctaDoctor', lang));
    return LayoutBuilder(builder: (context, box) {
      // Equal halves, unless one name needs more than its half. Only a short
      // phone lets them grow past the margin.
      final half =
          size.shortNarrow ? (box.maxWidth - between) / 2 : double.infinity;
      Widget column(double need, double other, Widget button) => need > half
          ? SizedBox(width: need, child: button)
          : other > half
              ? SizedBox(width: box.maxWidth - between - other, child: button)
              : Expanded(child: button);
      return Row(children: [
        column(needPatient, needDoctor, patient),
        SizedBox(width: between),
        column(needDoctor, needPatient, doctor),
      ]);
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
