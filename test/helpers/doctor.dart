// A signed-in doctor with a fake backend. All people and figures are invented.
import 'dart:async';
import 'dart:convert';

import 'package:bitsxlamarato_frontend_2025/services/api_service.dart';
import 'package:bitsxlamarato_frontend_2025/services/demo_mode.dart';
import 'package:bitsxlamarato_frontend_2025/services/session_manager.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/test_secure_storage.dart';

const doctorEmail = 'metge@exemple.test';

Map<String, dynamic> profileJson(String id, String name, String surname) => {
      'email': '$id@exemple.test',
      'name': name,
      'surname': surname,
      'role': {'gender': 'female', 'age': 50, 'doctors': [doctorEmail]},
    };

Map<String, dynamic> recordJson(String id, String name, String surname) => {
      'patient': profileJson(id, name, surname),
      'scores': <Object>[],
      'questions': <Object>[],
      'graph_files': <Object>[],
    };

Future<void> signInDoctor() async {
  SharedPreferences.setMockInitialValues({});
  SessionManager.configure(secureStore: InMemorySecureStore());
  ApiService.reset();
  await DemoMode.deactivate();
  await SessionManager.saveToken('token');
  await SessionManager.saveUserData({
    'email': doctorEmail,
    'name': 'Laia',
    'surname': 'Prova',
    'user_type': 'doctor',
    'role': {'patients': <String>[]},
  });
}

Future<void> signOut() async {
  await DemoMode.deactivate();
  await SessionManager.logout();
  ApiService.reset();
}

/// The doctor's endpoints. [people] maps an id to name and surname; [mine] are
/// the linked ids. With [activity] null the backend is an old one.
class FakeBackend {
  FakeBackend({
    required this.people,
    required this.mine,
    this.activity,
  }) {
    ApiService.configure(client: MockClient(_handle));
  }

  final Map<String, (String, String)> people;
  final List<String> mine;
  final Map<String, Map<String, dynamic>>? activity;

  /// Path and query of every request, in order.
  final requests = <String>[];
  int open = 0;
  int maxOpen = 0;

  /// A patient's own record in place of the empty one, by id.
  final records = <String, Map<String, dynamic>>{};

  /// A request whose path ends with a key waits for its completer.
  final gates = <String, Completer<void>>{};

  /// A request whose path ends with one of these gets that status.
  final statuses = <String, int>{};

  Map<String, dynamic> _profile(String id) =>
      profileJson(id, people[id]!.$1, people[id]!.$2);

  Future<http.Response> _handle(http.Request request) async {
    final path = request.url.path.replaceFirst('/api/v1', '');
    requests.add(path + (request.url.hasQuery ? '?${request.url.query}' : ''));
    open++;
    if (open > maxOpen) maxOpen = open;
    try {
      // A real gap, so that two requests sent at once would overlap.
      await Future<void>.delayed(const Duration(milliseconds: 1));
      for (final gate in gates.entries) {
        if (path.endsWith(gate.key)) await gate.value.future;
      }
      for (final status in statuses.entries) {
        if (path.endsWith(status.key)) return _json({}, status.value);
      }
      return _route(request, path);
    } finally {
      open--;
    }
  }

  http.Response _route(http.Request request, String path) {
    if (path == '/user/doctor/patients/mine') {
      return _json([
        for (final id in mine)
          {
            ..._profile(id),
            if (activity != null) 'activity': activity![id] ?? {},
          },
      ]);
    }
    if (path == '/user/doctor/patients/search') {
      final q = request.url.queryParameters['q']!.toLowerCase();
      return _json({
        'query': q,
        'results': [
          for (final id in people.keys)
            if ('${people[id]!.$1} ${people[id]!.$2}'.toLowerCase().contains(q))
              _profile(id),
        ],
      });
    }
    if (path.startsWith('/user/doctor/patients/')) {
      final ids = [
        for (final email in (jsonDecode(request.body) as Map)['patients'])
          '$email'.split('@').first,
      ];
      path.endsWith('/assign') ? mine.addAll(ids) : mine.removeWhere(ids.contains);
      return _json({
        'email': doctorEmail,
        'name': 'Laia',
        'surname': 'Prova',
        'role': {
          'patients': [for (final id in mine) '$id@exemple.test'],
        },
      });
    }
    if (path.startsWith('/user/') && path.contains('@')) {
      final id = path.substring('/user/'.length).split('@').first;
      return _json(
          records[id] ?? recordJson(id, people[id]!.$1, people[id]!.$2));
    }
    return _json({}, 401);
  }

  static http.Response _json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: const {'content-type': 'application/json'});
}
