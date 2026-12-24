import 'package:flutter/material.dart';

// Bondhon brand colors
const bondhonPink = Color(0xFFE91E63); // primary
const bondhonPurple = Color(0xFF7B1FA2); // secondary
const bondhonBgLight = Color(0xFFFFF5F7); // light background
const bondhonText = Color(0xFF212121); // dark text

/// Pink -> purple gradient used by the logo, buttons and the profile cover fallback.
const bondhonGradient = LinearGradient(
  colors: [bondhonPink, bondhonPurple],
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
);

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final base = ColorScheme.fromSeed(seedColor: bondhonPink, brightness: b);
  final scheme = base.copyWith(
    primary: bondhonPink,
    secondary: bondhonPurple,
    onSurface: dark ? null : bondhonText,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? const Color(0xFF18191A) : bondhonBgLight,
    cardTheme: CardThemeData(
      color: dark ? const Color(0xFF242526) : Colors.white,
      elevation: 0.5,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xFF242526) : Colors.white,
      foregroundColor: dark ? Colors.white : bondhonText,
      elevation: 0.5,
      titleTextStyle: const TextStyle(color: bondhonPink, fontSize: 26, fontWeight: FontWeight.w800),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: bondhonPink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    ),
  );
}
