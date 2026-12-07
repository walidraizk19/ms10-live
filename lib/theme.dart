import 'package:flutter/material.dart';

/// MS10 visual identity - gold on black.
/// Black base, warm dark cards, gold for anything active, white for kickoff
/// times so they read on any card in daylight.
/// One switchable palette. Every colour in the app comes from here, so a
/// theme is a different set of values over the same tokens, never a second
/// copy of a screen.
class Ms10Palette {
  const Ms10Palette({
    required this.id,
    required this.nameAr,
    required this.bg,
    required this.surface,
    required this.card,
    required this.cardRaised,
    required this.accent,
    required this.accentLight,
    required this.accentDeep,
    required this.onAccent,
    required this.textPrimary,
    required this.textMuted,
    required this.textFaint,
    required this.border,
    required this.borderStrong,
    required this.kickoff,
    required this.liveRed,
    required this.win,
    required this.crestTile,
    required this.chipLabel,
  });

  final String id;
  final String nameAr;
  final Color bg;
  final Color surface;
  final Color card;
  final Color cardRaised;
  final Color accent;
  final Color accentLight;
  final Color accentDeep;
  final Color onAccent;
  final Color textPrimary;
  final Color textMuted;
  final Color textFaint;
  final Color border;
  final Color borderStrong;
  final Color kickoff;
  final Color liveRed;
  final Color win;

  /// The label colour on an accent-filled chip. Gold ships with white labels
  /// on its chips, so gold keeps white; the newer palettes use onAccent, which
  /// is the colour that actually reads on their brighter accents.
  final Color chipLabel;

  /// The tile a competition crest sits on. Provider logos are drawn for white
  /// backgrounds, so a white logo on a white surface disappears; the tile is
  /// part of the palette so the same rule holds in every theme.
  final Color crestTile;

  LinearGradient get gradient => LinearGradient(
        colors: [accentDeep, accent, accentLight],
        stops: const [0.0, 0.55, 1.0],
        begin: Alignment.centerRight,
        end: Alignment.centerLeft,
      );
}

/// The five themes Walid asked for. gold is the app as it ships today.
const Map<String, Ms10Palette> ms10Palettes = {
  'gold': Ms10Palette(
    id: 'gold',
    nameAr: 'ذهبي',
    bg: Color(0xFF000000),
    surface: Color(0xFF0B0A08),
    card: Color(0xFF14120E),
    cardRaised: Color(0xFF201C14),
    accent: Color(0xFFE8B94A),
    accentLight: Color(0xFFF7DE9A),
    accentDeep: Color(0xFFB07E1E),
    onAccent: Color(0xFF171204),
    textPrimary: Color(0xFFF7F3E8),
    textMuted: Color(0xFFA79E8C),
    textFaint: Color(0xFF837B6C),
    border: Color(0x14FFFFFF),
    borderStrong: Color(0x2BFFFFFF),
    kickoff: Color(0xFFFFFFFF),
    liveRed: Color(0xFFFF4D6D),
    win: Color(0xFF35C46F),
    crestTile: Color(0x14FFFFFF),
    chipLabel: Color(0xFFFFFFFF),
  ),
  'white': Ms10Palette(
    id: 'white',
    nameAr: 'أبيض',
    bg: Color(0xFFF6F7F9),
    surface: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    cardRaised: Color(0xFFEDEFF3),
    accent: Color(0xFF14181E),
    accentLight: Color(0xFF3D444E),
    accentDeep: Color(0xFF000000),
    onAccent: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF10141A),
    textMuted: Color(0xFF5A616B),
    textFaint: Color(0xFF8A919B),
    border: Color(0x14000000),
    borderStrong: Color(0x24000000),
    kickoff: Color(0xFF10141A),
    liveRed: Color(0xFFD7263D),
    win: Color(0xFF12874A),
    crestTile: Color(0xFF7C8698),
    chipLabel: Color(0xFFFFFFFF),
  ),
  'blue': Ms10Palette(
    id: 'blue',
    nameAr: 'أزرق',
    bg: Color(0xFF04070D),
    surface: Color(0xFF080D16),
    card: Color(0xFF0E1522),
    cardRaised: Color(0xFF16202F),
    accent: Color(0xFF3B82F6),
    accentLight: Color(0xFF8FC0FF),
    accentDeep: Color(0xFF1D4ED8),
    onAccent: Color(0xFF04121F),
    textPrimary: Color(0xFFF2F6FC),
    textMuted: Color(0xFF97A4B8),
    textFaint: Color(0xFF6F7C90),
    border: Color(0x14FFFFFF),
    borderStrong: Color(0x2BFFFFFF),
    kickoff: Color(0xFFFFFFFF),
    liveRed: Color(0xFFFF4D6D),
    win: Color(0xFF35C46F),
    crestTile: Color(0x14FFFFFF),
    chipLabel: Color(0xFF04121F),
  ),
  'red': Ms10Palette(
    id: 'red',
    nameAr: 'أحمر',
    bg: Color(0xFF080404),
    surface: Color(0xFF110808),
    card: Color(0xFF1A0D0D),
    cardRaised: Color(0xFF241414),
    accent: Color(0xFFEF4444),
    accentLight: Color(0xFFFF9A9A),
    accentDeep: Color(0xFFB91C1C),
    onAccent: Color(0xFF1A0505),
    textPrimary: Color(0xFFFCF3F3),
    textMuted: Color(0xFFB39B9B),
    textFaint: Color(0xFF8C7878),
    border: Color(0x14FFFFFF),
    borderStrong: Color(0x2BFFFFFF),
    kickoff: Color(0xFFFFFFFF),
    liveRed: Color(0xFFFF6B6B),
    win: Color(0xFF35C46F),
    crestTile: Color(0x14FFFFFF),
    chipLabel: Color(0xFF1A0505),
  ),
  'green': Ms10Palette(
    id: 'green',
    nameAr: 'أخضر',
    bg: Color(0xFF030705),
    surface: Color(0xFF071009),
    card: Color(0xFF0C1810),
    cardRaised: Color(0xFF142219),
    accent: Color(0xFF22C55E),
    accentLight: Color(0xFF8BE8AE),
    accentDeep: Color(0xFF15803D),
    onAccent: Color(0xFF04160B),
    textPrimary: Color(0xFFF1FBF4),
    textMuted: Color(0xFF97B3A1),
    textFaint: Color(0xFF708C7B),
    border: Color(0x14FFFFFF),
    borderStrong: Color(0x2BFFFFFF),
    kickoff: Color(0xFFFFFFFF),
    liveRed: Color(0xFFFF4D6D),
    win: Color(0xFF35C46F),
    crestTile: Color(0x14FFFFFF),
    chipLabel: Color(0xFF04160B),
  ),
};

