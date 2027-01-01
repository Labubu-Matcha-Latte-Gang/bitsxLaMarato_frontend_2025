import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/features/screens/landing/landing_scroll.dart';
import 'package:bitsxlamarato_frontend_2025/platform/platform.dart';
import 'package:bitsxlamarato_frontend_2025/qa/qa.dart';
import 'package:bitsxlamarato_frontend_2025/routing/routes.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/motion.dart';
import 'package:bitsxlamarato_frontend_2025/theme/theme.dart';
import 'package:bitsxlamarato_frontend_2025/theme/tokens.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

Future<AppState> startUp() async {
  if (kQa) {
    debugPrint(qaMarker());
  }
  SessionManager.registerSessionExpiredCallback(
    NavigationService.redirectToLogin,
  );

  // Reports and voice pieces of the last run, on a phone. Not awaited.
  unawaited(deleteTempFiles());
  await DemoMode.dropOldToken();
  final demoRole = sessionGet('ns.demo');
  if (demoRole == 'patient' || demoRole == 'doctor') {
    await DemoMode.activate(role: demoRole!);
  } else {
    final restored = await ApiService.restoreSession();
    Map<String, dynamic>? userData = await SessionManager.getUserData();
    // A sign-in that never got its profile: the role is not known yet. An older
    // build left the same without the mark: a type but no email.
    bool pending() => userData?['pending_profile'] == true;
    if (restored &&
        (userData == null ||
            userData['user_type'] == null ||
            (userData['user_type'] == 'unknown' && userData['email'] == null) ||
            pending())) {
      try {
        // The profile does not say whether today's question was answered.
        await ApiService.getAndCacheCurrentUser(
          alreadyRespondedToday:
              userData?['already_responded_today'] as bool?,
        );
        userData = await SessionManager.getUserData();
      } catch (_) {}
    }
    // Removed, not only ignored: leaving a demo reads the stored session again.
    if (pending()) await SessionManager.logout();
    // The profile fallback can expire the session, so check the token again.
    final hasSession =
        restored && ((await SessionManager.getToken())?.isNotEmpty ?? false);
    // A profile left in storage without a session stands for nobody.
    SessionManager.profile.value = hasSession ? userData : null;
    SessionManager.kind.value =
        hasSession ? SessionManager.kindOf(userData) : SessionKind.none;
  }
  return AppState.load();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A screen reader then needs no hidden button first.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();

  final appState = await startUp();
  runApp(MyApp(appState: appState));
}

bool _isCalm(BuildContext? context) =>
    context != null
        ? calm(context)
        : WidgetsBinding.instance.platformDispatcher.accessibilityFeatures
                .disableAnimations ||
            reducedMotion;

class MyApp extends StatefulWidget {
  const MyApp({super.key, required this.appState, this.initialRoute});

  final AppState appState;
  final String? initialRoute;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _observer = NsRouteObserver();

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_keepFocusSeen);
  }

  FocusNode? _focused;

  // Flutter scrolls only the way the traversal goes: after the last control the
  // first one takes the focus and stays above the window.
  void _keepFocusSeen() {
    final node = FocusManager.instance.primaryFocus;
    if (node == _focused) return;
    _focused = node;
    if (FocusManager.instance.highlightMode != FocusHighlightMode.traditional) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = node?.context;
      if (context == null || !context.mounted || !node!.hasPrimaryFocus) return;
      // The landing rests on its places and moves itself.
      if (Scrollable.maybeOf(context)?.widget.physics is LandingPhysics) return;
      // Each does nothing when that edge is already inside.
      for (final policy in [
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ]) {
        Scrollable.ensureVisible(context, alignmentPolicy: policy);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_keepFocusSeen);
    _observer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: widget.appState,
      child: ListenableBuilder(
        listenable: widget.appState,
        builder: (context, _) => MaterialApp(
          title: 'NeuroSight',
          navigatorKey: NavigationService.navigatorKey,
          navigatorObservers: [_observer],
          debugShowCheckedModeBanner: false,
          theme: nsTheme(Brightness.light),
          darkTheme: nsTheme(Brightness.dark),
          themeMode: widget.appState.themeMode,
          initialRoute: widget.initialRoute,
          onGenerateInitialRoutes: (initial) => buildInitialRoutes(
            initial,
            widget.appState,
            calm: _isCalm(context),
          ),
          onGenerateRoute: (settings) => buildRoute(
            settings,
            widget.appState,
            fromPath: _observer.currentPath,
            calm: _isCalm(
                NavigationService.navigatorKey.currentContext ?? context),
          ),
          builder: (context, child) {
            setHtmlCalm(calm(context));
            // The language of the text on screen: only the landing is
            // translated, everything else is Catalan.
            final screen = ValueListenableBuilder<bool?>(
              valueListenable: _observer.landing,
              child: child,
              builder: (context, landing, inner) {
                if (landing != null) {
                  setHtmlLang(landing ? widget.appState.language : 'ca');
                }
                return inner!;
              },
            );
            return ValueListenableBuilder<String>(
              valueListenable: _observer.title,
              child: screen,
              builder: (context, title, inner) => Title(
                color: NsColors.of(context).accent,
                title: title,
                child: inner!,
              ),
            );
          },
        ),
      ),
    );
  }
}
