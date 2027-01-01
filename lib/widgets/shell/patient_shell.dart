import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../services/demo_mode.dart';
import '../../services/session_manager.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../buttons.dart';
import '../icons.dart';
import '../ns_dialog.dart';
import 'demo_strip.dart';
import 'nav_items.dart';
import 'theme_button.dart';

/// Lets the page inside a shell ask before the shell takes the patient away.
class LeaveGuard {
  Future<bool> Function()? ask;

  Future<bool> mayLeave() async => await ask?.call() ?? true;

  static LeaveGuard? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_LeaveGuardScope>()?.guard;
}

class _LeaveGuardScope extends InheritedWidget {
  const _LeaveGuardScope({required this.guard, required super.child});

  final LeaveGuard guard;

  @override
  bool updateShouldNotify(_LeaveGuardScope oldWidget) => false;
}

/// Shared patient frame: optional demo strip, responsive sidebar (>=840 px) or
/// bottom bar (<840 px), floating theme button and 18 px base content size
/// (D223-237, D416-431, D628-632, D657, D667).
class PatientShell extends StatefulWidget {
  const PatientShell({
    super.key,
    required this.currentRoute,
    required this.child,
  });

  final String currentRoute;
  final Widget child;

  /// Sign-out confirmation dialog (D657, Appendix B; 16 px text and 560 width).
  static Future<void> showSignOutDialog(BuildContext context) {
    final isDemo = DemoMode.isActive || SessionManager.isDemo;
    final body = isDemo
        ? 'Sortiràs de la demo i tornaràs a la pàgina d’inici.'
        : 'Tornaràs a la pàgina d’inici.';

    return showNsDialog<void>(
      context,
      width: 560,
      textSize: 16,
      builder: (dialogContext) => NsDialog(
        title: 'Vols tancar la sessió?',
        children: [Text(body)],
        actions: [
          NsButton(
            'Cancel·la',
            kind: NsButtonKind.line,
            autofocus: true,
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
          NsButton(
            'Tanca la sessió',
            kind: NsButtonKind.fill,
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              if (DemoMode.isActive || SessionManager.isDemo) {
                await DemoMode.deactivate();
              } else {
                await SessionManager.logout();
              }
              if (context.mounted) {
                Navigator.of(context, rootNavigator: true)
                    .pushNamedAndRemoveUntil('/', (_) => false);
              }
            },
          ),
        ],
      ),
    );
  }

  /// "Més opcions" dialog on narrow screens (D667; 16 px text and 560 width).
  static Future<void> showMoreDialog(
    BuildContext context, {
    required String currentRoute,
    required void Function(String route) onNavigate,
    VoidCallback? onSignOut,
  }) {
    final c = NsColors.of(context);
    return showNsDialog<void>(
      context,
      width: 560,
      textSize: 16,
      builder: (dialogContext) => NsDialog(
        title: 'Més opcions',
        children: [
          Column(
            children: [
              for (final item in patientMoreItems)
                _MoreMenuRow(
                  label: item.label,
                  icon: item.icon,
                  current: currentRoute == item.route,
                  dividerColor: c.line,
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    onNavigate(item.route);
                  },
                ),
              _MoreMenuRow(
                label: 'Tanca la sessió',
                icon: NsIcon.out,
                current: false,
                dividerColor: null,
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  onSignOut != null ? onSignOut() : showSignOutDialog(context);
                },
              ),
            ],
          ),
        ],
        actions: [
          NsButton(
            'Tanca',
            kind: NsButtonKind.line,
            big: true,
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ],
      ),
    );
  }

  @override
  State<PatientShell> createState() => _PatientShellState();
}

class _PatientShellState extends State<PatientShell> {
  // The page keeps its state when the width moves it between the two frames.
  final _content = GlobalKey();
  final _guard = LeaveGuard();

  String get currentRoute => widget.currentRoute;

  Future<void> _go(BuildContext context, String route) async {
    if (route == currentRoute) return;
    if (!await _guard.mayLeave() || !context.mounted) return;
    Navigator.of(context).pushReplacementNamed(route);
  }

