import 'package:material_ui/material_ui.dart';

class KinoColors {
  static const background = Color(0xFF000000);
  static const surface = Color(0xFF0C0C0D);
  static const elevated = Color(0xFF181818);
  static const primaryTint = Color(0xFF0F0F23);
  static const secondaryTint = Color(0xFF1E1B4B);
  static const accent = Color(0xFFE11D48);
  static const foreground = Color(0xFFF8FAFC);
  static const mutedForeground = Color(0xFF94A3B8);
  static const border = Color(0xFF312E81);
  static const destructive = Color(0xFFEF4444);
  static const focusRing = Color(0xFFFFFFFF);
}

ThemeData buildKinoDarkTheme() {
  const scheme = ColorScheme.dark(
    primary: KinoColors.accent,
    onPrimary: Colors.white,
    secondary: KinoColors.secondaryTint,
    onSecondary: Colors.white,
    surface: KinoColors.surface,
    onSurface: KinoColors.foreground,
    error: KinoColors.destructive,
    onError: Colors.black,
    outline: KinoColors.border,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: KinoColors.background,
    canvasColor: KinoColors.background,
    cardColor: KinoColors.surface,
    dividerColor: Colors.white12,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: KinoColors.foreground,
      titleTextStyle: TextStyle(
        color: KinoColors.foreground,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: KinoColors.surface,
      indicatorColor: KinoColors.accent.withValues(alpha: 0.22),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? KinoColors.accent : KinoColors.mutedForeground,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? KinoColors.foreground : KinoColors.mutedForeground,
        );
      }),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: KinoColors.surface,
      indicatorColor: KinoColors.accent.withValues(alpha: 0.24),
      selectedIconTheme: const IconThemeData(color: KinoColors.accent, size: 26),
      unselectedIconTheme:
          const IconThemeData(color: KinoColors.mutedForeground, size: 24),
      selectedLabelTextStyle: const TextStyle(
        color: KinoColors.foreground,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
      unselectedLabelTextStyle: const TextStyle(
        color: KinoColors.mutedForeground,
        fontSize: 13,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: KinoColors.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: KinoColors.foreground,
        minimumSize: const Size(48, 46),
        side: const BorderSide(color: Colors.white24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: KinoColors.elevated,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white12),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white12),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KinoColors.accent, width: 1.5),
      ),
      labelStyle: const TextStyle(color: KinoColors.mutedForeground),
      hintStyle: const TextStyle(color: KinoColors.mutedForeground),
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        color: KinoColors.foreground,
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      headlineSmall: TextStyle(
        color: KinoColors.foreground,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
      titleMedium: TextStyle(
        color: KinoColors.foreground,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      bodyMedium: TextStyle(
        color: KinoColors.foreground,
        fontSize: 14,
        height: 1.45,
      ),
      bodySmall: TextStyle(
        color: KinoColors.mutedForeground,
        fontSize: 12,
        height: 1.4,
      ),
    ),
  );
}
