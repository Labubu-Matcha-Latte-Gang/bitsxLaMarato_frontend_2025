import 'dart:async';

import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/patient_repository.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../helpers/doctor.dart';

const _people = {
  'u1': ('Anna', 'Prova'),
  'u2': ('Berta', 'Exemple'),
  'u3': ('Carles', 'Mostra'),
  'u4': ('Dídac', 'Fictici'),
  'u5': ('Elna', 'Prova'),
  'u6': ('Ferran', 'Mostra'),
};

const _mine = '/user/doctor/patients/mine?include=activity';
String _record(String id) => '/user/$id@exemple.test?graphs=false';

Future<void> _until(bool Function() done) async {
  while (!done()) {
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PatientRepository repository;

  setUp(() async {
    await signInDoctor();
    repository = PatientRepository();
  });

  tearDown(() async {
    repository.dispose();
    await signOut();
  });

  FakeBackend backend(List<String> ids, {bool old = false}) => FakeBackend(
        people: Map.of(_people),
        mine: List.of(ids),
        activity: old ? null : {},
      );

  test('a new answer needs one request', () async {
    final api = backend(['u1', 'u2']);
    await repository.load();
    expect(api.requests, [_mine]);
    expect(repository.patients!.map((p) => p.email),
        ['u1@exemple.test', 'u2@exemple.test']);
    expect(repository.patients!.first.activity, isNotNull);
    expect(repository.loading, isFalse);
  });

  test('an old answer asks for each patient', () async {
    final api = backend(['u1'], old: true);
    await repository.load();
    expect(api.requests, [_mine, _record('u1')]);
    expect(repository.patients!.single.data, isNotNull);
  });

  test('five records are asked one after the other, in the order of the list',
      () async {
    final api = backend(['u3', 'u1', 'u5', 'u2', 'u4'], old: true);
    final first = repository.load();
    final second = repository.load();
    await Future.wait([first, second]);
    expect(api.maxOpen, 1);
    expect(api.requests, [
      _mine,
      for (final id in ['u3', 'u1', 'u5', 'u2', 'u4']) _record(id),
    ]);
  });

  test('a failing patient is kept without data and can be retried', () async {
    final api = backend(['u1', 'u2', 'u3'], old: true)
      ..statuses['u2@exemple.test'] = 500
      ..statuses['u3@exemple.test'] = 500;
    await repository.load();
    expect(repository.patients!.map((p) => p.failed), [false, true, true]);
    expect(repository.failed, isFalse);

    api.statuses.clear();
    api.requests.clear();
    api.maxOpen = 0;
    await Future.wait([
      repository.retry('u2@exemple.test'),
      repository.retry('u3@exemple.test'),
    ]);
    expect(api.maxOpen, 1);
    expect(api.requests, [_record('u2'), _record('u3')]);
    expect(repository.patients!.every((p) => p.data != null), isTrue);
  });

  test('an empty list', () async {
    backend([]);
    await repository.load();
    expect(repository.patients, isEmpty);
  });

  test('a failed list can be loaded again', () async {
    final api = backend(['u1'])..statuses['/mine'] = 500;
    await repository.load();
    expect(repository.failed, isTrue);
    expect(repository.patients, isNull);
    api.statuses.clear();
    await repository.load();
    expect(repository.failed, isFalse);
    expect(repository.patients, hasLength(1));
  });

  test('a 401 ends the session and stores nothing', () async {
    backend(['u1'])
      ..statuses['/mine'] = 401
      ..statuses['/user/login'] = 401;
    await repository.load();
    expect(SessionManager.kind.value, SessionKind.none);
    expect(repository.patients, isNull);
    expect(repository.failed, isFalse);
    expect(repository.loading, isFalse);
  });

  test('a demo that starts during a load stops it and keeps no real patient',
      () async {
    final gate = Completer<void>();
    final api = backend(['u1', 'u2', 'u3'], old: true)
      ..gates['u1@exemple.test'] = gate;
    final load = repository.load();
    await _until(() => api.requests.length == 2);

    await DemoMode.activate(role: 'doctor');
    final demoRequests = <Uri>[];
    ApiService.setDemoClient(MockClient((request) async {
      demoRequests.add(request.url);
      return http.Response('{}', 404);
    }));
    gate.complete();
    await load;

    expect(api.requests, [_mine, _record('u1')]);
    expect(demoRequests, isEmpty);
    expect(repository.patients, isNull);
    expect(repository.loading, isFalse);
  });

  test('a change of session empties the list, both ways', () async {
    final api = backend(['u1']);
    await repository.load();
    await DemoMode.activate(role: 'doctor');
    expect(repository.patients, isNull);
    await repository.load();
    expect(repository.patients!.map((p) => p.email),
        isNot(contains('u1@exemple.test')));
    await DemoMode.deactivate();
    expect(repository.patients, isNull);
    expect(api.requests, [_mine]);
  });

  test('a sign-in as another doctor empties the list', () async {
    backend(['u1']);
    await repository.load();
    await SessionManager.saveUserData(
        {'email': 'altra@exemple.test', 'user_type': 'doctor'});
    expect(repository.patients, isNull);
  });

  test('adding fetches only the new record from an old backend', () async {
    final api = backend(['u1'], old: true);
    await repository.load();
    api.requests.clear();
    expect(await repository.add('u2@exemple.test'), isTrue);
    expect(api.requests,
        ['/user/doctor/patients/assign', _mine, _record('u2')]);
    expect(repository.patients!.map((p) => p.email),
        ['u1@exemple.test', 'u2@exemple.test']);
  });

  test('unlinking removes the row, also from a load begun before', () async {
    final gate = Completer<void>();
    final api = backend(['u1', 'u2']);
    await repository.load();
    api.gates['/mine'] = gate;
    final reload = repository.load();
    await _until(() => api.open == 1);
    final unlink = repository.unlink('u1@exemple.test');
    await _until(() => api.requests.last.endsWith('/unassign'));
    // The old list is on its way with the patient still in it.
    api.mine.add('u1');
    gate.complete();
    await reload;
    expect(await unlink, isTrue);
    expect(repository.patients!.map((p) => p.email), ['u2@exemple.test']);
  });

  test('a refused change keeps the list', () async {
    final api = backend(['u1'])..statuses['/unassign'] = 500;
    await repository.load();
    await expectLater(
        repository.unlink('u1@exemple.test'), throwsA(isA<ApiException>()));
    expect(repository.patients, hasLength(1));
    api.statuses['/assign'] = 500;
    await expectLater(
        repository.add('u2@exemple.test'), throwsA(isA<ApiException>()));
    expect(repository.patients, hasLength(1));
  });

  test('an answer after the session ended changes nothing', () async {
    final gate = Completer<void>();
    final api = backend(['u1'])..gates['/unassign'] = gate;
    await repository.load();
    final unlink = repository.unlink('u1@exemple.test');
    await _until(() => api.open == 1);
    await DemoMode.activate(role: 'doctor');
    gate.complete();
    expect(await unlink, isFalse);
    expect(repository.patients, isNull);
  });
}
