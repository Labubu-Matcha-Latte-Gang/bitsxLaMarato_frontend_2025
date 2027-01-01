import 'dart:convert';

import 'clock.dart' as clock;
import 'demo_data.dart';

class _PatientRecord {
  _PatientRecord({
    required this.spec,
    required this.scores,
    required this.sessions,
    required this.questions,
  });

  final DemoPatientSpec spec;
  final List<Map<String, dynamic>> scores;
  final List<Map<String, dynamic>> sessions;
  final List<Map<String, dynamic>> questions;
}

/// Shared in-memory state for the demo session, built relative to `now()`.
class DemoStore {
  DemoStore({DateTime Function()? nowFn})
      : _nowFn = nowFn ?? clock.now,
        _doctorProfile = Map<String, dynamic>.from(DemoData.doctorProfile) {
    _doctorProfile['role'] =
        Map<String, dynamic>.from(DemoData.doctorProfile['role'] as Map)
          ..['patients'] = List<String>.from(
            (DemoData.doctorProfile['role'] as Map)['patients'] as List,
          );
    _reset();
  }

  static DemoStore? _shared;

  /// Shared demo store for the current page load; cleared on reload or [resetShared].
  static DemoStore get instance => _shared ??= DemoStore();

  static void resetShared({DateTime Function()? nowFn}) {
    _shared = DemoStore(nowFn: nowFn);
  }

  final DateTime Function() _nowFn;
  final Map<String, dynamic> _doctorProfile;
  late Map<String, dynamic> _patientSessionProfile;
  final Map<String, _PatientRecord> _patients = {};
  final List<String> _assignedEmails = [];
  bool respondedToday = false;

  void _reset() {
    final current = _nowFn();
    _patients.clear();
    _assignedEmails.clear();
    respondedToday = false;
    _patientSessionProfile =
        DemoData.patientSessionProfile(respondedToday: false);

    for (final spec in DemoData.patients) {
      if (spec.initialAssigned) _assignedEmails.add(spec.email);
      _patients[spec.email] = _buildRecord(spec, current);
    }
    (_doctorProfile['role'] as Map<String, dynamic>)['patients'] =
        List<String>.from(_assignedEmails);
  }

  DateTime _dateAt(DateTime current, int daysAgo, int hour, int minute) {
    final today = DateTime(current.year, current.month, current.day);
    final candidate =
        DateTime(today.year, today.month, today.day - daysAgo, hour, minute);
    if (daysAgo == 0 && !candidate.isBefore(current)) {
      final before = current.subtract(const Duration(minutes: 1));
      return before.isBefore(today) ? today : before;
    }
    return candidate;
  }

  _PatientRecord _buildRecord(DemoPatientSpec spec, DateTime current) {
    if (spec.weeklyGlobal.isEmpty) {
      return _PatientRecord(spec: spec, scores: [], sessions: [], questions: []);
    }

    final scores = _buildScores(spec, current);
    final sessions = _buildSessions(spec, current);
    final questions = _buildQuestions(spec, current);
    return _PatientRecord(
      spec: spec,
      scores: scores,
      sessions: sessions,
      questions: questions,
    );
  }

