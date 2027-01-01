import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemNavigator;

import '../../../../models/question_models.dart';
import '../../../../qa/qa.dart';
import '../../../../services/demo_mode.dart';
import '../../../../services/session_manager.dart';
import '../../../../theme/motion.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/announce.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/icons.dart';
import '../../../../widgets/ns_dialog.dart';
import '../../../../widgets/shell/patient_shell.dart';
import '../../../../widgets/skeleton.dart';
import '../../../../widgets/state_box.dart';
import '../../../../widgets/transcript.dart';
import 'demo_recorder.dart';
import 'recorder_controller.dart';
import 'voice_line.dart';

typedef QuestionLoader = Future<Question> Function();
typedef PatientRecorderBuilder = VoiceRecorder Function(
  Question question, {
  required bool isDemo,
});

/// Owns the question request and recorder for the current route.
class QuestionRecorderPage extends StatefulWidget {
  const QuestionRecorderPage({
    super.key,
    required this.loadQuestion,
    this.recorderBuilder,
    this.diary = false,
  });

  final QuestionLoader loadQuestion;
  final PatientRecorderBuilder? recorderBuilder;
  final bool diary;

  @override
  State<QuestionRecorderPage> createState() => _QuestionRecorderPageState();
}

class _QuestionRecorderPageState extends State<QuestionRecorderPage> {
  static const _sampleTranscript =
      'Avui em sento força bé. He dormit bé i tinc energia '
      'per fer les activitats cognitives.';

  Question? _question;
  VoiceRecorder? _controller;
  bool _loading = true;
  bool _questionFailed = false;
  String? _qa;

  bool get _isDemo => DemoMode.isActive || SessionManager.isDemo;

  @override
  void initState() {
    super.initState();
    _loadQuestion();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (kQa) _qa = qaState(ModalRoute.of(context)?.settings);
    LeaveGuard.maybeOf(context)?.ask = _mayLeave;
  }

  bool get _isRecording => _controller?.state == RecorderState.recording;

