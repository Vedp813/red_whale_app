import 'package:flutter/material.dart';

class AppTheme {
  // Colors
  static const Color oceanDeep = Color(0xFF0D4F6E);
  static const Color oceanMid = Color(0xFF0E6080);
  static const Color whaleCrimson = Color(0xFFD0283A);
  static const Color whaleLight = Color(0xFFE8324A);
  static const Color cardWhite = Color(0xFFFFFFFF);
  static const Color textMuted = Color(0xFF9BB8C6);
  static const Color drawerBg = Color(0xFF0A3D55);
  static const Color drawerCard = Color(0xFF0F5570);
  static const Color dividerColor = Color(0xFF1A6B8A);

  // Expose for compatibility with older code
  static Color get ocean => oceanDeep;

  static ThemeData get themeData {
    return ThemeData(
      primaryColor: oceanDeep,
      scaffoldBackgroundColor: oceanDeep,
      colorScheme: ColorScheme.fromSwatch().copyWith(primary: oceanDeep, secondary: whaleCrimson),
      appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, foregroundColor: Colors.white, elevation: 0),
      textTheme: const TextTheme(
        titleLarge: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
        bodyMedium: TextStyle(color: Colors.white),
      ),
    );
  }
}
