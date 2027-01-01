// What every game page shares: header, statistics, progress, the introduction
// "Com es juga" and the dialogs.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../routing/page_transition.dart';
import '../../../../theme/motion.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/icons.dart';
import '../../../../widgets/ns_dialog.dart';
import '../../../../widgets/shell/demo_strip.dart';
import '../../../../widgets/shell/theme_button.dart';
import '../../../../widgets/toast.dart';
import 'game_clock.dart';
import 'result_sender.dart';

/// Keys 1 to [count] of a keyboard press [onKey] with 0 to count - 1, wherever
/// the focus is on the page. A held key answers once.
class DigitKeys extends StatefulWidget {
  const DigitKeys({
    super.key,
    required this.count,
    required this.onKey,
    required this.child,
  });

  final int count;
  final ValueChanged<int> onKey;
  final Widget child;

  @override
  State<DigitKeys> createState() => _DigitKeysState();
}

class _DigitKeysState extends State<DigitKeys> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handle);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handle);
    super.dispose();
  }

  bool _handle(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is! KeyDownEvent ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed ||
        // A dialog over the page takes the keys.
        !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return false;
    }
    final digit = int.tryParse(RegExp(r'^(?:Numpad )?([1-9])$')
            .firstMatch(event.logicalKey.keyLabel)
            ?.group(1) ??
        '');
    if (digit == null || digit > widget.count) return false;
    widget.onKey(digit - 1);
    return true;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The digit of [DigitKeys] beside what it presses, only where a keyboard is
/// likely: a wide window. It is not part of the control's name.
class KeyHint extends StatelessWidget {
  const KeyHint(this.index, {super.key});

  final int index;

  static bool shown(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= NsWidth.twoColumns;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Text('${index + 1}',
            key: const ValueKey('key-hint'),
            style: nsText(15, 400, height: 1.5)
                .copyWith(color: NsColors.of(context).ink2)),
      );
}

/// A statistic: its name and its value.
typedef GameStat = (String, String);

/// Leaves the game for its catalogue. The stack is dropped, so no back control
/// can lead to an empty screen.
void leaveGame(BuildContext context, [String route = '/activities']) =>
    Navigator.of(context).pushNamedAndRemoveUntil(route, (_) => false);

bool _phone(Size window) => window.width < NsWidth.tablet;

bool _shortPhone(Size window) =>
    _phone(window) && window.height <= NsHeight.shortNarrowMax;

/// The whole page of a game. It holds [clock] while a dialog covers the page
/// and redraws with each of its ticks; the page starts, stops and disposes it.
class GameFrame extends StatefulWidget {
  const GameFrame({
    super.key,
    required this.title,
    required this.level,
    required this.builder,
    this.exitRoute = '/activities',
    this.onRestart,
    this.clock,
    this.stats,
    this.progress,
    this.announcement = '',
    this.fullWidth = false,
  });

  final String title;
  final String level;

  /// The board or the introduction. `room` is the width of the content and the
  /// height left under the statistics; taller content makes the page scroll.
  /// From 900 px of window width shorter content is centred in that height.
  /// With [fullWidth] the board is laid over the whole window instead.
  final Widget Function(BuildContext context, Size room) builder;

  /// Where the back button goes.
  final String exitRoute;

  /// No restart button without it.
  final VoidCallback? onRestart;
  final GameClock? clock;

  /// Read again on every tick of [clock]. Null during the introduction.
  final List<GameStat> Function()? stats;

  /// From 0 to 1; no bar without it.
  final double Function()? progress;

  /// Read out by a screen reader when it changes.
  final String announcement;

  /// No side margins around the board, so that a part of it can reach over them
  /// and still take taps. The page keeps everything else inside `room.width`,
  /// which stays the same, by centring it.
  final bool fullWidth;

  @override
  State<GameFrame> createState() => _GameFrameState();
}

class _GameFrameState extends State<GameFrame> {
  // Time the app is hidden or paused is not time played.
  late final AppLifecycleListener _lifecycle;
  bool _away = _isAway(WidgetsBinding.instance.lifecycleState);

