import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/models/patient_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:bitsxlamarato_frontend_2025/theme/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utils/test_secure_storage.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

Map<String, dynamic> _account(Map<String, dynamic> role) => {
      'access_token': 'token',
      'email': 'prova@example.com',
      'name': 'Prova',
      'surname': 'Inventada',
      'role': role,
    };

const _patientRole = {'gender': 'other', 'age': 70, 'doctors': <String>[]};
const _doctorRole = {'gender': 'other', 'patients': <String>[]};

void _answer(Future<http.Response> Function(http.Request) handler) =>
    ApiService.configure(client: MockClient(handler));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppState state;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    SessionManager.kind.value = SessionKind.none;
    SessionManager.profile.value = null;
    SessionManager.themeDark.value = null;
    ApiService.reset();
    state = AppState();
  });

  tearDown(() {
    state.dispose();
    ApiService.reset();
  });

  test('theme and language survive a restart', () async {
    final first = await AppState.load();
    expect(first.themeMode, ThemeMode.dark);
    expect(first.language, 'ca');
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);

    await first.setDark(false);
    await first.setLanguage('en');
    first.dispose();
    SessionManager.themeDark.value = null;

    final second = await AppState.load();
    expect(second.themeMode, ThemeMode.light);
    expect(second.language, 'en');
    second.dispose();
  });

  test('a theme saved by an old screen reaches the app', () async {
    await SessionManager.saveThemeMode(false);

    expect(state.isDark, isFalse);
  });

  test('sign-in gives the kind at once, sign-out takes it away', () async {
    _answer((request) async => request.url.path.endsWith('/user/login')
        ? _json({'access_token': 'token', 'already_responded_today': true})
        : _json(_account(_doctorRole)));
    var changes = 0;
    state.addListener(() => changes++);

    await ApiService.loginUser(
        LoginRequest(email: 'prova@example.com', password: 'x'));

    expect(state.kind, SessionKind.doctor);
    expect(state.profile?['name'], 'Prova');
    expect(changes, greaterThan(0));

    await SessionManager.logout();

    expect(state.kind, SessionKind.none);
    expect(state.profile, isNull);
  });

  test('patient registration gives the kind at once', () async {
    _answer((_) async => _json(_account(_patientRole), 201));

    await ApiService.registerPatient(PatientRegistrationRequest(
      name: 'Prova',
      surname: 'Inventada',
      email: 'prova@example.com',
      password: 'x',
      gender: 'other',
      age: 70,
      heightCm: 170,
      weightKg: 70,
    ));

    expect(state.kind, SessionKind.patient);
  });

  test('doctor registration gives the kind at once', () async {
    _answer((_) async => _json(_account(_doctorRole), 201));

    await ApiService.registerDoctor(DoctorRegistrationRequest(
      name: 'Prova',
      surname: 'Inventada',
      email: 'prova@example.com',
      password: 'x',
      gender: 'other',
    ));

    expect(state.kind, SessionKind.doctor);
  });

  test('a profile change with the same kind is passed on', () async {
    await SessionManager.saveUserData({'user_type': 'doctor', 'name': 'A'});
    var changes = 0;
    state.addListener(() => changes++);

    await SessionManager.saveUserData({'user_type': 'doctor', 'name': 'B'});

    expect(changes, 1);
    expect(state.profile?['name'], 'B');
  });

  test('a profile without a type leaves a known kind', () async {
    await SessionManager.saveUserData({'user_type': 'doctor'});
    await SessionManager.saveUserData({'name': 'Prova'});
    expect(state.kind, SessionKind.doctor);

    await SessionManager.saveUserData({'user_type': 'unknown'});
    expect(state.kind, SessionKind.patient);

    SessionManager.kind.value = SessionKind.none;
    await SessionManager.saveUserData({'name': 'Prova'});
    expect(state.kind, SessionKind.patient);
  });

  test('clearSession ends the session', () async {
    await SessionManager.saveUserData({'user_type': 'patient'});

    await SessionManager.clearSession();

    expect(state.kind, SessionKind.none);
  });

  test('an expired session ends the kind at once', () async {
    await SessionManager.saveToken('token');
    await SessionManager.saveUserData({'user_type': 'patient'});
    _answer((_) async => _json({'message': 'caducada'}, 401));

    await expectLater(
        ApiService.getCurrentUser(), throwsA(isA<ApiException>()));

    expect(state.kind, SessionKind.none);
  });

  testWidgets('calm follows the setting of the system', (tester) async {
    for (final disabled in [false, true]) {
      late bool result;
      await tester.pumpWidget(MediaQuery(
        data: MediaQueryData(disableAnimations: disabled),
        child: Builder(builder: (context) {
          result = calm(context);
          return const SizedBox();
        }),
      ));
      expect(result, disabled);
    }
  });
}
