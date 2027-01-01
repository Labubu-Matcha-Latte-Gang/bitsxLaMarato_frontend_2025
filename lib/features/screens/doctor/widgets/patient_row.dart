import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../domain/dates.dart';
import '../../../../domain/patient_summary.dart';
import '../../../../models/user_models.dart';
import '../../../../platform/platform.dart';
import '../../../../routing/page_transition.dart';
import '../../../../routing/patient_key.dart';
import '../../../../services/patient_repository.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/focus_ring.dart';
import '../../../../widgets/icons.dart';
import 'sparkline.dart';

const _gap = 24.0;
const _check = 44.0;

/// The widths of the table's seven columns in a row [width] wide (D398-401):
/// 44, name and reason sharing what is left (1 to 1.5, the name 150 at least),
/// then 260, 112, 100 and 112.
List<double> _tableColumns(double width) {
  final rest = math.max(0.0, width - _check - 260 - 112 - 100 - 112 - 6 * _gap);
  final name = math.min(rest, math.max(150.0, rest / 2.5));
  return [_check, name, rest - name, 260, 112, 100, 112];
}

/// "Dona, 68 anys"; what the profile lacks is left out.
String patientFacts(UserProfile profile) {
  final gender = translateGenderToCatalan(profile.role.gender);
  final age = profile.role.age;
  return [
    if (gender != null) gender,
    if (age != null) '$age anys',
  ].join(', ');
}

/// The column names above the table, from 1080 px.
class PatientTableHeader extends StatelessWidget {
  const PatientTableHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    const names = [
      '',
      'Pacient',
      'Per revisar',
      'Puntuació global, canvi en 4 setmanes',
      'Darrera sessió',
      'Regularitat',
    ];
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: LayoutBuilder(builder: (context, box) {
          final widths = _tableColumns(box.maxWidth);
          return Row(children: [
            for (final (i, name) in names.indexed) ...[
              if (i > 0) const SizedBox(width: _gap),
              SizedBox(
                width: widths[i],
                child: Text(name,
                    style:
                        nsText(14, 550, height: 1.5).copyWith(color: c.ink2)),
              ),
            ],
          ]);
        }),
      ),
    );
  }
}

/// One patient of the list: the row opens the patient; the checkbox and
/// "Desvincula" lie above it (D377-381, D396-408, D935).
class PatientRow extends StatefulWidget {
  const PatientRow({
    super.key,
    required this.entry,
    required this.summary,
    required this.now,
    required this.selected,
    required this.onSelect,
    required this.onOpen,
    required this.onUnlink,
    required this.onRetry,
  });

  final PatientEntry entry;
  final PatientSummary summary;
  final DateTime now;
  final bool selected;
  final ValueChanged<bool> onSelect;
  final VoidCallback onOpen;
  final VoidCallback? onUnlink;
  final VoidCallback onRetry;

  @override
  State<PatientRow> createState() => _PatientRowState();
}

class _PatientRowState extends State<PatientRow> {
  bool _hovered = false, _focused = false;

