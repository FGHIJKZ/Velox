import 'package:material_ui/material_ui.dart';

/// Velox v7 OLED Dark + Indigo-Violet Design System (inspired by crgwwdc.shop).
class VeloxColors {
  static const background = Color(0xFF000000);
  static const surface = Color(0xFF0C0E13);
  static const elevated = Color(0xFF14171F);
  static const nightHero = Color(0xFF0C0E1F);
  static const nightHeroBorder = Color(0xFF1F2242);
  static const glassFill = Color(0xB80C0E13);
  static const glassBorder = Color(0xFF2E3544);
  static const hairlineSoft = Color(0x1EFFFFFF);

  // Indigo-Violet primary accent (crgwwdc.shop Dark Mode tokens)
  static const accent = Color(0xFF6D72F5);
  static const accentDeep = Color(0xFF5257E6);
  static const violet = Color(0xFF8B5CF6);
  static const indigoGlow = Color(0xFF818CF8);
  static const emerald = Color(0xFF22C55E);
  static const amber = Color(0xFFF59E0B);

  static const foreground = Color(0xFFF8FAFC);
  static const mutedForeground = Color(0xFF929AA8);
  static const destructive = Color(0xFFEF4444);
  static const focusRing = Color(0xFFFFFFFF);

  static const accentGradient = LinearGradient(
    colors: [accent, violet],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const heroTextGradient = LinearGradient(
    colors: [Color(0xFFA9ACFF), Color(0xFFD3A6FF), Color(0xFFFF8CC0)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const goldRankGradient = LinearGradient(
    colors: [Color(0xFFFDE047), Color(0xFFF59E0B), Color(0xFFB45309)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const silverRankGradient = LinearGradient(
    colors: [Color(0xFFF1F5F9), Color(0xFF94A3B8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const bronzeRankGradient = LinearGradient(
    colors: [Color(0xFFFDBA74), Color(0xFFC2410C)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

ThemeData buildVeloxDarkThemeV165() {
  const scheme = ColorScheme.dark(
    primary: VeloxColors.accent,
    onPrimary: Colors.white,
    secondary: VeloxColors.violet,
    onSecondary: Colors.white,
    surface: VeloxColors.surface,
    onSurface: VeloxColors.foreground,
    inverseSurface: VeloxColors.elevated,
    onInverseSurface: VeloxColors.foreground,
    error: VeloxColors.destructive,
    onError: Colors.black,
    outline: VeloxColors.glassBorder,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'NotoSansThai',
    fontFamilyFallback: const ['Roboto', 'sans-serif'],
    colorScheme: scheme,
    scaffoldBackgroundColor: VeloxColors.background,
    canvasColor: VeloxColors.background,
    cardColor: VeloxColors.surface,
    dividerColor: const Color(0xFF1F2430),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: VeloxColors.foreground,
      titleTextStyle: TextStyle(
        color: VeloxColors.foreground,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: VeloxColors.elevated,
      contentTextStyle: const TextStyle(
        color: VeloxColors.foreground,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      actionTextColor: VeloxColors.accent,
      behavior: SnackBarBehavior.floating,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: VeloxColors.glassBorder),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: VeloxColors.surface,
      textStyle: const TextStyle(color: VeloxColors.foreground, fontSize: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: VeloxColors.glassBorder),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: VeloxColors.surface,
      titleTextStyle: const TextStyle(
        color: VeloxColors.foreground,
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: const TextStyle(
        color: VeloxColors.foreground,
        fontSize: 14,
        height: 1.5,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: VeloxColors.glassBorder),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: VeloxColors.surface,
      selectedColor: VeloxColors.accent.withValues(alpha: 0.22),
      side: const BorderSide(color: VeloxColors.glassBorder),
      shape: const StadiumBorder(),
      labelStyle: const TextStyle(
        color: VeloxColors.foreground,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: VeloxColors.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 46),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: VeloxColors.foreground,
        backgroundColor: VeloxColors.surface.withValues(alpha: 0.85),
        minimumSize: const Size(48, 46),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        side: const BorderSide(color: VeloxColors.glassBorder),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: VeloxColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: VeloxColors.glassBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: VeloxColors.glassBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: VeloxColors.accent, width: 1.5),
      ),
      labelStyle: const TextStyle(color: VeloxColors.mutedForeground),
      hintStyle: const TextStyle(color: VeloxColors.mutedForeground),
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        color: VeloxColors.foreground,
        fontSize: 30,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.7,
      ),
      headlineSmall: TextStyle(
        color: VeloxColors.foreground,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
      ),
      titleMedium: TextStyle(
        color: VeloxColors.foreground,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
      ),
      bodyMedium: TextStyle(
        color: VeloxColors.foreground,
        fontSize: 14,
        height: 1.5,
      ),
      bodySmall: TextStyle(
        color: VeloxColors.mutedForeground,
        fontSize: 12,
        height: 1.4,
      ),
    ),
  );
}
