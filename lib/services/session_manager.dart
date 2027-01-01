import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../platform/platform.dart' as platform;

typedef SessionExpiredCallback = void Function();

/// Who is using the app.
enum SessionKind { none, patient, doctor, demoPatient, demoDoctor }

abstract class SecureKeyValueStore {
  Future<void> write(String key, String value);
  Future<String?> read(String key);
  Future<void> delete(String key);
  Future<void> deleteAll(Iterable<String> keys);
}

class FlutterSecureStorageAdapter implements SecureKeyValueStore {
  FlutterSecureStorageAdapter()
      : _storage = const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
        );

  final FlutterSecureStorage _storage;

  @override
  Future<void> delete(String key) => _storage.delete(key: key);

  @override
  Future<void> deleteAll(Iterable<String> keys) async {
    for (final key in keys) {
      await _storage.delete(key: key);
    }
  }

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
}

class SessionManager {
  static const String _tokenKey = 'access_token';
  static const String _refreshTokenKey = 'refresh_token';
  static const String _tokenExpiryKey = 'access_token_expiry';
  static const String _userDataKey = 'user_data';
  static const String _themeModeKey = 'theme_mode';

  /// The one source of the session kind. Right as soon as the call that changes
  /// the session returns. Only this class and `main()` write it.
  static final ValueNotifier<SessionKind> kind =
      ValueNotifier(SessionKind.none);

  /// The last profile saved for the session, null without one.
  static final ValueNotifier<Map<String, dynamic>?> profile =
      ValueNotifier(null);

  /// The theme chosen since start-up, null before the first choice.
  static final ValueNotifier<bool?> themeDark = ValueNotifier(null);

  static Map<String, dynamic>? _demoProfile;

  static String? _account;

  /// The account this tab is signed in as: the subject of its token, '' for a
  /// token without one, null signed out. Kept in memory, as the other tabs
  /// share the storage and may change it at any time.
  static String? get account => isDemo ? 'demo' : _account;

  static String? _accountOf(String? token) =>
      token == null || token.isEmpty ? null : subjectOf(token) ?? '';

  /// Takes the stored session as this tab's own.
  static Future<void> adoptAccount() async {
    if (!isDemo) _account = _accountOf(await getToken());
  }

  /// Whether this tab and the storage still hold [account] (read from
  /// [account] when the work began). Ask before sending or storing for it. A
  /// change made by another tab signs this one out and leads to sign-in.
  static Future<bool> stillSignedInAs(String? account) async {
    if (account == null || account != SessionManager.account) return false;
    if (isDemo) return true;
    final stored = _accountOf(await getToken());
    // Changed by this tab while reading: nothing to tell.
    if (account != SessionManager.account) return false;
    if (stored == account) return true;
    // The stored session is the other tab's now: it stays.
    _account = null;
    _clearKind();
    _onSessionExpired?.call();
    return false;
  }

  /// Whether the in-memory demo layer is currently active.
  static bool get isDemo => _demoProfile != null;

  /// Activates the in-memory demo layer without touching persistent storage.
  static void enterDemo(Map<String, dynamic> userData) {
    _demoProfile = Map<String, dynamic>.from(userData);
    profile.value = Map<String, dynamic>.from(_demoProfile!);
    kind.value = _demoProfile?['user_type'] == 'doctor'
        ? SessionKind.demoDoctor
        : SessionKind.demoPatient;
  }

  /// Drops the in-memory demo layer and restores [kind] and [profile] from
  /// the stored real session if one exists.
  static Future<void> leaveDemo() async {
    _demoProfile = null;
    final token = await getToken();
    final stored = await getUserData();
    // A sign-in that never got its profile has no known role: a start asks.
    if (token != null &&
        token.isNotEmpty &&
        stored?['pending_profile'] != true) {
      _account = _accountOf(token);
      profile.value = stored;
      kind.value = kindOf(stored);
    } else {
      _account = null;
      _clearKind();
    }
  }

