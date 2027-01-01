// What a failed request says on screen: no address, no email, no exception.
import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/models/patient_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/qr_api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utils/test_secure_storage.dart';

const _page = '<html>Exception at http://intern.example.test for a@example.test';

// Nothing of these may reach a message.
final _planted = <String, (int, Map<String, Object>)>{
  'a 500 with a message': (500, {'message': 'planted text'}),
  'a 500 with an error': (500, {'error': 'planted text'}),
  'a 503 with field errors': (
    503,
    {'errors': {'a': ['planted text']}}
  ),
  'a 409 with an email': (409, {'message': 'planted a@example.test'}),
  'a 422 with an email': (422, {'message': 'planted a@example.test'}),
  'a 422 with an email in the field errors': (
    422,
    {'errors': {'email': ['planted a@example.test']}}
  ),
  'a 404 with an address': (404, {'message': 'planted https://intern.test'}),
  'a 422 with an exception name': (422, {'message': 'planted ValueError: x'}),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    ApiService.reset(closeExistingClient: true);
  });
  tearDown(() => ApiService.reset(closeExistingClient: true));

  final calls = <String, Future<Object?> Function()>{
    'signing in': () => ApiService.loginUser(
        LoginRequest(email: 'a@example.test', password: 'x')),
    'registering a patient': () =>
        ApiService.registerPatient(PatientRegistrationRequest(
          name: 'A',
          surname: 'B',
          email: 'a@example.test',
          password: 'x',
          gender: 'female',
          age: 50,
          heightCm: 170,
          weightKg: 65,
        )),
    'registering a doctor': () =>
        ApiService.registerDoctor(DoctorRegistrationRequest(
          name: 'A',
          surname: 'B',
          email: 'a@example.test',
          password: 'x',
          gender: 'female',
        )),
  };
  final failures = <String, Future<http.Response> Function(http.Request)>{
    'no network': (r) async =>
        throw http.ClientException('Failed to fetch a@example.test', r.url),
    for (final status in [500, 502])
      'a $status page': (r) async => http.Response(_page, status),
    'a sign-in whose profile request fails': (r) async {
      if (r.method == 'POST' && r.url.path.endsWith('/login')) {
        return http.Response('{"access_token":"t"}', 200);
      }
      throw http.ClientException('Failed to fetch', r.url);
    },
  };

  final requests = <String, Future<Object?> Function()>{
    ...calls,
    'searching patients': () => ApiService.searchPatientsForDoctor('ab'),
    'the QR code': () async {
      final answer = await QRApiService.generateQRCode();
      expect(answer['success'], false);
      throw ApiException(answer['error'] as String, 0);
    },
  };

  requests.forEach((what, call) {
    _planted.forEach((how, answer) {
      test('$what with $how shows none of it', () async {
        await SessionManager.saveToken('t');
        ApiService.configure(
          client: MockClient((r) async =>
              http.Response(jsonEncode(answer.$2), answer.$1)),
        );
        await expectLater(
          call(),
          throwsA(isA<ApiException>().having(
              (e) => e.message, 'message', isNot(contains('planted')))),
        );
      });
    });
  });

  test('the QR code with no network shows no address', () async {
    await SessionManager.saveToken('t');
    ApiService.configure(
      client: MockClient((r) async =>
          throw http.ClientException('Failed to fetch a@example.test', r.url)),
    );
    final answer = await QRApiService.generateQRCode();
    expect(answer['error'], 'No s’ha pogut generar el codi QR');
  });

  for (final what in [
    'registering a patient',
    'registering a doctor',
    'searching patients',
  ]) {
    test('$what still shows what a 409 says', () async {
      await SessionManager.saveToken('t');
      const said = 'Error de validació: falta el nom.';
      ApiService.configure(
        client: MockClient((r) async =>
            http.Response.bytes(utf8.encode(jsonEncode({'message': said})), 409,
                headers: {'content-type': 'application/json; charset=utf-8'})),
      );
      await expectLater(
        requests[what]!(),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', said)),
      );
    });
  }

  calls.forEach((what, call) {
    failures.forEach((how, handler) {
      test('$what with $how', () async {
        ApiService.configure(client: MockClient(handler));
        try {
          await call();
        } on ApiException catch (e) {
          expect(e.message,
              isNot(matches(RegExp('https?:|@|Exception|<html|uri='))));
          return;
        }
        // The profile failure only reaches a sign-in.
        expect(how, 'a sign-in whose profile request fails');
      });
    });
  });
}
