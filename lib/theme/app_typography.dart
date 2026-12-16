import 'package:flutter/material.dart';

/// Type scale (Manrope). Sizes in logical pixels.
///
/// display 32/700 · headline 24/700 · title 18/700 · body 16/500 ·
/// bodySmall 14/500 · label 14/700 · caption 12/600
class AppTypography {
  AppTypography._();

  static const String family = 'Manrope';

  static TextTheme textTheme(Color color, Color muted) {
    TextStyle s(double size, FontWeight w, double h, {Color? c, double ls = 0}) =>
        TextStyle(
          fontFamily: family,
          fontSize: size,
          fontWeight: w,
          height: h / size,
          letterSpacing: ls,
          color: c ?? color,
        );

    return TextTheme(
      displayLarge: s(40, FontWeight.w800, 48, ls: -0.5),
      displayMedium: s(32, FontWeight.w800, 40, ls: -0.4),
      displaySmall: s(28, FontWeight.w700, 36, ls: -0.3),
      headlineLarge: s(28, FontWeight.w700, 36, ls: -0.3),
      headlineMedium: s(24, FontWeight.w700, 32, ls: -0.2),
      headlineSmall: s(20, FontWeight.w700, 28),
      titleLarge: s(18, FontWeight.w700, 26),
      titleMedium: s(16, FontWeight.w700, 24),
      titleSmall: s(14, FontWeight.w700, 20),
      bodyLarge: s(16, FontWeight.w500, 24),
      bodyMedium: s(14, FontWeight.w500, 20),
      bodySmall: s(12, FontWeight.w500, 16, c: muted),
      labelLarge: s(14, FontWeight.w700, 20, ls: 0.1),
      labelMedium: s(12, FontWeight.w700, 16, ls: 0.2),
      labelSmall: s(11, FontWeight.w600, 16, ls: 0.3, c: muted),
    );
  }
}