  /// The kind a stored profile stands for. Any signed-in type other than
  /// `doctor` counts as a patient, matching the existing screens.
  static SessionKind kindOf(Map<String, dynamic>? userData) =>
      userData?['user_type'] == 'doctor'
          ? SessionKind.doctor
          : SessionKind.patient;

  static void _clearKind() {
    profile.value = null;
    kind.value = SessionKind.none;
  }

  static SecureKeyValueStore? _secureStoreOverride;
  static SessionExpiredCallback? _onSessionExpired;

  static void configure({SecureKeyValueStore? secureStore}) {
    _secureStoreOverride = secureStore;
    _account = null;
  }

  static SecureKeyValueStore get _secureStore =>
      _secureStoreOverride ?? FlutterSecureStorageAdapter();

  static void registerSessionExpiredCallback(SessionExpiredCallback callback) {
    _onSessionExpired = callback;
  }

  static Future<bool> saveSession({
    required String accessToken,
    String? refreshToken,
    Map<String, dynamic>? userData,
  }) async {
    if (isDemo) {
      if (userData != null) {
        _demoProfile = Map<String, dynamic>.from(userData);
        profile.value = Map<String, dynamic>.from(_demoProfile!);
      }
      return true;
    }

    final tokenSaved = await saveToken(accessToken);
    if (!tokenSaved) {
      return false;
    }

    final refreshSaved = await saveRefreshToken(refreshToken);
    if (!refreshSaved) {
      return false;
    }

    if (userData != null) {
      final userSaved = await saveUserData(userData);
      if (!userSaved) {
        await logout();
        return false;
      }
    }

    return true;
  }

  static Future<bool> saveToken(String token) async {
    if (isDemo) return true;
    try {
      // Before the write: a sign-out made during it must win.
      _account = _accountOf(token);
      await _secureStore.write(_tokenKey, token);
      await _persistExpiryFromToken(token);
      return true;
    } catch (e) {
      print('Error saving token: $e');
      return false;
    }
  }

  static Future<bool> saveRefreshToken(String? token) async {
    if (isDemo) return true;
    try {
      if (token == null || token.isEmpty) {
        await _secureStore.delete(_refreshTokenKey);
        return true;
      }
      await _secureStore.write(_refreshTokenKey, token);
      return true;
    } catch (e) {
      print('Error saving refresh token: $e');
      return false;
    }
  }

  static Future<String?> getToken() async {
    if (isDemo) return 'demo';
    try {
      return _secureStore.read(_tokenKey);
    } catch (e) {
      print('Error getting token: $e');
      return null;
    }
  }

  static Future<String?> getRefreshToken() async {
    if (isDemo) return 'demo';
    try {
      return _secureStore.read(_refreshTokenKey);
    } catch (e) {
      print('Error getting refresh token: $e');
      return null;
    }
  }

  static Future<bool> isLoggedIn() async {
    final token = await getToken();
    if (token == null || token.isEmpty) return false;
    return !isTokenExpired(token);
  }

  static Future<bool> saveUserData(Map<String, dynamic> userData) async {
    if (isDemo) {
      _demoProfile = Map<String, dynamic>.from(userData);
      profile.value = Map<String, dynamic>.from(_demoProfile!);
      return true;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setString(_userDataKey, json.encode(userData));
      if (saved) {
        profile.value = userData;
        if (userData['user_type'] != null || kind.value == SessionKind.none) {
          kind.value = kindOf(userData);
        }
      }
      return saved;
    } catch (e) {
      print('Error saving user data: $e');
      return false;
    }
  }

  static Future<Map<String, dynamic>?> getUserData() async {
    if (isDemo) return Map<String, dynamic>.from(_demoProfile!);
    try {
      final prefs = await SharedPreferences.getInstance();
      final userDataString = prefs.getString(_userDataKey);
      if (userDataString != null) {
        return json.decode(userDataString) as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      print('Error getting user data: $e');
      return null;
    }
  }

  static Future<bool> saveThemeMode(bool isDarkMode) async {
    themeDark.value = isDarkMode;
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setBool(_themeModeKey, isDarkMode);
    } catch (e) {
      print('Error saving theme mode: $e');
      return false;
    }
  }

