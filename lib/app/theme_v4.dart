import 'package:material_ui/material_ui.dart';

class VeloxColors {
  static const background = Color(0xFF07080C);
  static const surface = Color(0xFF11131C);
  static const elevated = Color(0xFF1A1D2B);
  static const glassFill = Color(0x99141724);
  static const glassBorder = Color(0x26FFFFFF);
  static const accent = Color(0xFFFF2E5B);
  static const accentDeep = Color(0xFFE11D48);
  static const indigoGlow = Color(0xFF6366F1);
  static const foreground = Color(0xFFF8FAFC);
  static const mutedForeground = Color(0xFF94A3B8);
  static const destructive = Color(0xFFEF4444);
  static const focusRing = Color(0xFFFFFFFF);

  static const accentGradient = LinearGradient(
    colors: [accent, accentDeep],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

ThemeData buildVeloxDarkThemeV4() {
  const scheme = ColorScheme.dark(
    primary: VeloxColors.accent,
    onPrimary: Colors.white,
    secondary: VeloxColors.indigoGlow,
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
    colorScheme: scheme,
    scaffoldBackgroundColor: VeloxColors.background,
    canvasColor: VeloxColors.background,
    cardColor: VeloxColors.surface,
    dividerColor: Colors.white10,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: VeloxColors.foreground,
      titleTextStyle: TextStyle(
        color: VeloxColors.foreground,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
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
        borderRadius: BorderRadius.circular(14),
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
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: VeloxColors.glassBorder),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: VeloxColors.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 46),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: VeloxColors.foreground,
        backgroundColor: Colors.white.withValues(alpha: 0.08),
        minimumSize: const Size(48, 46),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        side: const BorderSide(color: Color(0x33FFFFFF)),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: VeloxColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: VeloxColors.glassBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: VeloxColors.glassBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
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
        letterSpacing: -0.6,
      ),
      headlineSmall: TextStyle(
        color: VeloxColors.foreground,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      titleMedium: TextStyle(
        color: VeloxColors.foreground,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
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
