import 'package:flutter/material.dart';

/// DG Khata design system: DG Orange + Emerald Green, warm paper background
class AppColors {
  static const orange = Color(0xFFA53600);
  static const orangeContainer = Color(0xFFCE4604);
  static const green = Color(0xFF006D30);
  static const greenContainer = Color(0xFF92F5A4);
  static const error = Color(0xFFBA1A1A);
  static const bg = Color(0xFFFFF8F6);
  static const card = Color(0xFFFFFFFF);
  static const surfaceLow = Color(0xFFFFF1EC);
  static const text = Color(0xFF261814);
  static const whatsapp = Color(0xFF128C7E);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.orange,
    primary: AppColors.orange,
    secondary: AppColors.green,
    error: AppColors.error,
    surface: AppColors.bg,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.orange,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Color(0xFFFFDBCF),
    ),
  );
}
