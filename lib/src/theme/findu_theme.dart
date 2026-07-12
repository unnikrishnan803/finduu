import 'package:flutter/material.dart';

class FindUTheme {
  const FindUTheme._();

  static ThemeData light() {
    const primary = Color(0xFF176B87);
    const secondary = Color(0xFFB2533E);
    const tertiary = Color(0xFF4F6F52);
    const surface = Color(0xFFF8FAF7);

    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        secondary: secondary,
        tertiary: tertiary,
        surface: surface,
      ),
      scaffoldBackgroundColor: surface,
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        backgroundColor: surface,
        surfaceTintColor: surface,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: Color(0xFFDCE5DF)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: Color(0xFF176B87),
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      ),
      textTheme: const TextTheme().apply(
        bodyColor: Color(0xFF162A2E),
        displayColor: Color(0xFF162A2E),
      ),
    );
  }
}
