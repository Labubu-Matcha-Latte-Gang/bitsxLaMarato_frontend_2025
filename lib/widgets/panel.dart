// The panel that groups content.
import 'package:flutter/material.dart';

import '../theme/tokens.dart';

class NsPanel extends StatelessWidget {
  const NsPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// A ground of its own. Such a panel has no edge in the light theme.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(NsRadius.l),
        boxShadow:
            color == null && Theme.of(context).brightness == Brightness.light
                ? [BoxShadow(color: c.line, spreadRadius: 1)]
                : null,
      ),
      child: child,
    );
  }
}
