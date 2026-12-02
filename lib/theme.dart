import 'package:flutter/material.dart';

class Ms10Colors {
  static const bg = Color(0xFF0B0F1E);
  static const surface = Color(0xFF131A2E);
  static const card = Color(0xFF161F38);
  static const purple = Color(0xFF7C4DFF);
  static const cyan = Color(0xFF00E5FF);
  static const liveRed = Color(0xFFFF3D71);
  static const gold = Color(0xFFFFD166);
  static const textPrimary = Color(0xFFF2F5FF);
  static const textMuted = Color(0xFF8A93B2);

  static const gradient = LinearGradient(
    colors: [purple, cyan],
    begin: Alignment.centerRight,
    end: Alignment.centerLeft,
  );
}

ThemeData buildMs10Theme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: Ms10Colors.bg,
    colorScheme: const ColorScheme.dark(
      primary: Ms10Colors.cyan,
      secondary: Ms10Colors.purple,
      surface: Ms10Colors.surface,
      onSurface: Ms10Colors.textPrimary,
    ),
    textTheme: base.textTheme.apply(
      fontFamily: 'Cairo',
      bodyColor: Ms10Colors.textPrimary,
      displayColor: Ms10Colors.textPrimary,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Ms10Colors.bg,
      elevation: 0,
      centerTitle: true,
    ),
    cardTheme: CardThemeData(
      color: Ms10Colors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0x1AFFFFFF)),
      ),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Ms10Colors.surface,
      selectedItemColor: Ms10Colors.cyan,
      unselectedItemColor: Ms10Colors.textMuted,
      type: BottomNavigationBarType.fixed,
    ),
  );
}
