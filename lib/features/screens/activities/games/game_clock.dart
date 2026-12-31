// The time a game has been played.
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../demo/clock.dart' as app_clock;

/// Counts from [start] to start to stop, leaving out the time it is [held].
/// The time is read through [now] only (the demo clock, which `DEMO_NOW`
/// stops), so tests pass their own. Listeners hear a tick each second, to
/// redraw; the value never depends on the ticks.
class GameClock extends ChangeNotifier {
  GameClock({
    DateTime Function() now = app_clock.now,
    Duration start = Duration.zero,
  })  : _now = now,
        _banked = start;

  final DateTime Function() _now;
  Duration _banked;
  DateTime? _since;
  Timer? _timer;
  bool _running = false, _held = false;

  Duration get elapsed {
    final since = _since;
    return since == null ? _banked : _banked + _now().difference(since);
  }

  void start() {
    _running = true;
    _sync();
  }

  /// The game is over.
  void stop() {
    _running = false;
    _sync();
  }

  /// A new game: from zero, whatever the start value was.
  void restart() {
    _banked = Duration.zero;
    _since = null;
    _running = true;
    _sync();
    notifyListeners();
  }

  /// While a dialog covers the game. `GameFrame` sets this.
  set held(bool value) {
    _held = value;
    _sync();
  }

  void _sync() {
    final counting = _running && !_held;
    if (counting && _since != null) return;
    _timer?.cancel();
    if (counting) {
      _since = _now();
      _timer =
          Timer.periodic(const Duration(seconds: 1), (_) => notifyListeners());
    } else {
      _banked = elapsed;
      _since = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
