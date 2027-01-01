import 'dart:async';
import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/main.dart';
import 'package:bitsxlamarato_frontend_2025/models/patient_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/navigation_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/test_secure_storage.dart';

const _realUser = <String, dynamic>{
  'name': 'Dra.',
  'surname': 'Real',
  'email': 'real.doc@exemple.test',
  'user_type': 'doctor',
  'role': {
    'gender': 'female',
    'patients': ['pat1@exemple.test'],
    'doctors': <String>[],
  },
};

Map<String, dynamic> _doctorPayload({
  String email = 'updated@exemple.test',
  String name = 'Updated',
  List<String> patients = const ['pat1@exemple.test'],
}) =>
    {
      'email': email,
      'name': name,
      'surname': 'Doc',
      'role': {
        'gender': 'other',
        'patients': patients,
      },
    };

Map<String, dynamic> _patientPayload({String email = 'pat@exemple.test'}) => {
      'email': email,
      'name': 'Pacient',
      'surname': 'Prova',
      'role': {
        'gender': 'other',
        'age': 65,
        'doctors': <String>[],
      },
    };

String _expiredJwt() {
  final header = base64Url
      .encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'))
      .replaceAll('=', '');
  final payload = base64Url
      .encode(utf8.encode('{"sub":"real.doc@exemple.test","exp":1577836800}'))
      .replaceAll('=', '');
  return '$header.$payload.sig';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late InMemorySecureStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = InMemorySecureStore();
    SessionManager.configure(secureStore: store);
    SessionManager.kind.value = SessionKind.none;
    SessionManager.profile.value = null;
    SessionManager.themeDark.value = null;
    ApiService.reset(closeExistingClient: true);
    await DemoMode.deactivate();
  });

  tearDown(() async {
    await DemoMode.deactivate();
    ApiService.reset(closeExistingClient: true);
  });

  Future<String> seedRealDoctor({String token = 'real-token'}) async {
    await SessionManager.saveSession(
      accessToken: token,
      refreshToken: 'real-refresh',
      userData: _realUser,
    );
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('user_data')!;
  }

  test(
      'request started before leaving the demo stays on the demo client and throws ApiException',
      () async {
    await seedRealDoctor();
    final realRequests = <http.Request>[];
    ApiService.configure(
      client: MockClient((request) async {
        realRequests.add(request);
        return http.Response(jsonEncode(_doctorPayload()), 200);
      }),
    );

    await DemoMode.activate(role: 'doctor');
    final demoStarted = Completer<void>();
    final demoAnswer = Completer<http.Response>();
    final seenAuthHeaders = <String?>[];
    ApiService.setDemoClient(
      MockClient((request) {
        seenAuthHeaders.add(request.headers['Authorization']);
        if (!demoStarted.isCompleted) demoStarted.complete();
        return demoAnswer.future;
      }),
    );

    final pending = ApiService.getCurrentUser();
    await demoStarted.future;
    await DemoMode.deactivate();
    demoAnswer.complete(http.Response(jsonEncode(_doctorPayload()), 200));

    await expectLater(pending, throwsA(isA<ApiException>()));
    expect(seenAuthHeaders, ['Bearer demo']);
    expect(realRequests, isEmpty);
  });

  test(
      'late demo assignPatientsToDoctor leaves stored user_data unchanged letter by letter',
      () async {
    final storedBefore = await seedRealDoctor();
    final realRequests = <http.Request>[];
    ApiService.configure(
      client: MockClient((request) async {
        realRequests.add(request);
        return http.Response(jsonEncode(_doctorPayload()), 200);
      }),
    );

    await DemoMode.activate(role: 'doctor');
    final demoStarted = Completer<void>();
    final demoAnswer = Completer<http.Response>();
    ApiService.setDemoClient(
      MockClient((request) {
        if (!demoStarted.isCompleted) demoStarted.complete();
        return demoAnswer.future;
      }),
    );

    final pending = ApiService.assignPatientsToDoctor(['nou@exemple.test']);
    await demoStarted.future;
    await DemoMode.deactivate();
    demoAnswer.complete(
      http.Response(jsonEncode(_doctorPayload(name: 'LateDemoAssign')), 200),
    );

    await expectLater(pending, throwsA(isA<ApiException>()));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_data'), storedBefore);
    expect(SessionManager.kind.value, SessionKind.doctor);
    expect(realRequests, isEmpty);
  });

  test(
      'late demo unassignPatientsFromDoctor leaves stored user_data unchanged letter by letter',
      () async {
    final storedBefore = await seedRealDoctor();
    final realRequests = <http.Request>[];
    ApiService.configure(
      client: MockClient((request) async {
        realRequests.add(request);
        return http.Response(jsonEncode(_doctorPayload()), 200);
      }),
    );

    await DemoMode.activate(role: 'doctor');
    final demoStarted = Completer<void>();
    final demoAnswer = Completer<http.Response>();
    ApiService.setDemoClient(
      MockClient((request) {
        if (!demoStarted.isCompleted) demoStarted.complete();
        return demoAnswer.future;
      }),
    );

    final pending = ApiService.unassignPatientsFromDoctor(['pat1@exemple.test']);
    await demoStarted.future;
    await DemoMode.deactivate();
    demoAnswer.complete(
      http.Response(
          jsonEncode(_doctorPayload(name: 'LateDemoUnassign', patients: [])),
          200),
    );

    await expectLater(pending, throwsA(isA<ApiException>()));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_data'), storedBefore);
    expect(SessionManager.kind.value, SessionKind.doctor);
    expect(realRequests, isEmpty);
  });

  test(
      'real assign answered after demo started changes neither demo profile nor stored one',
      () async {
    final storedBefore = await seedRealDoctor();
    final realStarted = Completer<void>();
    final realAnswer = Completer<http.Response>();
    ApiService.configure(
      client: MockClient((request) {
        if (!realStarted.isCompleted) realStarted.complete();
        return realAnswer.future;
      }),
    );

    final pending = ApiService.assignPatientsToDoctor(['p@exemple.test']);
    await realStarted.future;
    await DemoMode.activate(role: 'patient');
    final demoProfileBefore = jsonEncode(SessionManager.profile.value);

    realAnswer.complete(
      http.Response(jsonEncode(_doctorPayload(name: 'LateRealAssign')), 200),
    );

    await expectLater(pending, throwsA(isA<ApiException>()));
    expect(jsonEncode(SessionManager.profile.value), demoProfileBefore);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_data'), storedBefore);
    expect(SessionManager.kind.value, SessionKind.demoPatient);
  });

  test(
      'real retry answered after demo started throws ApiException and leaves demo and stored state unchanged',
      () async {
    await seedRealDoctor();
    final retryStarted = Completer<void>();
    final retryAnswer = Completer<http.Response>();
    var assignCalls = 0;

    ApiService.configure(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/user/login')) {
          return http.Response(
            jsonEncode({
              'access_token': 'fresh-real-token',
              'already_responded_today': false,
            }),
            200,
          );
        }
        assignCalls++;
        if (assignCalls == 1) {
          return http.Response(jsonEncode({'message': 'expired'}), 401);
        }
        if (!retryStarted.isCompleted) retryStarted.complete();
        return retryAnswer.future;
      }),
    );

    final pending = ApiService.assignPatientsToDoctor(['p@exemple.test']);
    await retryStarted.future;
    final prefs = await SharedPreferences.getInstance();
    final storedBeforeDemo = prefs.getString('user_data')!;
    await DemoMode.activate(role: 'patient');
    final demoProfileBefore = jsonEncode(SessionManager.profile.value);

    retryAnswer.complete(
      http.Response(jsonEncode(_doctorPayload(name: 'LateRetry')), 200),
    );

    await expectLater(pending, throwsA(isA<ApiException>()));
    expect(jsonEncode(SessionManager.profile.value), demoProfileBefore);
    expect(SessionManager.kind.value, SessionKind.demoPatient);
    expect(prefs.getString('user_data'), storedBeforeDemo);
  });

  test(
      'assign that ends inside demo updates demo profile and leaves kind on demoDoctor',
      () async {
    final storedBefore = await seedRealDoctor();
    await DemoMode.activate(role: 'doctor');
    ApiService.setDemoClient(
      MockClient(
        (_) async => http.Response(
          jsonEncode(_doctorPayload(name: 'DemoUpdated', patients: ['x@e.test'])),
          200,
        ),
      ),
    );

    final updated = await ApiService.assignPatientsToDoctor(['x@e.test']);
    expect(updated.name, 'DemoUpdated');
    expect(SessionManager.kind.value, SessionKind.demoDoctor);
    expect(SessionManager.profile.value?['name'], 'DemoUpdated');

    // Stored real profile stays intact even when demo profile changes.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_data'), storedBefore);

    // Even saving a profile with another user_type in patient demo leaves kind
    // unchanged and writes nothing to persistent storage.
    await DemoMode.activate(role: 'patient');
    await SessionManager.saveUserData({'user_type': 'doctor', 'name': 'InMem'});
    expect(SessionManager.kind.value, SessionKind.demoPatient);
    expect(prefs.getString('user_data'), storedBefore);
  });

  test(
      'real token refresh answered after demo started leaves stored tokens and user_data unchanged letter by letter',
      () async {
    final expired = _expiredJwt();
    final storedBefore = await seedRealDoctor(token: expired);
    final refreshStarted = Completer<void>();
    final refreshAnswer = Completer<http.Response>();

    ApiService.configure(
      client: MockClient((request) {
        if (request.url.path.endsWith('/user/login')) {
          if (!refreshStarted.isCompleted) refreshStarted.complete();
          return refreshAnswer.future;
        }
        return Future.value(http.Response(jsonEncode(_doctorPayload()), 200));
      }),
    );

    final pending = ApiService.getCurrentUser();
    await refreshStarted.future;
    await DemoMode.activate(role: 'patient');

    refreshAnswer.complete(
      http.Response(
        jsonEncode({
          'access_token': 'brand-new-token',
          'already_responded_today': true,
        }),
        200,
      ),
    );

    await expectLater(pending, throwsA(isA<ApiException>()));
    expect(await store.read('access_token'), expired);
    expect(await store.read('refresh_token'), 'real-refresh');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_data'), storedBefore);
  });

  test('stored real session survives a demo and is used again afterwards',
      () async {
    final storedBefore = await seedRealDoctor();
    final realAuthHeaders = <String?>[];
    ApiService.configure(
      client: MockClient((request) async {
        realAuthHeaders.add(request.headers['Authorization']);
        return http.Response(jsonEncode(_doctorPayload(name: 'RealBack')), 200);
      }),
    );

    await DemoMode.activate(role: 'patient');
    expect(await SessionManager.getToken(), 'demo');
    expect(await SessionManager.getRefreshToken(), 'demo');
    expect(await ApiService.restoreSession(), isTrue);
    expect(realAuthHeaders, isEmpty);

    await SessionManager.saveToken('demo-override');
    await SessionManager.saveRefreshToken('demo-refresh-override');
    await SessionManager.saveUserData({'user_type': 'patient', 'name': 'Tmp'});

    await DemoMode.deactivate();
    expect(SessionManager.kind.value, SessionKind.doctor);
    expect(await SessionManager.getToken(), 'real-token');
    expect(await SessionManager.getRefreshToken(), 'real-refresh');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_data'), storedBefore);

    final profile = await ApiService.getCurrentUser();
    expect(profile.name, 'RealBack');
    expect(realAuthHeaders, ['Bearer real-token']);
  });

  test(
      'dropOldToken deletes old fake token and demo profile without touching theme or making requests',
      () async {
    await SessionManager.saveSession(
      accessToken: DemoMode.fakeToken,
      refreshToken: DemoMode.fakeToken,
      userData: {'user_type': 'doctor', 'name': 'Demo'},
    );
    await SessionManager.saveThemeMode(false);
    final requests = <http.Request>[];
    ApiService.configure(
      client: MockClient((request) async {
        requests.add(request);
        return http.Response('{}', 500);
      }),
    );

    await DemoMode.dropOldToken();

    expect(await SessionManager.getToken(), isNull);
    expect(await SessionManager.getRefreshToken(), isNull);
    expect(await SessionManager.getUserData(), isNull);
    expect(await ApiService.restoreSession(), isFalse);
    expect(SessionManager.kind.value, SessionKind.none);
    expect(await SessionManager.getThemeMode(), isFalse);
    expect(requests, isEmpty);
  });

  test('startUp drops an old fake token before restoring without requests',
      () async {
    await SessionManager.saveSession(
      accessToken: DemoMode.fakeToken,
      refreshToken: DemoMode.fakeToken,
      userData: {'user_type': 'doctor', 'name': 'Demo'},
    );
    await SessionManager.saveThemeMode(false);
    final requests = <http.Request>[];
    ApiService.configure(
      client: MockClient((request) async {
        requests.add(request);
        return http.Response('{}', 500);
      }),
    );

    final state = await startUp();
    addTearDown(state.dispose);

    expect(state.kind, SessionKind.none);
    expect(state.isDark, isFalse);
    expect(await SessionManager.getToken(), isNull);
    expect(await SessionManager.getUserData(), isNull);
    expect(requests, isEmpty);
  });

  test('dropOldToken leaves a real token and profile unchanged', () async {
    final storedBefore = await seedRealDoctor();
    await SessionManager.saveThemeMode(false);

    await DemoMode.dropOldToken();

    expect(await SessionManager.getToken(), 'real-token');
    expect(await SessionManager.getRefreshToken(), 'real-refresh');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_data'), storedBefore);
    expect(await SessionManager.getThemeMode(), isFalse);
  });

  test(
      'signing in and both registrations during demo deactivate first and reach injected real client',
      () async {
    final paths = <String>[];
    ApiService.configure(
      client: MockClient((request) async {
        expect(DemoMode.isActive, isFalse);
        expect(SessionManager.isDemo, isFalse);
        paths.add(request.url.path);
        if (request.url.path.endsWith('/user/login')) {
          return http.Response(
            jsonEncode({
              'access_token': 'tok-login',
              'already_responded_today': false,
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/user')) {
          return http.Response(jsonEncode(_patientPayload()), 200);
        }
        if (request.url.path.endsWith('/user/patient')) {
          return http.Response(
            jsonEncode({
              'access_token': 'tok-pat',
              ..._patientPayload(),
            }),
            201,
          );
        }
        return http.Response(
          jsonEncode({
            'access_token': 'tok-doc',
            ..._doctorPayload(),
          }),
          201,
        );
      }),
    );

    await DemoMode.activate(role: 'patient');
    await ApiService.loginUser(
      LoginRequest(email: 'pat@exemple.test', password: 'pw'),
    );
    expect(SessionManager.kind.value, SessionKind.patient);

    await DemoMode.activate(role: 'doctor');
    await ApiService.registerPatient(
      PatientRegistrationRequest(
        name: 'Pacient',
        surname: 'Prova',
        email: 'pat@exemple.test',
        password: 'Password1!',
        gender: 'other',
        age: 65,
        heightCm: 170,
        weightKg: 70,
      ),
    );
    expect(SessionManager.kind.value, SessionKind.patient);

    await DemoMode.activate(role: 'patient');
    await ApiService.registerDoctor(
      DoctorRegistrationRequest(
        name: 'Doc',
        surname: 'Prova',
        email: 'doc@exemple.test',
        password: 'Password1!',
        gender: 'other',
      ),
    );
    expect(SessionManager.kind.value, SessionKind.doctor);

    expect(paths, [
      '/api/v1/user/login',
      '/api/v1/user',
      '/api/v1/user/patient',
      '/api/v1/user/doctor',
    ]);
  });

  test(
      'logout followed by deactivate leaves injected client and stored real session in place, and leaveDemo without real session sets none',
      () async {
    final storedBefore = await seedRealDoctor();
    final realRequests = <http.Request>[];
    ApiService.configure(
      client: MockClient((request) async {
        realRequests.add(request);
        return http.Response(jsonEncode(_doctorPayload()), 200);
      }),
    );

    await DemoMode.activate(role: 'patient');
    final ok = await SessionManager.logout();
    expect(ok, isTrue);
    expect(DemoMode.isActive, isTrue);

    await DemoMode.deactivate();
    await DemoMode.deactivate();
    expect(DemoMode.isActive, isFalse);
    expect(SessionManager.isDemo, isFalse);
    expect(SessionManager.kind.value, SessionKind.doctor);
    expect(await store.read('access_token'), 'real-token');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_data'), storedBefore);

    await ApiService.getCurrentUser();
    expect(realRequests, hasLength(1));

    // Without a stored real session, leaveDemo sets SessionKind.none.
    await SessionManager.logout();
    await DemoMode.activate(role: 'doctor');
    expect(SessionManager.kind.value, SessionKind.demoDoctor);
    await SessionManager.leaveDemo();
    expect(SessionManager.kind.value, SessionKind.none);
  });

  testWidgets(
      'starting demo from none allows /doctor and leaving sends /doctor to /auth',
      (tester) async {
    final state = AppState();
    addTearDown(state.dispose);

    await tester.pumpWidget(MyApp(appState: state, initialRoute: '/auth'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(SessionManager.kind.value, SessionKind.none);

    await DemoMode.activate(role: 'doctor');
    NavigationService.navigatorKey.currentState!.pushNamed('/doctor');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      ModalRoute.of(tester.element(find.byType(Scaffold).last))!.settings.name,
      '/doctor',
    );

    await DemoMode.deactivate();
    NavigationService.navigatorKey.currentState!.pushNamed('/doctor');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      ModalRoute.of(tester.element(find.byType(Scaffold).last))!.settings.name,
      '/auth',
    );
  });
}
