import 'package:flutter/material.dart';

// Primary color requested by user: #003c60
final Color _primaryColor = const Color(0xff003C5F);

final ThemeData appTheme = ThemeData(
  brightness: Brightness.dark,
  // Use the primary teal-blue for the scaffold background (matches mock)
  scaffoldBackgroundColor: _primaryColor,
  primaryColor: _primaryColor,
  // Generate a color scheme from the primary seed then override surface/secondary to white
  colorScheme: ColorScheme.fromSeed(seedColor: _primaryColor, brightness: Brightness.dark).copyWith(
    secondary: Colors.white,
    surface: Colors.white,
    onSurface: Colors.black87,
    onPrimary: Colors.white,
    onSecondary: _primaryColor,
  ),
  // Make cards white like the design
  cardColor: Colors.white,
  // Text styles
  textTheme: const TextTheme(
    titleLarge: TextStyle(fontSize: 24.0, fontWeight: FontWeight.bold),
    bodyLarge: TextStyle(fontSize: 14.0),
  ),
  // Buttons will use primary color for foreground where appropriate
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: _primaryColor,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.0)),
    ),
  ),
);
