import '../demo/demo_http_client.dart';
import '../demo/demo_store.dart';
import '../platform/platform.dart';
import 'api_service.dart';
import 'session_manager.dart';

/// Singleton that tracks whether the app is running in demo mode.
/// In demo mode, all API calls are intercepted by [DemoHttpClient]
/// and return in-memory sample data — nothing is sent to the real backend.
class DemoMode {
  DemoMode._();
  static final DemoMode _instance = DemoMode._();
  factory DemoMode() => _instance;

  bool _active = false;
  String _role = 'patient'; // 'patient' or 'doctor'

  static bool get isActive => _instance._active;
  static String get role => _instance._role;

  // Kept only so start-up recognises and clears tokens from older builds.
  static const String fakeToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9'
      '.eyJzdWIiOiJkZW1vQG5ldXJvc2lnaHQuYXBwIiwiZXhwIjoxODkzNDU2MDAwfQ'
      '.demo_signature';

  /// Activates demo mode for [role] ('patient' or 'doctor') in memory and
  /// browser sessionStorage, without touching persistent storage.
  static Future<void> activate({required String role}) async {
    _instance._role = role;
    _instance._active = true;

    final store = DemoStore.instance;
    ApiService.setDemoClient(DemoHttpClient(role: role, store: store));
    sessionSet('ns.demo', role);
    SessionManager.enterDemo(store.currentProfile(role));
  }

  /// Deactivates demo mode and restores any stored real session without calling
  /// [SessionManager.logout] or [ApiService.reset].
  static Future<void> deactivate() async {
    _instance._active = false;
    _instance._role = 'patient';
    ApiService.setDemoClient(null);
    sessionSet('ns.demo', null);
    await SessionManager.leaveDemo();
  }

  /// Removes a stale `.demo_signature` token and its profile left by an older
  /// version, without making network calls or touching preferences.
  static Future<void> dropOldToken() async {
    if (SessionManager.isDemo) return;
    final token = await SessionManager.getToken();
    if (token != null && token.endsWith('.demo_signature')) {
      await SessionManager.logout();
    }
  }
}
