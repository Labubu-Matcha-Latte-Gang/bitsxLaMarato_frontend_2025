import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/main.dart';
import 'package:bitsxlamarato_frontend_2025/models/patient_models.dart';
import 'package:bitsxlamarato_frontend_2025/routing/routes.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utils/test_secure_storage.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

Map<String, dynamic> _profilePayload(Map<String, dynamic> role) => {
      'email': 'prova@example.com',
      'name': 'Prova',
      'surname': 'Inventada',
      'role': role,
    };

void _expectGuard(SessionKind kind) {
  final isDoctor = kind == SessionKind.doctor;
  final isPatient = kind == SessionKind.patient;
  expect(
    resolveRoute('/patient', kind, respondedToday: false),
    isPatient ? '/patient' : '/auth',
  );
  expect(
    resolveRoute('/activities', kind, respondedToday: false),
    isPatient ? '/activities' : '/auth',
  );
  expect(
    resolveRoute('/qr', kind, respondedToday: false),
    isPatient ? '/qr' : '/auth',
  );
  expect(
    resolveRoute('/doctor', kind, respondedToday: false),
    isDoctor ? '/doctor' : '/auth',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    SessionManager.kind.value = SessionKind.none;
    SessionManager.profile.value = null;
    SessionManager.themeDark.value = null;
    ApiService.reset();
  });

  tearDown(ApiService.reset);

  test('startUp handles every stored type and profile fallback', () async {
    Future<AppState> runStartUp({
      required bool hasToken,
      Map<String, dynamic>? storedUser,
      required bool respondedToday,
      required Future<http.Response> Function(http.Request) onUserGet,
    }) async {
      SharedPreferences.setMockInitialValues(
        storedUser == null ? {} : {'user_data': jsonEncode(storedUser)},
      );
      final store = InMemorySecureStore();
      if (hasToken) await store.write('access_token', 'tok');
      SessionManager.configure(secureStore: store);
      SessionManager.kind.value = SessionKind.none;
      SessionManager.profile.value = null;
      var loginCalls = 0;
      ApiService.configure(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/user/login')) {
            loginCalls++;
            if (loginCalls > 1) return _json({'message': 'expired'}, 401);
            return _json({
              'access_token': 'fresh',
              'already_responded_today': respondedToday,
            });
          }
          return onUserGet(request);
        }),
      );
      return startUp();
    }

    for (final responded in [false, true]) {
      final patientHome = responded ? '/activities' : '/patient';

      final cases = <({
        String name,
        bool hasToken,
        Map<String, dynamic>? stored,
        Future<http.Response> Function(http.Request) onUser,
        SessionKind kind,
        String home,
      })>[
        (
          name: 'doctor',
          hasToken: true,
          stored: {'user_type': 'doctor'},
          onUser: (_) async => _json({}, 500),
          kind: SessionKind.doctor,
          home: '/doctor',
        ),
        (
          name: 'patient',
          hasToken: true,
          stored: {'user_type': 'patient'},
          onUser: (_) async => _json({}, 500),
          kind: SessionKind.patient,
          home: patientHome,
        ),
        (
          name: 'unknown',
          hasToken: true,
          stored: {'user_type': 'unknown'},
          onUser: (_) async => _json({}, 500),
          kind: SessionKind.patient,
          home: patientHome,
        ),
        (
          name: 'admin',
          hasToken: true,
          stored: {'user_type': 'admin'},
          onUser: (_) async => _json({}, 500),
          kind: SessionKind.patient,
          home: patientHome,
        ),
        (
          name: 'missing + 500',
          hasToken: true,
          stored: {'name': 'Prova'},
          onUser: (_) async => _json({'message': 'err'}, 500),
          kind: SessionKind.patient,
          home: patientHome,
        ),
        (
          name: 'missing + doctor profile',
          hasToken: true,
          stored: {'name': 'Prova'},
          onUser: (_) async =>
              _json(_profilePayload({'role_type': 'doctor'})),
          kind: SessionKind.doctor,
          home: '/doctor',
        ),
        (
          name: 'missing + 401 ends session',
          hasToken: true,
          stored: {'name': 'Prova'},
          onUser: (_) async => _json({'message': 'expired'}, 401),
          kind: SessionKind.none,
          home: '/',
        ),
        (
          name: 'no token with old profile',
          hasToken: false,
          stored: {'user_type': 'doctor'},
          onUser: (_) async => _json({}, 500),
          kind: SessionKind.none,
          home: '/',
        ),
      ];

      for (final c in cases) {
        final appState = await runStartUp(
          hasToken: c.hasToken,
          storedUser: c.stored,
          respondedToday: responded,
          onUserGet: c.onUser,
        );
        addTearDown(appState.dispose);
        expect(appState.kind, c.kind, reason: '${c.name} responded=$responded');
        expect(
          homeRoute(
            appState.kind,
            respondedToday:
                appState.profile?['already_responded_today'] == true,
          ),
          c.home,
          reason: '${c.name} responded=$responded',
        );
        _expectGuard(appState.kind);
      }
    }
  });

  test('loginUser sets the expected kind and home for every role_type',
      () async {
    for (final responded in [false, true]) {
      final patientHome = responded ? '/activities' : '/patient';
      for (final (role, expectedKind, expectedHome) in [
        ({'role_type': 'doctor'}, SessionKind.doctor, '/doctor'),
        ({'role_type': 'patient'}, SessionKind.patient, patientHome),
        ({'role_type': 'admin'}, SessionKind.patient, patientHome),
        (<String, dynamic>{}, SessionKind.patient, patientHome),
      ]) {
        SharedPreferences.setMockInitialValues({});
        SessionManager.configure(secureStore: InMemorySecureStore());
        SessionManager.kind.value = SessionKind.none;
        SessionManager.profile.value = null;
        ApiService.configure(
          client: MockClient((request) async {
            if (request.url.path.endsWith('/user/login')) {
              return _json({
                'access_token': 'tok',
                'already_responded_today': responded,
              });
            }
            return _json(_profilePayload(role));
          }),
        );

        final res = await ApiService.loginUser(
          LoginRequest(email: 'prova@example.com', password: 'x'),
        );
        final kind = SessionManager.kind.value;
        expect(kind, expectedKind, reason: '$role responded=$responded');
        expect(
          homeRoute(kind, respondedToday: res.alreadyRespondedToday),
          expectedHome,
          reason: '$role responded=$responded',
        );
        _expectGuard(kind);
      }
    }
  });

  test('start after an unfinished sign-in keeps the daily answer', () async {
    SharedPreferences.setMockInitialValues({
      'user_data': jsonEncode({
        'user_type': 'unknown',
        'pending_profile': true,
        'already_responded_today': true,
      }),
    });
    final store = InMemorySecureStore();
    await store.write('access_token', 'tok');
    SessionManager.configure(secureStore: store);
    ApiService.configure(
      client: MockClient((request) async =>
          request.url.path.endsWith('/user/login')
              ? _json(
                  {'access_token': 'fresh', 'already_responded_today': true})
              : _json(_profilePayload({'role_type': 'patient'}))),
    );
    final state = await startUp();
    addTearDown(state.dispose);
    expect(state.profile?['already_responded_today'], isTrue);
  });
}
