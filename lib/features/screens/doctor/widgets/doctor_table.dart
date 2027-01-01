import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/announce.dart';
import '../../../../widgets/focus_ring.dart';

/// A table with column names and, in the first column, row names. It scrolls
/// sideways when it does not fit; the region has a name and takes the arrow
/// keys (D664, D960).
class DoctorTable extends StatefulWidget {
  const DoctorTable({
    super.key,
    required this.label,
    required this.header,
    required this.rows,
    this.rowPadding = 11,
  });

  /// Name of the region for screen readers.
  final String label;
  final List<String> header;
  final List<List<String>> rows;
  final double rowPadding;

  @override
  State<DoctorTable> createState() => _DoctorTableState();
}

class _DoctorTableState extends State<DoctorTable> {
  final _scroll = ScrollController();
  bool _focused = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _move(double by) {
    if (!_scroll.hasClients) return;
    _scroll.jumpTo((_scroll.offset + by)
        .clamp(0, _scroll.position.maxScrollExtent)
        .toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    TextStyle style(bool strong) => nsText(15, strong ? 600 : 400, height: 1.5)
        .copyWith(
            color: c.ink,
            fontFeatures: const [FontFeature.tabularFigures()]);
    // The width of a text set on one line, or of its longest word.
    double width(String text, bool strong, {required bool wrapped}) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style(strong)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final result =
          wrapped ? painter.minIntrinsicWidth : painter.maxIntrinsicWidth;
      painter.dispose();
      return result;
    }

    final all = [widget.header, ...widget.rows];
    List<double> columns({required bool wrapped}) => [
          for (var i = 0; i < widget.header.length; i++)
            [
              for (final (r, row) in all.indexed)
                width(row[i], r == 0 || i == 0, wrapped: wrapped),
            ].reduce((a, b) => a > b ? a : b).ceilToDouble() +
                14,
        ];
    final widest = columns(wrapped: false);
    final narrowest = columns(wrapped: true);
    TableRow line(List<String> cells, bool head) => TableRow(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.line)),
          ),
          children: [
            for (final (i, cell) in cells.indexed)
              Padding(
                padding: EdgeInsets.fromLTRB(
                    0, widget.rowPadding, 14, widget.rowPadding),
                // The column names are read with each row, not on their own.
                child: head
                    ? ExcludeSemantics(
                        child: Text(cell, style: style(true)))
                    : spokenCell(widget.header, cells, i,
                        Text(cell, style: style(i == 0))),
              ),
          ],
        );

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.label,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _move(-80),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () => _move(80),
        },
        child: Focus(
          onFocusChange: (value) => setState(() => _focused = value &&
              FocusManager.instance.highlightMode ==
                  FocusHighlightMode.traditional),
          child: FocusRing(
            show: _focused,
            radius: NsRadius.s,
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                child: Table(
                  columnWidths: {
                    for (final (i, w)
                        in _share(narrowest, widest, box.maxWidth).indexed)
                      i: FixedColumnWidth(w),
                  },
                  children: [
                    line(widget.header, true),
                    for (final row in widget.rows) line(row, false),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The column widths an HTML table takes in [room]: spare room is shared in
/// proportion to the widest texts; without it the columns wrap, down to their
/// longest words.
List<double> _share(List<double> narrowest, List<double> widest, double room) {
  double sum(List<double> values) => values.fold(0, (a, b) => a + b);
  final low = sum(narrowest), high = sum(widest);
  if (high <= room) return [for (final w in widest) w * room / high];
  if (low >= room) return narrowest;
  final part = (room - low) / (high - low);
  return [
    for (final (i, w) in narrowest.indexed) w + (widest[i] - w) * part,
  ];
}
