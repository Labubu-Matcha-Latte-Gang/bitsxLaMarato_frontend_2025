import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../../../theme/motion.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/icons.dart';
import '../../../../widgets/skeleton.dart';
import '../../../../widgets/state_box.dart';
import '../../../../widgets/transcript.dart';
import 'recorder_controller.dart';
import 'voice_line.dart';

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
    if (_lastState == RecorderState.sending && current == RecorderState.done) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _doneFocus.requestFocus();
        }
      });
    }
    if (current != RecorderState.recording) _shortStopSeconds = null;
    _lastState = current;
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onControllerChanged);
    _doneFocus.dispose();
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
                        child: Text(
                          widget.heading!,
                          style: nsText(
                            titleSize,
                            650,
                            height: titleLineHeight,
                            tracking: -0.026,
                          ).copyWith(color: c.ink),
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
        builder: (context, _) {
          final controller = widget.controller!;
          final state = controller.state;

          if (state == RecorderState.failed) {
            return wrapColumn(
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: StateBox(
                    error: true,
                    title: 'No s’ha pogut enviar la gravació',
                    text: 'Comprova la connexió i torna-ho a provar.',
                    actions: [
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
                          header: true,
                          child: Text(
                            widget.doneHeading,
                            textAlign: TextAlign.center,
                            style: nsText(headingFontSize, 650, height: 1.2)
                                .copyWith(color: c.ink),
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
                        if (widget.isHome) ...[
                          Text(
                            'Això és el que hem entès:',
                            textAlign: TextAlign.center,
                            style: nsText(baseTextSize, 400, height: 1.5)
                                .copyWith(color: c.ink2),
                          ),
                          if (transcript.trim().isNotEmpty) Padding(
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

          final qSize = recorderQuestionSize(size);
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
          final VoidCallback? micOnPressed = switch (state) {
            RecorderState.idle || RecorderState.denied => controller.start,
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

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              wrapColumn(
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 13.75 * qSize),
                    child: Semantics(
                      header: true,
                      child: Text(
                        widget.questionText,
                        textAlign: TextAlign.center,
                        style: nsText(
                          qSize,
                          650,
                          height: 1.25,
                          tracking: -0.028,
                        ).copyWith(color: c.ink),
                      ),
                    ),
                  ),
                ),
              ),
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
                        onPressed: micOnPressed,
                        label: micLabel,
                        ringOffset: -10,
                        pressScale: .97,
                        radius: NsRadius.full,
                        builder: (context, hovered) {
                          final enabled = micOnPressed != null;
                          return AnimatedScale(
                            scale: hovered && !calm(context) ? 1.03 : 1,
                            duration: calm(context)
                                ? Duration.zero
                                : NsDuration.hoverMove,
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
                        Text(
                          statusTitle,
                          textAlign: TextAlign.center,
                          style: nsText(24, 650, height: 1.5)
                              .copyWith(color: c.ink),
                        ),
                        if (state == RecorderState.recording)
                          ExcludeSemantics(
                            child: Text(
                              _formatElapsed(controller.elapsed),
                              textAlign: TextAlign.center,
                              style: nsText(28, 650, height: 1.5).copyWith(
                                color: c.ink,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        if (state == RecorderState.recording)
                          Semantics(
                            liveRegion: true,
                            container: true,
                            child: Text(
                              statusSubtitle,
                              textAlign: TextAlign.center,
                              style: nsText(baseTextSize, 400, height: 1.5)
                                  .copyWith(color: c.ink2),
                            ),
                          )
                        else
                          Text(
                            statusSubtitle,
                            textAlign: TextAlign.center,
                            style: nsText(baseTextSize, 400, height: 1.5)
                                .copyWith(color: c.ink2),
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
