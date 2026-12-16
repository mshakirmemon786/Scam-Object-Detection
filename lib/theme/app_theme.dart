import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'app_typography.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(
        brightness: Brightness.light,
        scheme: const ColorScheme(
          brightness: Brightness.light,
          primary: AppPalette.lightPrimary,
          onPrimary: AppPalette.lightOnPrimary,
          primaryContainer: AppPalette.lightPrimaryContainer,
          onPrimaryContainer: Color(0xFF00382C),
          secondary: AppPalette.lightPrimary,
          onSecondary: AppPalette.lightOnPrimary,
          secondaryContainer: AppPalette.lightSurfaceHigh,
          onSecondaryContainer: AppPalette.lightText,
          surface: AppPalette.lightSurface,
          onSurface: AppPalette.lightText,
          onSurfaceVariant: AppPalette.lightMuted,
          surfaceContainerLowest: AppPalette.lightBackground,
          surfaceContainerLow: AppPalette.lightBackground,
          surfaceContainer: AppPalette.lightSurface,
          surfaceContainerHigh: AppPalette.lightSurfaceHigh,
          surfaceContainerHighest: AppPalette.lightSurfaceHigh,
          outline: AppPalette.lightMuted,
          outlineVariant: AppPalette.lightOutline,
          error: AppPalette.lightError,
          onError: Color(0xFFFFFFFF),
          errorContainer: Color(0xFFF9DEDC),
          onErrorContainer: Color(0xFF410E0B),
          inverseSurface: AppPalette.lightText,
          onInverseSurface: AppPalette.lightBackground,
          scrim: Color(0xFF000000),
        ),
        background: AppPalette.lightBackground,
        extra: AppColors.light,
      );

  static ThemeData get dark => _build(
        brightness: Brightness.dark,
        scheme: const ColorScheme(
          brightness: Brightness.dark,
          primary: AppPalette.darkPrimary,
          onPrimary: AppPalette.darkOnPrimary,
          primaryContainer: AppPalette.darkPrimaryContainer,
          onPrimaryContainer: Color(0xFFBFF0E1),
          secondary: AppPalette.darkPrimary,
          onSecondary: AppPalette.darkOnPrimary,
          secondaryContainer: AppPalette.darkSurfaceHigh,
          onSecondaryContainer: AppPalette.darkText,
          surface: AppPalette.darkSurface,
          onSurface: AppPalette.darkText,
          onSurfaceVariant: AppPalette.darkMuted,
          surfaceContainerLowest: AppPalette.darkBackground,
          surfaceContainerLow: AppPalette.darkBackground,
          surfaceContainer: AppPalette.darkSurface,
          surfaceContainerHigh: AppPalette.darkSurfaceHigh,
          surfaceContainerHighest: AppPalette.darkSurfaceHigh,
          outline: AppPalette.darkMuted,
          outlineVariant: AppPalette.darkOutline,
          error: AppPalette.darkError,
          onError: Color(0xFF601410),
          errorContainer: Color(0xFF8C1D18),
          onErrorContainer: Color(0xFFF9DEDC),
          inverseSurface: AppPalette.darkText,
          onInverseSurface: AppPalette.darkBackground,
          scrim: Color(0xFF000000),
        ),
        background: AppPalette.darkBackground,
        extra: AppColors.dark,
      );

  static ThemeData _build({
    required Brightness brightness,
    required ColorScheme scheme,
    required Color background,
    required AppColors extra,
  }) {
    final text = AppTypography.textTheme(scheme.onSurface, extra.muted);
    const minButton = Size(kMinTouch, 52);
    final controlShape =
        RoundedRectangleBorder(borderRadius: AppRadius.controlBr);

    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: AppRadius.controlBr,
          borderSide: BorderSide(color: c, width: w),
        );

    final isDark = brightness == Brightness.dark;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      fontFamily: AppTypography.family,
      textTheme: text,
      primaryTextTheme: text,
      extensions: [extra],
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: minButton,
          shape: controlShape,
          textStyle: text.labelLarge?.copyWith(fontSize: 16),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: minButton,
          shape: controlShape,
          side: BorderSide(color: scheme.outlineVariant, width: 1.5),
          foregroundColor: scheme.onSurface,
          textStyle: text.labelLarge?.copyWith(fontSize: 16),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(kMinTouch, kMinTouch),
          shape: controlShape,
          foregroundColor: scheme.primary,
          textStyle: text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(kMinTouch, kMinTouch),
          foregroundColor: scheme.onSurface,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpace.m, vertical: AppSpace.m),
        hintStyle: text.bodyLarge?.copyWith(color: extra.muted),
        labelStyle: text.bodyLarge?.copyWith(color: extra.muted),
        floatingLabelStyle: text.labelMedium?.copyWith(color: scheme.primary),
        errorStyle: text.bodySmall?.copyWith(color: scheme.error),
        prefixIconColor: extra.muted,
        suffixIconColor: extra.muted,
        border: border(scheme.outlineVariant),
        enabledBorder: border(scheme.outlineVariant),
        focusedBorder: border(scheme.primary, 2),
        errorBorder: border(scheme.error),
        focusedErrorBorder: border(scheme.error, 2),
        disabledBorder: border(scheme.outlineVariant),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardBr,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        minVerticalPadding: AppSpace.s,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.m),
        iconColor: scheme.onSurface,
        titleTextStyle: text.titleSmall?.copyWith(fontSize: 16),
        subtitleTextStyle: text.bodyMedium?.copyWith(color: extra.muted),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: scheme.surface,
        showDragHandle: true,
        dragHandleColor: scheme.outlineVariant,
        shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.cardBr),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyLarge,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle:
            text.bodyMedium?.copyWith(color: scheme.onInverseSurface),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.controlBr),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? scheme.onPrimary
                : scheme.outline),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.surfaceContainerHighest),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? Colors.transparent
                : scheme.outline),
      ),
      progressIndicatorTheme:
          ProgressIndicatorThemeData(color: scheme.primary),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          shape: controlShape,
          textStyle: text.labelLarge,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
    );
  }
}
