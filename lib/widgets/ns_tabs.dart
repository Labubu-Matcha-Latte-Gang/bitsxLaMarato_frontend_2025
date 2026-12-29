// Tabs: a rail with a sliding indicator, and the panel under it.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/motion.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import 'buttons.dart';

/// The rail. Only the selected tab is in the Tab order; arrows wrap, and the
/// tab they reach is selected at once. It takes the full width of its parent
/// (in a `Row` wrap it in `Expanded`) and scrolls when the tabs do not fit.
class NsTabs<T> extends StatefulWidget {
  const NsTabs({
    super.key,
    required this.label,
    required this.tabs,
    required this.value,
    required this.onChanged,
  });

  /// Name of the group for screen readers.
  final String label;

  /// Value and text of each tab, in order.
  final Map<T, String> tabs;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  State<NsTabs<T>> createState() => _NsTabsState<T>();
}

class _NsTabsState<T> extends State<NsTabs<T>>
    with SingleTickerProviderStateMixin {
  late final _slide = AnimationController(
      vsync: this, duration: NsDuration.tabIndicator, value: 1);
  final _scroll = ScrollController();
  final _row = GlobalKey();
  final _keys = <T, GlobalKey>{};
  final _nodes = <T, FocusNode>{};

  /// Where the indicator was when the selection changed.
  Rect? _from;

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(NsTabs<T> old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value) return;
    _from = _indicator(old.value);
    calm(context) ? _slide.value = 1 : _slide.forward(from: 0);
    _reveal();
  }

  @override
  void dispose() {
    _slide.dispose();
    _scroll.dispose();
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// The box of a tab within the row; null before the first layout.
  Rect? _rectOf(T value) {
    final tab = _keys[value]?.currentContext?.findRenderObject() as RenderBox?;
    final row = _row.currentContext?.findRenderObject();
    if (tab == null || row == null || !tab.hasSize) return null;
    return tab.localToGlobal(Offset.zero, ancestor: row) & tab.size;
  }

  Rect? _indicator(T value) {
    final to = _rectOf(value);
    if (to == null || _from == null) return to;
    return Rect.lerp(_from, to, NsCurve.out.transform(_slide.value));
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        final tab = _rectOf(widget.value);
        if (tab == null) return;
        final view = _scroll.position;
        if (tab.left >= view.pixels &&
            tab.right <= view.pixels + view.viewportDimension) {
          return;
        }
        _scroll
            .jumpTo((tab.left - 24).clamp(0, view.maxScrollExtent).toDouble());
      });

  void _step(int by) {
    final values = widget.tabs.keys.toList();
    final at = values.indexWhere((v) => _nodes[v]!.hasFocus);
    if (at < 0) return;
    final next = values[(at + by) % values.length];
    _nodes[next]!.requestFocus();
    if (next != widget.value) widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.label,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowRight): () => _step(1),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () => _step(1),
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _step(-1),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () => _step(-1),
        },
        child: SizedBox(
          width: double.infinity,
          child: DecoratedBox(
            decoration:
                BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              child: CustomPaint(
                foregroundPainter: _IndicatorPainter(
                    () => _indicator(widget.value), c.accent, _slide),
                child: Row(
                  key: _row,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, MapEntry(:key, value: text))
                        in widget.tabs.entries.indexed) ...[
                      if (i > 0) const SizedBox(width: 4),
                      _tab(key, text, c, NsTextSize.of(context)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(T key, String text, NsColors c, double size) {
    final selected = key == widget.value;
    final node = _nodes.putIfAbsent(key, FocusNode.new)
      ..skipTraversal = !selected;
    return MergeSemantics(
      key: _keys.putIfAbsent(key, GlobalKey.new),
      child: Semantics(
        selected: selected,
        child: NsPressable(
          focusNode: node,
          onPressed: () {
            if (!selected) widget.onChanged(key);
          },
          radius: NsRadius.tabFocus,
          ringOffset: -4,
          pressScale: 1,
          builder: (context, hovered) => Container(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(text,
                  style: nsText(size, 600, height: 1.5)
                      .copyWith(color: selected || hovered ? c.ink : c.ink2)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reads the tab's box while painting, so it follows any change of layout.
class _IndicatorPainter extends CustomPainter {
  _IndicatorPainter(this.tab, this.color, Listenable slide)
      : super(repaint: slide);

  final Rect? Function() tab;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = tab();
    if (r == null) return;
    canvas.drawRect(Rect.fromLTWH(r.left, size.height - 3, r.width, 3),
        Paint()..color = color);
  }

  @override
  bool shouldRepaint(_IndicatorPainter old) => true;
}

/// The content under the rail. A new [index] comes in from the side of travel
/// and starts with a fresh state.
class NsTabPanel extends StatefulWidget {
  const NsTabPanel({
    super.key,
    required this.index,
    required this.label,
    required this.child,
  });

  final int index;

  /// Name for screen readers: the text of the selected tab.
  final String label;
  final Widget child;

  @override
  State<NsTabPanel> createState() => _NsTabPanelState();
}

class _NsTabPanelState extends State<NsTabPanel>
    with SingleTickerProviderStateMixin {
  late final _in = AnimationController(
      vsync: this, duration: NsDuration.tabContent, value: 1);
  int _side = 1;

  @override
  void didUpdateWidget(NsTabPanel old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    _side = widget.index > old.index ? 1 : -1;
    calm(context) ? _in.value = 1 : _in.forward(from: 0);
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        explicitChildNodes: true,
        label: widget.label,
        child: AnimatedBuilder(
          animation: _in,
          child: KeyedSubtree(key: ValueKey(widget.index), child: widget.child),
          builder: (context, child) {
            final t = NsCurve.out.transform(_in.value);
            return Opacity(
              opacity: t,
              // Hidden content is still there for a screen reader.
              alwaysIncludeSemantics: true,
              child: Transform.translate(
                  offset: Offset(20.0 * _side * (1 - t), 0), child: child),
            );
          },
        ),
      );
}
