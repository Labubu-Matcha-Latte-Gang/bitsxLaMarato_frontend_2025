// The short message at the bottom of the window.
import 'dart:async';

import 'package:flutter/material.dart';

import '../services/navigation_service.dart';
import '../theme/motion.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';

_Toast? _shown;

/// Shows [message] for five seconds; a newer one takes its place. It lives in
/// the navigator's overlay, so it stays through a change of page, and needs no
/// context: a screen that is already gone can still report. [overlay] is for a
/// tree without the app's navigator.
void showNsToast(String message, {OverlayState? overlay}) {
  final target =
      overlay ?? NavigationService.navigatorKey.currentState?.overlay;
  if (target == null) return;
  final shown = _shown;
  if (shown != null && shown.overlay == target) return shown.say(message);
  shown?.remove();
  target.insert((_shown = _Toast(target, message)).entry);
}

class _Toast extends ChangeNotifier {
  _Toast(this.overlay, this.message);

  final OverlayState overlay;
  String message;
  late final entry = OverlayEntry(builder: (_) => _ToastView(this));

  void say(String next) {
    message = next;
    notifyListeners();
  }

  void remove() {
    _shown = null;
    entry
      ..remove()
      ..dispose();
  }
}

class _ToastView extends StatefulWidget {
  const _ToastView(this.toast);

  final _Toast toast;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView> {
  Timer? _timer;

  // A live region is read when it is new or its text changes, so each message
  // gets a node of its own: the same one twice is said twice.
  int _message = 0;

  @override
  void initState() {
    super.initState();
    widget.toast.addListener(_restart);
    _restart();
  }

  void _restart() {
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 5), widget.toast.remove);
    if (mounted) setState(() => _message++);
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.toast.removeListener(_restart);
    // The whole overlay is going away.
    if (_shown == widget.toast) _shown = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    return Positioned(
      left: 16,
      right: 16,
      bottom: 104 + MediaQuery.paddingOf(context).bottom,
      child: Align(
        heightFactor: 1,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: calm(context) ? Duration.zero : NsDuration.toast,
          curve: NsCurve.out,
          builder: (context, t, child) => Opacity(
            opacity: t,
            alwaysIncludeSemantics: true,
            child: Transform.translate(
                offset: Offset(0, 16 * (1 - t)), child: child),
          ),
          child: Semantics(
            key: ValueKey(_message),
            container: true,
            liveRegion: true,
            child: Material(
              color: c.ink,
              borderRadius: BorderRadius.circular(NsRadius.s),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                child: Text(widget.toast.message,
                    style: nsText(16, 550, height: 1.5).copyWith(color: c.bg)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
