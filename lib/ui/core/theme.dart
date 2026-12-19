import 'package:flutter/material.dart';

/// Warm daylight motorsport design system matching the uploaded RideLink redesign.
class RideLinkTheme {
  static const Color bgDark = Color(0xFFF4F1EA); // Warm cream canvas
  static const Color cardDark = Color(0xFFFFFFFF); // Crisp white cards
  static const Color surfaceElevated = Color(0xFFE8E4DA); // Segmented pill track
  static const Color hairline = Color(0xFFEAE6DD); // Warm subtle divider

  static const Color accentAmber = Color(0xFFD94A16); // Burnt signal orange
  static const Color accentSoft = Color(0xFFFDF1EB); // Soft peach wash
  static const Color accentGreen = Color(0xFF0E8A5E); // Crisp emerald
  static const Color accentGreenSoft = Color(0xFFE6F5EE); // Mint pill bg
  static const Color accentRed = Color(0xFFD92638); // SOS red
  static const Color accentWarn = Color(0xFFD97706); // Low-BW amber
  static const Color accentBlue = Color(0xFF2563EB);
  static const Color accentPurple = Color(0xFF7C3AED);

  static const Color textPrimary = Color(0xFF17181C); // Deep charcoal ink
  static const Color textSecondary = Color(0xFF6B675F); // Warm slate
  static const Color textMuted = Color(0xFF7C7870);

  static const List<BoxShadow> softShadow = [
    BoxShadow(
      color: Color(0x0D17181C),
      blurRadius: 16,
      offset: Offset(0, 4),
    ),
  ];

  static Color avatarColorFor(String name) {
    final lower = name.toLowerCase();
    if (lower.startsWith('y') || lower.startsWith('c')) return accentAmber;
    if (lower.startsWith('a') || lower.startsWith('s')) return accentBlue;
    if (lower.startsWith('m') || lower.startsWith('f')) return accentGreen;
    if (lower.startsWith('k') || lower.startsWith('b')) return accentPurple;
    return const Color(0xFF181A20);
  }

  static ThemeData get darkTheme {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: const Color(0xFF0C0E12),
      splashFactory: InkSparkle.splashFactory,
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFFFF6B3D),
        secondary: Color(0xFFF4F5F7),
        surface: Color(0xFF15181F),
        error: Color(0xFFFF4D5E),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF15181F),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
    );
  }

  static ThemeData get lightTheme {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: bgDark,
      splashFactory: InkSparkle.splashFactory,
      colorScheme: const ColorScheme.light(
        primary: accentAmber,
        secondary: textPrimary,
        surface: cardDark,
        error: accentRed,
      ),
      cardTheme: CardThemeData(
        color: cardDark,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bgDark,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: hairline,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF6F4EE),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: accentAmber, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        labelStyle: const TextStyle(color: textSecondary, fontSize: 13.5),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: const BorderSide(color: Color(0xFFDDD8CD)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accentAmber,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
    );
  }
}
