import 'package:flutter/material.dart';

/// ReoChi's shared visual system: violet neon accents inspired by Oreo and Mochi.
class ReoChiTheme {
  ReoChiTheme._();

  static final ThemeData light = _build(Brightness.light);
  static final ThemeData dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF7650E8),
          brightness: brightness,
        ).copyWith(
          primary: isDark ? const Color(0xFFB9A2FF) : const Color(0xFF7048E8),
          onPrimary: isDark ? const Color(0xFF24105A) : Colors.white,
          primaryContainer: isDark
              ? const Color(0xFF4B347D)
              : const Color(0xFFECE4FF),
          onPrimaryContainer: isDark
              ? const Color(0xFFF0E9FF)
              : const Color(0xFF27145C),
          secondary: isDark ? const Color(0xFFE6A4D2) : const Color(0xFF9A438D),
          secondaryContainer: isDark
              ? const Color(0xFF56354F)
              : const Color(0xFFF7E3F2),
          tertiary: isDark ? const Color(0xFFAFC4FF) : const Color(0xFF5269A8),
          surface: isDark ? const Color(0xFF15111F) : const Color(0xFFFFFCFF),
          onSurface: isDark ? const Color(0xFFF1EAF8) : const Color(0xFF211A2B),
          surfaceContainerLowest: isDark
              ? const Color(0xFF100C18)
              : Colors.white,
          surfaceContainerLow: isDark
              ? const Color(0xFF1D1729)
              : const Color(0xFFF6F1FC),
          surfaceContainer: isDark
              ? const Color(0xFF241D32)
              : const Color(0xFFF0EAF8),
          surfaceContainerHighest: isDark
              ? const Color(0xFF30283F)
              : const Color(0xFFE9E1F2),
          outlineVariant: isDark
              ? const Color(0xFF494153)
              : const Color(0xFFE3DAEF),
        );

    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.55)),
    );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: scheme.outlineVariant),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark
          ? const Color(0xFF100D18)
          : const Color(0xFFF8F5FC),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 19,
          fontWeight: FontWeight.w800,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        shape: cardShape,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.primary, width: 1.7),
        ),
        errorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: scheme.error, width: 1.7),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        elevation: 0,
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.65),
        thickness: 1,
        space: 1,
      ),
    );
  }
}
