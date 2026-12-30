import 'package:bitsxlamarato_frontend_2025/demo/clock.dart' as clock;
import 'package:bitsxlamarato_frontend_2025/demo/demo_data.dart';
import 'package:bitsxlamarato_frontend_2025/demo/demo_store.dart';
import 'package:flutter_test/flutter_test.dart';

int? _weeklyMean(
  List<Map<String, dynamic>> scores,
  DateTime today,
  int k,
) {
  final start = DateTime(today.year, today.month, today.day - (7 * k + 6));
  final end = DateTime(today.year, today.month, today.day - 7 * k + 1);
  final values = <double>[];
  for (final s in scores) {
    final dt = DateTime.parse(s['completed_at'] as String).toLocal();
    if (!dt.isBefore(start) && dt.isBefore(end)) {
      values.add((s['score'] as num).toDouble() * 10);
    }
  }
  if (values.isEmpty) return null;
  final sum = values.reduce((a, b) => a + b);
  return (sum / values.length).round();
}

int _activeDays14(
  Map<String, dynamic> activity,
  DateTime today,
) {
  final start = DateTime(today.year, today.month, today.day - 13);
  final end = DateTime(today.year, today.month, today.day + 1);
  final days = <DateTime>{};

  void addDate(String iso) {
    final dt = DateTime.parse(iso).toLocal();
    if (!dt.isBefore(start) && dt.isBefore(end)) {
      days.add(DateTime(dt.year, dt.month, dt.day));
    }
  }

  for (final s in (activity['scores'] as List).cast<Map<String, dynamic>>()) {
    addDate(s['completed_at'] as String);
  }
  for (final iso in (activity['sessions'] as List).cast<String>()) {
    addDate(iso);
  }
  return days.length;
}

void main() {
  test('clock.now returns a valid DateTime', () {
    final value = clock.now();
    expect(value, isA<DateTime>());
  });

  test(
      'Appendix C weekly values, changes, active days and flags hold on today, Monday, Sunday and 1 March',
      () {
    final referenceDates = [
      DateTime.now(),
      DateTime(2025, 12, 22, 12, 0), // Monday
      DateTime(2025, 12, 21, 12, 0), // Sunday
      DateTime(2025, 3, 1, 12, 0), // 1 March (non-leap)
      DateTime(2024, 3, 1, 12, 0), // 1 March (leap year)
    ];

    const expectedWeekly = {
      'demo@exemple.test': [95, 94, 95, 93, 91, 89, 87, 85],
      'maria@exemple.test': [61, 63, 62, 66, 68, 70, 71, 74],
      'joan@exemple.test': [70, 69, 71, 70, 72, 70, 71, 71],
      'pere@exemple.test': [82, 83, 81, 82, 83, 82],
    };
    const expectedChange = {
      'demo@exemple.test': -8,
      'maria@exemple.test': 8,
      'joan@exemple.test': 1,
      'pere@exemple.test': -1,
    };
    const expectedActiveDays = {
      'demo@exemple.test': 12,
      'maria@exemple.test': 10,
      'joan@exemple.test': 8,
      'pere@exemple.test': 2,
    };

    for (final ref in referenceDates) {
      final today = DateTime(ref.year, ref.month, ref.day);
      final store = DemoStore(nowFn: () => ref);
      final list = store.assignedPatients(includeActivity: true);

      expect(
        list.map((e) => e['email']).toList(),
        [
          'demo@exemple.test',
          'maria@exemple.test',
          'joan@exemple.test',
          'pere@exemple.test',
        ],
      );

      for (final entry in list) {
        final email = entry['email'] as String;
        final activity = entry['activity'] as Map<String, dynamic>;
        final detail = store.patientData(email)!;
        final scores =
            (detail['scores'] as List).cast<Map<String, dynamic>>();

        final windows = <int>[];
        for (var k = 7; k >= 0; k--) {
          final mean = _weeklyMean(scores, today, k);
          if (mean != null) windows.add(mean);
        }
        expect(windows, expectedWeekly[email], reason: '$email on $ref');

        final change = windows.last - windows[windows.length - 5];
        expect(change, expectedChange[email], reason: '$email on $ref');

        expect(_activeDays14(activity, today), expectedActiveDays[email],
            reason: '$email on $ref');

        final lastAt =
            DateTime.parse(activity['last_activity_at'] as String).toLocal();
        final daysAgo =
            today.difference(DateTime(lastAt.year, lastAt.month, lastAt.day)).inDays;
        final idle = daysAgo >= 7;
        final drop = !idle && change <= -5;
        if (email == 'demo@exemple.test') {
          expect(drop, isTrue);
          expect(idle, isFalse);
          expect(daysAgo, 0);
        } else if (email == 'pere@exemple.test') {
          expect(idle, isTrue);
          expect(daysAgo, 12);
        } else {
          expect(idle, isFalse);
          expect(drop, isFalse);
          expect(daysAgo, 1);
        }

        // Last 8 (or 6 for Pere) sessions carry the exact speech series.
        final sessions =
            (detail['sessions'] as List).cast<Map<String, dynamic>>();
        final tail = sessions.sublist(sessions.length - windows.length);
        expect(tail, hasLength(windows.length));
        if (email == 'demo@exemple.test') {
          expect(
            tail
                .map((s) => (s['metrics'] as Map)['topic_adherence'])
                .toList(),
            DemoData.speechMetricSeries['topic_adherence'],
          );
          expect(
            tail
                .map((s) => (s['metrics'] as Map)['pronoun_noun_ratio'])
                .toList(),
            DemoData.speechMetricSeries['pronoun_noun_ratio'],
          );
        }
      }

      // Anna Prova exists in search only and has no data.
      final anna = store.patientData('anna@exemple.test')!;
      expect(anna['scores'], isEmpty);
      expect(anna['sessions'], isEmpty);
      expect(anna['questions'], isEmpty);
    }
  });

  test('opening demo at 00:30 places today records one minute before now', () {
    final ref = DateTime(2025, 12, 22, 0, 30);
    final store = DemoStore(nowFn: () => ref);
    final list = store.assignedPatients(includeActivity: true);
    final demoActivity = list.first['activity'] as Map<String, dynamic>;
    final lastAt =
        DateTime.parse(demoActivity['last_activity_at'] as String).toLocal();
    expect(lastAt, DateTime(2025, 12, 22, 0, 29));
  });
}