  static bool _isAway(AppLifecycleState? state) =>
      state == AppLifecycleState.hidden || state == AppLifecycleState.paused;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: (state) {
      _away = _isAway(state);
      _hold();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hold();
  }

  @override
  void didUpdateWidget(GameFrame old) {
    super.didUpdateWidget(old);
    if (old.clock != widget.clock) _hold();
  }

  // Runs again whenever a route comes over this page or leaves it.
  void _hold() => widget.clock?.held =
      _away || !(ModalRoute.of(context)?.isCurrent ?? true);

  Widget _header(NsColors c, bool phone) {
    final gap = SizedBox(width: phone ? 0 : 8);
    return Padding(
      padding: EdgeInsets.only(bottom: phone ? 6 : 12),
      child: Row(children: [
        NsIconButton(
          icon: NsIcon.back,
          label: 'Surt de l’activitat',
          onPressed: () => leaveGame(context, widget.exitRoute),
        ),
        gap,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The route observer moves the focus here after a page change.
              Focus(
                skipTraversal: true,
                child: Semantics(
                  header: true,
                  child: SharedName(
                    tag: gameTitleTag(ModalRoute.of(context)?.settings.name),
                    child: Text(widget.title,
                        // More lines only for enlarged text.
                        maxLines:
                            MediaQuery.textScalerOf(context).scale(10) > 10
                                ? 3
                                : 1,
                        overflow: TextOverflow.ellipsis,
                        style: nsText(phone ? 18 : 20, 650,
                            height: 1.2, tracking: -.018)),
                  ),
                ),
              ),
              Text(widget.level,
                  style: nsText(16, 400, height: 1.3).copyWith(color: c.ink2)),
            ],
          ),
        ),
        if (widget.onRestart != null) ...[
          gap,
          NsIconButton(
            icon: NsIcon.redo,
            label: 'Reinicia la partida',
            onPressed: widget.onRestart,
          ),
        ],
        gap,
        const ThemeButton(),
      ]),
    );
  }

  Widget _meta(BuildContext context, NsColors c, Size window) {
    final stats = widget.stats;
    final progress = widget.progress;
    final done = progress?.call().clamp(0.0, 1.0);
    return Padding(
      padding: EdgeInsets.only(
          bottom: _shortPhone(window)
              ? 10
              : window.width >= NsWidth.twoColumns &&
                      window.height <= NsHeight.shortWideMax
                  ? 8
                  : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stats != null) GameStats(stats(), header: true),
          if (done != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Semantics(
                label: 'Progrés',
                value: '${(done * 100).round()}%',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: ColoredBox(
                    color: c.surface2,
                    child: SizedBox(
                      height: 8,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: done),
                        duration: calm(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 300),
                        curve: NsCurve.out,
                        builder: (context, t, _) => FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: t,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: c.accent,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _page(BuildContext context) {
    final c = NsColors.of(context);
    final window = MediaQuery.sizeOf(context);
    final phone = _phone(window);
    // With the window wide enough for the sidebar the design pads more.
    final wide = window.width >= NsWidth.sidebar;
    final top = phone
        ? 8.0
        : wide
            ? 16.0
            : 12.0;
    final bottom = phone ? 10.0 : 16.0;
    final width = (window.width - (wide ? 96 : 40)).clamp(0.0, 1120.0);
    final side = (window.width - width) / 2;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(side, top, side, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [_header(c, phone), _meta(context, c, window)],
            ),
          ),
        ),
        SliverLayoutBuilder(
          builder: (context, sliver) {
            final margin = widget.fullWidth ? 0.0 : side;
            final left = (sliver.viewportMainAxisExtent -
                    sliver.precedingScrollExtent -
                    bottom)
                .clamp(0.0, double.infinity);
            return SliverPadding(
              padding: EdgeInsets.fromLTRB(margin, 0, margin, bottom),
              sliver: SliverToBoxAdapter(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: left),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: window.width >= NsWidth.twoColumns
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Builder(
                        builder: (context) =>
                            widget.builder(context, Size(width, left)),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final clock = widget.clock;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(children: [
          const DemoStrip(),
          Expanded(
            child: NsTextSize(
              size: 18,
              child: DefaultTextStyle(
                style: nsText(18, 400, height: 1.5).copyWith(color: c.ink),
                child: Stack(children: [
                  Positioned.fill(
                    child: clock == null
                        ? Builder(builder: _page)
                        : ListenableBuilder(
                            listenable: clock,
                            builder: (context, _) => _page(context),
                          ),
                  ),
                  Positioned(
                    left: 0,
                    bottom: 0,
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      label: widget.announcement,
                      child: const SizedBox(width: 1, height: 1),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The statistics of a game, above the board ([header]) or in a dialog.
class GameStats extends StatelessWidget {
  const GameStats(this.stats, {super.key, this.header = false});

  final List<GameStat> stats;
  final bool header;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final window = MediaQuery.sizeOf(context);
    final phone = _phone(window);
    final narrow = header && window.width < 390;
    final grid = narrow && stats.length >= 4;
    final valueSize = grid
        ? 18.0
        : header && phone
            ? 20.0
            : 22.0;

    final nameStyle = nsText(15, 400, height: 1.3).copyWith(color: c.ink2);
    final valueStyle = nsText(valueSize, 650, height: 1.2)
        .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

    Widget item(GameStat stat) {
      final name = Text(stat.$1, style: nameStyle);
      final value = Text(stat.$2, style: valueStyle);
      return MergeSemantics(
        child: grid
            // Name and value on one line, 8 px apart, on one baseline.
            ? Text.rich(TextSpan(children: [
                TextSpan(text: stat.$1, style: name.style),
                TextSpan(
                    text: ' ',
                    style: nsText(15, 400).copyWith(letterSpacing: 4)),
                TextSpan(text: stat.$2, style: value.style),
              ]))
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [name, value],
              ),
      );
    }

    if (grid) {
      return Table(
        // Two equal halves; a longer second column takes what it needs, as
        // the grid of the design does ("Temps restant").
        columnWidths: const {
          1: MaxColumnWidth(
            FractionColumnWidth(.5),
            MinColumnWidth(IntrinsicColumnWidth(), FractionColumnWidth(.65)),
          ),
        },
        children: [
          for (var i = 0; i < stats.length; i += 2)
            TableRow(children: [
              for (var j = i; j < i + 2; j++)
                Padding(
                  padding: EdgeInsets.only(
                      top: i == 0 ? 0 : 6, right: j == i ? 10 : 0),
                  child:
                      j < stats.length ? item(stats[j]) : const SizedBox(),
                ),
            ]),
        ],
      );
    }
    Widget line(double spacing) => SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment:
                narrow ? WrapAlignment.spaceBetween : WrapAlignment.start,
            spacing: spacing,
            runSpacing: 6,
            children: [for (final stat in stats) item(stat)],
          ),
        );
    if (!header || !phone) return line(28);
    if (narrow) return line(10);
    // The design keeps one line from 390 px: the gap gives way, down to 8 px.
    // When that is not enough (larger text) the line wraps.
    return LayoutBuilder(builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      final base = DefaultTextStyle.of(context).style;
      double width(String text, TextStyle style) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: base.merge(style)),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout();
        // Not rounded up: a line that fits at 16 px must keep 16 px.
        final result = painter.width;
        painter.dispose();
        return result;
      }

      var used = 0.0;
      for (final stat in stats) {
        used += max(width(stat.$1, nameStyle), width(stat.$2, valueStyle));
      }
      final gap = ((box.maxWidth - used) / max(1, stats.length - 1))
          .floorToDouble();
      return line(gap >= 8 && gap < 16 ? gap : 16);
    });
  }
}

/// "Com es juga": the numbered rules with "Comença" and "Surt", and beside them
/// (below them under 900 px) the [example] of the game.
class GameIntro extends StatelessWidget {
  const GameIntro({
    super.key,
    required this.steps,
    required this.onStart,
    this.exitRoute = '/activities',
    this.example = const [],
  });

  final List<String> steps;
  final VoidCallback onStart;
  final String exitRoute;

  /// One under the other, centred.
  final List<Widget> example;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final window = MediaQuery.sizeOf(context);
    final phone = _phone(window);
    final short = _shortPhone(window);
    final shortest = phone && window.height <= NsHeight.recoFanHiddenMax;
    final two = window.width >= NsWidth.twoColumns;
    final size = short ? 17.0 : 18.0;
    final buttonHeight = short ? 50.0 : null;

    final rules = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('Com es juga',
              style: nsText(gameIntroTitleSize(window), 650,
                  height: 1.2, tracking: -.018)),
        ),
        SizedBox(height: short ? 10 : 18),
        for (final (i, step) in steps.indexed)
          Padding(
            padding: EdgeInsets.only(
                top: i == 0
                    ? 0
                    : shortest
                        ? 4
                        : short
                            ? 8
                            : 14),
            child: MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 32,
                    child: Text('${i + 1}',
                        style: nsText(size, 700, height: 1.5)
                            .copyWith(color: c.accent)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(step, style: nsText(size, 400, height: 1.5)),
                  ),
                ],
              ),
            ),
          ),
        SizedBox(height: phone ? 20 : 28),
        Wrap(spacing: 10, runSpacing: 10, children: [
          NsButton('Comença',
              big: true, minHeight: buttonHeight, onPressed: onStart),
          NsButton('Surt',
              big: true,
              minHeight: buttonHeight,
              kind: NsButtonKind.line,
              onPressed: () => leaveGame(context, exitRoute)),
        ]),
      ],
    );
    final shown = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, part) in example.indexed) ...[
          if (i > 0) SizedBox(height: phone ? 8 : 16),
          part,
        ],
      ],
    );
    final gap = shortest
        ? 12.0
        : phone
            ? 20.0
            : 36.0;

    return Padding(
      padding: EdgeInsets.only(
          top: two
              ? 48
              : phone
                  ? 8
                  : 20,
          bottom: phone ? 8 : 20),
      child: DefaultTextStyle.merge(
        textAlign: TextAlign.start,
        style: TextStyle(fontSize: size),
        child: two
            ? Row(children: [
                Expanded(child: rules),
                const SizedBox(width: 72),
                Expanded(
                  child: DefaultTextStyle.merge(
                      textAlign: TextAlign.center, child: shown),
                ),
              ])
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  rules,
                  if (example.isNotEmpty) ...[
                    SizedBox(height: gap),
                    DefaultTextStyle.merge(
                        textAlign: TextAlign.center, child: shown),
                  ],
                ],
              ),
      ),
    );
  }
}

