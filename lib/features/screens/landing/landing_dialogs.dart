// The three dialogs of the landing: the nine metrics, the technologies and one
// member of the team.
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../l10n/landing_strings.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../widgets/buttons.dart';
import '../../../widgets/ns_dialog.dart';
import 'places/team_place.dart';

/// Entries of each of the three groups of metrics, and of technologies.
const _metrics = [
  [1, 2, 3],
  [4, 5, 6],
  [7, 8, 9]
];
const _technologies = [2, 3, 4, 3];

/// Wide enough for the metrics in three columns.
const _width = 980.0;

Future<void> showMetricsDialog(BuildContext context, String lang) =>
    showNsDialog<void>(
      context,
      width: _width,
      builder: (context) => _listDialog(
        context,
        lang,
        title: 'metricsTitle',
        columns: (width) =>
            MediaQuery.sizeOf(context).width >= NsWidth.activitiesHeaderWide
                ? 3
                : 1,
        groups: [
          for (final (i, entries) in _metrics.indexed)
            (
              'group${i + 1}',
              [for (final n in entries) 'metric$n'],
            ),
        ],
      ),
    );

Future<void> showTechnologiesDialog(BuildContext context, String lang) =>
    showNsDialog<void>(
      context,
      width: _width,
      builder: (context) => _listDialog(
        context,
        lang,
        title: 'technologies',
        // As many of 150 px or more as fit, four at most.
        columns: (width) => ((width + 36) / 186).floor().clamp(1, 4),
        groups: [
          for (final (i, count) in _technologies.indexed)
            (
              'tech${i + 1}',
              [for (var n = 1; n <= count; n++) 'tech${i + 1}_$n'],
            ),
        ],
      ),
    );

/// Groups of names and descriptions in [columns] columns, and a close button.
Widget _listDialog(
  BuildContext context,
  String lang, {
  required String title,
  required int Function(double width) columns,
  required List<(String, List<String>)> groups,
}) {
  final c = NsColors.of(context);
  Widget group((String, List<String>) group) {
    final (heading, entries) = group;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.accent, width: 2))),
          child: Semantics(
            header: true,
            child: Text(landingText(heading, lang),
                style: nsText(17, 650, height: 1.2, tracking: -.018)),
          ),
        ),
        for (final entry in entries) ...[
          const SizedBox(height: 12),
          Text(landingText('${entry}Name', lang),
              style: nsText(16, 650, height: 1.5)),
          Text(landingText('${entry}Text', lang),
              style: nsText(15, 400, height: 1.5).copyWith(color: c.ink2)),
        ],
      ],
    );
  }

  return NsDialog(
    title: landingText(title, lang),
    children: [
      LayoutBuilder(builder: (context, box) {
        final across = columns(box.maxWidth);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var row = 0; row * across < groups.length; row++) ...[
              if (row > 0) const SizedBox(height: 22),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = row * across; i < (row + 1) * across; i++) ...[
                    if (i > row * across) const SizedBox(width: 36),
                    Expanded(
                        child: i < groups.length
                            ? group(groups[i])
                            : const SizedBox()),
                  ],
                ],
              ),
            ],
          ],
        );
      }),
    ],
    actions: [
      NsButton(
        landingText('close', lang),
        autofocus: true,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );
}

/// Opens [address] outside the app: a new tab on the web.
Future<void> _open(String address) =>
    launchUrl(Uri.parse(address), mode: LaunchMode.externalApplication);

Future<void> showMemberDialog(
        BuildContext context, TeamMember member, String lang) =>
    showNsDialog<void>(
      context,
      builder: (context) {
        final c = NsColors.of(context);
        final name = landingText('${member.key}Name', lang);
        return NsDialog(
          title: name,
          heading: Row(
            children: [
              ClipOval(
                child: Image.asset(
                  'assets/team/${member.key}.webp',
                  width: 92,
                  height: 92,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(name,
                          style: nsText(26, 650, height: 1.2, tracking: -.018)),
                    ),
                    Text(landingText('${member.key}Role', lang),
                        style: nsText(16, 600, height: 1.5)
                            .copyWith(color: c.accent)),
                  ],
                ),
              ),
            ],
          ),
          children: [Text(landingText('${member.key}Text', lang))],
          actions: [
            NsButton(
              'LinkedIn',
              kind: NsButtonKind.line,
              autofocus: true,
              onPressed: () =>
                  _open('https://www.linkedin.com/in/${member.linkedin}/'),
            ),
            NsButton(
              'GitHub',
              kind: NsButtonKind.line,
              onPressed: () => _open('https://github.com/${member.github}'),
            ),
            NsButton(
              landingText('close', lang),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
