import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../domain/dates.dart';
import '../../../../domain/patient_summary.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/chips.dart';
import '../../../../widgets/icons.dart';
import '../../../../widgets/steady_scroll.dart';
import '../../../../widgets/week_chart.dart';
import '../widgets/doctor_table.dart';

const _months = [
  'gener',
  'febrer',
  'març',
  'abril',
  'maig',
  'juny',
  'juliol',
  'agost',
  'setembre',
  'octubre',
  'novembre',
  'desembre',
];

/// "3 de novembre", "7 d’abril".
String longDay(DateTime day) {
  final month = _months[day.month - 1];
  final of = 'aeiou'.contains(month[0]) ? 'd’' : 'de ';
  return '${day.day} $of$month';
}

/// The sentence a chart is read as: its first and last value (D981).
String chartSentence(String name, List<double?> values, List<DateTime> ends,
    String unit, {String after = ''}) {
  final first = values.indexWhere((v) => v != null);
  if (first < 0) return '$name: —';
  final last = values.lastIndexWhere((v) => v != null);
  return '$name: de ${values[first]!.round()} $unit el ${longDay(ends[first])} '
      'a ${values[last]!.round()} ${formatWeekOf(ends[last])}$after';
}

/// A title with the switch to the table, the series to choose from and the
/// chart, which takes the height that is left (D959, D961-962).
class ChartPanel extends StatefulWidget {
  const ChartPanel({
    super.key,
    required this.title,
    this.intro,
    required this.seriesLabel,
    required this.series,
    required this.selected,
    required this.onSelected,
    this.caption,
    required this.table,
    required this.onTable,
    required this.chart,
    required this.tableLabel,
    required this.header,
    required this.rows,
  });

  final String title;
  final String? intro;

  /// Name of the group of series, and their names.
  final String seriesLabel;
  final List<String> series;
  final int selected;
  final ValueChanged<int> onSelected;

  /// Over the chart, not over the table.
  final String? caption;
  final bool table;
  final VoidCallback onTable;
  final Widget chart;
  final String tableLabel;
  final List<String> header;
  final List<List<String>> rows;

  @override
  State<ChartPanel> createState() => _ChartPanelState();
}

class _ChartPanelState extends State<ChartPanel> {
  // The table makes the panel scroll: "Taula" must keep the focus.
  final _scroll = SteadyScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final phone = size.width < NsWidth.tablet;
    final tiny = phone && size.height <= NsHeight.recoFanHiddenMax;
    final shortPhone = phone && size.height <= NsHeight.shortNarrowMax;
    final shortWide = size.width >= NsWidth.twoColumns &&
        size.height <= NsHeight.shortWideMax;
    final lowest = tiny
        ? 112.0
        : shortPhone
            ? 150.0
            : shortWide
                ? 140.0
                : 210.0;
    final small = nsText(tiny ? 14 : 15, 400, height: tiny ? 1.35 : 1.5)
        .copyWith(color: c.ink2);
    final chips = [
      for (final (i, name) in widget.series.indexed)
        NsChip(name,
            pressed: i == widget.selected,
            onPressed: () => widget.onSelected(i)),
    ];

    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(widget.title,
                    style: nsText(phone ? 18 : 22, 650,
                            height: 1.2, tracking: -.018)
                        .copyWith(color: c.ink)),
              ),
            ),
            const SizedBox(width: 10),
            // On phones its padding hangs into the margin, so the words
            // end at the content's edge (L527).
            Transform.translate(
              offset: Offset(phone ? 10 : 0, 0),
              child: NsButton(
                widget.table ? 'Gràfic' : 'Taula',
                kind: NsButtonKind.text,
                icon: widget.table ? NsIcon.up : NsIcon.grid,
                minHeight: 44,
                onPressed: widget.onTable,
              ),
            ),
          ],
        ),
        if (widget.intro != null) Text(widget.intro!, style: small),
        const SizedBox(height: 10),
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: widget.seriesLabel,
          child: phone
              // One row that scrolls sideways, out to the screen's edges.
              ? _Bleed(
                  by: 20,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(children: [
                      for (final (i, chip) in chips.indexed) ...[
                        if (i > 0) const SizedBox(width: 8),
                        chip,
                      ],
                    ]),
                  ),
                )
              : Wrap(spacing: 8, runSpacing: 8, children: chips),
        ),
        if (!widget.table && widget.caption != null) ...[
          const SizedBox(height: 10),
          Text(widget.caption!, style: small),
        ],
        SizedBox(height: shortWide ? 4 : 10),
      ],
    );

    // The chips and the button's focus ring reach into the page's margins,
    // which the scroll view's own clip would cut off.
    return ClipRect(
      clipper: const _IntoMargins(),
      child: CustomScrollView(
          controller: _scroll, clipBehavior: Clip.none, slivers: [
        SliverToBoxAdapter(child: head),
        if (widget.table)
          SliverToBoxAdapter(
            child: DoctorTable(
                label: widget.tableLabel,
                header: widget.header,
                rows: widget.rows,
                rowPadding: 9),
          )
        else
          SliverLayoutBuilder(
            builder: (context, sliver) => SliverToBoxAdapter(
              child: SizedBox(
                height: math.max(
                    lowest,
                    sliver.viewportMainAxisExtent -
                        sliver.precedingScrollExtent),
                child: widget.chart,
              ),
            ),
          ),
      ]),
    );
  }
}