  @override
  void initState() {
    super.initState();
    keepSemanticLinksInApp();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final c = NsColors.of(context);
    final table = size.width >= NsWidth.doctorTable;
    final phone = size.width < NsWidth.tablet;
    final shortPhone = phone && size.height <= NsHeight.shortNarrowMax;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: widget.onOpen,
        child: FocusRing(
          show: _focused,
          radius: 0,
          offset: -3,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: 8,
              vertical: table
                  ? 14
                  : shortPhone
                      ? 10
                      : phone
                          ? 12
                          : 16,
            ),
            decoration: BoxDecoration(
              color: _hovered ? c.surface : null,
              border: Border(bottom: BorderSide(color: c.line)),
            ),
            child: LayoutBuilder(
              builder: (context, box) => table
                  ? _table(context, box.maxWidth)
                  : phone
                      ? _phone(context, box.maxWidth)
                      : _columns(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _table(BuildContext context, double width) {
    final widths = _tableColumns(width);
    final failed = widget.entry.failed;
    final cells = <Widget>[
      _checkbox(context),
      _name(context),
      _reason(context),
      failed ? const SizedBox() : _score(context),
      failed ? const SizedBox() : _session(context),
      failed ? const SizedBox() : _regularity(context),
      _unlink(context),
    ];
    return Row(children: [
      for (final (i, cell) in cells.indexed) ...[
        if (i > 0) const SizedBox(width: _gap),
        SizedBox(width: widths[i], child: cell),
      ],
    ]);
  }

  /// 600 to 1079 px: name and reason in the middle, figures on the right.
  Widget _columns(BuildContext context) {
    Widget line(Widget first, Widget middle, Widget end) => Row(children: [
          SizedBox(width: _check, child: first),
          const SizedBox(width: _gap),
          Expanded(child: middle),
          const SizedBox(width: _gap),
          SizedBox(width: 250, child: end),
        ]);
    final failed = widget.entry.failed;
    return Column(children: [
      line(_checkbox(context), _name(context),
          Align(alignment: Alignment.centerRight, child: _unlink(context))),
      const SizedBox(height: 6),
      line(const SizedBox(), _reason(context),
          failed ? const SizedBox() : _score(context)),
      if (!failed) ...[
        const SizedBox(height: 6),
        line(const SizedBox(), _session(context), _regularity(context)),
      ],
    ]);
  }

  Widget _phone(BuildContext context, double width) {
    const column = _check + 8;
    final wrapped = MediaQuery.sizeOf(context).width <= NsWidth.doctorRowWrapMax;
    final failed = widget.entry.failed;
    // The last column is as wide as the wider of "Desvincula" and regularity.
    final scaler = MediaQuery.textScalerOf(context);
    double measure(String text, int weight) => (TextPainter(
          text: TextSpan(text: text, style: nsText(15, weight)),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout())
            .width;
    final end = math.min(
        (width - column - 8) * .6,
        [
          // The button adds 4 px of padding and 1 px of border to each side.
          measure('Desvincula', 500) + 10,
          48.0,
          if (!wrapped && !failed) measure(_regularityText(), 400) + 4,
        ].reduce(math.max).ceilToDouble() +
            1);

    Widget indented(Widget child, [double extra = 0]) => Padding(
          padding: EdgeInsets.only(left: column + extra),
          child: Align(alignment: Alignment.centerLeft, child: child),
        );
    return Column(children: [
      Row(children: [
        SizedBox(width: _check, child: _checkbox(context)),
        const SizedBox(width: 8),
        Expanded(child: _name(context)),
        const SizedBox(width: 8),
        SizedBox(
          width: end,
          child: Align(
              alignment: Alignment.centerRight, child: _unlink(context)),
        ),
      ]),
      const SizedBox(height: 4),
      indented(_reason(context)),
      if (!failed) ...[
        // 4 px of the grid and 4 of the score's own margin.
        const SizedBox(height: 8),
        indented(_score(context)),
        const SizedBox(height: 4),
        if (wrapped) ...[
          indented(_session(context)),
          const SizedBox(height: 4),
          indented(_regularity(context), 26),
        ] else
          Row(children: [
            const SizedBox(width: column),
            Expanded(child: _session(context)),
            const SizedBox(width: 8),
            SizedBox(width: end, child: _regularity(context)),
          ]),
      ],
    ]);
  }

  Widget _checkbox(BuildContext context) {
    final c = NsColors.of(context);
    return SizedBox.square(
      dimension: _check,
      child: Center(
        // Material draws 18 px, the design 22.
        child: Transform.scale(
          scale: 22 / 18,
          child: Checkbox(
            // 36 px, which the scale makes the 44 of the design.
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: const VisualDensity(horizontal: -1, vertical: -1),
            semanticLabel:
                'Selecciona ${widget.entry.profile.name} ${widget.entry.profile.surname} per comparar',
            value: widget.selected,
            onChanged: (value) => widget.onSelect(value ?? false),
            activeColor: c.accent,
            checkColor: c.onAccent,
            side: BorderSide(color: c.outline, width: 1.6),
          ),
        ),
      ),
    );
  }

  String get _fullName =>
      '${widget.entry.profile.name} ${widget.entry.profile.surname}'.trim();

  Widget _name(BuildContext context) {
    final c = NsColors.of(context);
    final facts = patientFacts(widget.entry.profile);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          // A node of its own with an address: without one the browser does
          // not know it as a link.
          container: true,
          link: true,
          linkUrl: Uri.parse(
              '#/doctor/patient?p=${patientKey(widget.entry.email)}'),
          onTap: widget.onOpen,
          child: FocusableActionDetector(
            actions: {
              ActivateIntent: CallbackAction<ActivateIntent>(
                  onInvoke: (_) => widget.onOpen()),
              ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
                  onInvoke: (_) => widget.onOpen()),
            },
            onShowFocusHighlight: (value) => setState(() => _focused = value),
            child: SharedName(
              tag: patientNameTag(widget.entry.email),
              child: Text(
                _fullName,
                style: nsText(17, 650, height: 1.5).copyWith(
                  color: c.ink,
                  decoration: _hovered ? TextDecoration.underline : null,
                  decorationColor: c.ink,
                ),
              ),
            ),
          ),
        ),
        if (facts.isNotEmpty)
          Text(facts,
              style: nsText(15, 400, height: 1.6).copyWith(color: c.ink2)),
      ],
    );
  }

