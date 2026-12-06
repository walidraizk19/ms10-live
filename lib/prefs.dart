import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

class Prefs {
  static const _kOnboarded = 'onboarded';
  static const _kTheme = 'theme_id';
  static const _kLeagues = 'favorite_leagues';
  static const _kTeamId = 'fav_team_id';
  static const _kTeamName = 'fav_team_name';
  static const _kTeamNameAr = 'fav_team_name_ar';
  static const _kTeamLogo = 'fav_team_logo';
  static const _kTeamLeague = 'fav_team_league';

  static Future<String?> themeId() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kTheme);
  }

  static Future<void> setThemeId(String id) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kTheme, id);
  }

  static Future<bool> isOnboarded() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kOnboarded) ?? false;
  }

  static Future<List<String>> favoriteLeagues() async {
    final p = await SharedPreferences.getInstance();
    return p.getStringList(_kLeagues) ?? const [];
  }

  static Future<TeamPick?> favoriteTeam() async {
    final p = await SharedPreferences.getInstance();
    final id = p.getString(_kTeamId);
    if (id == null) return null;
    return TeamPick(
      id: id,
      name: p.getString(_kTeamName) ?? '',
      nameAr: p.getString(_kTeamNameAr) ?? '',
      logo: p.getString(_kTeamLogo),
      leagueSlug: p.getString(_kTeamLeague) ?? '',
    );
  }

  static Future<void> save({
    required List<String> leagueSlugs,
    TeamPick? team,
  }) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kOnboarded, true);
    await p.setStringList(_kLeagues, leagueSlugs);
    if (team != null) {
      await p.setString(_kTeamId, team.id);
      await p.setString(_kTeamName, team.name);
      await p.setString(_kTeamNameAr, team.nameAr);
      await p.setString(_kTeamLogo, team.logo ?? '');
      await p.setString(_kTeamLeague, team.leagueSlug);
    } else {
      await p.remove(_kTeamId);
    }
  }
}
