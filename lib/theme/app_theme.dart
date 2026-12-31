import 'package:flutter/material.dart';

/// Vintage palette: burgundy corduroy, gold stars, tan leopard, dark roast.
/// Gold and tan only sit on dark surfaces or as fills with dark text; on the
/// cream background they are too light to carry readable text.
class AppColors {
  const AppColors._();

  static const Color primary = Color(0xFF6B1A1A);
  static const Color primaryDeep = Color(0xFF4E1111);
  static const Color primarySoft = Color(0xFFF4E3DD);
  static const Color gold = Color(0xFFD4A843);
  static const Color tan = Color(0xFFC4954A);
  static const Color darkSurface = Color(0xFF2C1A0E);

  static const Color background = Color(0xFFFBF7F0);
  static const Color surface = Color(0xFFFFFDF8);
  static const Color ink = darkSurface;
  static const Color muted = Color(0xFF6E5A4C);
  static const Color accent = primary;
  static const Color accentDeep = primaryDeep;
  static const Color accentSoft = primarySoft;
  static const Color accentOnInk = gold;
  static const Color online = Color(0xFF3E7A48);
  static const Color danger = Color(0xFFB3261E);
  static const Color dangerSoft = Color(0xFFFAE6E2);
  static const Color line = Color(0xFFE7DAC7);
  static const Color lineStrong = Color(0xFFD4C0A5);
  static const Color fill = Color(0xFFF3EBDD);
  static const Color fillStrong = Color(0xFFE8DBC8);
}

const String _sans = 'Montserrat';
const String _serif = 'Fraunces';

