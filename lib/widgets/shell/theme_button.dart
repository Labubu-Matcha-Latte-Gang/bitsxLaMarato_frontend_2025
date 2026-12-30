import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../services/session_manager.dart';
import '../buttons.dart';
import '../icons.dart';

/// Round icon button toggling dark and light theme (Spec 2.2, D1012).
class ThemeButton extends StatelessWidget {
  const ThemeButton({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.maybeOf(context);
    final isDark =
        app?.isDark ?? (Theme.of(context).brightness == Brightness.dark);
    return NsIconButton(
      icon: isDark ? NsIcon.sun : NsIcon.moon,
      label: 'Canvia entre tema clar i fosc',
      onPressed: () {
        if (app != null) {
          app.setDark(!isDark);
        } else {
          SessionManager.saveThemeMode(!isDark);
        }
      },
    );
  }
}