/// A game dialog: 440 px wide with 18 px text. Use it, not [showNsDialog]: a
/// game page's own context stands above [GameFrame], where the size is 16.
Future<T?> showGameDialog<T>(BuildContext context,
        {required WidgetBuilder builder}) =>
    showNsDialog<T>(context, width: 440, textSize: 18, builder: builder);

/// The content of a game dialog. [buttons] are `big`, the main one first; they
/// stand one under the other over the full width at every window size.
class GameDialog extends StatelessWidget {
  const GameDialog({
    super.key,
    required this.title,
    this.children = const [],
    required this.buttons,
  });

  final String title;
  final List<Widget> children;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) => NsDialog(
        title: title,
        children: [
          ...children,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, button) in buttons.indexed) ...[
                if (i > 0) const SizedBox(height: 10),
                button,
              ],
            ],
          ),
        ],
      );
}

/// Who sends a result, and when.
enum GameResultKind {
  /// Memory, Sudoku, Wordle: on the dialog's main button.
  button,

  /// Sorting: at once, and the dialog says so.
  sorting,

  /// Stroop: at once, without a note.
  stroop,
}

/// Shows the result of a finished game and sends it, once. Call it once per
/// finished game, after stopping the clock. The result goes to the activity
/// that was tapped, which the route carries. Without one (a typed address, a
/// reload) it goes to [activityId], which Sorting and Stroop give, or to the
/// one titled [activity].
Future<void> showGameResult(
  BuildContext context, {
  required GameResultKind kind,
  required String activity,
  String? activityId,
  required double score,
  required double seconds,
  required String title,
  required String message,
  List<GameStat> stats = const [],
  String sendLabel = 'Accepta',
  String? againLabel,
  VoidCallback? onAgain,
}) {
  final tapped = ModalRoute.of(context)?.settings.arguments;
  return showGameDialog<void>(
      context,
      builder: (_) => _Result(
        kind: kind,
        send: (sentMessage) => ResultSender(
          title: activity,
          id: tapped is String && tapped.isNotEmpty ? tapped : activityId,
          score: score,
          seconds: seconds,
          sentMessage: sentMessage,
        ),
        title: title,
        message: message,
        stats: stats,
        sendLabel: sendLabel,
        againLabel: againLabel,
        onAgain: onAgain,
      ),
    );
}

