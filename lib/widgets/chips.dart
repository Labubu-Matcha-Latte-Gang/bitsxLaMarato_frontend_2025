// Toggle chips.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'buttons.dart';

class NsChip extends StatelessWidget {
  const NsChip(
    this.label, {
    super.key,
    required this.pressed,
    required this.onPressed,
    this.dense = false,
  });

  final String label;
  final bool pressed;
  final VoidCallback? onPressed;

  /// The smaller chip of the patient page; it stays 44 px high for a finger.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final touch = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    return NsPressable(
      onPressed: onPressed,
      toggled: pressed,
      radius: NsRadius.s,
      builder: (context, hovered) => Container(
        constraints: BoxConstraints(minHeight: dense && !touch ? 40 : 44),
        padding: EdgeInsets.symmetric(
            horizontal: dense ? 14 : 18, vertical: dense ? 6 : 8),
        decoration: BoxDecoration(
          color: pressed
              ? c.accentSoft
              : hovered
                  ? c.surface2
                  : null,
          border: Border.all(color: pressed ? c.accent : c.outline),
          borderRadius: BorderRadius.circular(NsRadius.s),
        ),
        // The factors keep the chip as wide as its text.
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(label,
              style: nsText(dense ? 15 : 16, 550, height: 1.5)
                  .copyWith(color: c.ink)),
        ),
      ),
    );
  }
}