ThemeData buildAppTheme() {
  final baseScheme = ColorScheme.fromSeed(
    seedColor: AppColors.accent,
    brightness: Brightness.light,
  );

  final scheme = baseScheme.copyWith(
    primary: AppColors.accent,
    onPrimary: Colors.white,
    primaryContainer: AppColors.accentSoft,
    onPrimaryContainer: AppColors.accentDeep,
    secondary: AppColors.tan,
    onSecondary: AppColors.darkSurface,
    secondaryContainer: AppColors.fill,
    onSecondaryContainer: AppColors.ink,
    tertiary: AppColors.gold,
    onTertiary: AppColors.darkSurface,
    error: AppColors.danger,
    onError: Colors.white,
    errorContainer: AppColors.dangerSoft,
    onErrorContainer: AppColors.danger,
    surface: AppColors.background,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    surfaceContainerLowest: AppColors.surface,
    surfaceContainerLow: AppColors.surface,
    surfaceContainer: AppColors.fill,
    surfaceContainerHigh: AppColors.fill,
    surfaceContainerHighest: AppColors.fillStrong,
    outline: AppColors.lineStrong,
    outlineVariant: AppColors.line,
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: AppColors.darkSurface,
    onInverseSurface: Color(0xFFFFFDF8),
    inversePrimary: AppColors.gold,
    surfaceTint: Colors.transparent,
  );

  final baseText = ThemeData.light(
    useMaterial3: true,
  ).textTheme.apply(fontFamily: _sans, bodyColor: AppColors.ink, displayColor: AppColors.ink);

  final textTheme = baseText.copyWith(
    displayLarge: const TextStyle(
      fontFamily: _serif,
      fontSize: 46,
      height: 1.05,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.3,
      color: AppColors.ink,
    ),
    displayMedium: const TextStyle(
      fontFamily: _serif,
      fontSize: 34,
      height: 1.1,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.2,
      color: AppColors.ink,
    ),
    displaySmall: const TextStyle(
      fontFamily: _serif,
      fontSize: 28,
      height: 1.15,
      fontWeight: FontWeight.w400,
      color: AppColors.ink,
    ),
    headlineMedium: const TextStyle(
      fontFamily: _sans,
      fontSize: 24,
      height: 1.25,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
      color: AppColors.ink,
    ),
    headlineSmall: const TextStyle(
      fontFamily: _sans,
      fontSize: 20,
      height: 1.3,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.2,
      color: AppColors.ink,
    ),
    titleLarge: const TextStyle(
      fontFamily: _sans,
      fontSize: 17,
      height: 1.35,
      fontWeight: FontWeight.w700,
      color: AppColors.ink,
    ),
    titleMedium: const TextStyle(
      fontFamily: _sans,
      fontSize: 15,
      height: 1.4,
      fontWeight: FontWeight.w700,
      color: AppColors.ink,
    ),
    titleSmall: const TextStyle(
      fontFamily: _sans,
      fontSize: 13.5,
      height: 1.4,
      fontWeight: FontWeight.w700,
      color: AppColors.ink,
    ),
    bodyLarge: const TextStyle(
      fontFamily: _sans,
      fontSize: 15,
      height: 1.5,
      fontWeight: FontWeight.w400,
      color: AppColors.ink,
    ),
    bodyMedium: const TextStyle(
      fontFamily: _sans,
      fontSize: 14,
      height: 1.5,
      fontWeight: FontWeight.w400,
      color: AppColors.ink,
    ),
    bodySmall: const TextStyle(
      fontFamily: _sans,
      fontSize: 12.5,
      height: 1.45,
      fontWeight: FontWeight.w400,
      color: AppColors.muted,
    ),
    labelLarge: const TextStyle(
      fontFamily: _sans,
      fontSize: 14,
      height: 1.2,
      fontWeight: FontWeight.w700,
      color: AppColors.ink,
    ),
    labelMedium: const TextStyle(
      fontFamily: _sans,
      fontSize: 12.5,
      height: 1.2,
      fontWeight: FontWeight.w600,
      color: AppColors.ink,
    ),
    labelSmall: const TextStyle(
      fontFamily: _sans,
      fontSize: 11.5,
      height: 1.25,
      fontWeight: FontWeight.w600,
      color: AppColors.muted,
    ),
  );

  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: AppColors.line),
  );
  final inputFocusedBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: AppColors.accent, width: 1.6),
  );
  final inputErrorBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: AppColors.danger, width: 1.4),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    fontFamily: _sans,
    textTheme: textTheme,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: 58,
      iconTheme: IconThemeData(color: AppColors.ink, size: 24),
      actionsIconTheme: IconThemeData(color: AppColors.ink, size: 24),
      titleTextStyle: TextStyle(
        fontFamily: _sans,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      labelStyle: const TextStyle(
        fontFamily: _sans,
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        color: AppColors.muted,
      ),
      floatingLabelStyle: const TextStyle(
        fontFamily: _sans,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
      hintStyle: const TextStyle(
        fontFamily: _sans,
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
        color: AppColors.muted,
      ),
      helperStyle: const TextStyle(
        fontFamily: _sans,
        fontSize: 12,
        height: 1.35,
        color: AppColors.muted,
      ),
      helperMaxLines: 2,
      errorStyle: const TextStyle(
        fontFamily: _sans,
        fontSize: 12,
        height: 1.35,
        fontWeight: FontWeight.w500,
        color: AppColors.danger,
      ),
      errorMaxLines: 2,
      prefixIconColor: AppColors.muted,
      suffixIconColor: AppColors.muted,
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputFocusedBorder,
      errorBorder: inputErrorBorder,
      focusedErrorBorder: inputErrorBorder,
      disabledBorder: inputBorder,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.fillStrong,
        disabledForegroundColor: const Color(0xFF7A6A5C),
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontFamily: _sans,
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: Colors.transparent,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        side: const BorderSide(color: AppColors.lineStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontFamily: _sans,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accent,
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(
          fontFamily: _sans,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    iconButtonTheme: const IconButtonThemeData(
      style: ButtonStyle(foregroundColor: WidgetStatePropertyAll(AppColors.ink)),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.line,
      thickness: 1,
      space: 1,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: const TextStyle(
        fontFamily: _sans,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: _sans,
        fontSize: 14.5,
        height: 1.45,
        color: AppColors.muted,
      ),
      actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: AppColors.lineStrong,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      elevation: 0,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      contentTextStyle: const TextStyle(
        fontFamily: _sans,
        fontSize: 13.5,
        height: 1.35,
        fontWeight: FontWeight.w500,
        color: Colors.white,
      ),
      actionTextColor: AppColors.accentOnInk,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(
        fontFamily: _sans,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.ink,
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.accent,
      linearTrackColor: AppColors.fillStrong,
      circularTrackColor: AppColors.fillStrong,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: AppColors.accent,
      inactiveTrackColor: AppColors.fillStrong,
      thumbColor: AppColors.accent,
      overlayColor: AppColors.accent.withValues(alpha: 0.12),
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
      showValueIndicator: ShowValueIndicator.never,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: AppColors.ink,
      selectionColor: AppColors.accent.withValues(alpha: 0.24),
      selectionHandleColor: AppColors.accent,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: const TextStyle(
        fontFamily: _sans,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: Colors.white,
      ),
      waitDuration: const Duration(milliseconds: 500),
    ),
  );
}