class _Result extends StatefulWidget {
  const _Result({
    required this.kind,
    required this.send,
    required this.title,
    required this.message,
    required this.stats,
    required this.sendLabel,
    required this.againLabel,
    required this.onAgain,
  });

  final GameResultKind kind;
  final ResultSender Function(String? sentMessage) send;
  final String title, message, sendLabel;
  final List<GameStat> stats;
  final String? againLabel;
  final VoidCallback? onAgain;

  @override
  State<_Result> createState() => _ResultState();
}

class _ResultState extends State<_Result> {
  static const _sending = 'S’estan enviant els resultats…';
  static const _retry = 'Torna-ho a provar';

  ResultSender? _sender;
  ModalRoute<Object?>? _route;

  bool get _onButton => widget.kind == GameResultKind.button;

  String? get _sentMessage => switch (widget.kind) {
        GameResultKind.button => 'Els resultats s’han registrat correctament.',
        GameResultKind.sorting => 'Resultats enviats automàticament.',
        GameResultKind.stroop => null,
      };

  bool _onScreen() => mounted && (_route?.isCurrent ?? false);

  @override
  void initState() {
    super.initState();
    if (!_onButton) _start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  void _start() => _sender = widget.send(_sentMessage)
    ..onScreen = _onScreen
    ..addListener(_changed);

  void _send() {
    final sender = _sender;
    if (sender == null) {
      setState(_start);
    } else {
      sender.retry();
    }
  }

  void _changed() {
    // Gone or covered: the sender has told it with a toast.
    if (!_onScreen()) return;
    if (_onButton && _sender!.value == SendState.sent) {
      leaveGame(context);
      showNsToast(_sentMessage!);
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _sender?.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final state = _sender?.value;
    final sending = state == SendState.sending;
    final failed = state == SendState.failed;
    final note = switch (state) {
      null => null,
      SendState.sending => _sending,
      SendState.failed => resultFailedMessage,
      SendState.sent =>
        widget.kind == GameResultKind.sorting ? _sentMessage : null,
    };

    final dialog = GameDialog(
      title: widget.title,
      buttons: [
        if (_onButton)
          NsButton(
            sending
                ? _sending
                : failed
                    ? _retry
                    : widget.sendLabel,
            big: true,
            autofocus: true,
            onPressed: sending ? null : _send,
          ),
        // Offline a failed result cannot be sent: the way out without it.
        if (_onButton && failed)
          NsButton('Tanca',
              big: true,
              kind: NsButtonKind.line,
              onPressed: () => leaveGame(context)),
        if (!_onButton) ...[
          if (failed)
            NsButton(_retry, big: true, onPressed: _send),
          NsButton(
            widget.kind == GameResultKind.stroop ? 'Torna als tests' : 'Tanca',
            big: true,
            autofocus: true,
            kind: failed ? NsButtonKind.line : NsButtonKind.fill,
            onPressed: () => leaveGame(
                context,
                widget.kind == GameResultKind.stroop
                    ? '/tests'
                    : '/activities'),
          ),
        ],
        if (widget.againLabel != null)
          NsButton(
            widget.againLabel!,
            big: true,
            kind: NsButtonKind.line,
            onPressed: () {
              Navigator.of(context).pop();
              widget.onAgain?.call();
            },
          ),
      ],
      children: [
        Text(widget.message),
        if (widget.stats.isNotEmpty) GameStats(widget.stats),
        if (note != null)
          Semantics(
            liveRegion: true,
            child: Text(note, style: TextStyle(color: c.ink2)),
          ),
      ],
    );
    // A button game has sent nothing yet: Escape or Android back would lose
    // the result, so only the buttons close its dialog.
    return PopScope(canPop: !_onButton, child: dialog);
  }
}
