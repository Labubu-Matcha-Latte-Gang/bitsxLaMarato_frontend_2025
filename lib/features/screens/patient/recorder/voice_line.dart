import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../../theme/motion.dart';
import '../../../../theme/tokens.dart';
import 'recorder_controller.dart';

/// Animated wave and dotted baseline behind the central microphone button
/// (D241, D436, D516, D785-792). Updates once per second when [calm] is true.
class VoiceLine extends StatefulWidget {
  const VoiceLine({
    super.key,
    required this.state,
    required this.elapsed,
    this.frozenSeconds,
    this.height = 176,
  });

  final RecorderState state;
  final Duration elapsed;
  final double? frozenSeconds;
  final double height;

  @override
  State<VoiceLine> createState() => _VoiceLineState();
}

class _VoiceLineState extends State<VoiceLine>
    with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  final Stopwatch _stopwatch = Stopwatch();
  double _baseSeconds = 0;

  @override
  void initState() {
    super.initState();
    _syncRecordingClock(previousState: null);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant VoiceLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state ||
        oldWidget.frozenSeconds != widget.frozenSeconds) {
      _syncRecordingClock(previousState: oldWidget.state);
      _syncTicker();
    } else if (widget.state == RecorderState.recording &&
        widget.elapsed < oldWidget.elapsed) {
      _baseSeconds = widget.elapsed.inMilliseconds / 1000.0;
      _stopwatch
        ..reset()
        ..start();
    }
  }

  void _syncRecordingClock({required RecorderState? previousState}) {
    if (widget.state == RecorderState.recording) {
      if (widget.frozenSeconds != null) {
        _stopwatch.stop();
        _baseSeconds = widget.frozenSeconds!;
      } else if (previousState != RecorderState.recording) {
        _baseSeconds = widget.elapsed.inMilliseconds / 1000.0;
        _stopwatch
          ..reset()
          ..start();
      }
    } else {
      _stopwatch
        ..stop()
        ..reset();
      _baseSeconds = 0;
    }
  }

  void _syncTicker() {
    final shouldTick = widget.state == RecorderState.recording &&
        widget.frozenSeconds == null &&
        !calm(context);
    if (shouldTick) {
      _ticker ??= createTicker((_) {
        if (mounted) setState(() {});
      });
      if (!_ticker!.isActive) {
        _ticker!.start();
      }
    } else {
      _ticker?.stop();
    }
  }

  double _displaySeconds(bool isCalm) {
    if (widget.state != RecorderState.recording) return 0;
    if (widget.frozenSeconds != null) return widget.frozenSeconds!;
    if (isCalm) return widget.elapsed.inSeconds.toDouble();
    return _baseSeconds + _stopwatch.elapsedMicroseconds / 1e6;
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final isCalm = calm(context);
    final sec = _displaySeconds(isCalm);
    return ExcludeSemantics(
      child: SizedBox(
        width: double.infinity,
        height: widget.height,
        child: CustomPaint(
          painter: _VoiceLinePainter(
            accent: c.accent,
            outline: c.outline,
            state: widget.state,
            seconds: sec,
          ),
        ),
      ),
    );
  }
}

class _VoiceLinePainter extends CustomPainter {
  const _VoiceLinePainter({
    required this.accent,
    required this.outline,
    required this.state,
    required this.seconds,
  });

  final Color accent;
  final Color outline;
  final RecorderState state;
  final double seconds;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    if (w <= 0) return;
    final y = size.height / 2;
    final c = w / 2;
    final e = c - 84.0;
    if (e <= 0) return;

    final live = state == RecorderState.recording;
    final all = state == RecorderState.sending;
    final path = Path();

    for (var x = 0.0; x <= e; x += 2.0) {
      final t = seconds - (e - x) / 70.0;
      final on = live ? t > 0 : all;
      double env = 0.0;
      if (on) {
        final modT = t.remainder(3.7);
        final pulse =
            modT > 2.9 ? 0.0 : 0.3 + 0.7 * math.sin(t * 2.3).abs();
        env = pulse * math.min(1.0, (e - x) / 50.0);
      }
      final py = y +
          math.sin(x * 0.42 + (live ? -seconds * 3.0 : 0.0)) * env * 38.0;
      if (x == 0.0) {
        path.moveTo(x, py);
      } else {
        path.lineTo(x, py);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );

    final dots = <Offset>[];
    for (var x = w - e; x <= w; x += 9.0) {
      dots.add(Offset(x, y));
    }
    if (dots.isNotEmpty) {
      canvas.drawPoints(
        PointMode.points,
        dots,
        Paint()
          ..color = outline
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _VoiceLinePainter old) =>
      old.accent != accent ||
      old.outline != outline ||
      old.state != state ||
      old.seconds != seconds;
}
