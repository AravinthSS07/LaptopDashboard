import 'package:flutter/material.dart';

/// Stitch Material 3 dark tonal design tokens and theme.
class TonalTheme {
  TonalTheme._();

  // Surface Tokens
  static const Color surface = Color(0xFF121318);
  static const Color surfaceContainerLow = Color(0xFF1A1B20);
  static const Color surfaceContainer = Color(0xFF1E1F25);
  static const Color surfaceContainerHigh = Color(0xFF282A31);
  static const Color surfaceContainerHighest = Color(0xFF34343A);

  // Brand & Accent Tokens
  static const Color primary = Color(0xFFD3E2FF);
  static const Color primaryContainer = Color(0xFFA8C7FA);
  static const Color onPrimaryContainer = Color(0xFF062E6F);

  static const Color secondary = Color(0xFF80CFFF);

  static const Color tertiary = Color(0xFFA6F2CD);
  static const Color tertiaryContainer = Color(0xFF8AD5B2);
  static const Color onTertiaryContainer = Color(0xFF055E42);

  // Content & Border Tokens
  static const Color onSurface = Color(0xFFE3E1E9);
  static const Color onSurfaceVariant = Color(0xFFC3C6D0);
  static const Color outline = Color(0xFF8D9199);
  static const Color outlineVariant = Color(0xFF43474F);
  static const Color error = Color(0xFFFFB4AB);

  // Corner Radii
  static const double radiusMetricCard = 16.0;
  static const double radiusNotificationItem = 16.0;
  static const double radiusContainer = 24.0;

  /// Tabular font features for numeric readouts, avoiding horizontal jitter.
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  static TextStyle get tabularTextStyle => const TextStyle(
        fontFeatures: tabularFigures,
      );

  static ThemeData get darkTheme {
    final colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: primary,
      onPrimary: const Color(0xFF003258),
      primaryContainer: primaryContainer,
      onPrimaryContainer: onPrimaryContainer,
      secondary: secondary,
      onSecondary: const Color(0xFF00344F),
      secondaryContainer: const Color(0xFF004B70),
      onSecondaryContainer: const Color(0xFFC7E7FF),
      tertiary: tertiary,
      onTertiary: const Color(0xFF003822),
      tertiaryContainer: tertiaryContainer,
      onTertiaryContainer: onTertiaryContainer,
      error: error,
      onError: const Color(0xFF690005),
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant: onSurfaceVariant,
      outline: outline,
      outlineVariant: outlineVariant,
      surfaceContainerLowest: const Color(0xFF0C0E13),
      surfaceContainerLow: surfaceContainerLow,
      surfaceContainer: surfaceContainer,
      surfaceContainerHigh: surfaceContainerHigh,
      surfaceContainerHighest: surfaceContainerHighest,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: surface,
      colorScheme: colorScheme,
      canvasColor: surface,
      cardColor: surfaceContainer,
      dialogTheme: const DialogThemeData(
        backgroundColor: surfaceContainer,
      ),
      shadowColor: Colors.transparent,
      cardTheme: CardThemeData(
        color: surfaceContainer,
        elevation: 0,
        margin: EdgeInsets.zero,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMetricCard),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceContainer,
        elevation: 0,
        modalElevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusContainer)),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: outlineVariant,
        thickness: 1,
        space: 1,
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          color: onSurface,
          fontWeight: FontWeight.w600,
          fontFeatures: tabularFigures,
        ),
        headlineMedium: TextStyle(
          color: onSurface,
          fontWeight: FontWeight.w600,
          fontFeatures: tabularFigures,
        ),
        headlineSmall: TextStyle(
          color: onSurface,
          fontWeight: FontWeight.w600,
          fontFeatures: tabularFigures,
        ),
        titleLarge: TextStyle(
          color: onSurface,
          fontWeight: FontWeight.w600,
        ),
        titleMedium: TextStyle(
          color: onSurface,
          fontWeight: FontWeight.w500,
        ),
        titleSmall: TextStyle(
          color: onSurfaceVariant,
          fontWeight: FontWeight.w500,
        ),
        bodyLarge: TextStyle(
          color: onSurface,
        ),
        bodyMedium: TextStyle(
          color: onSurfaceVariant,
        ),
        bodySmall: TextStyle(
          color: outline,
        ),
        labelLarge: TextStyle(
          color: onSurface,
          fontWeight: FontWeight.w600,
        ),
        labelMedium: TextStyle(
          color: onSurfaceVariant,
          fontWeight: FontWeight.w500,
        ),
        labelSmall: TextStyle(
          color: outline,
          fontFeatures: tabularFigures,
        ),
      ),
    );
  }
}