  static Future<bool?> getThemeMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_themeModeKey);
    } catch (e) {
      print('Error getting theme mode: $e');
      return null;
    }
  }

  static Future<bool> logout() async {
    if (isDemo) {
      await leaveDemo();
      return true;
    }
    _account = null;
    try {
      await _deleteStored();
      return true;
    } catch (e) {
      print('Error during logout: $e');
      return false;
    } finally {
      _clearKind();
    }
  }

  static Future<void> _deleteStored() async {
    final prefs = await SharedPreferences.getInstance();
    await _secureStore
        .deleteAll({_tokenKey, _refreshTokenKey, _tokenExpiryKey});
    await prefs.remove(_userDataKey);
    // Not awaited: signing out does not wait for the disk.
    unawaited(platform.deleteTempFiles());
  }

  /// Takes back what a sign-in that did not finish stored for [token]'s
  /// account. Unlike [logout] it does so in a demo too, and leaves the demo.
  static Future<void> dropSignIn(String token) async {
    final stored = _accountOf(await _secureStore.read(_tokenKey));
    if (stored != _accountOf(token)) return;
    if (!isDemo) {
      await logout();
      return;
    }
    _account = null;
    await _deleteStored();
  }

  static Future<bool> clearSession() async {
    if (isDemo) {
      await leaveDemo();
      return true;
    }
    _account = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await _secureStore
          .deleteAll({_tokenKey, _refreshTokenKey, _tokenExpiryKey});
      return await prefs.clear();
    } catch (e) {
      print('Error clearing session: $e');
      return false;
    } finally {
      _clearKind();
    }
  }

  static Future<void> handleExpiredSession() async {
    // A demo has no session that could expire.
    if (isDemo) return;
    await logout();
    _onSessionExpired?.call();
  }

  static Future<DateTime?> getAccessTokenExpiry() async {
    if (isDemo) return null;
    try {
      final raw = await _secureStore.read(_tokenExpiryKey);
      if (raw == null) return null;
      return DateTime.tryParse(raw);
    } catch (e) {
      print('Error reading token expiry: $e');
      return null;
    }
  }

  static bool isTokenExpired(
    String token, {
    Duration tolerance = const Duration(minutes: 1),
  }) {
    final expiry = _extractExpiry(token);
    if (expiry == null) return false;
    final now = DateTime.now().toUtc();
    return now.isAfter(expiry.subtract(tolerance));
  }

  static Future<bool> isStoredTokenExpired({
    Duration tolerance = const Duration(minutes: 1),
  }) async {
    final token = await getToken();
    if (token == null) return true;
    return isTokenExpired(token, tolerance: tolerance);
  }

  /// The account [token] belongs to (its `sub` claim). It stays when the token
  /// is refreshed. Null for a token without one, the demo's included.
  static String? subjectOf(String? token) {
    try {
      final payload = base64Url.normalize(token!.split('.')[1]);
      final claims = json.decode(utf8.decode(base64Url.decode(payload)));
      return (claims as Map)['sub']?.toString();
    } catch (_) {
      return null;
    }
  }

  static Future<void> _persistExpiryFromToken(String token) async {
    try {
      final expiry = _extractExpiry(token);
      if (expiry == null) {
        await _secureStore.delete(_tokenExpiryKey);
      } else {
        await _secureStore.write(
          _tokenExpiryKey,
          expiry.toIso8601String(),
        );
      }
    } catch (e) {
      print('Error saving token expiry: $e');
    }
  }

  static DateTime? _extractExpiry(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final normalized = base64Url.normalize(parts[1]);
      final payload = json.decode(
        utf8.decode(base64Url.decode(normalized)),
      ) as Map<String, dynamic>;
      final exp = payload['exp'];
      if (exp is int) {
        return DateTime.fromMillisecondsSinceEpoch(exp * 1000, isUtc: true);
      } else if (exp is double) {
        return DateTime.fromMillisecondsSinceEpoch(
          (exp * 1000).round(),
          isUtc: true,
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
