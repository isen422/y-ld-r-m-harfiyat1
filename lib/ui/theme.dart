import 'package:flutter/material.dart';

const Color kYellow = Color(0xFFFFC107);
const Color kBlack = Color(0xFF121212);
const Color kAnthracite = Color(0xFF2B2D31);

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: kYellow,
    brightness: b,
    primary: dark ? kYellow : const Color(0xFF8A6500),
    onPrimary: dark ? Colors.black : Colors.white,
    secondary: kYellow,
    surface: dark ? const Color(0xFF1C1D20) : const Color(0xFFF7F6F2),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    fontFamily: 'DejaVuSans',
    scaffoldBackgroundColor: dark ? kBlack : const Color(0xFFF1F0EB),
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? kAnthracite : kBlack,
      foregroundColor: kYellow,
      centerTitle: false,
      titleTextStyle: const TextStyle(
          fontFamily: 'DejaVuSans', fontWeight: FontWeight.bold, fontSize: 18, color: kYellow),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: kYellow,
        foregroundColor: Colors.black,
        minimumSize: const Size(64, 52),
        textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: kYellow, foregroundColor: Colors.black),
  );
}
