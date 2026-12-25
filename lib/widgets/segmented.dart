// The segmented control.
import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'buttons.dart';

/// Equal segments, one of them pressed.
class NsSegmented<T> extends StatelessWidget {
  const NsSegmented({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  /// Name of the group for screen readers.
  final String label;

  /// Value and text of each segment, in order.
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      heightFactor: 1,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: label,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 440),
          clipBehavior: Clip.antiAlias,
          foregroundDecoration: BoxDecoration(
            border: Border.all(color: c.outline),
            borderRadius: BorderRadius.circular(NsRadius.full),
          ),
          decoration:
              BoxDecoration(borderRadius: BorderRadius.circular(NsRadius.full)),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, MapEntry(:key, value: text))
                    in options.entries.indexed)
                  Expanded(
                    child: NsPressable(
                      onPressed: () => onChanged(key),
                      toggled: key == value,
                      ringOffset: -4,
                      pressScale: 1,
                      builder: (context, hovered) => Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: key == value
                              ? c.accentSoft
                              : hovered
                                  ? c.surface2
                                  : null,
                          border: i == 0
                              ? null
                              : Border(left: BorderSide(color: c.outline)),
                        ),
                        child: Text(text,
                            textAlign: TextAlign.center,
                            style: nsText(16, 600, height: 1.5)
                                .copyWith(color: c.ink)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
