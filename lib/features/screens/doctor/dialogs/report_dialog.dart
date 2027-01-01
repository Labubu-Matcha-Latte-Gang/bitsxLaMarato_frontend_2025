import 'package:flutter/material.dart';

import '../../../../domain/dates.dart';
import '../../../../domain/patient_summary.dart';
import '../../../../models/user_models.dart';
import '../../../../services/patient_repository.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/announce.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/ns_dialog.dart';
import '../panels/results_panel.dart';
import 'session_dialog.dart';

/// The demo's report (D375, D984): it is shown here, and no file is made. The
/// texts are samples, so this is for the demo only.
Future<void> showReportDialog(
  BuildContext context, {
  required PatientRepository repository,
  required UserProfile profile,
  required List<ScoreSummary> scores,
  required PatientSummary summary,
}) {
  final session = repository.session;
  return showNsDialog<void>(
    context,
    width: 760,
    builder: (context) => SessionDialog(
      repository: repository,
      session: session,
      child: _Report(profile: profile, scores: scores, summary: summary),
    ),
  );
}

class _Report extends StatelessWidget {
  const _Report(
      {required this.profile, required this.scores, required this.summary});

  final UserProfile profile;
  final List<ScoreSummary> scores;
  final PatientSummary summary;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final name = '${profile.name} ${profile.surname}'.trim();
    final age = profile.role.age;
    String sentence(String? text) {
      final t = text?.trim() ?? '';
      return t.isEmpty ? '' : ' $t.';
    }

    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Semantics(
            header: true,
            child: Text(text,
                style: nsText(17, 650, height: 1.2, tracking: -.018)),
          ),
        );
    Widget section(String title, List<Widget> children) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [heading(title), ...children],
        );

    return NsDialog(
      title: 'Informe de $name',
      children: [
        Text('A la demo, l’informe es mostra aquí i no es descarrega cap PDF.',
            style: TextStyle(color: c.ink2)),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: c.bg,
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(NsRadius.s),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              section('Dades del pacient', [
                Text('$name${age != null && age > 0 ? ', $age anys' : ''}.'
                    '${sentence(profile.role.ailments)}'
                    '${sentence(profile.role.treatments)}'),
              ]),
              const SizedBox(height: 18),
              section('Interpretació generada per IA', [
                const Text(
                    'El perfil cognitiu mostra fortaleses en velocitat de '
                    'processament i memòria visual. Ajuden a millorar '
                    'l’atenció selectiva i la capacitat de filtrar '
                    'distraccions, àrees on hi ha marge de millora.'),
                const SizedBox(height: 6),
                Text(
                    'Text de mostra, igual per a tots els pacients de la demo.',
                    style: nsText(15, 400, height: 1.5)
                        .copyWith(color: c.ink2)),
              ]),
              const SizedBox(height: 18),
              section('Resultats', [_table(c, MediaQuery.textScalerOf(context))]),
            ],
          ),
        ),
      ],
      actions: [
        NsButton('Tanca',
            autofocus: true, onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }

  /// The newest activity of each area with the area's latest score.
  Widget _table(NsColors c, TextScaler scaler) {
    final newest = newestScores(scores);
    final rows = <List<String>>[];
    for (final area in summaryAreas) {
      final value = latestOfArea(summary, area);
      final score = newest.where((s) => scoreArea(s) == area).firstOrNull;
      if (value == null || score == null) continue;
      rows.add([
        activityName(score),
        '$value',
        score.secondsToFinish > 0
            ? formatDuration(score.secondsToFinish)
            : '—',
      ]);
    }
    if (rows.isEmpty) return const Text('—');
    final cell = nsText(15, 400, height: 1.5).copyWith(
        color: c.ink, fontFeatures: const [FontFeature.tabularFigures()]);
    final strong = cell.copyWith(
        fontWeight: FontWeight.w600,
        fontVariations: const [FontVariation('wght', 600)]);
    // As an HTML table does: the spare room is shared in proportion to the
    // widest texts.
    double widest(int column) => [
          for (final row in rows)
            (TextPainter(
              text: TextSpan(
                  text: row[column], style: column == 0 ? strong : cell),
              textDirection: TextDirection.ltr,
              textScaler: scaler,
            )..layout())
                    .width +
                14,
        ].reduce((a, b) => a > b ? a : b);
    return Table(
      columnWidths: {
        for (var i = 0; i < 3; i++) i: FlexColumnWidth(widest(i)),
      },
      children: [
        for (final row in rows)
          TableRow(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.line)),
            ),
            children: [
              for (final (i, text) in row.indexed)
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 11, 14, 11),
                  child: spokenCell(
                      const ['Activitat', 'Puntuació', 'Temps'], row, i,
                      Text(text, style: i == 0 ? strong : cell)),
                ),
            ],
          ),
      ],
    );
  }
}
