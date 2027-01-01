import 'package:flutter/material.dart';

import '../../../../domain/activity_registry.dart';
import '../../../../models/user_models.dart';
import '../../../../theme/tokens.dart';
import '../../../../theme/type.dart';
import '../../../../widgets/buttons.dart';
import '../../../../widgets/icons.dart';
import 'patient_row.dart';

/// Whether [profile]'s name or surname holds [query], whatever their accents.
bool matchesPatient(UserProfile profile, String query) {
  String fold(String text) => foldActivityTitle(text.replaceAll('·', ''));
  return fold('${profile.name} ${profile.surname}').contains(fold(query));
}

/// The search field above the list (D938, D940, D651).
class PatientSearchBox extends StatelessWidget {
  const PatientSearchBox({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final style = nsText(16, 400, height: 1.5);
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(NsRadius.full),
      borderSide: BorderSide(color: c.outline),
    );
    return Semantics(
      label: 'Cerca pacients per nom o cognom',
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: style.copyWith(color: c.ink),
        decoration: InputDecoration(
          hintText: 'Nom o cognom, mínim 2 lletres',
          hintMaxLines: 3,
          hintStyle: style.copyWith(color: c.ink2),
          prefixIcon: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 12, 0),
            child: NsIconView(NsIcon.find, color: c.ink2),
          ),
          prefixIconConstraints: const BoxConstraints(minHeight: 52),
          contentPadding: const EdgeInsets.fromLTRB(0, 14, 20, 14),
          filled: true,
          fillColor: c.surface,
          // The design does not grey the field under the pointer.
          hoverColor: c.surface,
          border: outline,
          enabledBorder: outline,
          focusedBorder: outline.copyWith(
              borderSide: BorderSide(color: c.accent, width: 2)),
        ),
      ),
    );
  }
}

/// Found patients who are not on the doctor's list, each with "Afegeix"
/// (D348-349, D936).
class OtherPatients extends StatelessWidget {
  const OtherPatients({
    super.key,
    required this.patients,
    required this.busy,
    required this.onAdd,
  });

  final List<UserProfile> patients;

  /// Emails whose request is on its way.
  final Set<String> busy;
  final ValueChanged<UserProfile> onAdd;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('Pacients que no són a la teva llista',
                style: nsText(20, 650, height: 1.2, tracking: -.018)
                    .copyWith(color: c.ink)),
          ),
          const SizedBox(height: 6),
          for (final patient in patients)
            Container(
              key: ValueKey(patient.email),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.line)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${patient.name} ${patient.surname}'.trim(),
                            style: nsText(16, 700, height: 1.5)
                                .copyWith(color: c.ink)),
                        if (patientFacts(patient).isNotEmpty)
                          Text(patientFacts(patient),
                              style: nsText(15, 400, height: 1.6)
                                  .copyWith(color: c.ink2)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  NsButton(
                    'Afegeix',
                    kind: NsButtonKind.line,
                    semanticLabel:
                        'Afegeix ${patient.name} ${patient.surname}'.trim(),
                    onPressed:
                        busy.contains(patient.email) ? null : () => onAdd(patient),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
