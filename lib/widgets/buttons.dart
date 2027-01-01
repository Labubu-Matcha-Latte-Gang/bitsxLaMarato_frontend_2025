// Buttons, and the pressable behaviour every control of the design shares.
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../theme/motion.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import 'focus_ring.dart';
import 'icons.dart';

/// Something to press: keyboard focus with its ring, Enter and Space, the
/// press scale and one semantics node. A null [onPressed] disables it, yet it
/// keeps its place in the focus order and is announced as disabled.
/// Whether "current" or "chosen" goes into a control's name. The web engine of
/// Flutter 3.27 reads no `selected` flag; elsewhere the flag says it.
@visibleForTesting
bool nsStateInName = kIsWeb;

class NsPressable extends StatefulWidget {
  const NsPressable({
    super.key,
    required this.onPressed,
    required this.builder,
    this.label,
    this.toggled,
    this.current,
    this.radius = NsRadius.full,
    this.ringOffset = 3,
    this.ringColor,
    this.pressScale = .96,
    this.focusNode,
    this.autofocus = false,
    this.focusLikeHover = false,
  });

  final VoidCallback? onPressed;
  final Widget Function(BuildContext context, bool hovered) builder;

  /// Name for screen readers when the content has no text.
  final String? label;

  /// The meaning of `aria-pressed`.
  final bool? toggled;

  /// Marks the current page or the chosen tab: whether this is it, the
  /// control's name and what to call that state.
  final ({bool on, String name, String state})? current;
  final double radius;
  final double ringOffset;

  /// The accent when null: on an accent fill a ring inside it needs another.
  final Color? ringColor;
  final double pressScale;
  final FocusNode? focusNode;
  final bool autofocus;

  /// Keyboard focus looks like the pointer over it, inside the ring.
  final bool focusLikeHover;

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
    final current = widget.current;
    // The name then replaces what the content says.
    final named = current != null && nsStateInName;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: enabled,
        toggled: widget.toggled,
        selected: named ? null : current?.on,
        label: !named
            ? widget.label
            : current.on
                ? '${current.name}, ${current.state}'
                : current.name,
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
                color: widget.ringColor,
                child: ExcludeSemantics(
                  excluding: named,
                  child: widget.builder(
                      context,
                      (_hovered || widget.focusLikeHover && _focused) &&
                          enabled),
                ),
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

  /// Grey text that turns red under the pointer and on keyboard focus
  /// ("Desvincula").
  danger,
}

(Color ground, Color ink, Color border) _buttonStyle(
  NsColors c,
  NsButtonKind kind,
  bool hovered,
  bool enabled, {
  Color? tonalGround,
  bool tonalBorder = false,
}) {
  var (ground, ink) = switch (kind) {
    NsButtonKind.fill => (
        hovered ? Color.lerp(c.ink, c.accent, .88)! : c.accent,
        c.onAccent,
      ),
    NsButtonKind.tonal => (
        tonalGround ?? (hovered ? c.surface2 : c.accentSoft),
        c.ink,
      ),
    NsButtonKind.line || NsButtonKind.text => (
        hovered ? c.accentSoft : c.accentSoft.withValues(alpha: 0),
        c.accent,
      ),
    NsButtonKind.danger => (
        hovered ? c.accentSoft : c.accentSoft.withValues(alpha: 0),
        hovered ? c.error : c.ink2,
      ),
  };
  if (!enabled) (ground, ink) = (c.surface2, c.ink2);
  final border =
      kind == NsButtonKind.line || (tonalBorder && kind == NsButtonKind.tonal)
          ? c.outline
          : Colors.transparent;
  return (ground, ink, border);
}

class NsButton extends StatelessWidget {
  const NsButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.kind = NsButtonKind.fill,
    this.big = false,
    this.icon,
    this.minHeight,
    this.textSize,
    this.sidePadding,
    this.iconGap,
    this.semanticLabel,
    this.focusNode,
    this.autofocus = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final NsButtonKind kind;
  final bool big;
  final NsIcon? icon;
  final double? minHeight;
  final double? textSize;
  final double? sidePadding;
  final double? iconGap;

