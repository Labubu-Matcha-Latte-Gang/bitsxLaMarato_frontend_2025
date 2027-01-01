import 'dart:convert';
import 'dart:typed_data';

import 'package:bitsxlamarato_frontend_2025/app_state.dart';
import 'package:bitsxlamarato_frontend_2025/demo/demo_data.dart';
import 'package:bitsxlamarato_frontend_2025/demo/demo_http_client.dart';
import 'package:bitsxlamarato_frontend_2025/demo/demo_store.dart';
import 'package:bitsxlamarato_frontend_2025/models/activity_models.dart';
import 'package:bitsxlamarato_frontend_2025/models/user_models.dart';
import 'package:bitsxlamarato_frontend_2025/routing/routes.dart';
import 'package:bitsxlamarato_frontend_2025/services/activities_api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/qr_api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/test_secure_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DemoStore store;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SessionManager.configure(secureStore: InMemorySecureStore());
    SessionManager.kind.value = SessionKind.none;
    SessionManager.profile.value = null;
    ApiService.reset();
    DemoStore.resetShared(nowFn: () => DateTime(2025, 12, 22, 12, 0));
    store = DemoStore.instance;
  });

  tearDown(() async {
    await SessionManager.leaveDemo();
    ApiService.reset();
  });

  test('every endpoint parses cleanly with real models and mutates in memory',
      () async {
    // Doctor role endpoints.
    final docClient = DemoHttpClient(
      role: 'doctor',
      store: store,
      delay: Duration.zero,
    );
    ApiService.setDemoClient(docClient);
    SessionManager.enterDemo(store.currentProfile('doctor'));

    final doctor = await ApiService.getCurrentUser();
    expect(doctor.email, 'doctor@exemple.test');
    expect(doctor.role.patients, hasLength(4));

    final patients = await ApiService.getDoctorPatientsWithActivity();
    expect(patients.map((p) => p.profile.email), [
      'demo@exemple.test',
      'maria@exemple.test',
      'joan@exemple.test',
      'pere@exemple.test',
    ]);

    // include=activity and last_activity_at raw shape.
    final activityResp = await ApiService.performAuthenticatedRequest(
      (token, client) => client.get(
        Uri.parse(
            'https://apibits.kire.ovh/api/v1/user/doctor/patients/mine?include=activity'),
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
    expect(activityResp.statusCode, 200);
    final activityList = jsonDecode(activityResp.body) as List;
    expect(activityList, hasLength(4));
    expect((activityList.first as Map)['activity']['last_activity_at'],
        isNotEmpty);

    // Search reads `q` and folds accents/case.
    final searchAnna = await ApiService.searchPatientsForDoctor('prova');
    expect(searchAnna.results.map((p) => p.email), ['anna@exemple.test']);
    final searchEmpty = await ApiService.searchPatientsForDoctor('zzzz');
    expect(searchEmpty.results, isEmpty);

    // Assign & unassign mutate the in-memory list.
    final afterAssign =
        await ApiService.assignPatientsToDoctor(['anna@exemple.test']);
    expect(afterAssign.role.patients, contains('anna@exemple.test'));
    final afterUnassign =
        await ApiService.unassignPatientsFromDoctor(['pere@exemple.test']);
    expect(afterUnassign.role.patients, isNot(contains('pere@exemple.test')));

    // Patient detail with graphs=false, sessions and answer_text.
    final rawDetail = await ApiService.performAuthenticatedRequest(
      (token, client) => client.get(
        Uri.parse(
            'https://apibits.kire.ovh/api/v1/user/demo@exemple.test?graphs=false'),
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
    final detailJson = jsonDecode(rawDetail.body) as Map<String, dynamic>;
    expect(detailJson['sessions'], isA<List>());
    expect(
      ((detailJson['questions'] as List).first as Map)['answer_text'],
      DemoData.defaultDailyAnswer,
    );
    final parsedDetail = PatientDataResponse.fromJson(detailJson);
    expect(parsedDetail.scores.every((s) => s.score >= 0 && s.score <= 10),
        isTrue);
    expect(parsedDetail.graphFiles, isEmpty);

    // Report download returns 404.
    await expectLater(
      ApiService.downloadPatientReport('demo@exemple.test'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 404)),
    );

    // Patient role endpoints.
    final patClient = DemoHttpClient(
      role: 'patient',
      store: store,
      delay: Duration.zero,
    );
    ApiService.setDemoClient(patClient);
    SessionManager.enterDemo(store.currentProfile('patient'));

    final pat = await ApiService.getCurrentUser();
    expect(pat.email, 'demo@exemple.test');

    final activities = await ApiService.listActivities();
    expect(activities, hasLength(12));
    expect(
      activities.map((a) => a.activityType).toSet(),
      containsAll(['words', 'sorting', 'concentration']),
    );
    final filtered = await const ActivitiesApiService()
        .searchActivities(query: 'facil', type: 'words');
    expect(filtered.map((a) => a.title), ['Wordle Fàcil']);

    final foundByTitle = await ApiService.getActivity('WCST: Pràctica Estàndard');
    expect(foundByTitle.id, '963361f5-7ea8-45e4-ace7-b9d6bb567998');

    final rec = await ApiService.getRecommendedActivity();
    expect(rec.title, 'Memory Animals');

    // Completion validates 0..10 and appends score in memory.
    await expectLater(
      ApiService.completeActivity(
        ActivityCompleteRequest(id: 'act-001', score: 10.5, secondsToFinish: 10),
      ),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 422)),
    );
    final beforeScoreCount =
        (store.patientData('demo@exemple.test')!['scores'] as List).length;
    final completed = await ApiService.completeActivity(
      ActivityCompleteRequest(id: 'act-001', score: 9.5, secondsToFinish: 45),
    );
    expect(completed.score, 9.5);
    expect(
      (store.patientData('demo@exemple.test')!['scores'] as List).length,
      beforeScoreCount + 1,
    );

    final dailyQ = await ApiService.getDailyQuestion();
    expect(dailyQ.questionType, 'daily');
    final diaryQ = await ApiService.getDiaryQuestion();
    expect(diaryQ.questionType, 'diary');

    final recTask = await ApiService.getRecommendedTask();
    expect(recTask.cognitiveAreas, hasLength(4));
    expect(recTask.cognitiveAreas.map((a) => a.name),
        ['Memòria', 'Concentració', 'Velocitat', 'Multitasca']);
    expect(recTask.cognitiveAreas.map((a) => a.percentage), [78, 65, 82, 55]);

    final upload = await ApiService.uploadRecordingFromBytes(
      Uint8List.fromList([1, 2, 3]),
      filename: 'rec.webm',
      contentType: 'audio/webm',
      questionId: dailyQ.id,
    );
    expect(upload.transcription, DemoData.sampleTranscript);
    expect(store.respondedToday, isTrue);

    final qr = await QRApiService.generateQRCode(
      fillColor: '#112233',
      backColor: '#FFFFFF',
    );
    expect(qr['success'], isTrue);
    final dataUri = qr['qr_code'] as String;
    expect(dataUri, startsWith('data:image/svg+xml;base64,'));
    final decodedSvg = utf8.decode(base64Decode(dataUri.split(',').last));
    expect(decodedSvg, contains(DemoData.qrPath));

    // Auth endpoints & unknown paths return 404.
    for (final fn in [
      () => docClient.post(Uri.parse('https://apibits.kire.ovh/api/v1/user/login')),
      () => docClient.get(Uri.parse('https://apibits.kire.ovh/api/v1/user/login')),
      () => docClient.post(Uri.parse('https://apibits.kire.ovh/api/v1/user/patient')),
      () => docClient.post(Uri.parse('https://apibits.kire.ovh/api/v1/user/doctor')),
      () => docClient.get(Uri.parse('https://apibits.kire.ovh/api/v1/unknown')),
    ]) {
      final http.Response res = await fn();
      expect(res.statusCode, 404);
      expect((jsonDecode(res.body) as Map)['message'], isNotEmpty);
    }
  });

  test('patient demo initial route opens /patient before daily answer and /activities after it',
      () async {
    final appState = AppState();
    addTearDown(appState.dispose);
    addTearDown(DemoMode.deactivate);

    await DemoMode.activate(role: 'patient');
    expect(
      buildInitialRoutes('/', appState, calm: true).single.settings.name,
      '/patient',
    );

    ApiService.setDemoClient(
      DemoHttpClient(role: 'patient', store: store, delay: Duration.zero),
    );
    await ApiService.uploadRecordingFromBytes(
      Uint8List.fromList([1, 2, 3]),
      filename: 'rec.webm',
      contentType: 'audio/webm',
      questionId: DemoData.dailyQuestion['id'] as String,
    );
    await DemoMode.activate(role: 'patient');
    expect(
      buildInitialRoutes('/', appState, calm: true).single.settings.name,
      '/activities',
    );
  });
}
