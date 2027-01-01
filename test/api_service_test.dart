import 'dart:convert';
import 'package:bitsxlamarato_frontend_2025/models/activity_models.dart';
import 'package:bitsxlamarato_frontend_2025/models/patient_models.dart';
import 'package:bitsxlamarato_frontend_2025/models/transcription_models.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utils/test_secure_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    ApiService.reset(closeExistingClient: true);
  });

  tearDown(() {
    ApiService.reset(closeExistingClient: true);
  });

  test('listActivities builds auth headers and query parameters', () async {
    await SessionManager.saveToken('token-123');
    ApiService.configure(
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.headers['Authorization'], 'Bearer token-123');
        expect(request.url.path, '/api/v1/activity');
        expect(
          request.url.queryParameters,
          {
            'title': 'Puzzle',
            'difficulty_min': '0.5',
          },
        );

        final body = [
          {
            'id': '1',
            'title': 'Puzzle',
            'description': 'desc',
            'activity_type': 'logic',
            'difficulty': 0.5,
          },
        ];
        return http.Response(jsonEncode(body), 200);
      }),
    );

    final activities = await ApiService.listActivities(
      query: ActivityQueryParams(title: 'Puzzle', difficultyMin: 0.5),
    );

    expect(activities, hasLength(1));
    expect(activities.first.title, 'Puzzle');
    expect(activities.first.difficulty, 0.5);
  });

  test('listActivities throws when auth token is missing', () async {
    ApiService.configure(
      client: MockClient((request) async {
        return http.Response('[]', 200);
      }),
    );

    expect(
      ApiService.listActivities(),
      throwsA(
        isA<ApiException>().having((e) => e.statusCode, 'status', 401),
      ),
    );
  });

  test('getActivity filters by title via query param', () async {
    await SessionManager.saveToken('token');
    ApiService.configure(
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/activity');
        expect(request.url.queryParameters, {'title': 'Yoga'});

        final body = [
          {
            'id': '42',
            'title': 'Yoga',
            'description': 'desc',
            'activity_type': 'stretch',
            'difficulty': 0.2,
          },
        ];
        return http.Response(jsonEncode(body), 200);
      }),
    );

    final activity = await ApiService.getActivity('Yoga');

    expect(activity.id, '42');
    expect(activity.activityType, 'stretch');
    expect(activity.difficulty, 0.2);
  });

  test('completeActivity returns parsed response', () async {
    await SessionManager.saveToken('complete-token');
    ApiService.configure(
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/activity/complete');
        final body = {
          'patient': {'email': 'pat@example.com'},
          'activity': {
            'id': '42',
            'title': 'Yoga',
            'description': 'desc',
            'activity_type': 'stretch',
            'difficulty': 0.2,
          },
          'completed_at': '2024-03-01T10:00:00Z',
          'score': 90.0,
          'seconds_to_finish': 120.0
        };
        return http.Response(jsonEncode(body), 200);
      }),
    );

    final response = await ApiService.completeActivity(
      ActivityCompleteRequest(id: '42', score: 90.0, secondsToFinish: 120.0),
    );

    expect(response.activity.id, '42');
    expect(response.patient.email, 'pat@example.com');
    expect(response.score, 90.0);
    expect(response.secondsToFinish, 120.0);
  });

  test('loginUser parses token and user payload', () async {
    ApiService.configure(
      client: MockClient((request) async {
        final body = {
          'access_token': 'jwt-token',
          'already_responded_today': true,
        };
        return http.Response(jsonEncode(body), 200);
      }),
    );

    final response = await ApiService.loginUser(
      LoginRequest(email: 'doc@example.com', password: 'secret'),
    );

    expect(response.accessToken, 'jwt-token');
    expect(response.alreadyRespondedToday, true);
  });

  test('loginUser maps validation errors from server', () async {
    ApiService.configure(
      client: MockClient((request) async {
        final errors = {
          'email': ['Invalid email'],
          'password': ['Too short']
        };
        return http.Response(jsonEncode({'errors': errors}), 422);
      }),
    );

    expect(
      ApiService.loginUser(
        LoginRequest(email: 'bad', password: 'x'),
      ),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'status', 422)
            .having(
              (e) => e.message,
              'message',
              contains('Errors de validació'),
            ),
      ),
    );
  });

  test('registerPatient parses access token and role data', () async {
    ApiService.configure(
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/user/patient');
        final body = {
          'email': 'pat@example.com',
          'name': 'Pat',
          'surname': 'Smith',
          'access_token': 'reg-token',
          'role': {
            'ailments': 'none',
            'gender': 'male',
            'age': 30,
            'treatments': 'none',
            'height_cm': 170.0,
            'weight_kg': 70.0,
            'doctors': [],
          },
        };
        return http.Response(jsonEncode(body), 201);
      }),
    );

    final req = PatientRegistrationRequest(
      name: 'Pat',
      surname: 'Smith',
      email: 'pat@example.com',
      password: 'secret',
      ailments: 'none',
      gender: 'male',
      age: 30,
      treatments: 'none',
      heightCm: 170.0,
      weightKg: 70.0,
      doctors: const [],
    );

    final response = await ApiService.registerPatient(req);

    expect(response.accessToken, 'reg-token');
    expect(response.role.age, 30);
    expect(response.role.heightCm, 170.0);
    expect(await SessionManager.getToken(), 'reg-token');
  });

  test('registerPatient surfaces validation errors from server payload', () async {
    ApiService.configure(
      client: MockClient((request) async {
        final errors = {'email': 'already used', 'password': 'weak'};
        return http.Response(jsonEncode({'errors': errors}), 422);
      }),
    );

    final req = PatientRegistrationRequest(
      name: 'Pat',
      surname: 'Smith',
      email: 'pat@example.com',
      password: 'secret',
      ailments: 'none',
      gender: 'm',
      age: 30,
      treatments: 'none',
      heightCm: 170.0,
      weightKg: 70.0,
      doctors: const [],
    );

    expect(
      ApiService.registerPatient(req),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'status', 422)
            .having(
              (e) => e.message,
              'message',
              contains('Errors de validació'),
            ),
      ),
    );
  });

  test('registerDoctor parses access token and role data', () async {
    ApiService.configure(
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/user/doctor');
        final body = {
          'email': 'doc@example.com',
          'name': 'Doc',
          'surname': 'Who',
          'access_token': 'doctor-token',
          'role': {
            'patients': ['p1', 'p2'],
          },
        };
        return http.Response(jsonEncode(body), 201);
      }),
    );

    final req = DoctorRegistrationRequest(
      name: 'Doc',
      surname: 'Who',
      email: 'doc@example.com',
      password: 'secret',
      gender: 'male',
      patients: const [],
    );

    final response = await ApiService.registerDoctor(req);

    expect(response.accessToken, 'doctor-token');
    expect(response.role.patients, ['p1', 'p2']);
    expect(await SessionManager.getToken(), 'doctor-token');
  });

  test('getPatientData maps nested payloads', () async {
    await SessionManager.saveToken('token');
    ApiService.configure(
      client: MockClient((request) async {
        final body = {
          'patient': {
            'email': 'pat@example.com',
            'name': 'Pat',
            'surname': 'Smith',
            'role': {
              'ailments': 'none',
              'gender': 'm',
              'age': 30,
              'treatments': 'none',
              'height_cm': 170.0,
              'weight_kg': 70.0,
              'doctors': ['d1'],
            },
          },
          'scores': [
            {
              'activity_id': '1',
              'activity_title': 'Walk',
              'activity_type': 'cardio',
              'completed_at': '2024-02-02',
              'score': 80.0,
              'seconds_to_finish': 50.0,
            }
          ],
          'questions': [
            {
              'question': {
                'id': 'q1',
                'text': 'How are you?',
                'question_type': 'text',
                'difficulty': 1.0,
              },
              'answered_at': '2024-02-02',
              'analysis': {'mood': 0.9}
            }
          ],
          'graph_files': [
            {
              'filename': 'graph.png',
              'content_type': 'image/png',
              'content': 'base64data'
            }
          ],
        };
        return http.Response(jsonEncode(body), 200);
      }),
    );

    final response = await ApiService.getPatientData('pat@example.com');

    expect(response.patient.email, 'pat@example.com');
    expect(response.scores.single.activityTitle, 'Walk');
    expect(response.questions.single.analysis['mood'], 0.9);
    expect(response.graphFiles.single.filename, 'graph.png');
    expect(response.sessions, isEmpty);
  });

  test('getPatientData with graphs false queries graphs=false and parses sessions',
      () async {
    await SessionManager.saveToken('token');
    ApiService.configure(
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/user/pat@example.com');
        expect(request.url.queryParameters['graphs'], 'false');
        return http.Response(
          jsonEncode({
            'patient': {
              'email': 'pat@example.com',
              'name': 'Pat',
              'surname': 'Test',
              'role': <String, dynamic>{},
            },
            'scores': <dynamic>[],
            'questions': <dynamic>[],
            'graph_files': <dynamic>[],
            'sessions': [
              {
                'created_at': '2025-12-22T08:00:00Z',
                'metrics': {'topic_adherence': 0.88},
              },
            ],
          }),
          200,
        );
      }),
    );

    final response =
        await ApiService.getPatientData('pat@example.com', graphs: false);

    expect(response.graphFiles, isEmpty);
    expect(response.sessions, hasLength(1));
    expect(response.sessions.single.createdAt, '2025-12-22T08:00:00Z');
    expect(response.sessions.single.metrics['topic_adherence'], 0.88);
  });

  test('getDoctorPatientsWithActivity queries include=activity and parses activity',
      () async {
    await SessionManager.saveToken('token');
    ApiService.configure(
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/user/doctor/patients/mine');
        expect(request.url.queryParameters['include'], 'activity');
        return http.Response(
          jsonEncode([
            {
              'email': 'pat@example.com',
              'name': 'Pat',
              'surname': 'One',
              'role': {'age': 60},
              'activity': {
                'scores': [
                  {
                    'activity_title': 'Memory Animals',
                    'activity_type': 'multitasking',
                    'completed_at': '2025-12-22T08:00:00Z',
                    'score': 8.5,
                    'seconds_to_finish': 120.0,
                  }
                ],
                'sessions': ['2025-12-22T08:00:00Z'],
                'last_activity_at': '2025-12-22T08:00:00Z',
                'answers': 2,
              },
            },
            {
              'email': 'plain@example.com',
              'name': 'Plain',
              'surname': 'Two',
              'role': {'age': 50},
            },
          ]),
          200,
        );
      }),
    );

    final patients = await ApiService.getDoctorPatientsWithActivity();

    expect(patients, hasLength(2));
    expect(patients[0].profile.email, 'pat@example.com');
    expect(patients[0].activity, isNotNull);
    expect(patients[0].activity!.scores.single.score, 8.5);
    expect(patients[0].activity!.sessions, ['2025-12-22T08:00:00Z']);
    expect(patients[0].activity!.lastActivityAt, '2025-12-22T08:00:00Z');
    expect(patients[0].activity!.answers, 2);
    expect(patients[1].profile.email, 'plain@example.com');
    expect(patients[1].activity, isNull);
  });

  test('uploadTranscriptionChunk sends multipart data and parses response',
      () async {
    await SessionManager.saveToken('token');
    ApiService.configure(
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/transcription/chunk');
        expect(request.headers['authorization'], 'Bearer token');
        expect(
          request.headers['content-type'],
          contains('multipart/form-data'),
        );
        final sent = latin1.decode(request.bodyBytes);
        expect(sent, contains('name="session_id"\r\n\r\ns1\r\n'));
        expect(sent, contains('name="chunk_index"\r\n\r\n1\r\n'));
        expect(sent, contains('name="audio_blob"; filename='));

        return http.Response(
          jsonEncode(
            {'status': 'ok', 'partial_text': 'hola', 'analysis': {'tone': 1.0}},
          ),
          200,
        );
      }),
    );

    final response = await ApiService.uploadTranscriptionChunk(
      TranscriptionChunkRequest(
        sessionId: 's1',
        chunkIndex: 1,
        // Use a sufficiently large buffer to satisfy validation (>=1000 bytes for WAV)
        audioBytes: List<int>.filled(1200, 1),
      ),
    );

    expect(response.status, 'ok');
    expect(response.partialText, 'hola');
    expect(response.analysis['tone'], 1.0);
  });

  test('completeTranscriptionSession parses response', () async {
    await SessionManager.saveToken('token');
    ApiService.configure(
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/transcription/complete');
        final Map<String, dynamic> body = jsonDecode(request.body);
        expect(body.keys, unorderedEquals(['session_id', 'question_id']));
        expect(body['session_id'], 's1');
        expect(body['question_id'], 'q1');
        return http.Response(
          jsonEncode({'status': 'done', 'transcription': 'hello world'}),
          200,
        );
      }),
    );

    final response = await ApiService.completeTranscriptionSession(
      TranscriptionCompleteRequest(sessionId: 's1', questionId: 'q1'),
    );

    expect(response.status, 'done');
    expect(response.transcription, 'hello world');
  });

  group('a repeated request after a 401', () {
    String jwt(Map<String, Object> claims) =>
        'h.${base64Url.encode(utf8.encode(jsonEncode(claims)))}.s';

    // Answers the first list request 401, after [between] ran; the refresh
    // returns [refreshed].
    Future<List<String>> run({
      required String first,
      required String refreshed,
      Future<void> Function()? between,
      required Matcher outcome,
    }) async {
      final sent = <String>[];
      await SessionManager.saveToken(first);
      ApiService.configure(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/user/login')) {
            return http.Response(
                jsonEncode(
                    {'access_token': refreshed, 'role': {}, 'user': {}}),
                200);
          }
          sent.add(request.headers['Authorization']!);
          if (sent.length > 1) return http.Response('[]', 200);
          await between?.call();
          return http.Response('{}', 401);
        }),
      );
      await expectLater(ApiService.listActivities(), outcome);
      return sent;
    }

    final changed = throwsA(isA<ApiException>().having((e) => e.message,
        'message', 'La sessió ha canviat durant la sol·licitud.'));

    test('is not sent when another account signed in meanwhile', () async {
      final other = jwt({'sub': 'b'});
      final sent = await run(
        first: jwt({'sub': 'a'}),
        refreshed: other,
        between: () async => SessionManager.saveToken(other),
        outcome: changed,
      );
      expect(sent, ['Bearer ${jwt({'sub': 'a'})}']);
    });

    test('goes out with the refreshed token of the same account', () async {
      final next = jwt({'sub': 'a', 'n': 2});
      final sent = await run(
          first: jwt({'sub': 'a'}), refreshed: next, outcome: completes);
      expect(sent.last, 'Bearer $next');
      expect(sent, hasLength(2));
    });

    test('goes out as before with tokens that name no account', () async {
      final sent =
          await run(first: 'old', refreshed: 'new', outcome: completes);
      expect(sent, ['Bearer old', 'Bearer new']);
    });

    test('is not even sent once when the first refresh changes the account',
        () async {
      final sent = await run(
        first: jwt({'sub': 'a', 'exp': 1}),
        refreshed: jwt({'sub': 'b'}),
        outcome: changed,
      );
      expect(sent, isEmpty);
    });
  });

  test('an email with address characters stays one part of the path', () async {
    final asked = <Uri>[];
    ApiService.configure(
      client: MockClient((request) async {
        asked.add(request.url);
        return http.Response('{}', 404);
      }),
    );
    await SessionManager.saveToken('t');
    for (final email in ['a?b@x.test', 'a#b@x.test', 'a/b%c@x.test']) {
      await expectLater(
          ApiService.getPatientData(email), throwsA(isA<ApiException>()));
      expect(asked.last.pathSegments.last, email);
      await expectLater(
          ApiService.downloadPatientReport(email), throwsA(isA<ApiException>()));
      expect(asked.last.pathSegments.last, email);
      expect(asked.last.queryParameters, {'timezone': 'Europe/Madrid'});
    }
  });
}
