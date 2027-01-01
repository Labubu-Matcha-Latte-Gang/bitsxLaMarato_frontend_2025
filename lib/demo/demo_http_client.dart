import 'dart:convert';

import 'package:http/http.dart' as http;

import 'demo_data.dart';
import 'demo_store.dart';

/// In-memory HTTP client used when demo mode is active. Never performs real
/// network calls and returns 404 for unknown, auth or report endpoints.
class DemoHttpClient extends http.BaseClient {
  DemoHttpClient({
    this.role = 'patient',
    DemoStore? store,
    this.delay = const Duration(milliseconds: 300),
  }) : _store = store ?? DemoStore.instance;

  final String role;
  final DemoStore _store;
  final Duration delay;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (delay > Duration.zero) {
      await Future.delayed(delay);
    }

    final uri = request.url;
    final method = request.method.toUpperCase();
    final path = uri.path;
    final bodyText = await _readBody(request);
    final result = _route(method, path, uri.queryParameters, bodyText);
    final bytes = utf8.encode(json.encode(result.body));

    return http.StreamedResponse(
      Stream.value(bytes),
      result.status,
      headers: const {'content-type': 'application/json'},
      request: request,
    );
  }

  Future<String> _readBody(http.BaseRequest request) async {
    if (request is http.Request) return request.body;
    final bytes = await request.finalize().toBytes();
    return utf8.decode(bytes, allowMalformed: true);
  }

  _DemoResponse _route(
    String method,
    String path,
    Map<String, String> query,
    String rawBody,
  ) {
    // Sign-in, token refresh and registrations must end demo mode before
    // calling the real backend, so reaching them here is always an error.
    if (path.endsWith('/user/login') ||
        path.endsWith('/user/patient') ||
        path.endsWith('/user/doctor')) {
      return _notFound();
    }

    if (path.endsWith('/user') && !path.contains('doctor')) {
      if (method == 'GET') {
        return _DemoResponse(200, _store.currentProfile(role));
      }
      if (method == 'PUT' || method == 'PATCH') {
        final patch = _decodeMap(rawBody);
        return _DemoResponse(200, _store.updateProfile(role, patch));
      }
      if (method == 'DELETE') {
        return const _DemoResponse(200, {'status': 'deleted'});
      }
    }

    if (path.endsWith('/user/doctor/patients/mine') && method == 'GET') {
      final include = query['include'];
      if (include != null && include != 'activity') {
        return const _DemoResponse(422, {
          'message': 'El paràmetre include només accepta activity.',
        });
      }
      return _DemoResponse(
        200,
        _store.assignedPatients(includeActivity: include == 'activity'),
      );
    }

    if (path.endsWith('/user/doctor/patients/search') && method == 'GET') {
      final q = query['q'] ?? '';
      final limit = int.tryParse(query['limit'] ?? '') ?? 20;
      return _DemoResponse(200, _store.searchPatients(q, limit: limit));
    }

    if (path.endsWith('/user/doctor/patients/assign') && method == 'POST') {
      final emails = _decodeEmailList(rawBody);
      return _DemoResponse(200, _store.assignPatients(emails));
    }

    if (path.endsWith('/user/doctor/patients/unassign') && method == 'POST') {
      final emails = _decodeEmailList(rawBody);
      return _DemoResponse(200, _store.unassignPatients(emails));
    }

    final userPrefix = '/api/v1/user/';
    if (method == 'GET' && path.startsWith(userPrefix)) {
      final tail = Uri.decodeComponent(path.substring(userPrefix.length));
      if (tail.contains('@') && !tail.contains('/')) {
        final graphs = query['graphs'];
        if (graphs != null &&
            graphs != 'true' &&
            graphs != 'false' &&
            graphs != '0' &&
            graphs != '1') {
          return const _DemoResponse(422, {
            'message': 'El paràmetre graphs ha de ser cert o fals.',
          });
        }
        final data = _store.patientData(tail);
        return data == null ? _notFound() : _DemoResponse(200, data);
      }
    }

    if (path.contains('/report/')) {
      return const _DemoResponse(404, {
        'message': 'La descàrrega d’informes no està disponible en mode demo.',
      });
    }

    if (path.endsWith('/activity/recommended') && method == 'GET') {
      return _DemoResponse(200, DemoData.recommendedActivity);
    }

    if (path.endsWith('/activity/complete') && method == 'POST') {
      final body = _decodeMap(rawBody);
      final id = body['id']?.toString() ?? '';
      final scoreNum = body['score'];
      final secsNum = body['seconds_to_finish'];
      if (id.isEmpty || scoreNum is! num || secsNum is! num) {
        return const _DemoResponse(422, {
          'message': 'Falten camps obligatoris o tenen un format invàlid.',
        });
      }
      final score = scoreNum.toDouble();
      final seconds = secsNum.toDouble();
      if (score < 0 || score > 10 || seconds < 0) {
        return const _DemoResponse(422, {
          'message': 'La puntuació ha d’estar entre 0 i 10.',
        });
      }
      final result = _store.completeActivity(
        id: id,
        score: score,
        secondsToFinish: seconds,
      );
      return result == null ? _notFound() : _DemoResponse(200, result);
    }

    if (path.endsWith('/activity') && method == 'GET') {
      return _DemoResponse(200, _store.listActivities(query));
    }

    if (path.endsWith('/question/daily') && method == 'GET') {
      return _DemoResponse(200, DemoData.dailyQuestion);
    }

    if (path.endsWith('/question/diary') && method == 'GET') {
      return _DemoResponse(200, DemoData.diaryQuestion);
    }

    if (path.endsWith('/transcription/chunk') && method == 'POST') {
      return const _DemoResponse(200, {
        'status': 'accepted',
        'partial_text': '',
        'analysis': <String, dynamic>{},
      });
    }

    if (path.endsWith('/transcription/complete') && method == 'POST') {
      final body = _decodeMap(rawBody);
      final qid =
          body['question_id']?.toString() ?? DemoData.dailyQuestion['id'] as String;
      return _DemoResponse(200, _store.completeTranscription(qid));
    }

    if (path.endsWith('/qr') && method == 'POST') {
      final body = _decodeMap(rawBody);
      final dataUri = _store.qrDataUri(
        fillColor: body['fill_color']?.toString() ?? '#000000',
        backColor: body['back_color']?.toString() ?? '#FFFFFF',
      );
      return _DemoResponse(200, {'qr_code': dataUri});
    }

    if (path.endsWith('/llm-recommendation') && method == 'GET') {
      return _DemoResponse(200, DemoData.flashcardRecommendation);
    }

    return _notFound();
  }

  _DemoResponse _notFound() => const _DemoResponse(404, {
        'message': 'Ruta no disponible en mode demo.',
      });

  Map<String, dynamic> _decodeMap(String raw) {
    if (raw.isEmpty) return const {};
    try {
      final decoded = json.decode(raw);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return const {};
    }
  }

  List<String> _decodeEmailList(String raw) {
    final map = _decodeMap(raw);
    final list = map['patients'];
    if (list is! List) return const [];
    return list.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
  }
}

class _DemoResponse {
  const _DemoResponse(this.status, this.body);
  final int status;
  final Object body;
}
