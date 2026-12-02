import 'package:flutter/material.dart';

/// MS10 visual identity - true dark sports theme.
/// Real black base, dark grey cards, restrained cyan accent, no purple.
class Ms10Colors {
  // Layered surfaces: true black base, dark grey cards (user: "ثيم دارك")
  static const bg = Color(0xFF000000);
  static const surface = Color(0xFF0D0E12);
  static const card = Color(0xFF16181D);
  static const cardRaised = Color(0xFF1F222A);

  // Brand - clean tech: deep cyan, sky, ice (no purple/violet)
  static const purple = Color(0xFF00A6C0); // token kept, re-tinted deep cyan
  static const violet = Color(0xFF38BDF8); // token kept, re-tinted sky
  static const cyan = Color(0xFF00E5FF);

  // Accents
  static const liveRed = Color(0xFFFF3D71);
  static const gold = Color(0xFFFFD166);
  static const win = Color(0xFF2ECC71);

  // Text
  static const textPrimary = Color(0xFFF5F7FA);
  static const textMuted = Color(0xFF9AA3B2);
  static const textFaint = Color(0xFF6B7280);

  // Lines
  static const border = Color(0x12FFFFFF);
  static const borderStrong = Color(0x22FFFFFF);

  /// Signature gradient (cyan sweep: deep cyan -> sky -> ice).
  static const gradient = LinearGradient(
    colors: [purple, violet, Color(0xFF7DD3FC)],
    stops: [0.0, 0.55, 1.0],
    begin: Alignment.centerRight,
    end: Alignment.centerLeft,
  );

  /// Soft gradient wash for chips, glows and selected states.
  static LinearGradient gradientWash({double alpha = 0.16}) => LinearGradient(
        colors: [
          purple.withValues(alpha: alpha),
          cyan.withValues(alpha: alpha),
        ],
        begin: Alignment.centerRight,
        end: Alignment.centerLeft,
      );

  /// Raised-card shadow: deep, soft, slightly violet.
  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.35),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ];

  /// Subtle glow behind highlighted content (live score, selected chip).
  static List<BoxShadow> glow(Color color, {double alpha = 0.35}) => [
        BoxShadow(
          color: color.withValues(alpha: alpha),
          blurRadius: 16,
          spreadRadius: -2,
        ),
      ];

  /// Standard card decoration used across screens.
  static BoxDecoration cardDeco({double radius = 18}) => BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
        boxShadow: cardShadow,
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
    textTheme: base.textTheme
        .apply(
          fontFamily: 'Cairo',
          bodyColor: Ms10Colors.textPrimary,
          displayColor: Ms10Colors.textPrimary,
        )
        .copyWith(
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            height: 1.25,
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
        ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Ms10Colors.bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: 'Cairo',
        fontWeight: FontWeight.w800,
        fontSize: 17,
        letterSpacing: -0.2,
        color: Ms10Colors.textPrimary,
      ),
    ),
    cardTheme: CardThemeData(
      color: Ms10Colors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Ms10Colors.border),
      ),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: Ms10Colors.cyan,
      unselectedLabelColor: Ms10Colors.textMuted,
      labelStyle: TextStyle(
          fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 13),
      unselectedLabelStyle: TextStyle(
          fontFamily: 'Cairo', fontWeight: FontWeight.w600, fontSize: 13),
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(color: Ms10Colors.cyan, width: 2.5),
        insets: EdgeInsets.symmetric(horizontal: 18),
      ),
      dividerColor: Ms10Colors.border,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Ms10Colors.surface,
      selectedItemColor: Ms10Colors.cyan,
      unselectedItemColor: Ms10Colors.textFaint,
      selectedLabelStyle:
          TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 11.5),
      unselectedLabelStyle:
          TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w600, fontSize: 11),
      type: BottomNavigationBarType.fixed,
    ),
  );
}
