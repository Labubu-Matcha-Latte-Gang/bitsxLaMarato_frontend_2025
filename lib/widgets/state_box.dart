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
    this.textSize = 16,
  });

  final String title;
  final String? text;
  final List<Widget> actions;

  /// Announced to screen readers as soon as it appears.
  final bool error;

  /// The text in the quieter ink, as on the doctor's screens.
  final bool muted;

  /// Size of the text; the patient's screens use 18.
  final double textSize;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // One node, so that the announcement has the words in it.
          MergeSemantics(
            child: Semantics(
              liveRegion: error,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title,
                        style: nsText(24, 650, height: 1.2, tracking: -.018)
                            .copyWith(color: c.ink)),
                  ),
                  if (text != null) ...[
                    const SizedBox(height: 14),
                    Text(text!,
                        style: nsText(textSize, 400, height: 1.5)
                            .copyWith(color: muted ? c.ink2 : c.ink)),
                  ],
                ],
              ),
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 10, children: actions),
          ],
        ],
      ),
    );
  }
}
