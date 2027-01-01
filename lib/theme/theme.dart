// The Material themes built from the design tokens.
import 'package:flutter/material.dart';

import 'tokens.dart';

ThemeData nsTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? NsColors.dark : NsColors.light;
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: c.onAccent,
      primaryContainer: c.accentSoft,
      onPrimaryContainer: c.ink,
      // The design has one accent: the secondary slots repeat it.
      secondary: c.accent,
      onSecondary: c.onAccent,
      secondaryContainer: c.accentSoft,
      onSecondaryContainer: c.ink,
      tertiary: c.warn,
      onTertiary: c.bg,
      error: c.error,
      onError: c.bg,
      surface: c.bg,
      onSurface: c.ink,
      surfaceContainer: c.surface,
      surfaceContainerHigh: c.surface2,
      onSurfaceVariant: c.ink2,
      outline: c.outline,
      outlineVariant: c.line,
      inverseSurface: c.ink,
      onInverseSurface: c.bg,
      scrim: c.backdrop,
      surfaceTint: Colors.transparent,
    ),
    scaffoldBackgroundColor: c.bg,
    // The design shows a press by shrinking, never by a ripple.
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    // A tint: this is painted over the control's ground, under its text.
    focusColor: c.accent.withValues(alpha: .16),
    extensions: [c],
  );
}