  // Leaving drops what is being recorded, so it is asked about first.
  Future<bool> _mayLeave() async {
    if (!mounted || !_isRecording) return true;
    final leave = await showNsDialog<bool>(
      context,
      width: 440,
      builder: (dialogContext) => NsDialog(
        title: 'Vols sortir?',
        children: const [Text('La gravació que estàs fent es perdrà.')],
        actions: [
          NsButton(
            'Cancel·la',
            kind: NsButtonKind.line,
            autofocus: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          NsButton(
            'Surt',
            kind: NsButtonKind.fill,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  Future<void> _onBack(bool didPop, Object? _) async {
    if (didPop || !await _mayLeave() || !mounted) return;
    final navigator = Navigator.of(context);
    // With no page below, back leaves the app.
    navigator.canPop() ? navigator.pop() : await SystemNavigator.pop();
  }

  VoiceRecorder _createController(Question question) {
    final isDemo = _isDemo;
    final factory = widget.recorderBuilder;
    if (factory != null) {
      return factory(question, isDemo: isDemo);
    }
    if (!isDemo) {
      return RecorderController(questionId: question.id);
    }
    if (kQa) {
      final state = switch (_qa) {
        'rec' => RecorderState.recording,
        'sending' => RecorderState.sending,
        'done' => RecorderState.done,
        'denied' => RecorderState.denied,
        _ => null,
      };
      if (state != null) return _QaPreviewRecorder(state, _sampleTranscript);
    }
    return DemoRecorder(sampleTranscript: _sampleTranscript);
  }

  Future<void> _loadQuestion() async {
    setState(() {
      _loading = true;
      _questionFailed = false;
    });
    try {
      final question = await widget.loadQuestion();
      if (!mounted) return;
      final controller = _createController(question);
      _controller?.dispose();
      setState(() {
        _question = question;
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
    final name = (profile?['first_name'] ?? profile?['name'] ?? '')
        .toString()
        .trim();
    return name.isEmpty ? 'Hola' : 'Hola, ${name.split(RegExp(r'\s+')).first}';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, dynamic>?>(
      valueListenable: SessionManager.profile,
      builder: (context, profile, _) {
        final diary = widget.diary;
        void openActivities() =>
            Navigator.of(context).pushReplacementNamed('/activities');

        final panel = RecorderPanel(
          heading: diary ? 'Diari personal' : _greeting(profile),
          questionText: _question?.text ?? '',
          controller: _controller,
          doneHeading: diary ? 'Gravació completada!' : 'Resposta enregistrada!',
          emptyDoneNote: diary ? 'La teva entrada d’avui ja és al diari.' : '',
          nextLabel: diary ? 'Tanca' : 'Veure les activitats',
          onNext: diary
              ? () => Navigator.of(context).pushReplacementNamed('/patient')
              : openActivities,
          onSecondaryFail: openActivities,
          isLoadingQuestion: _loading,
          questionFailed: _questionFailed,
          onRetryQuestion: _loadQuestion,
          isDemo: _isDemo,
          isHome: !diary,
          frozenVoiceSeconds: kQa && _qa == 'rec' ? 14 : null,
        );
        return ListenableBuilder(
          listenable: _controller ?? const AlwaysStoppedAnimation(0),
          child: panel,
          builder: (context, panel) => PopScope(
            canPop: !_isRecording,
            onPopInvokedWithResult: _onBack,
            child: panel!,
          ),
        );
      },
    );
  }
}

class _QaPreviewRecorder extends ChangeNotifier implements VoiceRecorder {
  _QaPreviewRecorder(this.state, this.sample);

  @override
  final RecorderState state;
  final String sample;

  @override
  Duration get elapsed =>
      state == RecorderState.recording ? const Duration(seconds: 14) : Duration.zero;

  @override
  String? get transcript => state == RecorderState.done ? sample : null;

  @override
  String? get message => null;

  @override
  bool get isUploading => state == RecorderState.sending;

  @override
  bool get hasReachedMinimumDuration => elapsed.inSeconds >= 10;

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> retry() async {}
}

/// Shared patient voice recorder view for `#patient` and `#diary`
/// (D239-250, D432-441, D785-796, Spec 4.3, Appendix B).
class RecorderPanel extends StatefulWidget {
  const RecorderPanel({
    super.key,
    required this.questionText,
    required this.controller,
    required this.doneHeading,
    required this.nextLabel,
    required this.onNext,
    this.emptyDoneNote = '',
    this.secondaryFailLabel = 'Veure les activitats',
    this.onSecondaryFail,
    this.isLoadingQuestion = false,
    this.questionFailed = false,
    this.onRetryQuestion,
    this.isDemo = false,
    this.isHome = true,
    this.frozenVoiceSeconds,
    this.heading,
  });

  final String? heading;
  final String questionText;
  final VoiceRecorder? controller;
  final String doneHeading;
  final String emptyDoneNote;
  final String nextLabel;
  final VoidCallback onNext;
  final String secondaryFailLabel;
  final VoidCallback? onSecondaryFail;
  final bool isLoadingQuestion;
  final bool questionFailed;
  final VoidCallback? onRetryQuestion;
  final bool isDemo;
  final bool isHome;
  final double? frozenVoiceSeconds;

  @override
  State<RecorderPanel> createState() => _RecorderPanelState();
}

class _RecorderPanelState extends State<RecorderPanel> {
  final FocusNode _doneFocus = FocusNode();
  final FocusNode _failedFocus = FocusNode();
  final FocusNode _micFocus = FocusNode();
  RecorderState? _lastState;
  int? _shortStopSeconds;

  @override
  void initState() {
    super.initState();
    _lastState = widget.controller?.state;
    widget.controller?.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant RecorderPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onControllerChanged);
      _lastState = widget.controller?.state;
      _shortStopSeconds = null;
      widget.controller?.addListener(_onControllerChanged);
    }
  }

  void _onControllerChanged() {
    final current = widget.controller?.state;
    // A change that removes the focused control gives the focus a new place.
    final node = current == _lastState
        ? null
        : switch ((_lastState, current)) {
            (RecorderState.sending, RecorderState.done) => _doneFocus,
            (_, RecorderState.failed) => _failedFocus,
            (RecorderState.failed, _) => _micFocus,
            _ => null,
          };
    if (node != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) node.requestFocus();
      });
    }
    if (current != RecorderState.recording) _shortStopSeconds = null;
    _lastState = current;
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onControllerChanged);
    _doneFocus.dispose();
    _failedFocus.dispose();
    _micFocus.dispose();
    super.dispose();
  }

  String _formatElapsed(Duration elapsed) {
    final total = elapsed.inSeconds;
    final mins = (total ~/ 60).toString().padLeft(2, '0');
    final secs = (total % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= NsWidth.sidebar;
    final shortWide =
        size.width >= NsWidth.twoColumns && size.height <= NsHeight.shortWideMax;
    final compactPhone =
        size.width < NsWidth.tablet && size.height <= NsHeight.shortNarrowMax;

    final sidePad = wide ? 48.0 : 20.0;
    final topPad = wide ? (shortWide ? 12.0 : 20.0) : 12.0;
    final bottomPad = wide ? (shortWide ? 14.0 : 24.0) : 16.0;
    final gap = (size.height * 0.02).clamp(4.0, 22.0);
    final titleSize = pageTitleSize(size);
    final titleLineHeight =
        compactPhone && !widget.isHome ? 44.0 / titleSize : 48.0 / titleSize;
    final baseTextSize = NsTextSize.of(context);

    Widget wrapColumn(Widget child) => Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 1120 + sidePad * 2),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: sidePad),
              child: child,
            ),
          ),
        );