  Future<void> _signOut(BuildContext context) async {
    if (!await _guard.mayLeave() || !context.mounted) return;
    await showSignOutDialog(context);
  }

  static const showSignOutDialog = PatientShell.showSignOutDialog;
  static const showMoreDialog = PatientShell.showMoreDialog;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= NsWidth.sidebar;
    final bottomPadding = math.max(8.0, MediaQuery.paddingOf(context).bottom);

    // Each part of the shell is walked by itself, and the theme button comes
    // last: it is also the last stop of the browser's own order, so Tab leaves
    // the page from it and comes back in at the strip.
    final content = FocusTraversalGroup(
      key: _content,
      policy: WidgetOrderTraversalPolicy(),
      child: Stack(
        children: [
          Positioned.fill(
            child: FocusTraversalGroup(
              child: NsTextSize(
                size: 18,
                child: DefaultTextStyle(
                  style: nsText(18, 400, height: 1.5).copyWith(color: c.ink),
                  child: _LeaveGuardScope(guard: _guard, child: widget.child),
                ),
              ),
            ),
          ),
          Positioned(
            top: wide ? 20 : 8,
            right: wide ? 40 : 12,
            child: const ThemeButton(),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const DemoStrip(),
            Expanded(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FocusTraversalGroup(
                          child: _PatientSidebar(
                            currentRoute: currentRoute,
                            onNavigate: (r) => _go(context, r),
                            onSignOut: () => _signOut(context),
                          ),
                        ),
                        Expanded(child: content),
                      ],
                    )
                  : Column(
                      children: [
                        Expanded(child: content),
                        _PatientBottomBar(
                          currentRoute: currentRoute,
                          bottomPadding: bottomPadding,
                          onNavigate: (r) => _go(context, r),
                          onMore: () => showMoreDialog(
                            context,
                            currentRoute: currentRoute,
                            onNavigate: (r) => _go(context, r),
                            onSignOut: () => _signOut(context),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PatientSidebar extends StatefulWidget {
  const _PatientSidebar({
    required this.currentRoute,
    required this.onNavigate,
    required this.onSignOut,
  });

  final String currentRoute;
  final void Function(String route) onNavigate;
  final VoidCallback onSignOut;

  @override
  State<_PatientSidebar> createState() => _PatientSidebarState();
}

class _PatientSidebarState extends State<_PatientSidebar> {
  final _scroll = ScrollController();
  final _activeEntry = GlobalKey();
  final _footer = GlobalKey();
  Size? _lastSize;
  String? _lastRoute;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _revealCurrentEntry() {
    if (!mounted || !_scroll.hasClients) return;
    final entry = _activeEntry.currentContext?.findRenderObject();
    final footer = _footer.currentContext?.findRenderObject();
    if (entry == null || footer is! RenderBox || !footer.hasSize) return;
    final viewport = RenderAbstractViewport.maybeOf(entry);
    if (viewport == null) return;
    final position = _scroll.position;
    // The prototype reserves 94 px at the foot and 12 px around the target.
    final clearance = math.max(0.0, 106 - footer.size.height);
    final revealEnd = viewport.getOffsetToReveal(entry, 1).offset + clearance;
    final revealStart = viewport.getOffsetToReveal(entry, 0).offset - 12;
    final aligned = position.pixels < revealEnd
        ? revealEnd
        : math.min(position.pixels, revealStart);
    final offset = aligned.clamp(position.minScrollExtent, position.maxScrollExtent);
    if (offset != position.pixels) _scroll.jumpTo(offset);
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    if (_lastSize != size || _lastRoute != widget.currentRoute) {
      _lastSize = size;
      _lastRoute = widget.currentRoute;
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealCurrentEntry());
    }
    final short = size.height <= NsHeight.sidebarShortMax;
    final veryShort = size.height <= NsHeight.shortWideTightMax;
    final padV = (size.height * 0.02).clamp(8.0, 20.0);
    final gap = veryShort ? 2.0 : (size.height * 0.014).clamp(2.0, 14.0);
    final logoGap = veryShort ? 0.0 : (size.height * 0.016).clamp(2.0, 20.0);

    return Semantics(
      label: 'Principal',
      container: true,
      explicitChildNodes: true,
      child: Container(
        width: 116,
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(right: BorderSide(color: c.line)),
        ),
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                controller: _scroll,
                padding: EdgeInsets.fromLTRB(4, padV, 4, gap),
                child: Column(
                  children: [
                    NsPressable(
                      label: 'NeuroSight, inici',
                      radius: NsRadius.m,
                      onPressed: () => widget.onNavigate('/patient'),
                      builder: (context, _) => SizedBox(
                        width: double.infinity,
                        // At least the 44 px of the design's link.
                        height: short ? 44 : 54,
                        child: Padding(
                          padding: EdgeInsets.only(top: short ? 0 : 2),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: NsMark(width: short ? 36 : 48),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: logoGap + gap),
                    for (final (i, item) in patientSidebarItems.indexed) ...[
                      if (i > 0) SizedBox(height: gap),
                      PatientNavTile(
                        key: widget.currentRoute == item.route ? _activeEntry : null,
                        label: item.label,
                        icon: item.icon,
                        current: isPatientNavCurrent(
                          widget.currentRoute,
                          item.route,
                          wide: true,
                        ),
                        wide: true,
                        onPressed: () => widget.onNavigate(item.route),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              key: _footer,
              width: double.infinity,
              decoration: BoxDecoration(
                color: c.surface,
                boxShadow: [BoxShadow(color: c.line, offset: const Offset(0, -1))],
              ),
              padding: EdgeInsets.fromLTRB(4, 6, 4, padV),
              child: PatientNavTile(
                label: 'Tanca la sessió',
                icon: NsIcon.out,
                current: false,
                wide: true,
                onPressed: widget.onSignOut,
                signOut: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PatientBottomBar extends StatelessWidget {
  const _PatientBottomBar({
    required this.currentRoute,
    required this.bottomPadding,
    required this.onNavigate,
    required this.onMore,
  });

  final String currentRoute;
  final double bottomPadding;
  final void Function(String route) onNavigate;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    return Semantics(
      label: 'Principal',
      container: true,
      explicitChildNodes: true,
      child: Container(
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.line)),
        ),
        padding: EdgeInsets.fromLTRB(6, 8, 6, bottomPadding),
        child: Row(
          children: [
            for (final item in patientBottomItems)
              Expanded(
                child: PatientNavTile(
                  label: item.label,
                  icon: item.icon,
                  current: isPatientNavCurrent(
                    currentRoute,
                    item.route,
                    wide: false,
                  ),
                  wide: false,
                  compactBottom: true,
                  onPressed: () => onNavigate(item.route),
                ),
              ),
            Expanded(
              child: PatientNavTile(
                label: 'Més',
                icon: NsIcon.dots,
                current: isMoreMenuCurrent(currentRoute),
                wide: false,
                compactBottom: true,
                onPressed: onMore,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoreMenuRow extends StatelessWidget {
  const _MoreMenuRow({
    required this.label,
    required this.icon,
    required this.current,
    required this.onPressed,
    this.dividerColor,
  });

  final String label;
  final NsIcon icon;
  final bool current;
  final VoidCallback onPressed;
  final Color? dividerColor;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    return NsPressable(
      radius: NsRadius.s,
      onPressed: onPressed,
      current: (on: current, name: label, state: 'pàgina actual'),
      builder: (context, hovered) {
        final labelColor = current ? c.accent : c.ink;
        return Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          decoration: BoxDecoration(
            color: hovered ? c.surface2 : null,
            borderRadius: hovered ? BorderRadius.circular(NsRadius.s) : null,
            border: !hovered && dividerColor != null
                ? Border(bottom: BorderSide(color: dividerColor!))
                : null,
          ),
          child: Row(
            children: [
              NsIconView(icon, size: 28, color: c.accent),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: nsText(16, 600, height: 1.3)
                      .copyWith(color: labelColor),
                ),
              ),
              // A tick where the others point on: not told by colour alone.
              current
                  ? NsIconView(NsIcon.tick, color: c.accent)
                  : NsIconView(NsIcon.chev, color: c.ink2),
            ],
          ),
        );
      },
    );
  }
}
