// Form fields: the label above, the error below.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'buttons.dart';
import 'focus_ring.dart';
import 'icons.dart';

/// Height of a field, lower in short windows.
double nsFieldHeight(Size window) {
  if (window.width < NsWidth.tablet &&
      window.height <= NsHeight.shortNarrowMax) {
    return 46;
  }
  if (window.width >= NsWidth.twoColumns &&
      window.height <= NsHeight.shortWideMax) {
    return 44;
  }
  return 52;
}

class NsTextField extends StatefulWidget {
  const NsTextField({
    super.key,
    required this.label,
    this.controller,
    this.focusNode,
    this.error,
    this.password = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.inputFormatters,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController? controller;
  final FocusNode? focusNode;

  /// What is wrong with the value; null when nothing is.
  final String? error;

  /// Hides the text and adds the button that shows it.
  final bool password;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onSubmitted;

  @override
  State<NsTextField> createState() => _NsTextFieldState();
}

class _NsTextFieldState extends State<NsTextField> {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();
  bool _show = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final error = widget.error;
    final height = nsFieldHeight(MediaQuery.sizeOf(context));
    final borderWidth = error == null ? 1.0 : 2.0;
    final vPad = (height - 24.0) / 2;
    final rightPad = widget.password ? 60.0 : 16.0;

    return _Labelled(
      label: widget.label,
      error: error,
      field: (name) => Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // A field in a browser shows its ring however it got the focus.
          FocusRing(
            show: _focus.hasFocus,
            radius: NsRadius.s,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _focus.requestFocus,
              child: Container(
                constraints: BoxConstraints(minHeight: height),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.bg,
                  borderRadius: BorderRadius.circular(NsRadius.s),
                ),
                foregroundDecoration: BoxDecoration(
                  border: Border.all(
                    color: error == null ? c.outline : c.error,
                    width: borderWidth,
                  ),
                  borderRadius: BorderRadius.circular(NsRadius.s),
                ),
                child: MergeSemantics(
                  child: Semantics(
                    label: name,
                    child: TextField(
                      controller: widget.controller,
                      focusNode: _focus,
                      obscureText: widget.password && !_show,
                      keyboardType: widget.keyboardType,
                      textInputAction: widget.textInputAction,
                      autofillHints: widget.autofillHints,
                      inputFormatters: widget.inputFormatters,
                      onSubmitted: widget.onSubmitted,
                      textAlignVertical: TextAlignVertical.center,
                      cursorColor: c.accent,
                      style:
                          nsText(16, 400, height: 1.5).copyWith(color: c.ink),
                      strutStyle: const StrutStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        height: 1.5,
                        forceStrutHeight: true,
                      ),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        isDense: true,
                        hoverColor: Colors.transparent,
                        constraints: BoxConstraints(minHeight: height),
                        contentPadding: EdgeInsets.fromLTRB(
                          16,
                          vPad,
                          rightPad,
                          vPad,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (widget.password)
            Positioned(
              right: 4,
              top: 0,
              bottom: 0,
              child: Center(
                child: NsIconButton(
                  icon: _show ? NsIcon.eyeOff : NsIcon.eye,
                  label:
                      _show ? 'Amaga la contrasenya' : 'Mostra la contrasenya',
                  onPressed: () => setState(() => _show = !_show),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A choice from a short list, such as "Sexe".
class NsSelect<T> extends StatefulWidget {
  const NsSelect({
    super.key,
    required this.label,
    required this.placeholder,
    required this.options,
    required this.value,
    required this.onChanged,
    this.focusNode,
    this.error,
  });

  final String label;

  /// Shown while nothing is chosen.
  final String placeholder;

  /// Value and text of each option, in order.
  final Map<T, String> options;
  final T? value;
  final ValueChanged<T?> onChanged;
  final FocusNode? focusNode;
  final String? error;

  @override
  State<NsSelect<T>> createState() => _NsSelectState<T>();
}

class _NsSelectState<T> extends State<NsSelect<T>> {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
    FocusManager.instance.addHighlightModeListener(_onMode);
  }

  void _onFocus() => setState(() {});
  void _onMode(FocusHighlightMode _) => setState(() {});

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_onMode);
    _focus.removeListener(_onFocus);
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final style = nsText(16, 400).copyWith(color: c.ink);
    final error = widget.error;
    return _Labelled(
      label: widget.label,
      error: error,
      field: (name) => FocusRing(
        show: _focus.hasFocus &&
            FocusManager.instance.highlightMode ==
                FocusHighlightMode.traditional,
        radius: NsRadius.s,
        // The node is the whole field, border included: 44 px at the least.
        child: MergeSemantics(
          child: Semantics(
            label: name,
            child: Container(
              constraints: BoxConstraints(
                  minHeight: nsFieldHeight(MediaQuery.sizeOf(context))),
              decoration: BoxDecoration(
                color: c.bg,
                border: Border.all(
                    color: error == null ? c.outline : c.error,
                    width: error == null ? 1 : 2),
                borderRadius: BorderRadius.circular(NsRadius.s),
              ),
              // The border takes its width from these, so the text stays put.
              padding:
                  EdgeInsets.symmetric(horizontal: error == null ? 15 : 14),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<T>(
                  value: widget.value,
                  focusNode: _focus,
                  focusColor: Colors.transparent,
                  isExpanded: true,
                  // Dense, the button takes the height of the box around it.
                  isDense: true,
                  itemHeight: null,
                  style: style,
                  // The design has one chevron, pointing right.
                  icon: const RotatedBox(
                      quarterTurns: 1, child: NsIconView(NsIcon.chev)),
                  dropdownColor: c.surface,
                  borderRadius: BorderRadius.circular(NsRadius.s),
                  hint: Text(widget.placeholder, style: style),
                  items: [
                    for (final MapEntry(:key, :value) in widget.options.entries)
                      DropdownMenuItem(value: key, child: Text(value)),
                  ],
                  onChanged: widget.onChanged,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Label, field and error. Screen readers get all three from the field itself:
/// [field] takes its name, which ends with the error. (A browser drops the hint
/// of a text field, so the error cannot go there.)
class _Labelled extends StatelessWidget {
  const _Labelled({
    required this.label,
    required this.error,
    required this.field,
  });

  final String label;
  final String? error;
  final Widget Function(String name) field;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final error = this.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Text(label,
              style: nsText(NsTextSize.of(context), 600, height: 1.5)
                  .copyWith(color: c.ink)),
        ),
        const SizedBox(height: 6),
        field(error == null ? label : '$label\n$error'),
        if (error != null) ...[
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: Row(
              children: [
                NsIconView(NsIcon.warn, size: 20, color: c.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(error,
                      style: nsText(15, 550, height: 1.5)
                          .copyWith(color: c.error)),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
