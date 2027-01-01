// The public landing: five places in one scroll view under two floating bars.
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../../app_state.dart';
import '../../../services/demo_mode.dart';
import '../../../theme/theme.dart';
import '../../../theme/tokens.dart';
import '../../../theme/motion.dart';
import 'landing_bars.dart';
import 'landing_dialogs.dart';
import 'landing_scroll.dart';
import 'places/entrance.dart';
import 'places/fog_place.dart';
import 'places/how_place.dart';
import 'places/speech_place.dart';
import 'places/start_place.dart';
import 'places/team_place.dart';
import 'thread_painter.dart';
import 'thread_path.dart';

/// The addresses of the five places.
const landingPaths = ['/', '/boira', '/parla', '/com', '/equip'];

class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key, this.initialPlace = 0});

  final int initialPlace;

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen>
    with SingleTickerProviderStateMixin {
  late final _scroll = LandingScroll(heights: () => _layout?.sublist(1) ?? []);
  final _places = List.generate(5, (_) => GlobalKey());
  final _contents = List.generate(5, (_) => GlobalKey());
  final _headings = List.generate(5, (_) => FocusNode());
  final _view = GlobalKey();
  final _page = GlobalKey();
  final _keys = ThreadKeys();
  late final _thread = LandingThread(this);

  late int _at = widget.initialPlace;
  bool _moving = false, _tight = false;

  /// Places that have been on screen: each enters once.
  final _reached = <int>{};

  /// The viewport and the heights of the last layout, and how far into its
  /// place the window was.
  List<double>? _layout;
  double _inside = 0;
  double _full = 0;

  @override
  void initState() {
    super.initState();
    _scroll.controller.addListener(_onScroll);
    FocusManager.instance.addListener(_onFocus);
  }

  FocusNode? _focused;

  /// The keyboard reached a control of a place: the landing goes there.
  void _onFocus() {
    final node = FocusManager.instance.primaryFocus;
    if (node == _focused) return;
    _focused = node;
    if (FocusManager.instance.highlightMode != FocusHighlightMode.traditional) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || node == null || !node.hasPrimaryFocus) return;
      final box = node.context?.findRenderObject();
      for (final (i, key) in _places.indexed) {
        final place = key.currentContext?.findRenderObject();
        if (place == null) continue;
        final rect = layoutRectOf(box, place);
        if (rect != null) return _scroll.reveal(i, rect.top, rect.bottom);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    _scroll.dispose();
    _thread.dispose();
    for (final node in _headings) {
      node.dispose();
    }
    super.dispose();
  }

  void _measureLater() =>
      SchedulerBinding.instance.addPostFrameCallback((_) => _measure());

  /// After a layout: whether the bars may float, and that the window still
  /// shows the place it showed.
  void _measure() {
    if (!mounted || !_scroll.controller.hasClients) return;
    final size = MediaQuery.sizeOf(context);
    final padding = landingPlacePadding(size, tight: false).vertical;
    final tight = _contents.any((key) {
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      return box != null && box.size.height + padding > _full + 1;
    });
    if (tight != _tight) {
      setState(() => _tight = tight);
      _measureLater();
      return;
    }
    _weave();
    final position = _scroll.controller.position;
    final layout = [
      position.viewportDimension,
      for (final key in _places)
        (key.currentContext?.findRenderObject() as RenderBox?)?.size.height ??
            0,
    ];
    if (_same(layout, _layout)) {
      _scroll.measured();
      _thread.follow(position.pixels, calm: _scroll.isCalm);
      return;
    }
    final first = _layout == null;
    _layout = layout;
    final (lo, hi) = _scroll.ranges[first ? widget.initialPlace : _at];
    _scroll.controller.jumpTo((lo + (first ? 0 : _inside).clamp(0, hi - lo))
        .clamp(0, position.maxScrollExtent));
    _onScroll();
    _scroll.measured();
  }

  /// Finds the boxes the thread runs along and lays it through them.
  void _weave() {
    final page = _page.currentContext?.findRenderObject() as RenderBox?;
    if (page == null || !page.hasSize) return;
    final window = MediaQuery.sizeOf(context);
    Rect? box(GlobalKey key) => layoutRect(key, page);
    final voice = box(_keys.voice), fog = box(_keys.fogBar);
    final nodes = box(_keys.nodes), faces = box(_keys.faces);
    final end = box(_keys.end), first = box(_keys.endFirst);
    final words = _keys.words.map(box).nonNulls.toList();
    final tops = _places.map((key) => box(key)?.top).nonNulls.toList();
    if (tops.length != _places.length) return;
    final runs = [
      if (voice != null) ThreadRun(ThreadKind.voice, 0, voice),
      if (fog != null) ThreadRun(ThreadKind.flat, 1, fog),
      if (words.isNotEmpty)
        ThreadRun(ThreadKind.words, 2, words.first,
            parts: words,
            hesitation: speechWords.indexWhere((word) => word.$2 == 'pau')),
      if (nodes != null) ThreadRun(ThreadKind.nodes, 3, nodes),
      if (faces != null)
        ThreadRun(ThreadKind.faces, 4, faces, parts: [
          for (final row in _keys.faceRows.map(box).nonNulls)
            Rect.fromLTWH(
                row.left, row.top, row.width, teamPictureSize(window)),
        ]),
      if (end != null && first != null)
        ThreadRun(ThreadKind.end, 4, end, parts: [first]),
    ];
    _thread.lay(runs, tops, page.size.width, page.size.height);
  }

  static bool _same(List<double> a, List<double>? b) {
    if (b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).abs() > .5) return false;
    }
    return true;
  }

  void _onScroll() {
    // Not before the first jump: it would overwrite the address it came with.
    if (_layout == null) return;
    final position = _scroll.controller.position;
    _thread.follow(position.pixels, calm: _scroll.isCalm);
    final pixels = position.pixels, window = position.viewportDimension;
    final ranges = _scroll.ranges;
    final heights = _scroll.heights();
    var at = 0;
    var near = double.infinity;
    final reached = <int>[];
    for (final (i, (top, _)) in ranges.indexed) {
      if (top <= pixels + window / 2) at = i;
      if ((top - pixels).abs() < near) near = (top - pixels).abs();
      if (top < pixels + window - 4 && top + heights[i] > pixels + 4) {
        reached.add(i);
      }
    }
    _inside = pixels - ranges[at].$1;
    final moving = near >= 3;
    final changed = at != _at;
    if (changed || moving != _moving || !_reached.containsAll(reached)) {
      setState(() {
        _at = at;
        _moving = moving;
        _reached.addAll(reached);
      });
    }
    // Replaces the address: moving down the landing adds no history.
    if (changed && (ModalRoute.of(context)?.isCurrent ?? true)) {
      SystemNavigator.routeInformationUpdated(
          uri: Uri(path: landingPaths[at]), replace: true);
    }
  }

  /// A jump by the dock, the next button or the logo.
  void _jump(int index) {
    _scroll.goTo(index);
    _headings[index].requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    if (event is KeyUpEvent ||
        keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.pageDown:
        _scroll.step(1);
      case LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.pageUp:
        _scroll.step(-1);
      case LogicalKeyboardKey.home:
        _scroll.goTo(0);
      case LogicalKeyboardKey.end:
        _scroll.goTo(landingPaths.length - 1);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// The landing's demo buttons: the demo, then its home.
  Future<void> _enterDemo(String role) async {
    await DemoMode.activate(role: role);
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(
        role == 'doctor' ? '/doctor' : '/patient', (_) => false);
  }

  Widget _content(int i, String lang) => switch (i) {
        0 => StartPlace(
            lang: lang,
            heading: _headings[0],
            thread: _keys,
            onPatient: () => _enterDemo('patient'),
            onDoctor: () => _enterDemo('doctor'),
          ),
        1 => FogPlace(lang: lang, heading: _headings[1], thread: _keys),
        // The dialogs open with the screen's theme, not the royal one.
        2 => SpeechPlace(
            lang: lang,
            heading: _headings[2],
            thread: _keys,
            onMore: () => showMetricsDialog(context, lang),
          ),
        3 => HowPlace(lang: lang, heading: _headings[3], thread: _keys),
        _ => TeamPlace(
            lang: lang,
            heading: _headings[4],
            thread: _keys,
            onMember: (member) => showMemberDialog(context, member, lang),
            onPatient: () => _enterDemo('patient'),
            onDoctor: () => _enterDemo('doctor'),
            onTechnologies: () => showTechnologiesDialog(context, lang),
            onSignIn: () => Navigator.of(context).pushNamed('/auth'),
          ),
      };

  Widget _place(int i, String lang, Size size, double window) {
    Widget place(BuildContext context) {
      final c = NsColors.of(context);
      final ground = [c.bg, c.place2, c.royal, c.place4, c.place5][i];
      // The layers let the thread move without the content being drawn
      // again, and the page scroll without either.
      return RepaintBoundary(
        child: ConstrainedBox(
          key: _places[i],
          constraints: BoxConstraints(minHeight: window),
          child: ColoredBox(
            color: ground,
            child: CustomPaint(
              painter: ThreadPainter(_thread, i, c.accent),
              child: LandingLeave(
                scroll: _scroll,
                index: i,
                child: RepaintBoundary(
                  child: Padding(
                    padding: landingPlacePadding(size, tight: _tight),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        KeyedSubtree(
                          key: _contents[i],
                          // A content that grows moves what is around it.
                          child: NotificationListener<
                              SizeChangedLayoutNotification>(
                            onNotification: (_) {
                              _measureLater();
                              return true;
                            },
                            child: SizeChangedLayoutNotifier(
                              child: Entrance(
                                shown: _reached.contains(i),
                                child: _content(i, lang),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // The speech place is royal, and therefore dark, in both themes.
    return Theme(
      data: i == 2 ? nsTheme(Brightness.dark) : Theme.of(context),
      child: Builder(builder: place),
    );
  }

  /// A bar takes the colours of the place under it, the royal one included.
  Widget _bar(Widget Function(Color? ground) bar) => Theme(
        data: _at == 2 ? nsTheme(Brightness.dark) : Theme.of(context),
        child: Builder(builder: (context) {
          final c = NsColors.of(context);
          final ground = [c.bg, c.place2, c.royal, c.place4, c.place5][_at];
          return LandingWheel(
              scroll: _scroll, child: bar(_tight || _moving ? ground : null));
        }),
      );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final lang = AppScope.maybeOf(context)?.language ?? 'ca';
    _scroll.isCalm = calm(context);
    _measureLater();

    final header = _bar((ground) => LandingHeader(
          lang: lang,
          ground: ground,
          tight: _tight,
          onLogo: () => _jump(0),
        ));
    final dock = _bar((ground) => LandingDock(
          lang: lang,
          ground: ground,
          tight: _tight,
          at: _at,
          onSection: _jump,
        ));

    final places = LayoutBuilder(
      key: _view,
      builder: (context, box) {
        _measureLater();
        return NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            _measureLater();
            return false;
          },
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context)
                .copyWith(scrollbars: false, overscroll: false),
            child: LandingWheel(
              scroll: _scroll,
              child: SingleChildScrollView(
                controller: _scroll.controller,
                physics: LandingPhysics(_scroll,
                    parent: const ClampingScrollPhysics()),
                child: Column(
                  key: _page,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < landingPaths.length; i++)
                      _place(i, lang, size, box.maxHeight),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    return Scaffold(
      body: Focus(
        autofocus: true,
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: LayoutBuilder(
          builder: (context, box) {
            _full = box.maxHeight;
            // The bars float over the places, unless one of them is taller
            // than the window: then they take room of their own.
            return Column(
              children: [
                if (_tight) header else const SizedBox.shrink(),
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(child: places),
                      if (!_tight)
                        Positioned(left: 0, right: 0, top: 0, child: header),
                      if (!_tight)
                        Positioned(left: 0, right: 0, bottom: 0, child: dock),
                    ],
                  ),
                ),
                if (_tight) dock else const SizedBox.shrink(),
              ],
            );
          },
        ),
      ),
    );
  }
}
