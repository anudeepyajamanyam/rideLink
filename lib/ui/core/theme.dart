import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AlongsideTheme {
  // Exact Stitch Design System Tokens (alongside_design_system.md)
  static const Color brandOrange = Color(0xFFF95E13);
  static const Color brandOrangeAccessible = Color(0xFFE04E08);
  static const Color midnight = Color(0xFF111214);
  static const Color midnightSurface = Color(0xFF1C1E22);
  static const Color midnightElevated = Color(0xFF26292E);
  static const Color successGreen = Color(0xFF22C55E);
  static const Color warningAmber = Color(0xFFF59E0B);
  static const Color emergencyRed = Color(0xFFEF4444);
  static const Color warmIvory = Color(0xFFF7F7F8);
  static const Color white = Color(0xFFFFFFFF);
  static const Color slate = Color(0xFF5B6370);
  static const Color deepNavy = Color(0xFF2563EB);
  static const Color hairlineLight = Color(0xFFE8E8EC);
  static const Color hairlineDark = Color(0xFF2E3238);

  // Backwards-compatible semantic aliases
  static const Color bgVoid = warmIvory;
  static const Color bgDark = warmIvory;
  static const Color surfaceElevated = white;
  static const Color cardDark = white;
  static const Color surfaceBorder = hairlineLight;
  static const Color hairline = hairlineLight;
  static const Color accentAmber = brandOrange;
  static const Color accentSoft = Color(0x1FF05A24);
  static const Color accentGreen = successGreen;
  static const Color accentGreenSoft = Color(0x1F159B75);
  static const Color accentRed = emergencyRed;
  static const Color accentWarn = warningAmber;
  static const Color textPrimary = midnight;
  static const Color textSecondary = slate;

  static Color avatarColorFor(String seed) {
    const palette = [
      brandOrange,
      successGreen,
      deepNavy,
      Color(0xFF0284C7),
      Color(0xFF7C3AED),
    ];
    final idx = seed.codeUnits.fold<int>(0, (a, b) => a + b) % palette.length;
    return palette[idx];
  }

  static const List<BoxShadow> softShadow = [
    BoxShadow(
      color: Color(0x0D101820),
      blurRadius: 16,
      offset: Offset(0, 4),
    ),
  ];

  static ThemeData get lightTheme {
    final baseText = GoogleFonts.instrumentSansTextTheme();
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: warmIvory,
      colorScheme: const ColorScheme.light(
        primary: brandOrange,
        onPrimary: white,
        secondary: deepNavy,
        onSecondary: white,
        surface: white,
        onSurface: midnight,
        error: emergencyRed,
        onError: white,
      ),
      textTheme: baseText.copyWith(
        displayLarge: baseText.displayLarge?.copyWith(
          fontSize: 31,
          fontWeight: FontWeight.w700,
          color: midnight,
          letterSpacing: -0.8,
        ),
        headlineMedium: baseText.headlineMedium?.copyWith(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          color: midnight,
          letterSpacing: -0.6,
        ),
        titleLarge: baseText.titleLarge?.copyWith(
          fontSize: 19,
          fontWeight: FontWeight.w600,
          color: midnight,
        ),
        titleMedium: baseText.titleMedium?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: midnight,
        ),
        bodyMedium: baseText.bodyMedium?.copyWith(
          fontSize: 14.5,
          color: midnight,
        ),
        bodySmall: baseText.bodySmall?.copyWith(
          fontSize: 12.5,
          color: slate,
        ),
      ),
      cardTheme: CardThemeData(
        color: white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: hairlineLight, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandOrange,
          foregroundColor: white,
          minimumSize: const Size(64, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: deepNavy,
          minimumSize: const Size(64, 48),
          side: const BorderSide(color: hairlineLight, width: 1.3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: warmIvory,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: hairlineLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: brandOrange, width: 1.5),
        ),
      ),
      dividerColor: hairlineLight,
    );
  }

  static ThemeData get darkTheme {
    final baseText = GoogleFonts.instrumentSansTextTheme(ThemeData.dark().textTheme);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: midnight,
      colorScheme: const ColorScheme.dark(
        primary: brandOrange,
        onPrimary: white,
        secondary: successGreen,
        onSecondary: white,
        surface: midnightSurface,
        onSurface: white,
        error: emergencyRed,
        onError: white,
      ),
      textTheme: baseText.apply(
        bodyColor: white,
        displayColor: white,
      ),
      cardTheme: CardThemeData(
        color: midnightSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: hairlineDark, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandOrange,
          foregroundColor: white,
          minimumSize: const Size(64, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: white,
          minimumSize: const Size(64, 48),
          side: const BorderSide(color: hairlineDark, width: 1.3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: midnightElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: hairlineDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: brandOrange, width: 1.5),
        ),
      ),
      dividerColor: hairlineDark,
    );
  }
}
