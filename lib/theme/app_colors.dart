import 'package:flutter/material.dart';

/// Raw brand palette. Screens must NOT use these directly: use
/// `Theme.of(context).colorScheme` or `context.appColors`.
class AppPalette {
  AppPalette._();

  // Light
  static const lightBackground = Color(0xFFF6F8F7);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceHigh = Color(0xFFEAF0EE);
  static const lightText = Color(0xFF10201D);
  static const lightMuted = Color(0xFF50625E);
  static const lightOutline = Color(0xFFD5DFDC);
  static const lightPrimary = Color(0xFF0B6B57);
  static const lightOnPrimary = Color(0xFFFFFFFF);
  static const lightPrimaryContainer = Color(0xFFCDEDE3);
  static const lightError = Color(0xFFB3261E);

  // Dark
  static const darkBackground = Color(0xFF0C1513);
  static const darkSurface = Color(0xFF15211E);
  static const darkSurfaceHigh = Color(0xFF1E2D29);
  static const darkText = Color(0xFFE6EFEC);
  static const darkMuted = Color(0xFF9DB1AB);
  static const darkOutline = Color(0xFF2C3E39);
  static const darkPrimary = Color(0xFF5FD3B5);
  static const darkOnPrimary = Color(0xFF00382C);
  static const darkPrimaryContainer = Color(0xFF0F4A3C);
  static const darkError = Color(0xFFF2B8B5);

  /// Detection boxes and scan highlights ONLY.
  static const amber = Color(0xFFFFB02E);
  static const onAmber = Color(0xFF2A1A00);
}

/// Extra semantic colors that Material's ColorScheme has no slot for.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.detection,
    required this.onDetection,
    required this.muted,
    required this.surfaceHigh,
    required this.scrim,
    required this.success,
    required this.cameraBackdrop,
    required this.onCamera,
  });

  final Color detection;
  final Color onDetection;
  final Color muted;
  final Color surfaceHigh;
  final Color scrim;
  final Color success;

  /// Full-screen camera surface and the controls drawn on top of it.
  final Color cameraBackdrop;
  final Color onCamera;

  static const light = AppColors(
    detection: AppPalette.amber,
    onDetection: AppPalette.onAmber,
    muted: AppPalette.lightMuted,
    surfaceHigh: AppPalette.lightSurfaceHigh,
    scrim: Color(0x99000000),
    success: Color(0xFF1B7F4B),
    cameraBackdrop: Color(0xFF000000),
    onCamera: Color(0xFFFFFFFF),
  );

  static const dark = AppColors(
    detection: AppPalette.amber,
    onDetection: AppPalette.onAmber,
    muted: AppPalette.darkMuted,
    surfaceHigh: AppPalette.darkSurfaceHigh,
    scrim: Color(0xB3000000),
    success: Color(0xFF6FDC9B),
    cameraBackdrop: Color(0xFF000000),
    onCamera: Color(0xFFFFFFFF),
  );

  @override
  AppColors copyWith({
    Color? detection,
    Color? onDetection,
    Color? muted,
    Color? surfaceHigh,
    Color? scrim,
    Color? success,
    Color? cameraBackdrop,
    Color? onCamera,
  }) =>
      AppColors(
        detection: detection ?? this.detection,
        onDetection: onDetection ?? this.onDetection,
        muted: muted ?? this.muted,
        surfaceHigh: surfaceHigh ?? this.surfaceHigh,
        scrim: scrim ?? this.scrim,
        success: success ?? this.success,
        cameraBackdrop: cameraBackdrop ?? this.cameraBackdrop,
        onCamera: onCamera ?? this.onCamera,
      );

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      detection: Color.lerp(detection, other.detection, t)!,
      onDetection: Color.lerp(onDetection, other.onDetection, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      surfaceHigh: Color.lerp(surfaceHigh, other.surfaceHigh, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
      success: Color.lerp(success, other.success, t)!,
      cameraBackdrop: Color.lerp(cameraBackdrop, other.cameraBackdrop, t)!,
      onCamera: Color.lerp(onCamera, other.onCamera, t)!,
    );
  }
}

extension AppThemeContext on BuildContext {
  AppColors get appColors => Theme.of(this).extension<AppColors>()!;
  ColorScheme get scheme => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
}
