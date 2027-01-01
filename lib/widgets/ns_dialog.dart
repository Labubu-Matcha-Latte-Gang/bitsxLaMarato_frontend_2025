// Dialogs: centred on wide windows, a sheet from the bottom on phones.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/motion.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import 'steady_scroll.dart';

/// Shows what [builder] returns, normally an [NsDialog], over the app. Escape
/// closes it, the backdrop does not. The focus stays inside and goes back to
/// where it was; the control that must have it first sets `autofocus`.
///
/// [width] is the widest the dialog gets on a wide window and [textSize] that of
/// its text. Call with a context inside the shell so it picks up [NsTextSize];
/// the patient's dialogs in the design are 440 wide with 18.
Future<T?> showNsDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double width = 560,
  double? textSize,
}) =>
    Navigator.of(context, rootNavigator: true).push<T>(_NsDialogRoute<T>(
      builder: builder,
      width: width,
      textSize: textSize ?? NsTextSize.of(context),
      sheet: MediaQuery.sizeOf(context).width < NsWidth.tablet,
      still: calm(context),
      color: NsColors.of(context).backdrop,
    ));

class _NsDialogRoute<T> extends PopupRoute<T> {
  _NsDialogRoute({
    required this.builder,
    required this.width,
    required this.textSize,
    required this.sheet,
    required this.still,
    required this.color,
  });

  final WidgetBuilder builder;
  final double width, textSize;
  final bool sheet, still;
  final Color color;
  final _scroll = SteadyScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Duration get transitionDuration => still
      ? Duration.zero
      : sheet
          ? NsDuration.sheetIn
          : NsDuration.dialogIn;
  @override
  Duration get reverseTransitionDuration =>
      still ? Duration.zero : NsDuration.dialogOut;
  @override
  Color get barrierColor => color;
  // The backdrop is there before the dialog has settled.
  @override
  Curve get barrierCurve => Interval(
      0,
      NsDuration.backdrop.inMilliseconds /
          (sheet ? NsDuration.sheetIn : NsDuration.dialogIn).inMilliseconds);
  @override
  bool get barrierDismissible => false;
  @override
  String? get barrierLabel => null;

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation) {
    // The route ignores Escape when the backdrop cannot close it. The scope of
    // its own keeps the focus below this shortcut even with nothing focused.
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: FocusScope(
        autofocus: true,
        child: _frame(context, animation),
      ),
    );
  }

  Widget _frame(BuildContext context, Animation<double> animation) {
    final c = NsColors.of(context);
    final media = MediaQuery.of(context);
    final phone = media.size.width < NsWidth.tablet;
    final room =
        media.size.height - media.viewInsets.bottom - media.padding.top - 32;
    const corner = Radius.circular(NsRadius.l);
    final radius = phone
        ? const BorderRadius.vertical(top: corner)
        : const BorderRadius.all(corner);
    final box = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth:
            phone ? double.infinity : math.min(width, media.size.width - 32),
        maxHeight: math.max(0, math.min(860, room)),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: const [
            BoxShadow(
                color: Color.fromRGBO(0, 0, 0, .4),
                blurRadius: 64,
                offset: Offset(0, 24)),
          ],
        ),
        child: Material(
          color: c.surface,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(
              controller: _scroll,
              padding: phone
                  ? EdgeInsets.fromLTRB(
                      20, 24, 20, math.max(20, media.padding.bottom))
                  : const EdgeInsets.all(28),
              child: NsTextSize(
                size: textSize,
                child: DefaultTextStyle(
                  style:
                      nsText(textSize, 400, height: 1.5).copyWith(color: c.ink),
                  child: Builder(builder: builder),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(
          top: media.padding.top, bottom: media.viewInsets.bottom),
      child: Align(
        alignment: phone ? Alignment.bottomCenter : Alignment.center,
        child: AnimatedBuilder(
          animation: animation,
          child: box,
          builder: (context, child) {
            final back = animation.status == AnimationStatus.reverse;
            final t = back
                ? 1 - NsCurve.out.transform(1 - animation.value)
                : NsCurve.out.transform(animation.value);
            return Opacity(
              opacity: t,
              child: phone
                  ? FractionalTranslation(
                      translation: Offset(0, .4 * (1 - t)), child: child)
                  : Transform.scale(
                      scale: 1 - (back ? .015 : .02) * (1 - t), child: child),
            );
          },
        ),
      ),
    );
  }
}

/// The content of a dialog: its title, [children] one under the other and the
/// [actions] at the end, stacked on narrow windows with the last one on top.
class NsDialog extends StatelessWidget {
  const NsDialog({
    super.key,
    required this.title,
    this.heading,
    this.children = const [],
    this.actions = const [],
  });

  /// The name of the dialog, and its heading unless [heading] is given.
  final String title;

  /// Drawn instead of the title, for a heading with a picture.
  final Widget? heading;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final stacked =
        MediaQuery.sizeOf(context).width <= NsWidth.dialogActionsStackedMax;
    final parts = [
      heading ??
          Semantics(
            header: true,
            child: Text(title,
                style: nsText(26, 650, height: 1.2, tracking: -.018)),
          ),
      ...children,
      if (actions.isNotEmpty)
        stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, action) in actions.reversed.indexed) ...[
                    if (i > 0) const SizedBox(height: 10),
                    action,
                  ],
                ],
              )
            : Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: actions,
              ),
    ];
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: title,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, part) in parts.indexed) ...[
            if (i > 0) const SizedBox(height: 18),
            part,
          ],
        ],
      ),
    );
  }
}
