// Buttons, and the pressable behaviour every control of the design shares.
import 'package:flutter/material.dart';

import '../theme/motion.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import 'focus_ring.dart';
import 'icons.dart';

/// Something to press: keyboard focus with its ring, Enter and Space, the
/// press scale and one semantics node. A null [onPressed] disables it, yet it
/// keeps its place in the focus order and is announced as disabled.
class NsPressable extends StatefulWidget {
  const NsPressable({
    super.key,
    required this.onPressed,
    required this.builder,
    this.label,
    this.toggled,
    this.radius = NsRadius.full,
    this.ringOffset = 3,
    this.pressScale = .96,
    this.focusNode,
    this.autofocus = false,
  });

  final VoidCallback? onPressed;
  final Widget Function(BuildContext context, bool hovered) builder;

  /// Name for screen readers when the content has no text.
  final String? label;

  /// The meaning of `aria-pressed`.
  final bool? toggled;
  final double radius;
  final double ringOffset;
  final double pressScale;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  State<NsPressable> createState() => _NsPressableState();
}

class _NsPressableState extends State<NsPressable> {
  bool _focused = false, _hovered = false, _pressed = false;

  void _press(bool pressed) => setState(() => _pressed = pressed);

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final still = calm(context);
    void activate(Intent _) => widget.onPressed?.call();
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: enabled,
        toggled: widget.toggled,
        label: widget.label,
        onTap: widget.onPressed,
        child: FocusableActionDetector(
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          mouseCursor:
              enabled ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
          // The web sends ButtonActivateIntent for Enter, the rest Activate.
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: activate),
            ButtonActivateIntent:
                CallbackAction<ButtonActivateIntent>(onInvoke: activate),
          },
          onShowFocusHighlight: (v) => setState(() => _focused = v),
          onShowHoverHighlight: (v) => setState(() => _hovered = v),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: widget.onPressed,
            onTapDown: enabled ? (_) => _press(true) : null,
            onTapUp: enabled ? (_) => _press(false) : null,
            onTapCancel: enabled ? () => _press(false) : null,
            child: AnimatedScale(
              scale: _pressed && enabled && !still ? widget.pressScale : 1,
              duration: still ? Duration.zero : NsDuration.press,
              curve: NsCurve.out,
              child: FocusRing(
                show: _focused,
                radius: widget.radius,
                offset: widget.ringOffset,
                child: widget.builder(context, _hovered && enabled),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum NsButtonKind {
  fill,
  tonal,
  line,
  text,

  /// Grey text that turns red under the pointer ("Desvincula").
  danger,
}

class NsButton extends StatelessWidget {
  const NsButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.kind = NsButtonKind.fill,
    this.big = false,
    this.icon,
    this.trailing,
    this.semanticLabel,
    this.focusNode,
    this.autofocus = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final NsButtonKind kind;
  final bool big;
  final NsIcon? icon;

  /// With it the button is an entry: content from the start, this icon at the
  /// far end, moving under the pointer. Needs a bounded width.
  final NsIcon? trailing;

  /// Name for screen readers when the text says too little.
  final String? semanticLabel;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final entry = trailing != null;
    final danger = kind == NsButtonKind.danger;
    final plain = danger || kind == NsButtonKind.text;
    return NsPressable(
      label: semanticLabel,
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      builder: (context, hovered) {
        var (ground, ink) = switch (kind) {
          NsButtonKind.fill => (
              hovered ? Color.lerp(c.ink, c.accent, .88)! : c.accent,
              c.onAccent
            ),
          NsButtonKind.tonal => (hovered ? c.surface2 : c.accentSoft, c.ink),
          NsButtonKind.line || NsButtonKind.text => (
              hovered ? c.accentSoft : c.accentSoft.withValues(alpha: 0),
              c.accent
            ),
          NsButtonKind.danger => (
              hovered ? c.accentSoft : c.accentSoft.withValues(alpha: 0),
              hovered ? c.error : c.ink2
            ),
        };
        if (onPressed == null) (ground, ink) = (c.surface2, c.ink2);
        final border =
            kind == NsButtonKind.line || (entry && kind == NsButtonKind.tonal)
                ? c.outline
                : Colors.transparent;
        final text = Text(
          label,
          textAlign: entry ? TextAlign.start : TextAlign.center,
          style: nsText(big || entry ? 18 : 16, danger ? 500 : 600, height: 1.5)
              .copyWith(color: ink),
        );
        final named =
            semanticLabel == null ? text : ExcludeSemantics(child: text);
        return AnimatedContainer(
          duration: calm(context) ? Duration.zero : NsDuration.hoverFill,
          constraints: BoxConstraints(
              minWidth: 48,
              minHeight: big || entry
                  ? 60
                  : danger
                      ? 44
                      : 48),
          padding: EdgeInsets.symmetric(
              vertical: 10,
              horizontal: entry
                  ? 20
                  : danger
                      ? 12
                      : plain
                          ? 14
                          : big
                              ? 32
                              : 24),
          decoration: BoxDecoration(
            color: ground,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(NsRadius.full),
          ),
          child: Row(
            mainAxisSize: entry ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                NsIconView(icon!, color: ink),
                const SizedBox(width: 10),
              ],
              // A given name replaces the text for a screen reader.
              if (entry) Expanded(child: named) else Flexible(child: named),
              if (trailing != null) ...[
                const SizedBox(width: 10),
                // 4 px to the right: a sixth of the icon.
                AnimatedSlide(
                  offset: Offset(hovered && !calm(context) ? 1 / 6 : 0, 0),
                  duration:
                      calm(context) ? Duration.zero : NsDuration.hoverMove,
                  curve: NsCurve.out,
                  child: NsIconView(trailing!, color: ink),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// A round button with only an icon; [label] is its name.
class NsIconButton extends StatelessWidget {
  const NsIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
    this.focusNode,
    this.autofocus = false,
  });

  final NsIcon icon;
  final String label;
  final VoidCallback? onPressed;

  /// Ink when null.
  final Color? color;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    return NsPressable(
      label: label,
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      builder: (context, hovered) => Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: hovered ? c.surface2 : null,
        ),
        child: NsIconView(icon,
            color: onPressed == null ? c.ink2 : color ?? c.ink),
      ),
    );
  }
}
