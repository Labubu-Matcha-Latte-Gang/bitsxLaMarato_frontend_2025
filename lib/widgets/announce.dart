// A short message for screen readers about something that has just happened.
import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// Says [message] politely. Unlike a live region it is said again when the
/// same thing happens twice, and needs nothing on the screen.
void nsAnnounce(String message) =>
    SemanticsService.announce(message, TextDirection.ltr);

/// Takes the focus to the first field with an error, which is then read. When
/// the focus is there already nothing new would be read, so [error] is said.
void nsFocusError(FocusNode field, String error) =>
    field.hasFocus ? nsAnnounce(error) : field.requestFocus();

/// Says how many results a search has, once typing pauses. It draws nothing;
/// a null [count] means the answer has not come yet.
class SpokenResults extends StatefulWidget {
  const SpokenResults({super.key, required this.query, required this.count});

  final String query;
  final int? count;

  @override
  State<SpokenResults> createState() => _SpokenResultsState();
}

class _SpokenResultsState extends State<SpokenResults> {
  Timer? _pause;

  @override
  void initState() {
    super.initState();
    _wait();
  }

  @override
  void didUpdateWidget(SpokenResults old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query || old.count != widget.count) _wait();
  }

  void _wait() {
    _pause?.cancel();
    final count = widget.count;
    if (widget.query.isEmpty || count == null) return;
    _pause = Timer(
        const Duration(milliseconds: 700),
        () => nsAnnounce(switch (count) {
              0 => 'Cap resultat',
              1 => '1 resultat',
              _ => '$count resultats',
            }));
  }

  @override
  void dispose() {
    _pause?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// The cells of a table's row as one thing to read, each with its column's
/// name: the web engine of 3.27 has no table role to relate them. [index] is
/// the cell's own place; the first one carries the sentence for all.
Widget spokenCell(
        List<String> columns, List<String> row, int index, Widget cell) =>
    index > 0
        ? ExcludeSemantics(child: cell)
        : Semantics(
            container: true,
            label: [
              for (final (i, value) in row.indexed) '${columns[i]}: $value',
            ].join(', '),
            child: ExcludeSemantics(child: cell),
          );
