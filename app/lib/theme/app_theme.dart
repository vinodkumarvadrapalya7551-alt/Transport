import 'package:flutter/material.dart';

class AppTheme {
  static const Color primaryBlue = Color(0xFF0F4C81);
  static const Color accentTeal = Color(0xFF00897B);
  static const Color metroPurple = Color(0xFF7B1FA2);
  static const Color metroGreen = Color(0xFF2E7D32);
  static const Color busBlue = Color(0xFF1565C0);
  static const Color walkGreen = Color(0xFF388E3C);
  static const Color warningAmber = Color(0xFFEF6C00);
  static const Color dangerRed = Color(0xFFC62828);
  static const Color surfaceTint = Color(0xFFF4F7FB);

  static Color parseHex(String hex, {Color fallback = busBlue}) {
    final cleaned = hex.replaceAll('#', '').trim();
    if (cleaned.length == 6) {
      final val = int.tryParse('FF$cleaned', radix: 16);
      if (val != null) return Color(val);
    }
    return fallback;
  }

  static ThemeData buildTheme({bool largeText = false}) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryBlue,
      secondary: accentTeal,
      surface: Colors.white,
    );

    final double baseBody = largeText ? 18 : 15;
    final double baseTitle = largeText ? 22 : 18;
    final double buttonHeight = largeText ? 56 : 48;

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surfaceTint,
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 1.5,
        shadowColor: Colors.black12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE3E8EF)),
        ),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryBlue,
          foregroundColor: Colors.white,
          minimumSize: Size(120, buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: TextStyle(fontSize: baseBody, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: Size(100, buttonHeight),
          textStyle: TextStyle(fontSize: baseBody, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Size(100, buttonHeight - 4),
          textStyle: TextStyle(fontSize: baseBody - 1, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFCFD8E3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFCFD8E3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primaryBlue, width: 2),
        ),
      ),
      textTheme: TextTheme(
        headlineSmall: TextStyle(fontSize: baseTitle + 4, fontWeight: FontWeight.bold, color: const Color(0xFF102A43)),
        titleLarge: TextStyle(fontSize: baseTitle + 2, fontWeight: FontWeight.bold, color: const Color(0xFF102A43)),
        titleMedium: TextStyle(fontSize: baseTitle, fontWeight: FontWeight.w600, color: const Color(0xFF102A43)),
        bodyLarge: TextStyle(fontSize: baseBody, color: const Color(0xFF243B53)),
        bodyMedium: TextStyle(fontSize: baseBody - 1, color: const Color(0xFF334E68)),
        bodySmall: TextStyle(fontSize: baseBody - 2.5, color: const Color(0xFF627D98)),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
    );
  }
}
