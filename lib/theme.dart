import 'package:flutter/material.dart';

/// MS10 visual identity - gold on black.
/// Black base, warm dark cards, gold for anything active, white for kickoff
/// times so they read on any card in daylight.
class Ms10Colors {
  // Layered surfaces: true black base, warm dark cards.
  static const bg = Color(0xFF000000);
  static const surface = Color(0xFF0B0A08);
  static const card = Color(0xFF14120E);
  static const cardRaised = Color(0xFF201C14);

  // Brand - gold.
  static const gold = Color(0xFFE8B94A);
  static const goldLight = Color(0xFFF7DE9A);
  static const goldDeep = Color(0xFFB07E1E);

  // The old purple/violet/cyan token names are kept because many widgets
  // reference them; they now all resolve to gold, so no screen can quietly
  // fall back to the old palette.
  static const purple = gold;
  static const violet = goldLight;
  static const cyan = gold;

  // Accents
  static const liveRed = Color(0xFFFF4D6D);
  static const win = Color(0xFF35C46F);

  /// Kickoff times: plain white, never tinted.
  static const kickoff = Color(0xFFFFFFFF);

  /// Text that sits on a gold fill. White on gold is unreadable in daylight;
  /// this is the near-black that reads on every gold gradient stop.
  static const onGold = Color(0xFF171204);

  // Text
  static const textPrimary = Color(0xFFF7F3E8);
  static const textMuted = Color(0xFFA79E8C);
  static const textFaint = Color(0xFF837B6C);

  // Lines
  static const border = Color(0x14FFFFFF);
  static const borderStrong = Color(0x2BFFFFFF);

  /// Signature gradient (gold sweep: deep gold -> gold -> pale gold).
  static const gradient = LinearGradient(
    colors: [goldDeep, gold, goldLight],
    stops: [0.0, 0.55, 1.0],
    begin: Alignment.centerRight,
    end: Alignment.centerLeft,
  );

  /// Soft gradient wash for chips, glows and selected states.
  static LinearGradient gradientWash({double alpha = 0.16}) => LinearGradient(
        colors: [
          gold.withValues(alpha: alpha),
          goldLight.withValues(alpha: alpha),
        ],
        begin: Alignment.centerRight,
        end: Alignment.centerLeft,
      );

  /// Raised-card shadow: deep, soft, warm.
  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.55),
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
      primary: Ms10Colors.gold,
      secondary: Ms10Colors.goldDeep,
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
      labelColor: Ms10Colors.gold,
      unselectedLabelColor: Ms10Colors.textMuted,
      labelStyle: TextStyle(
          fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 13),
      unselectedLabelStyle: TextStyle(
          fontFamily: 'Cairo', fontWeight: FontWeight.w600, fontSize: 13),
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(color: Ms10Colors.gold, width: 2.5),
        insets: EdgeInsets.symmetric(horizontal: 18),
      ),
      dividerColor: Ms10Colors.border,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Ms10Colors.surface,
      selectedItemColor: Ms10Colors.gold,
      unselectedItemColor: Ms10Colors.textFaint,
      selectedLabelStyle:
          TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 11.5),
      unselectedLabelStyle:
          TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w600, fontSize: 11),
      type: BottomNavigationBarType.fixed,
    ),
  );
}
