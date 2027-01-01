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
    this.onRoyal = false,
  });

  final String label;
  final bool pressed;
  final VoidCallback? onPressed;

  /// The smaller chip of the patient page; it stays 44 px high for a finger.
  final bool dense;

  /// Landing chips over the royal band.
  final bool onRoyal;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final touch = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    final wide = MediaQuery.sizeOf(context).width >= NsWidth.twoColumns;
    final size =
        onRoyal ? (wide ? 16.0 : 15.0) : (dense ? 15.0 : NsTextSize.of(context));
    final horizontal = onRoyal ? (wide ? 18.0 : 12.0) : (dense ? 14.0 : 18.0);
    return NsPressable(
      onPressed: onPressed,
      toggled: pressed,
      radius: NsRadius.s,
      builder: (context, hovered) {
        final ground = onRoyal
            ? (pressed
                ? c.accent
                : hovered
                    ? const Color.fromRGBO(255, 255, 255, .1)
                    : null)
            : (pressed
                ? c.accentSoft
                : hovered
                    ? c.surface2
                    : null);
        final ink = onRoyal && pressed ? c.onAccent : c.ink;
        return Container(
          constraints: BoxConstraints(minHeight: dense && !touch ? 40 : 44),
          padding: EdgeInsets.symmetric(
              horizontal: horizontal, vertical: dense ? 6 : 8),
          decoration: BoxDecoration(
            color: ground,
            border: Border.all(color: pressed ? c.accent : c.outline),
            borderRadius: BorderRadius.circular(NsRadius.s),
          ),
          // The factors keep the chip as wide as its text.
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(label,
                style: nsText(size, 550, height: 1.5).copyWith(color: ink)),
          ),
        );
      },
    );
  }
}