  List<Map<String, dynamic>> _buildScores(
    DemoPatientSpec spec,
    DateTime current,
  ) {
    final s = spec.weeklyGlobal;
    final n = s.length;
    final chg = n >= 5 ? s.last - s[n - 5] : 0;

    final memPts = <int>[];
    final wordPts = <int>[];
    final concPts = <int>[];
    final memSec = <int>[];
    final wordSec = <int>[];
    final concSec = <int>[];

    for (var i = 0; i < n; i++) {
      if (spec.id == 'demo') {
        memPts.add(DemoData.demoMemorySeries[i]);
        wordPts.add(DemoData.demoWordsSeries[i]);
        concPts.add(DemoData.demoConcentrationSeries[i]);
        memSec.add(DemoData.demoMemorySeconds[i]);
        wordSec.add(DemoData.demoWordsSeconds[i]);
        concSec.add(DemoData.demoConcentrationSeconds[i]);
      } else {
        memPts.add(s[i] + i % 2);
        wordPts.add((s[i] + 5 - (s[i] - s[0]) * 0.3).round());
        concPts.add((s[i] - 6 + (s[i] - s[0]) * 0.3).round());
        memSec.add(_mixInt(DemoData.demoMemorySeconds, i, chg));
        wordSec.add(_mixInt(DemoData.demoWordsSeconds, i, chg));
        concSec.add(_mixInt(DemoData.demoConcentrationSeconds, i, chg));
      }
    }

    final out = <Map<String, dynamic>>[];
    // Oldest window to newest window so scores[] is ascending by date.
    for (var i = 0; i < n; i++) {
      final k = (n - 1 - i) + spec.windowsEndOffset;
      final days = _windowDays(spec, k);
      final dayTimes = <_TimedScore>[
        _TimedScore(
          activity: DemoData.activities[0], // Memory Animals
          daysAgo: days[0],
          hour: 7,
          minute: 50,
          points: memPts[i],
          seconds: memSec[i].toDouble(),
        ),
        _TimedScore(
          activity: DemoData.activities[2], // Wordle Fàcil
          daysAgo: days[1],
          hour: 10,
          minute: 20,
          points: wordPts[i],
          seconds: wordSec[i].toDouble(),
        ),
        _TimedScore(
          activity: DemoData.activities[11], // Stroop Test
          daysAgo: days[2],
          hour: 10,
          minute: 40,
          points: concPts[i],
          seconds: concSec[i].toDouble(),
        ),
      ]..sort((a, b) => b.daysAgo.compareTo(a.daysAgo));

      for (final item in dayTimes) {
        final at = _dateAt(current, item.daysAgo, item.hour, item.minute);
        out.add({
          'activity_id': item.activity['id'],
          'activity_title': item.activity['title'],
          'activity_type': item.activity['activity_type'],
          'completed_at': at.toUtc().toIso8601String(),
          'score': item.points / 10.0,
          'seconds_to_finish': item.seconds,
        });
      }
    }
    out.sort((a, b) =>
        (a['completed_at'] as String).compareTo(b['completed_at'] as String));
    return out;
  }

  List<int> _windowDays(DemoPatientSpec spec, int k) {
    if (k == 0) return spec.firstWindowDays;
    if (k == 1) {
      if (spec.id == 'pere') return [12, 13, 12];
      final active = <int>[];
      for (var d = 7; d <= 13; d++) {
        if (spec.active14[13 - d] == '1') active.add(d);
      }
      if (active.length >= 3) return active.sublist(0, 3);
    }
    return [7 * k, 7 * k + 1, 7 * k + 2];
  }

  List<Map<String, dynamic>> _buildSessions(
    DemoPatientSpec spec,
    DateTime current,
  ) {
    final n = spec.weeklyGlobal.length;
    final chg = n >= 5 ? spec.weeklyGlobal.last - spec.weeklyGlobal[n - 5] : 0;

    final series = <Map<String, num>>[];
    for (var i = 0; i < n; i++) {
      series.add({
        for (final entry in DemoData.speechMetricSeries.entries)
          entry.key: spec.id == 'demo'
              ? entry.value[i]
              : _mixNum(entry.value, i, chg),
      });
    }

    final active14Asc = <int>[];
    for (var d = 13; d >= 0; d--) {
      if (spec.active14.length == 14 && spec.active14[13 - d] == '1') {
        active14Asc.add(d);
      }
    }

    final sessions = <Map<String, dynamic>>[];
    if (spec.id == 'pere') {
      // Six values: four on older windows k=6..3, two on active days 13 and 12.
      final days = [42, 35, 28, 21, 13, 12];
      for (var i = 0; i < n; i++) {
        final d = days[i];
        final at = i == n - 1
            ? _dateAt(current, d, spec.lastHour, spec.lastMinute)
            : _dateAt(current, d, 10, 0);
        sessions.add({
          'created_at': at.toUtc().toIso8601String(),
          'metrics': series[i],
        });
      }
      return sessions;
    }

    // Extra sessions on older active days in the 14-day window go before the
    // eight-value series so the last eight sessions match the speech series.
    final extraCount = active14Asc.length - n;
    for (var idx = 0; idx < active14Asc.length; idx++) {
      final d = active14Asc[idx];
      final seriesIndex = idx < extraCount ? 0 : idx - extraCount;
      final isLast = idx == active14Asc.length - 1;
      final at = isLast
          ? _dateAt(current, d, spec.lastHour, spec.lastMinute)
          : _dateAt(current, d, 9, 0);
      sessions.add({
        'created_at': at.toUtc().toIso8601String(),
        'metrics': Map<String, num>.from(series[seriesIndex]),
      });
    }
    return sessions;
  }

