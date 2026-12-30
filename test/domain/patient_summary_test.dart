import 'package:bitsxlamarato_frontend_2025/demo/demo_store.dart';
import 'package:bitsxlamarato_frontend_2025/domain/dates.dart';
import 'package:bitsxlamarato_frontend_2025/domain/patient_summary.dart';
import 'package:bitsxlamarato_frontend_2025/models/patient_activity.dart';
import 'package:bitsxlamarato_frontend_2025/models/user_models.dart';
import 'package:flutter_test/flutter_test.dart';

ScoreSummary _score({
  required String title,
  String? type,
  required DateTime at,
  required int points,
}) {
  return ScoreSummary(
    activityId: 'id',
    activityTitle: title,
    activityType: type,
    completedAt: at.toUtc().toIso8601String(),
    score: points / 10.0,
    secondsToFinish: 60,
  );
}

void main() {
  final refNow = DateTime(2025, 12, 22, 12, 0);

  test('4-point and 5-point changes at the exact review edges', () {
    final prevAt = DateTime(2025, 12, 22 - 28, 10, 0);
    final nowAt = DateTime(2025, 12, 22, 10, 0);

    final drop4 = summarizeRaw(
      scores: [
        _score(title: 'Memory Animals', at: prevAt, points: 84),
        _score(title: 'Memory Animals', at: nowAt, points: 80),
      ],
      now: refNow,
    );
    expect(drop4.change4Weeks, -4);
    expect(drop4.trend, SummaryTrend.flat);
    expect(drop4.reviewReason, isNull);
    expect(
      drop4.sentence,
      'La puntuació global s’ha mantingut estable les darreres 4 setmanes.',
    );

    final drop5 = summarizeRaw(
      scores: [
        _score(title: 'Memory Animals', at: prevAt, points: 85),
        _score(title: 'Memory Animals', at: nowAt, points: 80),
      ],
      now: refNow,
    );
    expect(drop5.change4Weeks, -5);
    expect(drop5.trend, SummaryTrend.down);
    expect(drop5.reviewReason, 'Baixa 5 punts en 4 setmanes');
    expect(drop5.topArea, 'Memòria');
    expect(
      drop5.sentence,
      'La puntuació global ha baixat 5 punts en 4 setmanes. On més canvia és en memòria (−5).',
    );

    final drop6 = summarizeRaw(
      scores: [
        _score(title: 'Memory Animals', at: prevAt, points: 86),
        _score(title: 'Memory Animals', at: nowAt, points: 80),
      ],
      now: refNow,
    );
    expect(drop6.change4Weeks, -6);
    expect(drop6.trend, SummaryTrend.down);
    expect(drop6.reviewReason, 'Baixa 6 punts en 4 setmanes');

    final up4 = summarizeRaw(
      scores: [
        _score(title: 'Wordle Fàcil', type: 'words', at: prevAt, points: 70),
        _score(title: 'Wordle Fàcil', type: 'words', at: nowAt, points: 74),
      ],
      now: refNow,
    );
    expect(up4.trend, SummaryTrend.flat);

    final up5 = summarizeRaw(
      scores: [
        _score(title: 'Wordle Fàcil', type: 'words', at: prevAt, points: 70),
        _score(title: 'Wordle Fàcil', type: 'words', at: nowAt, points: 75),
      ],
      now: refNow,
    );
    expect(up5.trend, SummaryTrend.up);
    expect(up5.reviewReason, isNull);
    expect(
      up5.sentence,
      'La puntuació global ha pujat 5 punts en 4 setmanes. On més canvia és en paraules (+5).',
    );
  });

  test('idle edges at 6, 7 and 70 days through both API response types and inactive change wording', () {
    final prevAt = DateTime(2025, 12, 22 - 35, 10, 0);

    final idle6 = summarizeRaw(
      scores: [
        _score(title: 'Memory Animals', at: prevAt, points: 80),
        _score(
          title: 'Memory Animals',
          at: DateTime(2025, 12, 22 - 6, 10, 0),
          points: 80,
        ),
      ],
      now: refNow,
    );
    expect(idle6.daysSinceLast, 6);
    expect(idle6.reviewReason, isNull);

    // 7 days idle with a real drop (must NOT say "era estable").
    final idle7WithDrop = summarizeRaw(
      scores: [
        _score(title: 'Stroop Test', type: 'concentration', at: prevAt, points: 90),
        _score(
          title: 'Stroop Test',
          type: 'concentration',
          at: DateTime(2025, 12, 22 - 7, 10, 0),
          points: 82,
        ),
      ],
      now: refNow,
    );
    expect(idle7WithDrop.daysSinceLast, 7);
    expect(idle7WithDrop.reviewReason, 'Fa 7 dies sense activitat');
    expect(
      idle7WithDrop.sentence,
      'Fa 7 dies que no hi ha activitat. Fins llavors, la puntuació global havia baixat 8 punts en 4 setmanes.',
    );

    // 70 days idle via B02 PatientActivity (scores trimmed after 63 days, lastActivityAt filled).
    final day70 = DateTime(2025, 12, 22 - 70, 14, 15);
    final b02Idle70 = summarizePatientActivity(
      PatientActivity(
        scores: const [],
        sessions: const [],
        lastActivityAt: day70.toUtc().toIso8601String(),
        answers: 1,
      ),
      now: refNow,
    );
    expect(b02Idle70.latestScore, isNull);
    expect(b02Idle70.globalWeekly, everyElement(isNull));
    expect(b02Idle70.daysSinceLast, 70);
    expect(b02Idle70.reviewReason, 'Fa 70 dies sense activitat');
    expect(
      b02Idle70.sentence,
      'Fa 70 dies que no hi ha activitat.',
    );

    // Inactive with a measured flat change (< 5) keeps "era estable".
    final idle7Flat = summarizeRaw(
      scores: [
        _score(title: 'Memory Animals', at: prevAt, points: 80),
        _score(
          title: 'Memory Animals',
          at: DateTime(2025, 12, 22 - 7, 10, 0),
          points: 82,
        ),
      ],
      now: refNow,
    );
    expect(idle7Flat.change4Weeks, 2);
    expect(
      idle7Flat.sentence,
      'Fa 7 dies que no hi ha activitat. Fins llavors, la puntuació global era estable.',
    );

    // 70 days idle via B03 PatientDataResponse (full scores present, all older than 8 weeks).
    final b03Idle70 = summarizePatientData(
      PatientDataResponse(
        patient: UserProfile(
          email: 'old@exemple.test',
          name: 'Old',
          surname: 'Patient',
          role: const UserRoleData(),
        ),
        scores: [_score(title: 'Memory Animals', at: day70, points: 75)],
        questions: const [],
        graphFiles: const [],
      ),
      now: refNow,
    );
    expect(b03Idle70.latestScore, isNull);
    expect(b03Idle70.daysSinceLast, 70);
    expect(b03Idle70.reviewReason, 'Fa 70 dies sense activitat');
    expect(b03Idle70.sentence, 'Fa 70 dies que no hi ha activitat.');

    // Global drops via Sorting (counts in Global only) while Memòria moves up/flat: no topArea.
    final fourWeeksAgo = DateTime(2025, 12, 22 - 28, 10, 0);
    final noMatchingArea = summarizeRaw(
      scores: [
        _score(title: 'Memory Animals', at: fourWeeksAgo, points: 80),
        _score(title: 'Sorting', at: fourWeeksAgo, points: 90),
        _score(title: 'Memory Animals', at: DateTime(2025, 12, 22, 10, 0), points: 82),
        _score(title: 'Sorting', at: DateTime(2025, 12, 22, 10, 30), points: 70),
      ],
      now: refNow,
    );
    expect(noMatchingArea.change4Weeks, -9);
    expect(noMatchingArea.topArea, isNull);
    expect(noMatchingArea.topAreaChange, isNull);
    expect(
      noMatchingArea.sentence,
      'La puntuació global ha baixat 9 punts en 4 setmanes.',
    );

    // Never active patient is never flagged for review.
    final neverActive = summarizePatientActivity(
      const PatientActivity(scores: [], sessions: [], answers: 0),
      now: refNow,
    );
    expect(neverActive.hasAnyActivity, isFalse);
    expect(neverActive.reviewReason, isNull);
  });

  test('empty middle window, single score, and scores across a DST change', () {
    // Score only today and 28 days ago (middle windows are empty).
    final withMiddleGap = summarizeRaw(
      scores: [
        _score(
          title: 'Memory Animals',
          at: DateTime(2025, 12, 22 - 28, 10, 0),
          points: 70,
        ),
        _score(title: 'Memory Animals', at: DateTime(2025, 12, 22, 9, 0), points: 78),
      ],
      now: refNow,
    );
    expect(withMiddleGap.globalWeekly, [null, null, null, 70, null, null, null, 78]);
    expect(withMiddleGap.change4Weeks, 8);

    // Single score today gives no 4-week change.
    final single = summarizeRaw(
      scores: [_score(title: 'Sorting', at: DateTime(2025, 12, 22, 9, 0), points: 88)],
      now: refNow,
    );
    expect(single.latestScore, 88);
    expect(single.change4Weeks, isNull);
    expect(single.activeDays14, 1);
    expect(single.sentence, 'Encara no hi ha prou setmanes per calcular el canvi.');

    // Scores before and after DST transition (October transition & March transition).
    final dstRef = DateTime(2025, 10, 30, 12, 0);
    final acrossDst = summarizeRaw(
      scores: [
        _score(
          title: 'Memory Animals',
          at: DateTime(2025, 10, 2, 0, 15), // 28 days before Oct 30 across Oct 26 DST
          points: 80,
        ),
        _score(
          title: 'Memory Animals',
          at: DateTime(2025, 10, 30, 0, 15),
          points: 90,
        ),
      ],
      now: dstRef,
    );
    expect(acrossDst.globalWeekly[3], 80);
    expect(acrossDst.globalWeekly[7], 90);
    expect(acrossDst.change4Weeks, 10);
  });

  test('Appendix C figures and order match for all four demo patients across dates', () {
    final references = [
      DateTime(2025, 12, 22, 12, 0),
      DateTime(2025, 12, 22, 0, 30), // early morning before 08:00
      DateTime(2025, 3, 1, 12, 0),
    ];

    for (final ref in references) {
      final store = DemoStore(nowFn: () => ref);
      final patients = store
          .assignedPatients(includeActivity: true)
          .map(DoctorPatient.fromJson)
          .toList();

      final summaries = {
        for (final p in patients)
          p.profile.email: summarizePatientActivity(p.activity, now: ref),
      };

      expect(
        summaries['demo@exemple.test']!.globalWeekly,
        [95, 94, 95, 93, 91, 89, 87, 85],
      );
      expect(
        summaries['maria@exemple.test']!.globalWeekly,
        [61, 63, 62, 66, 68, 70, 71, 74],
      );
      expect(
        summaries['joan@exemple.test']!.globalWeekly,
        [70, 69, 71, 70, 72, 70, 71, 71],
      );
      expect(
        summaries['pere@exemple.test']!.globalWeekly,
        [null, 82, 83, 81, 82, 83, 82, null],
      );

      expect(summaries['demo@exemple.test']!.change4Weeks, -8);
      expect(summaries['maria@exemple.test']!.change4Weeks, 8);
      expect(summaries['joan@exemple.test']!.change4Weeks, 1);
      expect(summaries['pere@exemple.test']!.change4Weeks, -1);

      expect(summaries['demo@exemple.test']!.activeDays14, 12);
      expect(summaries['maria@exemple.test']!.activeDays14, 10);
      expect(summaries['joan@exemple.test']!.activeDays14, 8);
      expect(summaries['pere@exemple.test']!.activeDays14, 2);

      expect(
        summaries['demo@exemple.test']!.reviewReason,
        'Baixa 8 punts en 4 setmanes',
      );
      expect(summaries['maria@exemple.test']!.reviewReason, isNull);
      expect(summaries['joan@exemple.test']!.reviewReason, isNull);
      expect(
        summaries['pere@exemple.test']!.reviewReason,
        'Fa 12 dies sense activitat',
      );

      expect(
        formatSessionDate(summaries['maria@exemple.test']!.lastActivity!, now: ref),
        'Ahir, 18:20',
      );
      expect(
        formatSessionDate(summaries['joan@exemple.test']!.lastActivity!, now: ref),
        'Ahir, 11:05',
      );

      final ordered = orderPatientsForDoctor(
        patients,
        (p) => summaries[p.profile.email]!,
      );
      expect(
        ordered.map((p) => p.profile.email).toList(),
        [
          'demo@exemple.test',
          'pere@exemple.test',
          'maria@exemple.test',
          'joan@exemple.test',
        ],
      );
    }
  });
}
