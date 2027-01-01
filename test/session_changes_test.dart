// The session changes under work that is under way: a sign-out, another tab
// signing in, the demo. All accounts and tokens are invented.
import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utils/test_secure_storage.dart';

String token(String account, [int n = 0]) {
  final claims = base64Url.encode(
      utf8.encode(jsonEncode({'sub': account, 'exp': 4102444800, 'n': n})));
  return 'a.$claims.b';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late InMemorySecureStore store;
  var redirects = 0;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store = InMemorySecureStore();
    SessionManager.configure(secureStore: store);
    SessionManager.registerSessionExpiredCallback(() => redirects++);
    SessionManager.kind.value = SessionKind.none;
    SessionManager.profile.value = null;
    redirects = 0;
  });

  Future<void> signIn(String account) => SessionManager.saveSession(
      accessToken: token(account), userData: {'user_type': 'patient'});

  /// What another tab does: only the shared storage changes.
  Future<void> otherTab(String? account) => account == null
      ? store.delete('access_token')
      : store.write('access_token', token(account, 1));

  test('a sign-out here ends the account without a redirect', () async {
    await signIn('a');
    final account = SessionManager.account;
    expect(account, 'a');
    expect(await SessionManager.stillSignedInAs(account), isTrue);
    await SessionManager.logout();
    expect(await SessionManager.stillSignedInAs(account), isFalse);
    expect(redirects, 0);
  });

  test('a renewed token is the same account', () async {
    await signIn('a');
    await otherTab('a');
    expect(await SessionManager.stillSignedInAs('a'), isTrue);
  });

  for (final next in ['b', null]) {
    test('another tab changing the account to $next leads to sign-in',
        () async {
      await signIn('a');
      await otherTab(next);
      final theirs = await store.read('access_token');
      expect(await SessionManager.stillSignedInAs('a'), isFalse);
      expect(redirects, 1);
      expect(SessionManager.kind.value, SessionKind.none);
      expect(await store.read('access_token'), theirs);
    });
  }
}
