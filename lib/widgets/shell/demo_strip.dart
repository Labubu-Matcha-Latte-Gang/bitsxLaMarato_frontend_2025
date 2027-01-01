import 'package:flutter/material.dart';

import '../../services/demo_mode.dart';
import '../../services/session_manager.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../buttons.dart';
import '../icons.dart';

/// Top banner shown only in demo mode (D217-221, D628, Spec 2.3).
class DemoStrip extends StatelessWidget {
  const DemoStrip({super.key});

  Future<void> _leaveDemo(BuildContext context) async {
    await DemoMode.deactivate();
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true)
        .pushNamedAndRemoveUntil('/', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<SessionKind>(
      valueListenable: SessionManager.kind,
      builder: (context, kind, _) {
        final inDemo = DemoMode.isActive ||
            kind == SessionKind.demoPatient ||
            kind == SessionKind.demoDoctor;
        if (!inDemo) return const SizedBox.shrink();

        final c = NsColors.of(context);
        final width = MediaQuery.sizeOf(context).width;
        final compact = width <= NsWidth.demoStripCompactMax;
        final fontSize = compact ? 14.0 : 15.0;
        final scaled = MediaQuery.textScalerOf(context).scale(fontSize);

        final exitButton = NsPressable(
          onPressed: () => _leaveDemo(context),
          builder: (context, _) => Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Surt de la demo',
              style: nsText(fontSize, 650, height: 1.3).copyWith(
                color: c.accent,
                decoration: TextDecoration.underline,
                decorationColor: c.accent,
              ),
            ),
          ),
        );

        final label = Text(
          'Mode demo: dades de mostra, no es crida cap servei extern.',
          style: nsText(fontSize, 400, height: 1.3).copyWith(color: c.ink),
        );

        // Wrap onto a second line under large text scales so the label is never
        // crushed into one-letter columns on narrow phones.
        final useWrap = compact && scaled > 18;

        return Container(
          width: double.infinity,
          color: c.accentSoft,
          padding: EdgeInsets.symmetric(horizontal: compact ? 20 : 16),
          child: useWrap
              ? Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 2,
                  children: [
                    label,
                    IntrinsicWidth(child: exitButton),
                  ],
                )
              : Row(
                  mainAxisAlignment: compact
                      ? MainAxisAlignment.spaceBetween
                      : MainAxisAlignment.center,
                  children: [
                    if (!compact) ...[
                      NsIconView(NsIcon.flask, size: 20, color: c.ink),
                      const SizedBox(width: 14),
                      Flexible(child: label),
                      const SizedBox(width: 14),
                    ] else
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: label,
                        ),
                      ),
                    exitButton,
                  ],
                ),
        );
      },
    );
  }
}