  /// Name for screen readers when the text says too little.
  final String? semanticLabel;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final danger = kind == NsButtonKind.danger;
    final effectiveTextSize = textSize ?? (big ? 18 : NsTextSize.of(context));
    final effectiveMinHeight = minHeight ??
        (big
            ? 60
            : danger
                ? 44
                : 48);
    final effectiveSidePadding = sidePadding ??
        (big
            ? 32
            : danger
                ? 12
                : kind == NsButtonKind.text
                    ? 14
                    : 24);
    final effectiveIconGap = iconGap ?? 10;
    return NsPressable(
      label: semanticLabel,
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      focusLikeHover: danger,
      builder: (context, hovered) {
        final (ground, ink, border) =
            _buttonStyle(c, kind, hovered, onPressed != null);
        final text = Text(
          label,
          textAlign: TextAlign.center,
          style: nsText(effectiveTextSize, danger ? 500 : 600, height: 1.5)
              .copyWith(color: ink),
        );
        final named =
            semanticLabel == null ? text : ExcludeSemantics(child: text);
        return AnimatedContainer(
          duration: calm(context) ? Duration.zero : NsDuration.hoverFill,
          constraints:
              BoxConstraints(minWidth: 48, minHeight: effectiveMinHeight),
          padding: EdgeInsets.symmetric(
              vertical: 10, horizontal: effectiveSidePadding),
          decoration: BoxDecoration(
            color: ground,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(NsRadius.full),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                NsIconView(icon!, color: ink),
                SizedBox(width: effectiveIconGap),
              ],
              // A given name replaces the text for a screen reader.
              Flexible(child: named),
            ],
          ),
        );
      },
    );
  }
}

enum NsEntryPlace { start, team, signIn }

typedef _EntrySpec = ({
  double height,
  double textSize,
  double padding,
  double gap,
  bool centred,
  bool showIcon,
  bool showChevron,
});

_EntrySpec _entrySpec(Size window, NsEntryPlace place) {
  final w = window.width, h = window.height;
  if (place == NsEntryPlace.signIn) {
    if (w >= NsWidth.twoColumns) {
      return (
        height: h <= NsHeight.shortWideMax ? 52 : 60,
        textSize: 18,
        padding: 20,
        gap: 10,
        centred: false,
        showIcon: true,
        showChevron: true,
      );
    }
    return (
      height: 52,
      textSize: 16,
      padding: 8,
      gap: 10,
      centred: true,
      showIcon: false,
      showChevron: false,
    );
  }
  // Below 360 px the landing buttons drop both icons at every height.
  final noIcons = w < 360;
  if (w >= NsWidth.twoColumns) {
    return (
      height: h <= NsHeight.shortWideMax ? 52 : 60,
      textSize: 18,
      padding: 20,
      gap: 10,
      centred: false,
      showIcon: !noIcons,
      showChevron: !noIcons,
    );
  }
  if (h <= NsHeight.shortNarrowMax) {
    return (
      height: 50,
      textSize: 16,
      padding: 8,
      gap: 6,
      centred: true,
      showIcon: !noIcons,
      showChevron: false,
    );
  }
  return (
    height: w < NsWidth.entryTwoColumns ? 54 : 60,
    textSize: 18,
    padding: 20,
    gap: 10,
    centred: false,
    showIcon: !noIcons,
    showChevron: !noIcons,
  );
}

/// The demo entry buttons on the landing and sign-in pages.
class NsEntryButton extends StatelessWidget {
  const NsEntryButton(
    this.label, {
    super.key,
    required this.place,
    required this.icon,
    required this.onPressed,
    this.kind = NsButtonKind.fill,
  });

  final String label;
  final NsEntryPlace place;
  final NsIcon icon;
  final VoidCallback? onPressed;
  final NsButtonKind kind;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final spec = _entrySpec(MediaQuery.sizeOf(context), place);
    return NsPressable(
      onPressed: onPressed,
      builder: (context, hovered) {
        final tonalGround = switch (place) {
          NsEntryPlace.start => hovered ? c.surface2 : c.accentSoft,
          NsEntryPlace.team => c.surface,
          NsEntryPlace.signIn => c.royalTonal,
        };
        final (ground, ink, border) = _buttonStyle(
          c,
          kind,
          hovered,
          onPressed != null,
          tonalGround: tonalGround,
          tonalBorder: true,
        );
        final text = Text(
          label,
          textAlign: spec.centred ? TextAlign.center : TextAlign.start,
          style: nsText(spec.textSize, 600, height: 1.5).copyWith(color: ink),
        );
        return AnimatedContainer(
          duration: calm(context) ? Duration.zero : NsDuration.hoverFill,
          constraints: BoxConstraints(minWidth: 48, minHeight: spec.height),
          padding: EdgeInsets.symmetric(vertical: 10, horizontal: spec.padding),
          decoration: BoxDecoration(
            color: ground,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(NsRadius.full),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.max,
            mainAxisAlignment:
                spec.centred ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              if (spec.showIcon) ...[
                NsIconView(icon, color: ink),
                SizedBox(width: spec.gap),
              ],
              if (spec.centred)
                Flexible(child: text)
              else
                Expanded(child: text),
              if (spec.showChevron) ...[
                SizedBox(width: spec.gap),
                // 4 px to the right: a sixth of the icon.
                AnimatedSlide(
                  offset: Offset(hovered && !calm(context) ? 1 / 6 : 0, 0),
                  duration:
                      calm(context) ? Duration.zero : NsDuration.hoverMove,
                  curve: NsCurve.out,
                  child: NsIconView(NsIcon.chev, color: ink),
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
