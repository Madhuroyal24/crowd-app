import 'package:flutter/material.dart';

class AppTheme {
  // Brand & Background Colors matching web_app/styles.css
  static const Color primaryBlue = Color(0xFF3B82F6);
  static const Color bgDark = Color(0xFF060C18);
  static const Color cardDark = Color(0xFF0D1829);
  static const Color cardBorder = Color(0xFF1E293B);
  static const Color aiAccent = Color(0xFF8B5CF6);
  static const Color textMuted = Color(0xFF94A3B8);

  // Live Crowd Status Badges
  static const Color crowdLow = Color(0xFF10B981);      // Emerald Green (<5 min)
  static const Color crowdModerate = Color(0xFFF59E0B); // Amber Gold (5-20 min)
  static const Color crowdHigh = Color(0xFFEF4444);     // Coral Red (20-45 min)
  static const Color crowdVeryHigh = Color(0xFFDC2626); // Crimson (45+ min)

  static Color getCrowdColor(String level) {
    switch (level.toLowerCase().trim()) {
      case 'low':
        return crowdLow;
      case 'moderate':
      case 'medium':
        return crowdModerate;
      case 'high':
        return crowdHigh;
      case 'very high':
      case 'veryhigh':
      case 'critical':
        return crowdVeryHigh;
      default:
        return crowdModerate;
    }
  }

  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: primaryBlue,
      secondary: aiAccent,
      surface: cardDark,
    ),
    scaffoldBackgroundColor: bgDark,
    appBarTheme: const AppBarTheme(
      backgroundColor: bgDark,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
      iconTheme: IconThemeData(color: Colors.white),
    ),
    cardTheme: CardThemeData(
      color: cardDark,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: cardBorder, width: 1),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cardDark,
      indicatorColor: primaryBlue.withAlpha(50),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const TextStyle(color: primaryBlue, fontWeight: FontWeight.bold, fontSize: 12);
        }
        return const TextStyle(color: textMuted, fontSize: 12);
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: primaryBlue);
        }
        return const IconThemeData(color: textMuted);
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cardDark,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primaryBlue, width: 1.5),
      ),
    ),
  );

  static ThemeData lightTheme = darkTheme;
}
