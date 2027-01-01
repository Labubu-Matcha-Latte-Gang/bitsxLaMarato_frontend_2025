// The session changes under work that is under way: a sign-out, another tab
// signing in, the demo. All accounts and tokens are invented.
import 'dart:async';
import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/models/patient_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utils/test_secure_storage.dart';

String token(String account, [int n = 0, int exp = 4102444800]) {
  final claims = base64Url
      .encode(utf8.encode(jsonEncode({'sub': account, 'exp': exp, 'n': n})));
  return 'a.$claims.b';
}

http.Response json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

const profile = {
  'email': 'a@example.test',
  'name': 'A',
  'surname': 'B',
  'role': {'patients': <String>[]},
};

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
    ApiService.reset();
  });
  tearDown(ApiService.reset);

  /// A server whose answer to a path ending in [held] waits for [release].
  var release = Completer<http.Response>();
  var sent = <String>[];
  void serve(String held) {
    release = Completer<http.Response>();
    sent = [];
    ApiService.configure(client: MockClient((request) async {
      sent.add('${request.method} ${request.url.path}');
      if (request.url.path.endsWith(held)) return release.future;
      if (request.url.path.endsWith('/user/login')) {
        return json(
            {'access_token': token('a', 2), 'already_responded_today': true});
      }
      return json(profile);
    }));
  }

  Future<void> arrived() async {
    while (sent.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<void> nothingStored() async {
    expect(await store.read('access_token'), isNull);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    expect(SessionManager.kind.value, SessionKind.none);
    expect(redirects, 0);
  }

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

  test('a profile that arrives after sign-out is not stored', () async {
    await signIn('a');
    serve('/unassign');
    final work = ApiService.unassignPatientsFromDoctor(['p@example.test']);
    final refused = expectLater(work, throwsA(isA<ApiException>()));
    await arrived();
    await SessionManager.logout();
    release.complete(json(profile));
    await refused;
    await nothingStored();
  });

  for (final status in [200, 401]) {
    test('a renewal answered $status after sign-out changes nothing', () async {
      await SessionManager.saveSession(
          accessToken: token('a', 0, 1), userData: {'user_type': 'patient'});
      serve('/user/login');
      final refused =
          expectLater(ApiService.getCurrentUser(), throwsA(isA<ApiException>()));
      await arrived();
      await SessionManager.logout();
      release.complete(json(
          {'access_token': token('a', 2), 'already_responded_today': true},
          status));
      await refused;
      await nothingStored();
      expect(sent, hasLength(1));
    });
  }

  test('two requests that both renew the token both go through', () async {
    await SessionManager.saveSession(
        accessToken: token('a', 0, 1), userData: {'user_type': 'patient'});
    serve('/never');
    await Future.wait(
        [ApiService.getCurrentUser(), ApiService.getCurrentUser()]);
    expect(redirects, 0);
    expect(SessionManager.account, 'a');
  });

  for (final (what, exp) in [('a request', 4102444800), ('a renewal', 1)]) {
    for (final next in ['b', null]) {
      test('$what is not sent once another tab changed the account to $next',
          () async {
        await SessionManager.saveSession(
            accessToken: token('a', 0, exp),
            userData: {'user_type': 'patient'});
        serve('/never');
        await otherTab(next);
        final theirs = await store.read('access_token');
        await expectLater(
            ApiService.getCurrentUser(), throwsA(isA<ApiException>()));
        expect(sent, isEmpty);
        expect(redirects, 1);
        expect(await store.read('access_token'), theirs);
      });
    }
  }

  const registered = {
    'email': 'a@example.test',
    'name': 'A',
    'surname': 'B',
    'access_token': 't',
    'role': {'gender': 'female', 'patients': <String>[]},
  };

  Future<void> demoStores() async {
    expect(await store.read('access_token'), isNull);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    await DemoMode.deactivate();
    expect(SessionManager.kind.value, SessionKind.none);
  }

  Future<Object?> signInRequest() => ApiService.loginUser(
      LoginRequest(email: 'a@example.test', password: 'x'));

  for (final (what, held, send, answer) in [
    (
      'sign-in',
      '/user/login',
      signInRequest,
      json({'access_token': token('a'), 'already_responded_today': false}),
    ),
    ('the profile of a sign-in', '/v1/user', signInRequest, json(profile)),
    (
      'a registration',
      '/user/doctor',
      () => ApiService.registerDoctor(DoctorRegistrationRequest(
            name: 'A',
            surname: 'B',
            email: 'a@example.test',
            password: 'x',
            gender: 'female',
            patients: const [],
          )),
      json(registered, 201),
    ),
  ]) {
    test('a demo opened while $what is on its way keeps nothing of it',
        () async {
      addTearDown(DemoMode.deactivate);
      serve(held);
      final refused = expectLater(send(), throwsA(isA<ApiException>()));
      while (!sent.any((request) => request.endsWith(held))) {
        await Future<void>.delayed(Duration.zero);
      }
      await DemoMode.activate(role: 'doctor');
      final demo = SessionManager.profile.value;
      release.complete(answer);
      await refused;
      expect(SessionManager.profile.value, demo);
      expect(SessionManager.kind.value, SessionKind.demoDoctor);
      await demoStores();
    });
  }

  test('an expiry found late does not end a demo', () async {
    addTearDown(DemoMode.deactivate);
    await DemoMode.activate(role: 'patient');
    await SessionManager.handleExpiredSession();
    expect(SessionManager.isDemo, isTrue);
    expect(redirects, 0);
  });

  test('a signed-out tab neither uses nor ends what another tab stored',
      () async {
    serve('/never');
    await store.write('access_token', token('b', 0, 1));
    final theirs = await store.read('access_token');
    await expectLater(
        ApiService.getCurrentUser(), throwsA(isA<ApiException>()));
    expect(sent, isEmpty);
    expect(await store.read('access_token'), theirs);
  });
}