  List<Map<String, dynamic>> _buildQuestions(
    DemoPatientSpec spec,
    DateTime current,
  ) {
    final dailyAt = _dateAt(
      current,
      spec.lastDaysAgo,
      spec.lastHour,
      spec.lastMinute,
    );
    final diaryAt = _dateAt(current, spec.diaryDaysAgo, 18, 0);
    return [
      {
        'question': DemoData.dailyQuestion,
        'answered_at': dailyAt.toUtc().toIso8601String(),
        'answer_text': spec.dailyAnswer,
        'analysis': Map<String, double>.from(DemoData.answerMetrics),
      },
      {
        'question': DemoData.diaryQuestion,
        'answered_at': diaryAt.toUtc().toIso8601String(),
        'answer_text': spec.diaryAnswer,
        'analysis': Map<String, double>.from(DemoData.answerMetrics),
      },
    ];
  }

  int _mixInt(List<int> base, int i, int chg) {
    if (chg >= 5) return base[7 - i];
    return ((base[i] + base[7 - i]) / 2 + (i % 2)).round();
  }

  num _mixNum(List<num> base, int i, int chg) {
    if (chg >= 5) return base[7 - i];
    final v = base[i];
    if (v is int) {
      return ((v + base[7 - i]) / 2 + (i % 2)).round();
    }
    return (v + base[7 - i]) / 2;
  }

  Map<String, dynamic> currentProfile(String role) => role == 'doctor'
      ? _doctorSnapshot()
      : Map<String, dynamic>.from(_patientSessionProfile)
    ..['already_responded_today'] = respondedToday;

  Map<String, dynamic> updateProfile(String role, Map<String, dynamic> patch) {
    final target = role == 'doctor' ? _doctorProfile : _patientSessionProfile;
    for (final key in ['name', 'surname']) {
      if (patch[key] != null) target[key] = patch[key];
    }
    final roleMap = Map<String, dynamic>.from(target['role'] as Map);
    for (final key in [
      'ailments',
      'gender',
      'age',
      'treatments',
      'height_cm',
      'weight_kg',
      'doctors',
      'patients',
    ]) {
      if (patch.containsKey(key) && patch[key] != null) {
        roleMap[key] = patch[key];
      }
    }
    target['role'] = roleMap;
    return currentProfile(role);
  }

  Map<String, dynamic> _doctorSnapshot() {
    final out = Map<String, dynamic>.from(_doctorProfile);
    final roleMap = Map<String, dynamic>.from(out['role'] as Map);
    roleMap['patients'] = List<String>.from(_assignedEmails);
    out['role'] = roleMap;
    return out;
  }

  List<Map<String, dynamic>> assignedPatients({required bool includeActivity}) {
    final current = _nowFn();
    final cutoff = DateTime(current.year, current.month, current.day - 63);
    return [
      for (final email in _assignedEmails)
        if (_patients[email] case final rec?)
          _patientListEntry(
            rec,
            includeActivity: includeActivity,
            cutoff: cutoff,
          ),
    ];
  }

