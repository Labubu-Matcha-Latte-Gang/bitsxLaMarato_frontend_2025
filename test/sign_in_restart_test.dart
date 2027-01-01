// A sign-in whose profile request does not get through, and the start after it:
// the account's own home or the sign-in page, never the other role's home.
import 'dart:async';
import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/main.dart';
import 'package:bitsxlamarato_frontend_2025/models/patient_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utils/test_secure_storage.dart';

http.Response _json(Object body) => http.Response(jsonEncode(body), 200);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    SessionManager.kind.value = SessionKind.none;
    SessionManager.profile.value = null;
    ApiService.reset();
  });
  tearDown(ApiService.reset);

  /// The server, whose profile request does what [profile] does.
  void serve(Future<http.Response> Function() profile) {
    ApiService.configure(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/user/login')) {
          return _json(
              {'access_token': 't', 'already_responded_today': false});
        }
        return profile();
      }),
    );
  }

  Future<void> signIn() => ApiService.loginUser(
      LoginRequest(email: 'a@example.test', password: 'x'));

  Future<http.Response> down() async => throw http.ClientException('down');

  // Left in storage by a build that did not mark it.
  for (final (role, home) in [
    ('patient', SessionKind.patient),
    ('doctor', SessionKind.doctor),
  ]) {
    test('a $role with an unmarked placeholder is asked for the profile',
        () async {
      await SessionManager.saveSession(
        accessToken: 't',
        userData: {'user_type': 'unknown'},
      );
      serve(() async => _json({
            'email': 'a@example.test',
            'name': 'A',
            'surname': 'B',
            'role': {'role_type': role},
          }));
      final state = await startUp();
      addTearDown(state.dispose);
      expect(state.kind, home);
    });
  }

  for (final (role, home) in [
    ('patient', SessionKind.patient),
    ('doctor', SessionKind.doctor),
  ]) {
    Future<http.Response> answer() async => _json({
          'email': 'a@example.test',
          'name': 'A',
          'surname': 'B',
          'role': {'role_type': role},
        });

    for (final (later, profile) in [
      ('answers', answer),
      ('is still down', down),
    ]) {
      test('a $role whose sign-in failed starts signed out (server $later)',
          () async {
        serve(down);
        await expectLater(signIn(), throwsA(isA<ApiException>()));
        expect(SessionManager.kind.value, SessionKind.none);
        expect(await SessionManager.getToken(), isNull);

        serve(profile);
        final state = await startUp();
        addTearDown(state.dispose);
        expect(state.kind, SessionKind.none);
      });
    }

    // The page is closed while the profile is still on its way.
    for (final (later, profile, expected) in [
      ('answers', answer, home),
      ('is down', down, SessionKind.none),
    ]) {
      test('a $role who left during sign-in, then the server $later', () async {
        final never = Completer<http.Response>();
        serve(() => never.future);
        unawaited(signIn());
        while (await SessionManager.getUserData() == null) {
          await Future<void>.delayed(Duration.zero);
        }

        serve(profile);
        final state = await startUp();
        addTearDown(state.dispose);
        expect(state.kind, expected);

        // A demo in between must not bring the unknown account back.
        await DemoMode.activate(role: 'patient');
        await DemoMode.deactivate();
        expect(SessionManager.kind.value, expected);
      });
    }
  }

  test('leaving a demo does not give a role to a sign-in without its profile',
      () async {
    await SessionManager.saveSession(
      accessToken: 't',
      userData: {'user_type': 'unknown', 'pending_profile': true},
    );
    // A start inside a demo leaves the stored session as it is.
    await DemoMode.activate(role: 'patient');
    await DemoMode.deactivate();
    expect(SessionManager.kind.value, SessionKind.none);
    expect(SessionManager.account, isNull);
    // Kept: another tab may be signing in.
    expect(await SessionManager.getUserData(), isNotNull);
  });
}
