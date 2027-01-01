import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import 'recorder_controller.dart';

/// Simulated recorder for demo mode that never touches any audio plugin.
class DemoRecorder extends ChangeNotifier implements VoiceRecorder {
  DemoRecorder({
    this.sampleTranscript = defaultSampleTranscript,
    this.sendDuration = const Duration(milliseconds: 1800),
  });

  static const int minRecordingSeconds = 10;
  static const String defaultSampleTranscript =
      'Avui em sento força bé. [1.2] He dormit bé i tinc energia [0.9] '
      'per fer les activitats cognitives.';

  final String? sampleTranscript;
  final Duration sendDuration;

  Timer? _timer;
  Timer? _sendTimer;
  bool _disposed = false;
  RecorderState _state = RecorderState.idle;
  Duration _elapsed = Duration.zero;
  String? _transcript;
  String? _message;

  @override
  RecorderState get state => _state;

  @override
  Duration get elapsed => _elapsed;

  @override
  String? get transcript => _transcript;

  @override
  String? get message => _message;

  @override
  bool get isUploading => _state == RecorderState.sending;

  @override
  bool get hasReachedMinimumDuration =>
      _elapsed.inSeconds >= minRecordingSeconds;

  @override
  Future<void> start() async {
    if (_disposed ||
        _state == RecorderState.recording ||
        _state == RecorderState.sending) {
      return;
    }

    _timer?.cancel();
    _sendTimer?.cancel();

    _transcript = null;
    _message = null;
    _elapsed = Duration.zero;
    _state = RecorderState.recording;
    _notify();

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed || _state != RecorderState.recording) return;
      _elapsed += const Duration(seconds: 1);
      _notify();
    });
  }

  @override
  Future<void> stop() async {
    if (_disposed || _state != RecorderState.recording) return;

    if (!hasReachedMinimumDuration) {
      final remaining = minRecordingSeconds - _elapsed.inSeconds;
      _message = 'Encara falten $remaining segons per poder aturar.';
      _notify();
      return;
    }

    _timer?.cancel();
    _timer = null;

    _state = RecorderState.sending;
    _elapsed = Duration.zero;
    _message = null;
    _notify();

    _sendTimer?.cancel();
    _sendTimer = Timer(sendDuration, () {
      if (_disposed) return;
      _state = RecorderState.done;
      _transcript = sampleTranscript;
      _notify();
    });
  }

  @override
  Future<void> retry() => start();

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _sendTimer?.cancel();
    _sendTimer = null;
    super.dispose();
  }
}
