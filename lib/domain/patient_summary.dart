/// Pure derivation of doctor metrics and status text from raw patient
/// scores, sessions and answers (Plan 3.6, Spec 5, D923-956).
library;

import '../models/patient_activity.dart';
import '../models/user_models.dart';
import 'dates.dart';
import 'review_rules.dart';

enum SummaryTrend { down, flat, up }

const List<String> summaryAreas = ['Memòria', 'Paraules', 'Concentració'];

/// Summary derived for one patient relative to [now].
class PatientSummary {
  const PatientSummary({
    required this.today,
    required this.windowEnds,
    required this.globalWeekly,
    required this.areaWeekly,
    required this.latestScore,
    required this.change4Weeks,
    required this.topArea,
    required this.topAreaChange,
    required this.trend,
    required this.lastActivity,
    required this.daysSinceLast,
    required this.activeDays14,
    required this.active14Bits,
    required this.hasAnyActivity,
    required this.reviewReason,
    required this.sentence,
  });

  /// Local calendar midnight of the reference day.
  final DateTime today;

  /// End dates (`today - 7*k`) of the 8 weekly windows, oldest first (`k=7..0`).
  final List<DateTime> windowEnds;

  /// Weekly global points (`0..100`, rounded mean), `null` for empty windows.
  final List<int?> globalWeekly;

  /// Weekly points per area (`Memòria`, `Paraules`, `Concentració`).
  final Map<String, List<int?>> areaWeekly;

  /// Most recent non-null weekly global score, or `null` if none in 8 weeks.
  final int? latestScore;

  /// Latest weekly score minus the window 4 earlier, or `null` if empty.
  final int? change4Weeks;

  /// Area whose 4-week change moved furthest in the global change direction.
  final String? topArea;
  final int? topAreaChange;

  final SummaryTrend trend;

  /// Latest timestamp over all scores, spoken sessions and answers.
  final DateTime? lastActivity;

  /// Calendar days from [lastActivity] to [today], or `null` when no activity.
  final int? daysSinceLast;

  /// Distinct active days in `[today - 13 .. today]` (0..14).
  final int activeDays14;

  /// 14-bit strip (`true` = active), oldest (`today - 13`) to newest (`today`).
  final List<bool> active14Bits;

  final bool hasAnyActivity;

  /// Reason string shown under "Per revisar", or `null` when nothing is flagged.
  final String? reviewReason;

  /// Summary sentence at the top of the patient detail screen (D954 + App B).
  final String sentence;

  bool get needsReview => reviewReason != null;
}

/// Maps a score record to one of `Memòria`, `Paraules`, `Concentració`, or
/// `null` (when it counts toward Global only).
String? scoreArea(ScoreSummary score) {
  final title = score.activityTitle.toLowerCase();
  final type = (score.activityType ?? '').toLowerCase();
  if (title.contains('memory')) return 'Memòria';
  if (type == 'words' || title.contains('wordle')) return 'Paraules';
  if (type == 'concentration' || title.contains('stroop')) return 'Concentració';
  return null;
}

/// Formats signed change with typographic minus (`−8`, `+8`, `0`), matching D927.
String formatSignedDelta(int delta) {
  if (delta < 0) return '−${delta.abs()}';
  if (delta > 0) return '+$delta';
  return '0';
}

SummaryTrend trendFromChange(int? change) {
  if (change == null) return SummaryTrend.flat;
  if (change <= -dropPoints) return SummaryTrend.down;
  if (change >= dropPoints) return SummaryTrend.up;
  return SummaryTrend.flat;
}

DateTime _utcCalendar(DateTime dt) {
  final local = dt.toLocal();
  return DateTime.utc(local.year, local.month, local.day);
}

int? _latestChange(List<int?> series) {
  final lastIdx = series.lastIndexWhere((v) => v != null);
  if (lastIdx < dropWeeks) return null;
  final prev = series[lastIdx - dropWeeks];
  if (prev == null) return null;
  return series[lastIdx]! - prev;
}