    final Widget? headerSliver = widget.heading == null
        ? null
        : SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(top: topPad),
              child: wrapColumn(
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 56),
                    child: Semantics(
                      header: true,
                      child: Focus(
                        skipTraversal: true,
                        child: Text(
                          widget.heading!,
                          style: nsText(
                            titleSize,
                            650,
                            height: titleLineHeight,
                            tracking: -0.026,
                          ).copyWith(
                            color: c.ink,
                            leadingDistribution: TextLeadingDistribution.even,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

    Widget buildBody() {
      if (widget.isLoadingQuestion) {
        return wrapColumn(
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: const NsSkeleton(heights: [44, 176, 84]),
            ),
          ),
        );
      }
      if (widget.questionFailed || widget.controller == null) {
        return wrapColumn(
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: StateBox(
                error: true,
                title: 'No s’ha pogut carregar la pregunta',
                text: 'Comprova la connexió i torna-ho a provar.',
                actions: [
                  if (widget.onRetryQuestion != null)
                    NsButton(
                      'Torna-ho a provar',
                      kind: NsButtonKind.fill,
                      onPressed: widget.onRetryQuestion,
                    ),
                ],
              ),
            ),
          ),
        );
      }

      return ListenableBuilder(
        listenable: widget.controller!,
        child: wrapColumn(
          _RecorderQuestion(
            text: widget.questionText,
            size: recorderQuestionSize(size),
          ),
        ),
        builder: (context, question) {
          final controller = widget.controller!;
          final state = controller.state;

          final real = controller is RecorderController ? controller : null;

          if (state == RecorderState.failed) {
            // Nothing left to send again: only a new recording can help.
            final recordAgain = real != null && !real.canResend;
            // It may be stored: neither "not sent" nor "say it again" is sure.
            final unconfirmed = real?.unconfirmed ?? false;
            return wrapColumn(
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: StateBox(
                    error: true,
                    titleFocus: _failedFocus,
                    title: unconfirmed
                        ? controller.message!
                        : 'No s’ha pogut enviar la gravació',
                    // No message when the account changed under the recording.
                    text: unconfirmed
                        ? null
                        : (recordAgain ? controller.message : null) ??
                            'Comprova la connexió i torna-ho a provar.',
                    actions: [
                      if (!unconfirmed)
                        NsButton(
                          'Torna-ho a provar',
                          kind: NsButtonKind.fill,
                          onPressed: controller.retry,
                        ),
                      NsButton(
                        widget.secondaryFailLabel,
                        kind: NsButtonKind.line,
                        onPressed: widget.onSecondaryFail ?? widget.onNext,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          if (state == RecorderState.done) {
            final transcript = widget.isHome ? (controller.transcript ?? '') : '';
            final headingFontSize = savedHeadingSize(size);
            final txSize = transcriptSize(size);
            return wrapColumn(
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _RecorderReveal(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        NsIconView(NsIcon.check, size: 36, color: c.accent),
                        Semantics(
                          container: true,
                          header: true,
                          liveRegion: true,
                          child: Text(
                            widget.doneHeading,
                            textAlign: TextAlign.center,
                            style: nsText(
                              headingFontSize,
                              650,
                              height: 1.2,
                              tracking: -.018,
                            ).copyWith(
                              color: c.ink,
                              leadingDistribution: TextLeadingDistribution.even,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _RecorderReveal(
                    delay: const Duration(milliseconds: 70),
                    child: Column(
                      children: [
                        SizedBox(height: gap),
                        if (widget.isHome && transcript.trim().isNotEmpty) ...[
                          Text(
                            'Això és el que hem entès:',
                            textAlign: TextAlign.center,
                            style: nsText(baseTextSize, 400, height: 1.5)
                                .copyWith(color: c.ink2),
                          ),
                          Padding(
                            padding: EdgeInsets.only(top: gap + 10, bottom: 20),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: 26 * txSize),
                              child: Transcript(
                                transcript,
                                size: txSize,
                                weight: 520,
                                align: WrapAlignment.center,
                              ),
                            ),
                          ),
                        ] else if (widget.emptyDoneNote.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: Text(
                              widget.emptyDoneNote,
                              textAlign: TextAlign.center,
                              style: nsText(baseTextSize, 400, height: 1.5)
                                  .copyWith(color: c.ink2),
                            ),
                          ),
                        if (real?.partLost ?? false)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: Semantics(
                              container: true,
                              liveRegion: true,
                              child: Text(
                                'Una part de la gravació no s’ha pogut processar.',
                                textAlign: TextAlign.center,
                                style: nsText(baseTextSize, 400, height: 1.5)
                                    .copyWith(color: c.ink2),
                              ),
                            ),
                          ),
                        SizedBox(height: gap),
                        NsButton(
                          widget.nextLabel,
                          big: true,
                          kind: NsButtonKind.fill,
                          focusNode: _doneFocus,
                          onPressed: widget.onNext,
                        ),
                        if (widget.isDemo)
                          Padding(
                            padding: EdgeInsets.only(top: gap + 12),
                            child: Text(
                              'Resposta de mostra. A la demo no es grava la teva veu.',
                              textAlign: TextAlign.center,
                              style: nsText(16, 400, height: 1.5)
                                  .copyWith(color: c.ink2),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }

          final micLabel = switch (state) {
            RecorderState.idle => 'Prem per començar',
            RecorderState.recording => 'Atura i envia',
            RecorderState.sending => 'S’està processant la resposta',
            RecorderState.denied => 'Torna a demanar el micròfon',
            RecorderState.done || RecorderState.failed => '',
          };
          final micIcon = switch (state) {
            RecorderState.idle => NsIcon.mic,
            RecorderState.recording => NsIcon.stop,
            RecorderState.sending => NsIcon.dots,
            RecorderState.denied => NsIcon.micOff,
            RecorderState.done || RecorderState.failed => NsIcon.mic,
          };
          final statusTitle = switch (state) {
            RecorderState.recording => 'Gravant…',
            RecorderState.denied => 'No podem sentir-te',
            _ => micLabel,
          };

          final String statusSubtitle;
          if (state == RecorderState.recording) {
            final minimumReached = controller.hasReachedMinimumDuration;
            if (_shortStopSeconds != null && !minimumReached) {
              statusSubtitle =
                  'Encara falten $_shortStopSeconds segons per poder aturar.';
            } else if (!minimumReached) {
              statusSubtitle = 'Parla almenys 10 segons.';
            } else {
              statusSubtitle = 'Quan acabis, prem el botó per enviar.';
            }
          } else if (state == RecorderState.sending) {
            statusSubtitle = 'Si us plau, espera un moment.';
          } else if (state == RecorderState.denied) {
            statusSubtitle = kIsWeb
                ? 'El navegador ha bloquejat el micròfon. Permet-lo a la '
                    'configuració del lloc i torna-ho a provar.'
                : 'L’aplicació no té permís per fer servir el micròfon. '
                    'Dona-li permís a la configuració del telèfon i '
                    'torna-ho a provar.';
          } else {
            statusSubtitle = controller.message?.replaceAll("'", '’') ??
                'Parla almenys 10 segons, sense presses.';
          }

          final VoidCallback? micOnPressed = switch (state) {
            RecorderState.idle => controller.start,
            // Refused again nothing on the page changes, so it is said anew.
            RecorderState.denied => () async {
                await controller.start();
                if (mounted && controller.state == RecorderState.denied) {
                  nsAnnounce('$statusTitle. $statusSubtitle');
                }
              },
            RecorderState.recording => () {
                if (!controller.hasReachedMinimumDuration) {
                  setState(() {
                    _shortStopSeconds = 10 - controller.elapsed.inSeconds;
                  });
                }
                controller.stop();
              },
            RecorderState.sending ||
            RecorderState.done ||
            RecorderState.failed =>
              null,
          };
          final title = Text(
            statusTitle,
            textAlign: TextAlign.center,
            style: nsText(24, 650, height: 1.5).copyWith(
              color: c.ink,
              leadingDistribution: TextLeadingDistribution.even,
            ),
          );
          final subtitle = Text(
            statusSubtitle,
            textAlign: TextAlign.center,
            style: nsText(baseTextSize, 400, height: 1.5)
                .copyWith(color: c.ink2),
          );

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              question!,
              SizedBox(height: gap),
              SizedBox(
                height: 176,
                width: double.infinity,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    VoiceLine(
                      state: state,
                      elapsed: controller.elapsed,
                      frozenSeconds: widget.frozenVoiceSeconds,
                    ),
                    // 12 px halo separating the voice line from the mic circle (D437).
                    IgnorePointer(
                      child: Container(
                        width: 152,
                        height: 152,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.bg,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 128,
                      height: 128,
                      child: NsPressable(
                        focusNode: _micFocus,
                        onPressed: micOnPressed,
                        label: micLabel,
                        ringOffset: -10,
                        ringColor: c.onAccent,
                        pressScale: .97,
                        radius: NsRadius.full,
                        builder: (context, hovered) {
                          final enabled = micOnPressed != null;
                          return AnimatedScale(
                            scale: hovered && !calm(context) ? 1.03 : 1,
                            duration: calm(context)
                                ? Duration.zero
                                : NsDuration.micHover,
                            curve: NsCurve.out,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: enabled ? c.accent : c.surface2,
                              ),
                              child: Center(
                                child: NsIconView(
                                  micIcon,
                                  size: 52,
                                  color: enabled ? c.onAccent : c.ink2,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: gap),
              wrapColumn(
                _RecorderReveal(
                  key: ValueKey(state),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 90),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Said once each. While recording the title and the
                        // hint are two messages, so that a new hint does not
                        // repeat the title; the clock is not said at all.
                        if (state == RecorderState.recording) ...[
                          Semantics(
                              container: true, liveRegion: true, child: title),
                          ExcludeSemantics(
                            child: Text(
                              _formatElapsed(controller.elapsed),
                              textAlign: TextAlign.center,
                              style: nsText(28, 650, height: 1.5).copyWith(
                                color: c.ink,
                                leadingDistribution: TextLeadingDistribution.even,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          Semantics(
                              container: true,
                              liveRegion: true,
                              child: subtitle),
                        ] else if (state == RecorderState.idle &&
                            controller.message == null) ...[
                          title,
                          subtitle,
                        ] else
                          MergeSemantics(
                            child: Semantics(
                              liveRegion: true,
                              child: Column(children: [title, subtitle]),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
    }

    return CustomScrollView(
      slivers: [
        if (headerSliver != null) headerSliver,
        SliverLayoutBuilder(
          builder: (context, constraints) {
            final remaining = constraints.viewportMainAxisExtent -
                constraints.precedingScrollExtent;
            return SliverToBoxAdapter(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: remaining > 0 ? remaining : 0,
                ),
                child: Padding(
                  padding: EdgeInsets.only(
                    top: widget.heading == null ? topPad : 0,
                    bottom: bottomPad,
                  ),
                  child: Center(child: buildBody()),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _RecorderQuestion extends StatelessWidget {
  const _RecorderQuestion({required this.text, required this.size});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = nsText(size, 650, height: 1.25, tracking: -.028).copyWith(
      color: NsColors.of(context).ink,
      leadingDistribution: TextLeadingDistribution.even,
    );
    return Center(
      child: ConstrainedBox(
        // The design uses 22ch in Inter at the question weight.
        constraints: BoxConstraints(maxWidth: 14.169 * size),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Match the CSS heading's balanced wrapping while keeping its box.
            final painter = TextPainter(
              text: TextSpan(text: text, style: style),
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
            )..layout(maxWidth: constraints.maxWidth);
            final lines = painter.computeLineMetrics().length;
            var maxWidth = constraints.maxWidth;
            if (lines > 1 && lines <= 6) {
              var minWidth = maxWidth / lines;
              while (maxWidth - minWidth > .5) {
                final candidate = (minWidth + maxWidth) / 2;
                painter.layout(maxWidth: candidate);
                if (painter.computeLineMetrics().length > lines) {
                  minWidth = candidate;
                } else {
                  maxWidth = candidate;
                }
              }
            }
            painter.dispose();
            return Semantics(
              header: true,
              child: SizedBox(
                width: constraints.maxWidth,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Text(text, style: style, textAlign: TextAlign.center),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RecorderReveal extends StatelessWidget {
  const _RecorderReveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
  });

  final Widget child;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    if (calm(context)) return child;
    final duration = NsDuration.recorderStatus + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Interval(
        delay.inMilliseconds / duration.inMilliseconds,
        1,
        curve: NsCurve.out,
      ),
      child: child,
      builder: (context, visible, child) => Opacity(
        opacity: visible,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - visible)),
          child: child,
        ),
      ),
    );
  }
}
