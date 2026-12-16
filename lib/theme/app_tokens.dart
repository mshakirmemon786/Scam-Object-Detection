import 'package:flutter/material.dart';

/// 8pt spacing scale.
class AppSpace {
  AppSpace._();
  static const double xs = 4;
  static const double s = 8;
  static const double m = 16;
  static const double l = 24;
  static const double xl = 32;
  static const double xxl = 48;
  static const double xxxl = 64;

  /// Default horizontal page padding.
  static const EdgeInsets page = EdgeInsets.symmetric(horizontal: m);
}

/// Corner radii. Use only these.
class AppRadius {
  AppRadius._();
  static const double control = 16; // buttons, inputs
  static const double card = 24; // cards, sheets inner
  static const double sheet = 28; // bottom sheets
  static const double chip = 12;
  static const double pill = 999;

  static BorderRadius get controlBr => BorderRadius.circular(control);
  static BorderRadius get cardBr => BorderRadius.circular(card);
  static BorderRadius get chipBr => BorderRadius.circular(chip);
}

/// Minimum touch target (dp).
const double kMinTouch = 48;

/// Motion: subtle, and zero when the system asks to reduce motion.
class AppMotion {
  AppMotion._();
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 400);
  static const Curve curve = Curves.easeOutCubic;

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  static Duration of(BuildContext context, [Duration d = normal]) =>
      reduced(context) ? Duration.zero : d;
}