  Widget _reason(BuildContext context) {
    final c = NsColors.of(context);
    final small = nsText(15, 400, height: 1.5).copyWith(color: c.ink2);
    if (widget.entry.failed) {
      return Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('No s’han pogut carregar les dades d’aquest pacient.',
              style: small),
          NsButton(
            'Torna-ho a provar',
            kind: NsButtonKind.text,
            textSize: 15,
            minHeight: 44,
            sidePadding: 4,
            semanticLabel: 'Torna-ho a provar: $_fullName',
            onPressed: widget.onRetry,
          ),
        ],
      );
    }
    final reason = widget.summary.reviewReason;
    if (reason == null) {
      return Text(
        widget.summary.hasAnyActivity
            ? 'Res a destacar'
            : 'Encara sense dades',
        style: small,
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        NsIconView(NsIcon.flag, size: 20, color: c.warn),
        const SizedBox(width: 8),
        Flexible(
          child: Text(reason,
              style: nsText(15, 550, height: 1.5).copyWith(color: c.warn)),
        ),
      ],
    );
  }

  Widget _score(BuildContext context) {
    final c = NsColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final phone = width < NsWidth.tablet;
    final summary = widget.summary;
    final score = summary.latestScore;
    if (score == null) {
      return Text('Sense puntuacions',
          style: nsText(16, 400, height: 1.5).copyWith(color: c.ink2));
    }
    final change = summary.change4Weeks;
    final delta = change == null ? null : formatSignedDelta(change);
    final weeks = 'en ${summary.windowEnds.length ~/ 2} setmanes';
    final small = nsText(15, 550, height: 1.5).copyWith(
        color: c.ink, fontFeatures: const [FontFeature.tabularFigures()]);
    return Semantics(
      container: true,
      label: [
        'Puntuació global: $score',
        if (delta != null) '$delta punts $weeks',
      ].join(', '),
      excludeSemantics: true,
      child: Wrap(
        spacing: phone ? 8 : 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 30),
            child: Text('$score',
                style: nsText(20, 650, height: 1.5).copyWith(
                    color: c.ink,
                    fontFeatures: const [FontFeature.tabularFigures()])),
          ),
          Sparkline(values: summary.globalWeekly, width: phone ? 78 : 96),
          if (change != null)
            Row(mainAxisSize: MainAxisSize.min, children: [
              NsIconView(
                switch (trendFromChange(change)) {
                  SummaryTrend.down => NsIcon.down,
                  SummaryTrend.up => NsIcon.upr,
                  SummaryTrend.flat => NsIcon.flat,
                },
                size: 18,
                color: c.ink,
              ),
              const SizedBox(width: 5),
              Text(delta!, style: small),
              if (width < NsWidth.doctorTable) ...[
                const SizedBox(width: 5),
                Flexible(
                  child: Text(weeks,
                      style: nsText(15, 500, height: 1.5)
                          .copyWith(color: c.ink2)),
                ),
              ],
            ]),
        ],
      ),
    );
  }

  Widget _session(BuildContext context) {
    final c = NsColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final phone = width < NsWidth.tablet;
    final last = widget.summary.lastActivity;
    final value = last == null
        ? 'Sense respostes'
        : formatSessionDate(last, now: widget.now);
    final style = nsText(15, 400, height: 1.5).copyWith(color: c.ink);
    final labelled = !phone && width < NsWidth.doctorTable;
    return Semantics(
      container: true,
      label: 'Darrera sessió: $value',
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (phone) ...[
          NsIconView(NsIcon.clock, size: 18, color: c.ink2),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text.rich(
            TextSpan(children: [
              if (labelled)
                TextSpan(
                    text: 'Darrera sessió: ',
                    style: TextStyle(color: c.ink2)),
              TextSpan(text: value),
            ]),
            style: style,
          ),
        ),
      ]),
    );
  }

  String _regularityText() {
    if (!widget.summary.hasAnyActivity) return '—';
    final phone = MediaQuery.sizeOf(context).width < NsWidth.tablet;
    return '${widget.summary.activeDays14} de 14 dies${phone ? ' actius' : ''}';
  }

  Widget _regularity(BuildContext context) {
    final c = NsColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final labelled = width >= NsWidth.tablet && width < NsWidth.doctorTable;
    final value = _regularityText();
    return Semantics(
      container: true,
      label: 'Regularitat: $value',
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(children: [
          if (labelled)
            TextSpan(text: 'Regularitat: ', style: TextStyle(color: c.ink2)),
          TextSpan(text: value),
        ]),
        style: nsText(15, 400, height: 1.5).copyWith(color: c.ink),
      ),
    );
  }

  Widget _unlink(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < NsWidth.tablet;
    return NsButton(
      'Desvincula',
      kind: NsButtonKind.danger,
      textSize: phone ? 15 : null,
      sidePadding: phone ? 4 : null,
      semanticLabel: 'Desvincula $_fullName',
      onPressed: widget.onUnlink,
    );
  }
}