/// Which palette is live. Widgets read tokens through Ms10Colors, so nothing
/// else in the app has to know a theme exists.
final ValueNotifier<String> ms10ThemeId = ValueNotifier<String>('gold');

/// MS10 visual identity. The token names are the ones the screens already use;
/// their values come from the active palette, so a theme swap changes every
/// screen without touching any of them.
class Ms10Colors {
  static Ms10Palette get palette =>
      ms10Palettes[ms10ThemeId.value] ?? ms10Palettes['gold']!;

  static Color get bg => palette.bg;
  static Color get surface => palette.surface;
  static Color get card => palette.card;
  static Color get cardRaised => palette.cardRaised;

  static Color get gold => palette.accent;
  static Color get goldLight => palette.accentLight;
  static Color get goldDeep => palette.accentDeep;

  /// The old purple/violet/cyan token names are kept because many widgets
  /// reference them; they resolve to the active accent, so no screen can
  /// quietly fall back to an old palette.
  static Color get purple => palette.accent;
  static Color get violet => palette.accentLight;
  static Color get cyan => palette.accent;

  static Color get liveRed => palette.liveRed;
  static Color get win => palette.win;
  static Color get crestTile => palette.crestTile;

  /// Label on an accent-filled chip.
  static Color get chipLabel => palette.chipLabel;

  /// The live dot when it sits on an accent fill. A red dot on a red accent
  /// disappears, so where the accent sits in the same hue family as the live
  /// red the dot takes the on-accent colour instead. Derived from the palette,
  /// so a palette added later inherits the rule without being told.
  static Color get liveDotOnAccent {
    final a = HSVColor.fromColor(palette.accent);
    final r = HSVColor.fromColor(palette.liveRed);
    if (a.saturation < 0.35 || r.saturation < 0.35) return palette.liveRed;
    var d = (a.hue - r.hue).abs();
    if (d > 180) d = 360 - d;
    return d < 28 ? palette.onAccent : palette.liveRed;
  }

  /// Kickoff times: never tinted.
  static Color get kickoff => palette.kickoff;

  /// Text that sits on an accent fill.
  static Color get onGold => palette.onAccent;

  static Color get textPrimary => palette.textPrimary;
  static Color get textMuted => palette.textMuted;
  static Color get textFaint => palette.textFaint;

  static Color get border => palette.border;
  static Color get borderStrong => palette.borderStrong;

  /// Signature gradient (deep accent -> accent -> pale accent).
  static LinearGradient get gradient => palette.gradient;

  /// Soft gradient wash for chips, glows and selected states.
  static LinearGradient gradientWash({double alpha = 0.16}) => LinearGradient(
        colors: [
          gold.withValues(alpha: alpha),
          goldLight.withValues(alpha: alpha),
        ],
        begin: Alignment.centerRight,
        end: Alignment.centerLeft,
      );

  /// Raised-card shadow.
  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: palette.id == 'white' ? 0.10 : 0.55),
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
    colorScheme: ColorScheme.dark(
      primary: Ms10Colors.gold,
      secondary: Ms10Colors.goldDeep,
      surface: Ms10Colors.surface,
      onSurface: Ms10Colors.textPrimary,
    ),
    // Buttons. A disabled primary is a muted label on a distinct surface with
    // an edge, so it still reads; an enabled primary is a filled accent with a
    // label that sits on the accent. Both come from tokens, so every palette
    // gets the same rule and no screen has to restyle a button.
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? Ms10Colors.cardRaised
                : Ms10Colors.gold),
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? Ms10Colors.textMuted
                : Ms10Colors.onGold),
        overlayColor: WidgetStatePropertyAll(
            Ms10Colors.onGold.withValues(alpha: 0.10)),
        side: WidgetStateProperty.resolveWith((states) => BorderSide(
            color: states.contains(WidgetState.disabled)
                ? Ms10Colors.textFaint.withValues(alpha: 0.55)
                : Colors.transparent)),
        textStyle: const WidgetStatePropertyAll(TextStyle(
            fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 15)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? Ms10Colors.textFaint
                : Ms10Colors.gold),
        textStyle: const WidgetStatePropertyAll(TextStyle(
            fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 14)),
      ),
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
    appBarTheme: AppBarTheme(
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
        side: BorderSide(color: Ms10Colors.border),
      ),
    ),
    tabBarTheme: TabBarThemeData(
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
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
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
