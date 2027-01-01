// What a list or a page shows when there is nothing, or when loading failed.
import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';

class StateBox extends StatelessWidget {
  const StateBox({
    super.key,
    required this.title,
    this.text,
    this.actions = const [],
    this.error = false,
    this.muted = false,
    this.titleFocus,
  });

  final String title;
  final String? text;
  final List<Widget> actions;

  /// Announced to screen readers as soon as it appears.
  final bool error;

  /// The text in the quieter ink, as on the doctor's screens.
  final bool muted;

  /// Lets the screen put the focus on the title; Tab does not stop there.
  final FocusNode? titleFocus;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (titleFocus != null)
          Focus(focusNode: titleFocus, skipTraversal: true, child: _title(c))
        else
          _title(c),
        if (text != null) ...[
          const SizedBox(height: 14),
          Text(text!,
              style: nsText(NsTextSize.of(context), 400, height: 1.5)
                  .copyWith(color: muted ? c.ink2 : c.ink)),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // One live-region node only for an error, so the announcement holds both.
          if (error)
            MergeSemantics(
              child: Semantics(liveRegion: true, child: header),
            )
          else
            header,
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 10, children: actions),
          ],
        ],
      ),
    );
  }

  Widget _title(NsColors c) => Semantics(
        header: true,
        child: Text(title,
            style: nsText(24, 650, height: 1.2, tracking: -.018)
                .copyWith(color: c.ink)),
      );
}
