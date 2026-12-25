import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'platform/platform.dart';
import 'services/session_manager.dart';

/// The few values the whole app depends on. The session and the theme choice
/// are owned by [SessionManager]; this class only passes their changes on.
class AppState extends ChangeNotifier {
  AppState({bool isDark = true, String language = 'ca'})
      : _isDark = isDark,
        _language = language {
    SessionManager.kind.addListener(notifyListeners);
    SessionManager.profile.addListener(notifyListeners);
    SessionManager.themeDark.addListener(_onTheme);
    _stopMotion = onReducedMotionChange(notifyListeners);
  }

  static const _languageKey = 'language';

  /// Reads the saved choices; writes nothing.
  static Future<AppState> load() async {
    String? language;
    try {
      language =
          (await SharedPreferences.getInstance()).getString(_languageKey);
    } catch (_) {}
    return AppState(
      isDark: await SessionManager.getThemeMode() ?? true,
      language: language ?? 'ca',
    );
  }

  bool _isDark;
  String _language;
  late final void Function() _stopMotion;

  bool get isDark => _isDark;
  ThemeMode get themeMode => _isDark ? ThemeMode.dark : ThemeMode.light;

  /// Language of the landing: `ca` or `en`.
  String get language => _language;

  SessionKind get kind => SessionManager.kind.value;
  Map<String, dynamic>? get profile => SessionManager.profile.value;

  Future<void> setDark(bool isDark) => SessionManager.saveThemeMode(isDark);

  Future<void> setLanguage(String language) async {
    _language = language;
    setHtmlLang(language);
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance())
          .setString(_languageKey, language);
    } catch (_) {
      // The choice still holds until the app closes.
    }
  }

  void _onTheme() {
    _isDark = SessionManager.themeDark.value ?? _isDark;
    notifyListeners();
  }

  @override
  void dispose() {
    SessionManager.kind.removeListener(notifyListeners);
    SessionManager.profile.removeListener(notifyListeners);
    SessionManager.themeDark.removeListener(_onTheme);
    _stopMotion();
    super.dispose();
  }
}

/// Gives the [AppState] to the tree and rebuilds its dependants on a change.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  static AppState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()?.notifier;
}
