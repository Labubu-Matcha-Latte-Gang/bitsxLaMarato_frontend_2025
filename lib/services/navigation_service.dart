import 'package:flutter/material.dart';

/// Provides a global navigator key so non-UI layers can trigger navigation
/// events (e.g. redirect to login when a session expires).
class NavigationService {
  NavigationService._();

  static const String sessionExpiredMessage =
      'La sessió ha caducat. Torna a iniciar sessió.';

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static String? _pendingMessage;

  /// Reads and clears the one-time message left by [redirectToLogin].
  static String? takeMessage() {
    final message = _pendingMessage;
    _pendingMessage = null;
    return message;
  }

  static void redirectToLogin() {
    _pendingMessage = sessionExpiredMessage;
    final navigator = navigatorKey.currentState;
    if (navigator == null) return;

    navigator.pushNamedAndRemoveUntil('/auth', (route) => false);
  }
}
