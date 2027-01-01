import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../domain/dates.dart';
import '../../../../models/user_models.dart';
import '../../../../routing/page_transition.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/icons.dart';

/// The back button's own room to the left of the page's content (D470).
const headerOutdent = 12.0;

/// A heading that takes focus after a page change.
class PatientHeading extends StatelessWidget {
  const PatientHeading(this.text,
      {super.key, this.end = 0, this.page = false, this.tag});

  final String text;

  /// Room to keep free at the right.
  final double end;

  /// Over a page without the patient's header: the size of every page's title.
  final bool page;

  /// A patient's name, shared with the list.
  final Object? tag;

  @override
  Widget build(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    final size = page ? doctorTitleSize(window) : detailTitleSize(window);
    final title = Text(text,
        style: nsText(size, 650,
                height: page ? 1.2 : 48 / size, tracking: -.026)
            .copyWith(color: NsColors.of(context).ink));
    return Padding(
      padding: EdgeInsets.only(right: end),
      child: Semantics(
        header: true,
        child: Focus(
          skipTraversal: true,
          child: tag == null ? title : SharedName(tag: tag!, child: title),
        ),
      ),
    );
  }
}

/// Back, name, email, the facts of the profile and the two actions (D355,
/// D469-474, D975). Its left edge lies [headerOutdent] before the content's.
class PatientHeader extends StatelessWidget {
  const PatientHeader({
    super.key,
    required this.profile,
    required this.onBack,
    this.onQr,
    this.onReport,
    this.reporting = false,
  });

  final UserProfile profile;
  final VoidCallback onBack;

  /// The actions show only when both are given.
  final VoidCallback? onQr, onReport;

  /// The report is being fetched: its button waits and says so.
  final bool reporting;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= NsWidth.twoColumns;
    // A phone on its side: the actions float at the top right (D584).
    final floating = size.width >= NsWidth.landscapePhone &&
        !wide &&
        size.height <= NsHeight.landscapePhoneMax;
    final actions = onQr == null || onReport == null ? null : _actions(context);
    final reserved = floating && actions != null ? 392.0 : 0.0;

    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NsIconButton(
            icon: NsIcon.back,
            label: 'Torna a Els meus pacients',
            onPressed: onBack),
        const SizedBox(width: 12),
        Expanded(child: _identity(context, reserved)),
        if (wide && actions != null) ...[const SizedBox(width: 12), actions],
      ],
    );
    // The shape depends on the window only: the actions arrive with the data,
    // and the name must not be built anew while it is still flying in.
    if (floating) {
      return Stack(children: [
        row,
        if (actions != null) Positioned(right: 0, top: 2, child: actions),
      ]);
    }
    if (wide) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        if (actions != null) ...[
          SizedBox(
              height: size.width < NsWidth.tablet &&
                      size.height <= NsHeight.shortNarrowMax
                  ? 6
                  : 10),
          Padding(
            padding: const EdgeInsets.only(left: headerOutdent),
            child: actions,
          ),
        ],
      ],
    );
  }

  Widget _identity(BuildContext context, double reserved) {
    final c = NsColors.of(context);
    final phone = MediaQuery.sizeOf(context).width < NsWidth.tablet;
    final role = profile.role;
    final gender = translateGenderToCatalan(role.gender);
    final age = role.age, kg = role.weightKg, cm = role.heightCm;
    final illness = role.ailments?.trim() ?? '';
    // What was never filled in is left out, not shown as 0.
    final facts = [
      if (age != null && age > 0) ('Edat', '$age anys'),
      if (gender != null) ('Sexe', gender),
      if (kg != null && kg > 0)
        ('Pes', '${kg == kg.roundToDouble() ? kg.round() : decimalComma(kg)} kg'),
      if (cm != null && cm > 0) ('Alçada', '${cm.round()} cm'),
      if (illness.isNotEmpty) ('Diagnòstic', illness),
    ];
    final text = nsText(15, 400, height: 1.5).copyWith(color: c.ink);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PatientHeading('${profile.name} ${profile.surname}'.trim(),
            end: reserved, tag: patientNameTag(profile.email)),
        Padding(
          padding: EdgeInsets.only(right: reserved),
          child: Text(profile.email, style: text.copyWith(color: c.ink2)),
        ),
        if (facts.isNotEmpty)
          Wrap(
            spacing: phone ? 14 : 22,
            runSpacing: phone ? 0 : 2,
            children: [
              for (final (name, value) in facts)
                Semantics(
                  container: true,
                  label: '$name: $value',
                  excludeSemantics: true,
                  child: Text.rich(
                    TextSpan(children: [
                      // Phones show the value alone.
                      if (!phone) ...[
                        TextSpan(
                            text: name, style: TextStyle(color: c.ink2)),
                        const WidgetSpan(child: SizedBox(width: 7)),
                      ],
                      TextSpan(
                          text: value,
                          style: nsText(15, 600, height: 1.5)
                              .copyWith(color: c.ink)),
                    ]),
                    style: text,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _actions(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < NsWidth.tablet;
    final reportLabel =
        reporting ? 'S’està preparant l’informe…' : 'Descarrega l’informe';
    final press = reporting ? null : onReport;
    NsButton button(String label, NsIcon icon, VoidCallback? onPressed,
            {bool fill = false, double side = 10}) =>
        NsButton(
          label,
          kind: fill ? NsButtonKind.fill : NsButtonKind.line,
          icon: icon,
          onPressed: onPressed,
          sidePadding: phone ? side : 18,
          textSize: phone ? 15 : null,
          minHeight: phone ? 44 : null,
          iconGap: phone ? 6 : null,
        );
    final qr = button('Codi QR', NsIcon.qr, onQr!);
    final report = button(reportLabel, NsIcon.doc, press, fill: true);
    if (!phone) {
      return Wrap(spacing: 10, runSpacing: 10, children: [qr, report]);
    }
    // Both on one row, the spare room shared equally (flex: 1 1 auto).
    final scaler = MediaQuery.textScalerOf(context);
    double natural(String label) =>
        (TextPainter(
          text: TextSpan(text: label, style: nsText(15, 600)),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout())
            .width +
        // Icon, gap, padding and border.
        24 + 6 + 20 + 2;
    return LayoutBuilder(builder: (context, box) {
      final first = natural('Codi QR'), second = natural(reportLabel);
      final spare = box.maxWidth - 10 - first - second;
      // A little too wide gives up padding before it gives up the row.
      final side = spare < 0 ? 10 + spare / 4 : 10.0;
      if (side < 8) {
        return Wrap(spacing: 10, runSpacing: 10, children: [qr, report]);
      }
      final width = math.min(box.maxWidth,
          spare < 0 ? first - 2 * (10 - side) : first + spare / 2);
      return Row(children: [
        SizedBox(
            width: width,
            child: button('Codi QR', NsIcon.qr, onQr!, side: side)),
        const SizedBox(width: 10),
        Expanded(
            child: button(reportLabel, NsIcon.doc, press,
                fill: true, side: side)),
      ]);
    });
  }
}