  Map<String, dynamic> _patientListEntry(
    _PatientRecord rec, {
    required bool includeActivity,
    required DateTime cutoff,
  }) {
    final entry = DemoData.patientProfileJson(rec.spec);
    if (!includeActivity) return entry;

    final scores = rec.scores
        .where((s) {
          final dt = DateTime.tryParse(s['completed_at'] as String)?.toLocal();
          return dt != null && !dt.isBefore(cutoff);
        })
        .map((s) => {
              'activity_title': s['activity_title'],
              'activity_type': s['activity_type'],
              'completed_at': s['completed_at'],
              'score': s['score'],
              'seconds_to_finish': s['seconds_to_finish'],
            })
        .toList();

    final sessions = rec.sessions
        .map((s) => s['created_at'] as String)
        .where((iso) {
          final dt = DateTime.tryParse(iso)?.toLocal();
          return dt != null && !dt.isBefore(cutoff);
        })
        .toList();

    final allDates = <DateTime>[
      for (final s in rec.scores)
        if (DateTime.tryParse(s['completed_at'] as String) case final d?) d,
      for (final s in rec.sessions)
        if (DateTime.tryParse(s['created_at'] as String) case final d?) d,
      for (final q in rec.questions)
        if (DateTime.tryParse(q['answered_at'] as String) case final d?) d,
    ];
    allDates.sort();
    final lastIso = allDates.isEmpty ? null : allDates.last.toUtc().toIso8601String();

    entry['activity'] = {
      'scores': scores,
      'sessions': sessions,
      'last_activity_at': lastIso,
      'answers': rec.questions.length,
    };
    return entry;
  }

  Map<String, dynamic> searchPatients(String query, {int limit = 20}) {
    final foldedQuery = _fold(query.trim());
    final results = <Map<String, dynamic>>[];
    if (foldedQuery.isNotEmpty) {
      for (final rec in _patients.values) {
        final full =
            '${rec.spec.name} ${rec.spec.surname} ${rec.spec.email}';
        if (_fold(full).contains(foldedQuery)) {
          results.add(DemoData.patientProfileJson(rec.spec));
          if (results.length >= limit) break;
        }
      }
    }
    return {'query': query, 'results': results};
  }

  Map<String, dynamic> assignPatients(List<String> emails) {
    for (final email in emails) {
      if (_patients.containsKey(email) && !_assignedEmails.contains(email)) {
        _assignedEmails.add(email);
      }
    }
    return _doctorSnapshot();
  }

  Map<String, dynamic> unassignPatients(List<String> emails) {
    _assignedEmails.removeWhere(emails.contains);
    return _doctorSnapshot();
  }

  Map<String, dynamic>? patientData(String email) {
    final rec = _patients[email];
    if (rec == null) return null;
    return {
      'patient': DemoData.patientProfileJson(rec.spec),
      'scores': List<Map<String, dynamic>>.from(rec.scores),
      'questions': List<Map<String, dynamic>>.from(rec.questions),
      'sessions': List<Map<String, dynamic>>.from(rec.sessions),
      'graph_files': <Map<String, dynamic>>[],
    };
  }

  List<Map<String, dynamic>> listActivities(Map<String, String> query) {
    Iterable<Map<String, dynamic>> items = DemoData.activities;

    final id = query['id'];
    if (id != null && id.isNotEmpty) {
      items = items.where((a) => a['id'] == id);
    }
    final title = query['title'];
    if (title != null && title.isNotEmpty) {
      final t = _fold(title);
      items = items.where((a) => _fold(a['title'] as String).contains(t));
    }
    final search = query['search'];
    if (search != null && search.isNotEmpty) {
      final s = _fold(search);
      items = items.where((a) =>
          _fold('${a['title']} ${a['description']}').contains(s));
    }
    final type = query['activity_type'];
    if (type != null && type.isNotEmpty) {
      items = items.where((a) => a['activity_type'] == type);
    }
    final diff = double.tryParse(query['difficulty'] ?? '');
    if (diff != null) {
      items = items.where((a) => (a['difficulty'] as num).toDouble() == diff);
    }
    final diffMin = double.tryParse(query['difficulty_min'] ?? '');
    if (diffMin != null) {
      items =
          items.where((a) => (a['difficulty'] as num).toDouble() >= diffMin);
    }
    final diffMax = double.tryParse(query['difficulty_max'] ?? '');
    if (diffMax != null) {
      items =
          items.where((a) => (a['difficulty'] as num).toDouble() <= diffMax);
    }
    return items.map((a) => Map<String, dynamic>.from(a)).toList();
  }

