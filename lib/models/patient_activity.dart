import 'user_models.dart';

/// Activity summary returned per patient when requesting
/// `GET /api/v1/user/doctor/patients/mine?include=activity` (backend B02).
class PatientActivity {
  const PatientActivity({
    required this.scores,
    required this.sessions,
    this.lastActivityAt,
    required this.answers,
  });

  final List<ScoreSummary> scores;
  final List<String> sessions;
  final String? lastActivityAt;
  final int answers;

  factory PatientActivity.fromJson(Map<String, dynamic> json) {
    final scoresJson = (json['scores'] as List?) ?? const [];
    final sessionsJson = (json['sessions'] as List?) ?? const [];
    final rawLast = json['last_activity_at']?.toString();
    return PatientActivity(
      scores: scoresJson
          .whereType<Map<String, dynamic>>()
          .map(ScoreSummary.fromJson)
          .toList(),
      sessions: sessionsJson.map((e) => e.toString()).toList(),
      lastActivityAt: (rawLast != null && rawLast.isNotEmpty) ? rawLast : null,
      answers: (json['answers'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Entry in `GET /api/v1/user/doctor/patients/mine?include=activity`.
class DoctorPatient {
  const DoctorPatient({
    required this.profile,
    this.activity,
  });

  final UserProfile profile;
  final PatientActivity? activity;

  factory DoctorPatient.fromJson(Map<String, dynamic> json) {
    final rawActivity = json['activity'];
    return DoctorPatient(
      profile: UserProfile.fromJson(json),
      activity: rawActivity is Map<String, dynamic>
          ? PatientActivity.fromJson(rawActivity)
          : null,
    );
  }
}

/// Spoken transcription session entry returned in `GET /api/v1/user/{email}`
/// (backend B03).
class PatientSession {
  const PatientSession({
    required this.createdAt,
    required this.metrics,
  });

  final String createdAt;
  final Map<String, double> metrics;

  factory PatientSession.fromJson(Map<String, dynamic> json) {
    final rawMetrics = (json['metrics'] as Map?) ?? const {};
    final parsed = <String, double>{};
    rawMetrics.forEach((key, value) {
      if (value is num) {
        parsed[key.toString()] = value.toDouble();
      }
    });
    return PatientSession(
      createdAt: json['created_at']?.toString() ?? '',
      metrics: parsed,
    );
  }
}
