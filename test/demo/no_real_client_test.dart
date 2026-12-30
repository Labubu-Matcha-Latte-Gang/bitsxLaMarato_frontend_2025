import 'dart:io';
import 'dart:typed_data';

import 'package:bitsxlamarato_frontend_2025/models/activity_models.dart';
import 'package:bitsxlamarato_frontend_2025/models/patient_models.dart';
import 'package:bitsxlamarato_frontend_2025/models/transcription_models.dart';
import 'package:bitsxlamarato_frontend_2025/models/user_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/activities_api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/qr_api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/test_secure_storage.dart';

const _serviceFiles = [
  'lib/services/api_service.dart',
  'lib/services/qr_api_service.dart',
  'lib/services/activities_api_service.dart',
];

const _authFunctions = {
  'loginUser',
  'registerPatient',
  'registerDoctor',
};

Map<String, Future<void> Function()> _demoSafeCalls() => {
      'restoreSession': () async => ApiService.restoreSession(),
      'searchPatientsForDoctor': () async =>
          ApiService.searchPatientsForDoctor('demo'),
      'assignPatientsToDoctor': () async =>
          ApiService.assignPatientsToDoctor(['anna@exemple.test']),
      'unassignPatientsFromDoctor': () async =>
          ApiService.unassignPatientsFromDoctor(['pere@exemple.test']),
      'downloadPatientReport': () async =>
          ApiService.downloadPatientReport('demo@exemple.test'),
      'listActivities': () async => ApiService.listActivities(),
      'getActivity': () async => ApiService.getActivity('Memory Animals'),
      'getRecommendedActivity': () async => ApiService.getRecommendedActivity(),
      'completeActivity': () async => ApiService.completeActivity(
            ActivityCompleteRequest(
                id: 'act-001', score: 8.0, secondsToFinish: 60.0),
          ),
      'getDailyQuestion': () async => ApiService.getDailyQuestion(),
      'getDiaryQuestion': () async => ApiService.getDiaryQuestion(),
      'getCurrentUser': () async => ApiService.getCurrentUser(),
      'getAndCacheCurrentUser': () async => ApiService.getAndCacheCurrentUser(),
      'updateCurrentUser': () async => ApiService.updateCurrentUser(
            UserUpdateRequest(name: 'Demo', surname: 'User'),
          ),
      'patchCurrentUser': () async => ApiService.patchCurrentUser(
            UserPartialUpdateRequest(name: 'Demo'),
          ),
      'deleteCurrentUser': () async => ApiService.deleteCurrentUser(),
      'getDoctorPatients': () async => ApiService.getDoctorPatients(),
      'getDoctorPatientsWithActivity': () async =>
          ApiService.getDoctorPatientsWithActivity(),
      'getPatientData': () async =>
          ApiService.getPatientData('demo@exemple.test'),
      'uploadTranscriptionChunk': () async => ApiService.uploadTranscriptionChunk(
            TranscriptionChunkRequest(
              sessionId: 's1',
              chunkIndex: 0,
              audioBytes: const [1, 2, 3],
            ),
          ),
      'completeTranscriptionSession': () async =>
          ApiService.completeTranscriptionSession(
            TranscriptionCompleteRequest(
              sessionId: 's1',
              questionId: 'q-daily-demo',
            ),
          ),
      'uploadRecordingFromBytes': () async =>
          ApiService.uploadRecordingFromBytes(
            Uint8List.fromList([1, 2, 3]),
            filename: 'chunk.webm',
            contentType: 'audio/webm',
            questionId: 'q-daily-demo',
          ),
      'getRecommendedTask': () async => ApiService.getRecommendedTask(),
      'performAuthenticatedRequest': () async =>
          ApiService.performAuthenticatedRequest(
            (token, client) => client.get(
              Uri.parse('https://apibits.kire.ovh/api/v1/user'),
              headers: {'Authorization': 'Bearer $token'},
            ),
          ),
      'generateQRCode': () async => QRApiService.generateQRCode(),
      'fetchRecommendedActivities': () async =>
          const ActivitiesApiService().fetchRecommendedActivities(),
      'searchActivities': () async =>
          const ActivitiesApiService().searchActivities(query: 'Memory'),
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    SessionManager.kind.value = SessionKind.none;
    SessionManager.profile.value = null;
    ApiService.reset();
    await DemoMode.deactivate();
  });

  tearDown(() async {
    await DemoMode.deactivate();
    ApiService.reset();
  });

  test('all public service methods are accounted for', () {
    final pattern = RegExp(
      r'^  (?:static )?Future<.*> ([a-z]\w*)\(',
      multiLine: true,
    );
    final discovered = <String>{};
    for (final path in _serviceFiles) {
      final src = File(path).readAsStringSync();
      for (final match in pattern.allMatches(src)) {
        discovered.add(match.group(1)!);
      }
    }
    final safeCalls = _demoSafeCalls();
    expect(discovered, {...safeCalls.keys, ..._authFunctions});
  });

  test('no non-auth service call reaches the real client in demo mode',
      () async {
    final safeCalls = _demoSafeCalls();
    for (final role in ['patient', 'doctor']) {
      for (final entry in safeCalls.entries) {
        final realRequests = <http.Request>[];
        ApiService.configure(
          client: MockClient((request) async {
            realRequests.add(request);
            throw StateError('Real client touched by ${entry.key}');
          }),
        );

        await DemoMode.activate(role: role);
        try {
          await entry.value();
        } catch (_) {
          // Expected for endpoints like downloadPatientReport (404 in demo).
        }
        expect(
          realRequests,
          isEmpty,
          reason: '${entry.key} ($role) contacted real client',
        );
      }
    }
  });

  test(
      'loginUser, registerPatient and registerDoctor end demo before hitting real client',
      () async {
    final calls = <String, Future<void> Function()>{
      'loginUser': () => ApiService.loginUser(
            LoginRequest(email: 'a@exemple.test', password: 'pw'),
          ),
      'registerPatient': () => ApiService.registerPatient(
            PatientRegistrationRequest(
              name: 'A',
              surname: 'B',
              email: 'a@exemple.test',
              password: 'Password1!',
              gender: 'other',
              age: 40,
              heightCm: 170,
              weightKg: 70,
            ),
          ),
      'registerDoctor': () => ApiService.registerDoctor(
            DoctorRegistrationRequest(
              name: 'A',
              surname: 'B',
              email: 'a@exemple.test',
              password: 'Password1!',
              gender: 'other',
            ),
          ),
    };
    expect(calls.keys.toSet(), _authFunctions);

    const expectedPaths = {
      'loginUser': '/api/v1/user/login',
      'registerPatient': '/api/v1/user/patient',
      'registerDoctor': '/api/v1/user/doctor',
    };

    for (final entry in calls.entries) {
      final recorded = <(String, String?, bool, bool)>[];
      ApiService.configure(
        client: MockClient((request) async {
          recorded.add((
            request.url.path,
            request.headers['Authorization'],
            DemoMode.isActive,
            SessionManager.isDemo,
          ));
          return http.Response('{"message":"bad request"}', 400);
        }),
      );

      await DemoMode.activate(role: 'patient');
      await expectLater(entry.value(), throwsA(isA<ApiException>()));
      expect(recorded, hasLength(1), reason: entry.key);
      expect(recorded.single.$1, expectedPaths[entry.key], reason: entry.key);
      expect(recorded.single.$2, isNot('Bearer demo'), reason: entry.key);
      expect(recorded.single.$3, isFalse, reason: '${entry.key}: DemoMode.isActive');
      expect(recorded.single.$4, isFalse, reason: '${entry.key}: SessionManager.isDemo');
    }
  });
}
