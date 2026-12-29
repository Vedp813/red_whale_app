import 'package:flutter/material.dart';

class AppTheme {
  static const Color oceanDeep = Color(0xFF0C4A6E);
  static const Color oceanMid = Color(0xFF0E6080);
  static const Color whaleCrimson = Color(0xFFD0283A);
  static const Color whaleLight = Color(0xFFE8324A);
  static const Color cardWhite = Color(0xFFFFFFFF);
  static const Color textMuted = Color(0xFFB0CAD6);
  static const Color drawerBg = Color(0xFF0A3D55);
  static const Color drawerCard = Color(0xFF0F5570);
  static const Color dividerColor = Color(0xFF1A6B8A);

  static Color get ocean => oceanDeep;

  static ThemeData get themeData {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      primaryColor: oceanDeep,
      scaffoldBackgroundColor: oceanDeep,
      colorScheme: ColorScheme.fromSeed(
        seedColor: oceanDeep,
        brightness: Brightness.dark,
      ).copyWith(
        primary: oceanDeep,
        secondary: whaleCrimson,
        surface: cardWhite,
        onSurface: Colors.black87,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white38),
        radius: const Radius.circular(8),
        thickness: WidgetStateProperty.all(4),
      ),
      textTheme: const TextTheme(
        titleLarge: TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        bodyMedium: TextStyle(color: Colors.white),
      ),
    );
  }
}
