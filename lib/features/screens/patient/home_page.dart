import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../../models/question_models.dart';
import '../../../qa/qa.dart';
import '../../../services/api_service.dart';
import '../../../services/demo_mode.dart';
import '../../../services/session_manager.dart';
import 'recorder/demo_recorder.dart';
import 'recorder/recorder_controller.dart';
import 'recorder/recorder_panel.dart';

typedef QuestionLoader = Future<Question> Function();
typedef PatientRecorderBuilder = VoiceRecorder Function(
  Question question,
  bool isDemo,
);

/// Redesigned patient daily check-in home (`#patient`; Spec 4.3, D239-250,
/// D432-441, D633, D781-796, Appendix B).
class PatientHomePage extends StatefulWidget {
  const PatientHomePage({
    super.key,
    this.loadQuestion,
    this.recorderBuilder,
    this.frozenVoiceSeconds,
  });

  final QuestionLoader? loadQuestion;
  final PatientRecorderBuilder? recorderBuilder;
  final double? frozenVoiceSeconds;

  @override
  State<PatientHomePage> createState() => _PatientHomePageState();
}

class _PatientHomePageState extends State<PatientHomePage> {
  Question? _question;
  VoiceRecorder? _controller;
  bool _loading = true;
  bool _questionFailed = false;
  double? _qaFrozenSeconds;
  String? _qa;

  static const _sampleTranscript =
      'Avui em sento força bé. He dormit bé i tinc energia '
      'per fer les activitats cognitives.';

  bool get _isDemo => DemoMode.isActive || SessionManager.isDemo;

  @override
  void initState() {
    super.initState();
    _loadQuestion();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (kQa) {
      _qa = qaState(ModalRoute.of(context)?.settings);
      _qaFrozenSeconds = _qa == 'rec' ? 14 : null;
    }
  }

  VoiceRecorder _createController(Question question, bool isDemo) {
    if (widget.recorderBuilder != null) {
      return widget.recorderBuilder!(question, isDemo);
    }
    if (isDemo) {
      if (kQa && _qa != null) {
        final state = switch (_qa) {
          'rec' => RecorderState.recording,
          'sending' => RecorderState.sending,
          'done' => RecorderState.done,
          'denied' => RecorderState.denied,
          _ => null,
        };
        if (state != null) {
          return _QaPreviewRecorder(
            initialState: state,
            initialElapsed: _qa == 'rec' ? const Duration(seconds: 14) : Duration.zero,
            initialTranscript: _qa == 'done' ? _sampleTranscript : null,
          );
        }
      }
      return DemoRecorder(sampleTranscript: _sampleTranscript);
    }
    return RecorderController(
      questionId: question.id,
      oneSession: false,
      isWeb: kIsWeb,
    );
  }

  Future<void> _loadQuestion() async {
    setState(() {
      _loading = true;
      _questionFailed = false;
    });
    try {
      final loader = widget.loadQuestion ?? ApiService.getDailyQuestion;
      final q = await loader();
      if (!mounted) return;
      _controller?.dispose();
      final controller = _createController(q, _isDemo);
      setState(() {
        _question = q;
        _controller = controller;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _questionFailed = true;
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  String _greeting(Map<String, dynamic>? profile) {
    final raw =
        (profile?['first_name'] ?? profile?['name'] ?? '').toString().trim();
    if (raw.isEmpty) return 'Hola';
    final first = raw.split(RegExp(r'\s+')).first;
    return first.isEmpty ? 'Hola' : 'Hola, $first';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, dynamic>?>(
      valueListenable: SessionManager.profile,
      builder: (context, profile, _) {
        return RecorderPanel(
          heading: _greeting(profile),
          questionText: _question?.text ?? '',
          controller: _controller,
          doneHeading: 'Resposta enregistrada!',
          nextLabel: 'Veure les activitats',
          onNext: () =>
              Navigator.of(context).pushReplacementNamed('/activities'),
          isLoadingQuestion: _loading,
          questionFailed: _questionFailed,
          onRetryQuestion: _loadQuestion,
          isDemo: _isDemo,
          frozenVoiceSeconds: widget.frozenVoiceSeconds ?? _qaFrozenSeconds,
        );
      },
    );
  }
}

class _QaPreviewRecorder extends ChangeNotifier implements VoiceRecorder {
  _QaPreviewRecorder({
    required RecorderState initialState,
    required Duration initialElapsed,
    String? initialTranscript,
  })  : _state = initialState,
        _elapsed = initialElapsed,
        _transcript = initialTranscript;

  final RecorderState _state;
  final Duration _elapsed;
  final String? _transcript;

  @override
  RecorderState get state => _state;

  @override
  Duration get elapsed => _elapsed;

  @override
  String? get transcript => _transcript;

  @override
  String? get message => null;

  @override
  bool get isUploading => false;

  @override
  bool get hasReachedMinimumDuration => _elapsed.inSeconds >= 10;

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> retry() async {}
}