/// Derives [PatientSummary] from [PatientActivity] returned by B02.
PatientSummary summarizePatientActivity(
  PatientActivity? activity, {
  DateTime? now,
}) {
  if (activity == null) {
    return summarizeRaw(scores: const [], sessions: const [], now: now);
  }
  return summarizeRaw(
    scores: activity.scores,
    sessions: activity.sessions,
    lastActivityHint: activity.lastActivityAt,
    extraActivityCount: activity.answers,
    now: now,
  );
}

/// Derives [PatientSummary] from [PatientDataResponse] returned by B03 / old API.
PatientSummary summarizePatientData(
  PatientDataResponse data, {
  DateTime? now,
}) {
  return summarizeRaw(
    scores: data.scores,
    sessions: data.sessions.map((s) => s.createdAt).toList(),
    answers: data.questions.map((q) => q.answeredAt).toList(),
    now: now,
  );
}

/// Core pure derivation shared by list and detail summaries (Plan 3.6).
PatientSummary summarizeRaw({
  required List<ScoreSummary> scores,
  List<String> sessions = const [],
  List<String> answers = const [],
  String? lastActivityHint,
  int extraActivityCount = 0,
  DateTime? now,
}) {
  final localNow = (now ?? DateTime.now()).toLocal();
  final today = DateTime(localNow.year, localNow.month, localNow.day);
  final todayUtc = DateTime.utc(today.year, today.month, today.day);

  const windowCount = 8;
  final windowEnds = List<DateTime>.generate(windowCount, (i) {
    final k = windowCount - 1 - i;
    return DateTime(today.year, today.month, today.day - 7 * k);
  }, growable: false);

  final globalBuckets = List<List<double>>.generate(windowCount, (_) => []);
  final areaBuckets = <String, List<List<double>>>{
    for (final a in summaryAreas)
      a: List<List<double>>.generate(windowCount, (_) => []),
  };

  final active14Bits = List<bool>.filled(14, false);
  DateTime? latest;

  void recordTimestamp(DateTime dt) {
    if (latest == null || dt.isAfter(latest!)) latest = dt;
    final daysAgo = todayUtc.difference(_utcCalendar(dt)).inDays;
    if (daysAgo >= 0 && daysAgo < 14) {
      active14Bits[13 - daysAgo] = true;
    }
  }

  for (final score in scores) {
    final dt = parseBackendDate(score.completedAt);
    if (dt == null) continue;
    recordTimestamp(dt);

    final daysAgo = todayUtc.difference(_utcCalendar(dt)).inDays;
    if (daysAgo >= 0 && daysAgo < windowCount * 7) {
      final k = daysAgo ~/ 7;
      final index = windowCount - 1 - k;
      final points = score.score * 10.0;
      globalBuckets[index].add(points);
      final area = scoreArea(score);
      if (area != null) {
        areaBuckets[area]![index].add(points);
      }
    }
  }

  for (final raw in sessions) {
    final dt = parseBackendDate(raw);
    if (dt != null) recordTimestamp(dt);
  }
  for (final raw in answers) {
    final dt = parseBackendDate(raw);
    if (dt != null) recordTimestamp(dt);
  }
  final hintDt = parseBackendDate(lastActivityHint);
  if (hintDt != null && (latest == null || hintDt.isAfter(latest!))) {
    latest = hintDt;
  }

  List<int?> meanSeries(List<List<double>> buckets) => List<int?>.generate(
        windowCount,
        (i) => buckets[i].isEmpty
            ? null
            : (buckets[i].reduce((a, b) => a + b) / buckets[i].length).round(),
        growable: false,
      );

  final globalWeekly = meanSeries(globalBuckets);
  final areaWeekly = {
    for (final a in summaryAreas) a: meanSeries(areaBuckets[a]!),
  };

  final lastGlobalIdx = globalWeekly.lastIndexWhere((v) => v != null);
  final latestScore = lastGlobalIdx >= 0 ? globalWeekly[lastGlobalIdx] : null;
  final change4Weeks = _latestChange(globalWeekly);
  final trend = trendFromChange(change4Weeks);

  String? topArea;
  int? topAreaChange;
  if (change4Weeks != null && change4Weeks != 0 && lastGlobalIdx >= dropWeeks) {
    final prevIdx = lastGlobalIdx - dropWeeks;
    for (final area in summaryAreas) {
      final s = areaWeekly[area]!;
      final curr = s[lastGlobalIdx];
      final prev = s[prevIdx];
      if (curr == null || prev == null) continue;
      final diff = curr - prev;
      // Only consider areas moving in the same direction as the global change.
      if (change4Weeks < 0 ? diff >= 0 : diff <= 0) continue;
      if (topArea == null ||
          (change4Weeks < 0 ? diff < topAreaChange! : diff > topAreaChange!)) {
        topArea = area;
        topAreaChange = diff;
      }
    }
  }

  final activeDays14 = active14Bits.where((b) => b).length;
  final daysSinceLast =
      latest == null ? null : todayUtc.difference(_utcCalendar(latest!)).inDays;
  final hasAnyActivity =
      latest != null || scores.isNotEmpty || sessions.isNotEmpty || answers.isNotEmpty || extraActivityCount > 0;

  String? reviewReason;
  if (hasAnyActivity) {
    if (daysSinceLast != null && daysSinceLast >= idleDays) {
      reviewReason = 'Fa $daysSinceLast dies sense activitat';
    } else if (change4Weeks != null && change4Weeks <= -dropPoints) {
      reviewReason =
          'Baixa ${change4Weeks.abs()} punts en $dropWeeks setmanes';
    }
  }

  final String sentence;
  if (daysSinceLast != null && daysSinceLast >= idleDays) {
    if (change4Weeks == null) {
      sentence = 'Fa $daysSinceLast dies que no hi ha activitat.';
    } else if (change4Weeks.abs() < dropPoints) {
      sentence =
          'Fa $daysSinceLast dies que no hi ha activitat. Fins llavors, la puntuació global era estable.';
    } else if (change4Weeks < 0) {
      sentence =
          'Fa $daysSinceLast dies que no hi ha activitat. Fins llavors, la puntuació global havia baixat ${change4Weeks.abs()} punts en $dropWeeks setmanes.';
    } else {
      sentence =
          'Fa $daysSinceLast dies que no hi ha activitat. Fins llavors, la puntuació global havia pujat $change4Weeks punts en $dropWeeks setmanes.';
    }
  } else if (change4Weeks == null) {
    sentence = 'Encara no hi ha prou setmanes per calcular el canvi.';
  } else if (change4Weeks.abs() < dropPoints) {
    sentence =
        'La puntuació global s’ha mantingut estable les darreres $dropWeeks setmanes.';
  } else {
    final dirWord = change4Weeks < 0 ? 'baixat' : 'pujat';
    final areaPart = (topArea != null && topAreaChange != null)
        ? ' On més canvia és en ${topArea.toLowerCase()} (${formatSignedDelta(topAreaChange)}).'
        : '';
    sentence =
        'La puntuació global ha $dirWord ${change4Weeks.abs()} punts en $dropWeeks setmanes.$areaPart';
  }

  return PatientSummary(
    today: today,
    windowEnds: windowEnds,
    globalWeekly: globalWeekly,
    areaWeekly: areaWeekly,
    latestScore: latestScore,
    change4Weeks: change4Weeks,
    topArea: topArea,
    topAreaChange: topAreaChange,
    trend: trend,
    lastActivity: latest,
    daysSinceLast: daysSinceLast,
    activeDays14: activeDays14,
    active14Bits: List<bool>.unmodifiable(active14Bits),
    hasAnyActivity: hasAnyActivity,
    reviewReason: reviewReason,
    sentence: sentence,
  );
}

/// Orders patients with review flags first while preserving relative order.
List<T> orderPatientsForDoctor<T>(
  List<T> patients,
  PatientSummary Function(T item) summaryOf,
) {
  final review = <T>[];
  final rest = <T>[];
  for (final item in patients) {
    if (summaryOf(item).needsReview) {
      review.add(item);
    } else {
      rest.add(item);
    }
  }
  return [...review, ...rest];
}