/// The box and 20 px beside it, with room for a focus ring above.
class _IntoMargins extends CustomClipper<Rect> {
  const _IntoMargins();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-20, -6, size.width + 20, size.height);

  @override
  bool shouldReclip(_IntoMargins oldClipper) => false;
}

/// Lets [child] reach [by] beyond the box on both sides.
class _Bleed extends StatelessWidget {
  const _Bleed({required this.by, required this.child});

  final double by;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => SizedBox(
          // A chip is 44 px high, more with larger text.
          height: math.max(44, MediaQuery.textScalerOf(context).scale(24) + 18),
          child: OverflowBox(
            minWidth: box.maxWidth + 2 * by,
            maxWidth: box.maxWidth + 2 * by,
            child: child,
          ),
        ),
      );
}

/// Weekly points, overall and by area.
class ScoresPanel extends StatefulWidget {
  const ScoresPanel({super.key, required this.summary});

  final PatientSummary summary;

  @override
  State<ScoresPanel> createState() => _ScoresPanelState();
}

class _ScoresPanelState extends State<ScoresPanel> {
  int _selected = 0;
  bool _table = false;

  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    final names = ['Progressió global', ...summaryAreas];
    final series = [
      summary.globalWeekly,
      for (final area in summaryAreas) summary.areaWeekly[area]!,
    ];
    final weeks = [for (final end in summary.windowEnds) formatShortDay(end)];
    final values = [for (final v in series[_selected]) v?.toDouble()];
    final low = values.whereType<double>().fold<double>(100, math.min);
    final ticks = <double>[
      if (low < 40) ...[0, 20],
      if (low < 60) 40,
      60,
      80,
      100,
    ];

    return ChartPanel(
      title: 'Progressió de puntuacions',
      seriesLabel: 'Àmbit',
      series: const ['Global', ...summaryAreas],
      selected: _selected,
      onSelected: (i) => setState(() => _selected = i),
      table: _table,
      onTable: () => setState(() => _table = !_table),
      chart: WeekChart(
        values: values,
        weeks: weeks,
        ticks: ticks,
        label: chartSentence(
            names[_selected], values, summary.windowEnds, 'punts',
            after: ', sobre 100'),
        tip: (i) => '${weeks[i]}: ${values[i]!.round()} punts',
      ),
      tableLabel: 'Puntuacions per setmana',
      header: ['Setmana', ...names],
      rows: [
        for (final (i, week) in weeks.indexed)
          [week, for (final s in series) s[i] == null ? '—' : '${s[i]}'],
      ],
    );
  }
}
