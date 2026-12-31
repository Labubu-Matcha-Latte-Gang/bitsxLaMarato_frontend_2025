import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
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
    double width(String text, bool strong) => (TextPainter(
          text: TextSpan(text: text, style: style(strong)),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout())
            .width;
    final all = [widget.header, ...widget.rows];
    // Spare room goes to the columns in proportion to their widest text, as an
    // HTML table shares it out.
    final widest = [
      for (var i = 0; i < widget.header.length; i++)
        [
          for (final (r, row) in all.indexed) width(row[i], r == 0 || i == 0),
        ].reduce((a, b) => a > b ? a : b) +
            14,
    ];
    TableRow line(List<String> cells, bool head) => TableRow(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.line)),
          ),
          children: [
            for (final (i, cell) in cells.indexed)
              Padding(
                padding: EdgeInsets.fromLTRB(
                    0, widget.rowPadding, 14, widget.rowPadding),
                child: Text(cell, style: style(head || i == 0)),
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
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: box.maxWidth),
                  child: Table(
                    columnWidths: {
                      for (final (i, w) in widest.indexed)
                        i: IntrinsicColumnWidth(flex: w),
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
      ),
    );
  }
}
