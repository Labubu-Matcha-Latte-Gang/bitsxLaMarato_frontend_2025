import '../platform/platform.dart';
import 'api_service.dart';
import 'demo_http_client.dart';
import 'session_manager.dart';

/// Singleton that tracks whether the app is running in demo mode.
/// In demo mode, all API calls are intercepted by [DemoHttpClient]
/// and return hardcoded data — nothing is sent to the real backend.
class DemoMode {
  DemoMode._();
  static final DemoMode _instance = DemoMode._();
  factory DemoMode() => _instance;

  bool _active = false;
  String _role = 'patient'; // 'patient' or 'doctor'

  static bool get isActive => _instance._active;
  static String get role => _instance._role;

  // Fake JWT suffix left by older builds, recognised only so start-up drops it.
  static const String fakeToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9'
      '.eyJzdWIiOiJkZW1vQG5ldXJvc2lnaHQuYXBwIiwiZXhwIjoxODkzNDU2MDAwfQ'
      '.demo_signature';

  /// Activates demo mode for [role] ('patient' or 'doctor') in memory and
  /// browser sessionStorage, without touching persistent storage.
  static Future<void> activate({required String role}) async {
    _instance._role = role;
    _instance._active = true;

    ApiService.setDemoClient(DemoHttpClient());
    sessionSet('ns.demo', role);
    SessionManager.enterDemo(_buildFakeUserData(role));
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

  static Map<String, dynamic> _buildFakeUserData(String role) {
    if (role == 'doctor') {
      return {
        'user_type': 'doctor',
        'already_responded_today': true,
        'email': 'dr.demo@neurosight.app',
        'name': 'Demo',
        'surname': 'Doctor',
        'role': {
          'gender': 'other',
          'patients': [
            'pacient.demo@neurosight.app',
            'maria.garcia@neurosight.app',
            'joan.martinez@neurosight.app',
          ],
          'doctors': [],
        },
      };
    }
    return {
      'user_type': 'patient',
      'already_responded_today': true,
      'email': 'pacient.demo@neurosight.app',
      'name': 'Demo',
      'surname': 'Pacient',
      'role': {
        'ailments': 'Mild cognitive impairment',
        'gender': 'other',
        'age': 45,
        'treatments': 'Cognitive rehabilitation',
        'height_cm': 170.0,
        'weight_kg': 70.0,
        'doctors': ['dr.demo@neurosight.app'],
        'patients': [],
      },
    };
  }
}
