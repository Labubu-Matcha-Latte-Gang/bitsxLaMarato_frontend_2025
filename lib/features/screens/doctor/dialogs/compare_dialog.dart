import 'package:flutter/material.dart';

import '../../../../domain/dates.dart';
import '../../../../domain/patient_summary.dart';
import '../../../../services/patient_repository.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/ns_dialog.dart';
import '../widgets/doctor_table.dart';

/// The selected patients side by side (D664, D942). It shows nothing once the
/// session whose patients these are has ended.
Future<void> showCompareDialog(
  BuildContext context, {
  required PatientRepository repository,
  required List<PatientEntry> patients,
  required DateTime now,
}) {
  final session = repository.session;
  return showNsDialog<void>(
    context,
    width: 820,
    builder: (context) => ListenableBuilder(
      listenable: repository,
      builder: (context, _) => session != repository.session
          ? NsDialog(title: 'Comparativa de pacients', actions: [_close(context)])
          : NsDialog(
              title: 'Comparativa de pacients',
              children: [_table(patients, now)],
              actions: [_close(context)],
            ),
    ),
  );
}

Widget _close(BuildContext context) => NsButton('Tanca',
    autofocus: true, onPressed: () => Navigator.of(context).pop());

Widget _table(List<PatientEntry> patients, DateTime now) {
  final summaries = [for (final p in patients) p.summary(now: now)];
  String value(Object? v) => v == null ? '—' : '$v';
  // A fact that was never filled in may arrive as 0.
  num? fact(num? v) => v == null || v <= 0 ? null : v;
  List<String> row(String name, String Function(PatientEntry, PatientSummary) of) => [
        name,
        for (final (i, p) in patients.indexed) of(p, summaries[i]),
      ];

  return DoctorTable(
    label: 'Taula comparativa',
    header: [
      'Dada',
      for (final p in patients)
        '${p.profile.name} ${p.profile.surname}'.trim(),
    ],
    rows: [
      row('Edat', (p, _) => value(fact(p.profile.role.age))),
      row('Pes (kg)', (p, _) {
        final kg = fact(p.profile.role.weightKg);
        return kg == null ? '—' : decimalComma(kg);
      }),
      row('Alçada (cm)',
          (p, _) => value(fact(p.profile.role.heightCm)?.round())),
      row(
          'Darrera sessió',
          (_, s) => s.lastActivity == null
              ? 'Sense respostes'
              : formatSessionDate(s.lastActivity!, now: now)),
      row('Puntuació global', (_, s) => value(s.latestScore)),
      row(
          'Canvi en 4 setmanes',
          (_, s) => s.change4Weeks == null
              ? '—'
              : formatSignedDelta(s.change4Weeks!)),
      row('Dies amb activitat, de 14',
          (_, s) => value(s.hasAnyActivity ? s.activeDays14 : null)),
      // The design's figure: the latest week of the memory activities (D942).
      row(
          'Darrera puntuació',
          (_, s) => value(s.areaWeekly['Memòria']!
              .lastWhere((v) => v != null, orElse: () => null))),
      row('Preguntes contestades',
          (p, _) => value(p.activity?.answers ?? p.data?.questions.length)),
    ],
  );
}
