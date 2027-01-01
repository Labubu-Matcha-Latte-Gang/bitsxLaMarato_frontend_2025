import 'package:flutter/material.dart';

import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../buttons.dart';
import '../icons.dart';

class PatientNavItem {
  const PatientNavItem({
    required this.route,
    required this.label,
    required this.icon,
  });

  final String route;
  final String label;
  final NsIcon icon;
}

const List<PatientNavItem> patientSidebarItems = [
  PatientNavItem(route: '/patient', label: 'Avui', icon: NsIcon.mic),
  PatientNavItem(route: '/diary', label: 'Diari', icon: NsIcon.book),
  PatientNavItem(
    route: '/recommended',
    label: 'Recomanades',
    icon: NsIcon.star,
  ),
  PatientNavItem(route: '/activities', label: 'Activitats', icon: NsIcon.cards),
  PatientNavItem(route: '/tests', label: 'Tests', icon: NsIcon.clip),
  PatientNavItem(route: '/superat', label: 'Supera’t', icon: NsIcon.up),
  PatientNavItem(route: '/qr', label: 'Informe', icon: NsIcon.qr),
];

const List<PatientNavItem> patientBottomItems = [
  PatientNavItem(route: '/patient', label: 'Avui', icon: NsIcon.mic),
  PatientNavItem(route: '/diary', label: 'Diari', icon: NsIcon.book),
  PatientNavItem(route: '/activities', label: 'Activitats', icon: NsIcon.cards),
  PatientNavItem(route: '/qr', label: 'Informe', icon: NsIcon.qr),
];

const List<PatientNavItem> patientMoreItems = [
  PatientNavItem(
    route: '/recommended',
    label: 'Recomanades',
    icon: NsIcon.star,
  ),
  PatientNavItem(route: '/tests', label: 'Tests', icon: NsIcon.clip),
  PatientNavItem(route: '/superat', label: 'Supera’t', icon: NsIcon.up),
];

/// Current state per Spec 2.2 / D1014:
/// on narrow screens `/tests` highlights `Activitats` in the bottom bar.
bool isPatientNavCurrent(
  String currentRoute,
  String itemRoute, {
  required bool wide,
}) {
  if (currentRoute == itemRoute) return true;
  if (!wide && itemRoute == '/activities' && currentRoute == '/tests') {
    return true;
  }
  return false;
}

/// On narrow screens `Més` is highlighted while viewing Recomanades or Supera’t.
bool isMoreMenuCurrent(String currentRoute) =>
    currentRoute == '/recommended' || currentRoute == '/superat';

/// Navigation button with the pill indicator of D227-230.
class PatientNavTile extends StatelessWidget {
  const PatientNavTile({
    super.key,
    required this.label,
    required this.icon,
    required this.current,
    required this.wide,
    required this.onPressed,
    this.compactBottom = false,
    this.signOut = false,
  });

  final String label;
  final NsIcon icon;
  final bool current;
  final bool wide;
  final VoidCallback onPressed;
  final bool compactBottom;
  final bool signOut;

  @override
  Widget build(BuildContext context) {
    final c = NsColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final shortWide = wide && size.height <= NsHeight.sidebarShortMax;
    final pillHeight = shortWide ? 28.0 : 34.0;
    final labelSize = compactBottom && size.width <= NsWidth.navSmallTextMax
        ? 13.0
        : 15.0;

    return MergeSemantics(
      child: Semantics(
        selected: current,
        child: NsPressable(
          radius: NsRadius.m,
          onPressed: onPressed,
        builder: (context, hovered) {
          final Color pillColor = current
              ? c.accent
              : hovered
                  ? c.surface2
                  : c.surface2.withValues(alpha: 0);
          final Color iconColor = current ? c.onAccent : c.ink2;
          final Color labelColor = current ? c.ink : c.ink2;

          final lineHeight = shortWide || signOut ? 1.2 : 1.5;
          final text = Text(
            label,
            maxLines: wide ? 3 : 1,
            textAlign: TextAlign.center,
            style: nsText(labelSize, 600, height: lineHeight).copyWith(
              color: labelColor,
              leadingDistribution: wide ? TextLeadingDistribution.even : null,
            ),
          );
          // Large text shrinks to its fifth of the bar: no word is cut.
          final labelWidget =
              wide ? text : FittedBox(fit: BoxFit.scaleDown, child: text);
          final atDefaultScale = MediaQuery.textScalerOf(context)
                  .scale(labelSize) == labelSize;
          return Container(
            width: wide ? double.infinity : null,
            padding: EdgeInsets.symmetric(vertical: shortWide || signOut ? 0 : 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 64),
                  child: AnimatedContainer(
                    duration:
                        calm(context) ? Duration.zero : NsDuration.navPill,
                    curve: Curves.ease,
                    width: double.infinity,
                    height: pillHeight,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: pillColor,
                      borderRadius: BorderRadius.circular(NsRadius.full),
                    ),
                    child: NsIconView(icon, color: iconColor),
                  ),
                ),
                const SizedBox(height: 3),
                if (wide && atDefaultScale)
                  SizedBox(
                    height: labelSize * lineHeight * (signOut ? 2 : 1),
                    child: labelWidget,
                  )
                else
                  labelWidget,
              ],
            ),
          );
        },
      ),
    ),
  );
  }
}
