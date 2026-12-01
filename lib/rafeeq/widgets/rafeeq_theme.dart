import 'package:flutter/material.dart';

class RafeeqTheme {
  // الألوان الأساسية الهادئة والروحانية
  static const Color primaryAmber = Color(0xFFD97706);
  static const Color softCream = Color(0xFFFDFBF7);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color textDark = Color(0xFF1E293B);
  static const Color textMuted = Color(0xFF64748B);
  static const Color emeraldAccent = Color(0xFF059669);

  // ألوان ركن رمضان (Midnight Blue & Warm Gold)
  static const Color ramadanMidnight = Color(0xFF0F172A);
  static const Color ramadanCard = Color(0xFF1E293B);
  static const Color ramadanGold = Color(0xFFF59E0B);
  static const Color ramadanGoldLight = Color(0xFFFEF3C7);

  static ThemeData lightTheme() {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: softCream,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryAmber,
        primary: primaryAmber,
        surface: cardSurface,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: textDark,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
