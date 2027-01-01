// What a failed request says on screen: no address, no email, no exception.
import 'package:bitsxlamarato_frontend_2025/models/patient_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utils/test_secure_storage.dart';

const _page = '<html>Exception at http://intern.example.test for a@example.test';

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