  Map<String, dynamic>? completeActivity({
    required String id,
    required double score,
    required double secondsToFinish,
  }) {
    final activity = DemoData.activities.cast<Map<String, dynamic>?>().firstWhere(
          (a) => a!['id'] == id,
          orElse: () => null,
        );
    if (activity == null) return null;

    final completedAt = _nowFn().toUtc().toIso8601String();
    final rec = _patients[DemoData.demoPatientEmail];
    rec?.scores.add({
      'activity_id': activity['id'],
      'activity_title': activity['title'],
      'activity_type': activity['activity_type'],
      'completed_at': completedAt,
      'score': score,
      'seconds_to_finish': secondsToFinish,
    });
    return {
      'patient': Map<String, dynamic>.from(_patientSessionProfile),
      'activity': Map<String, dynamic>.from(activity),
      'completed_at': completedAt,
      'score': score,
      'seconds_to_finish': secondsToFinish,
    };
  }

  Map<String, dynamic> completeTranscription(String questionId) {
    final current = _nowFn();
    final rec = _patients[DemoData.demoPatientEmail];
    final isDiary = questionId == DemoData.diaryQuestion['id'];
    if (rec != null) {
      rec.sessions.add({
        'created_at': current.toUtc().toIso8601String(),
        'metrics': {
          for (final entry in DemoData.speechMetricSeries.entries)
            entry.key: entry.value.last,
        },
      });
      final question =
          isDiary ? DemoData.diaryQuestion : DemoData.dailyQuestion;
      rec.questions.removeWhere((q) => (q['question'] as Map)['id'] == questionId);
      rec.questions.add({
        'question': question,
        'answered_at': current.toUtc().toIso8601String(),
        'answer_text': DemoData.sampleTranscript,
        'analysis': Map<String, double>.from(DemoData.answerMetrics),
      });
    }
    if (!isDiary) respondedToday = true;
    return {
      'status': 'completed',
      'transcription': DemoData.sampleTranscript,
      'question_id': questionId,
      'analysis': Map<String, double>.from(DemoData.answerMetrics),
    };
  }

  String qrDataUri({String fillColor = '#000000', String backColor = '#FFFFFF'}) {
    final fill = _hexColor(fillColor, '#000000');
    final back = _hexColor(backColor, '#FFFFFF');
    final svg = '<svg viewBox="-2 -2 37 37" shape-rendering="crispEdges" '
        'xmlns="http://www.w3.org/2000/svg">'
        '<rect x="-2" y="-2" width="37" height="37" fill="$back"/>'
        '<path d="${DemoData.qrPath}" fill="$fill"/></svg>';
    return 'data:image/svg+xml;base64,${base64Encode(utf8.encode(svg))}';
  }

  static String _hexColor(String raw, String fallback) {
    final cleaned = raw.trim().replaceFirst('#', '');
    if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(cleaned)) return '#$cleaned';
    return fallback;
  }

  static String _fold(String input) {
    const map = {
      'à': 'a',
      'á': 'a',
      'ä': 'a',
      'â': 'a',
      'è': 'e',
      'é': 'e',
      'ë': 'e',
      'ê': 'e',
      'ì': 'i',
      'í': 'i',
      'ï': 'i',
      'î': 'i',
      'ò': 'o',
      'ó': 'o',
      'ö': 'o',
      'ô': 'o',
      'ù': 'u',
      'ú': 'u',
      'ü': 'u',
      'û': 'u',
      'ç': 'c',
      'ñ': 'n',
      '·': '',
    };
    final lower = input.toLowerCase();
    final buf = StringBuffer();
    for (var i = 0; i < lower.length; i++) {
      final ch = lower[i];
      buf.write(map[ch] ?? ch);
    }
    return buf.toString();
  }
}

class _TimedScore {
  const _TimedScore({
    required this.activity,
    required this.daysAgo,
    required this.hour,
    required this.minute,
    required this.points,
    required this.seconds,
  });

  final Map<String, dynamic> activity;
  final int daysAgo;
  final int hour;
  final int minute;
  final int points;
  final double seconds;
}
