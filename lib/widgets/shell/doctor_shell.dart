import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../buttons.dart';
import '../icons.dart';
import 'demo_strip.dart';
import 'patient_shell.dart';
import 'theme_button.dart';

/// Shared doctor frame: optional demo strip and a top bar with logo, theme and
/// sign-out over a content area (D333-337, D466-468, D648-650). The bar gives
/// way on the patient page on phones (D526, D584).
class DoctorShell extends StatelessWidget {
  const DoctorShell({super.key, required this.child, this.detail = false});

  final Widget child;

  /// The patient page.
  final bool detail;

  static bool _phone(Size s) => s.width < NsWidth.tablet;

  static bool _landscapePhone(Size s) =>
      s.width >= NsWidth.landscapePhone &&
      s.width < NsWidth.twoColumns &&
      s.height <= NsHeight.landscapePhoneMax;

  static bool _shortWide(Size s) =>
      s.width >= NsWidth.twoColumns && s.height <= NsHeight.shortWideMax;

  /// The padding of the scrolling content: 1200 px wide at most (D467, D567).
  static EdgeInsets contentPadding(Size s, {bool detail = false}) {
    final side = math.max(20.0, (s.width - 1200) / 2);
    final block = _shortWide(s) ? 10.0 : 20.0;
    final top = !detail
        ? block
        : _phone(s)
            ? 10.0
            : _landscapePhone(s)
                ? 8.0
                : block;
    return EdgeInsets.fromLTRB(side, top, side, block);
  }

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final hideBar = detail && (_phone(size) || _landscapePhone(size));
    final margin = size.width >= NsWidth.twoColumns ? 96.0 : 40.0;

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            const DemoStrip(),
            if (!hideBar)
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.line)),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: _shortWide(size) ? 50 : 58,
                      maxWidth: math.min(1200, size.width - margin),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: NsPressable(
                              label: 'NeuroSight, inici',
                              radius: NsRadius.s,
                              onPressed: () {
                                if (detail) {
                                  Navigator.of(context).pushNamedAndRemoveUntil(
                                      '/doctor', (_) => false);
                                }
                              },
                              builder: (context, _) => ConstrainedBox(
                                // The design's link is 44 px high.
                                constraints:
                                    const BoxConstraints(minHeight: 44),
                                child: ExcludeSemantics(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const NsMark(),
                                      const SizedBox(width: 10),
                                      // Large text shrinks to the room: the
                                      // name is never cut.
                                      Flexible(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            'NeuroSight',
                                            style:
                                                nsText(19, 700, tracking: -.02)
                                                    .copyWith(color: c.ink),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const ThemeButton(),
                        const SizedBox(width: 8),
                        NsIconButton(
                          icon: NsIcon.out,
                          label: 'Tanca la sessió',
                          onPressed: () =>
                              PatientShell.showSignOutDialog(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: DefaultTextStyle(
                style: nsText(16, 400, height: 1.5).copyWith(color: c.ink),
                // Half of the leading above the letters, as the design has it.
                textHeightBehavior: const TextHeightBehavior(
                    leadingDistribution: TextLeadingDistribution.even),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
