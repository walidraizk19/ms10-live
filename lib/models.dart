class FootyMatch {
  final String id;
  final String homeId; // ESPN team id, '' when unknown
  final String awayId;
  final String leagueSlug;
  final String leagueAr;
  final String home;
  final String away;
  final String homeAr;
  final String awayAr;
  final String homeScore;
  final String awayScore;
  final String state; // pre, in, post
  final String minute; // displayClock like 67' or HT
  final String detail; // shortDetail from provider
  final DateTime startUtc;
  final String? homeLogo;
  final String? awayLogo;
  final bool fromEgyptApi;

  const FootyMatch({
    required this.id,
    this.homeId = '',
    this.awayId = '',
    required this.leagueSlug,
    required this.leagueAr,
    required this.home,
    required this.away,
    required this.homeAr,
    required this.awayAr,
    required this.homeScore,
    required this.awayScore,
    required this.state,
    required this.minute,
    required this.detail,
    required this.startUtc,
    this.homeLogo,
    this.awayLogo,
    this.fromEgyptApi = false,
  });

  bool get isLive => state == 'in';
  bool get isDone => state == 'post';
  bool get isPre => state == 'pre';
}

class NewsItem {
  final String title;
  final String source;
  final String link;
  final DateTime? published;

  const NewsItem({
    required this.title,
    required this.source,
    required this.link,
    this.published,
  });
}

class StandingRow {
  final int pos;
  final String team;
  final String teamAr;
  final String? logo;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int gf;
  final int ga;
  final String diff;
  final int points;

  const StandingRow({
    required this.pos,
    required this.team,
    required this.teamAr,
    this.logo,
    required this.played,
    required this.won,
    required this.drawn,
    required this.lost,
    required this.gf,
    required this.ga,
    required this.diff,
    required this.points,
  });
}

class LeagueDef {
  final String slug;
  final String nameAr;
  final bool viaEgyptApi;
  final String? logoUrl;
  final String group; // country / confederation (Arabic), '' = ungrouped

  const LeagueDef(this.slug, this.nameAr,
      {this.viaEgyptApi = false, this.logoUrl, this.group = ''});
}

class MatchEvent {
  final String type; // goal, yellow, red, sub, penalty, whistle, other
  final String typeEn;
  final String minute;
  final String text;
  final bool scoring;
  final String player; // scorer / booked player / player coming on
  final String player2; // assist / player going off
  final String team; // team display name

  const MatchEvent({
    required this.type,
    required this.typeEn,
    required this.minute,
    required this.text,
    required this.scoring,
    this.player = '',
    this.player2 = '',
    this.team = '',
  });
}

class TeamStatLine {
  final String name;
  final String labelAr;
  final String homeVal;
  final String awayVal;

  const TeamStatLine({
    required this.name,
    required this.labelAr,
    required this.homeVal,
    required this.awayVal,
  });
}

class H2HGame {
  final String id;
  final DateTime? date;
  final String homeTeam;
  final String awayTeam;
  final String homeScore;
  final String awayScore;
  final String leagueAr;

  const H2HGame({
    this.id = '',
    this.date,
    required this.homeTeam,
    required this.awayTeam,
    required this.homeScore,
    required this.awayScore,
    this.leagueAr = '',
  });
}

class LineupPlayer {
  final String name;
  final String position;
  final String number;
  final bool starter;

  const LineupPlayer({
    required this.name,
    required this.position,
    required this.number,
    required this.starter,
  });
}

class TeamStandingInfo {
  final String rank;
  final String points;
  final String record; // e.g. 9-2-1 (W-D-L as provider gives)
  final String played;

  const TeamStandingInfo({
    required this.rank,
    required this.points,
    required this.record,
    required this.played,
  });
}

class H2HScorer {
  final String id; // ESPN athlete id, '' when unknown
  final String name;
  final String team;
  final int goals;

  const H2HScorer(
      {this.id = '',
      required this.name,
      required this.team,
      required this.goals});

  String get photo => id.isEmpty
      ? ''
      : 'https://a.espncdn.com/i/headshots/soccer/players/full/$id.png';
}

/// Season league stats for a team's top scorer (ESPN core statistics).
class KeyPlayer {
  final String id;
  final String name;
  final int goals;
  final int assists;
  final int apps;

  const KeyPlayer({
    this.id = '',
    required this.name,
    this.goals = 0,
    this.assists = 0,
    this.apps = 0,
  });

  String get photo => id.isEmpty
      ? ''
      : 'https://a.espncdn.com/i/headshots/soccer/players/full/$id.png';
}

/// One recent match of a team (from ESPN lastFiveGames), team-perspective.
class FormGame {
  final String id;
  final DateTime? date;
  final String opponent;
  final String? opponentLogo;
  final bool atHome;
  final String result; // W / D / L
  final int scoreFor;
  final int scoreAgainst;
  final String competition; // e.g. "2026-27 English Premier League"

  const FormGame({
    this.id = '',
    this.date,
    required this.opponent,
    this.opponentLogo,
    required this.atHome,
    required this.result,
    required this.scoreFor,
    required this.scoreAgainst,
    this.competition = '',
  });
}

/// Outcome-style stats computed from a team's recent [FormGame]s.
class OutcomeStats {
  final int games;
  final int wins;
  final int draws;
  final int losses;
  final int btts; // both teams scored
  final int over25;
  final int winOrDraw;
  final int cleanSheets;
  final double goalsForAvg;
  final double goalsAgainstAvg;

  const OutcomeStats({
    required this.games,
    required this.wins,
    required this.draws,
    required this.losses,
    required this.btts,
    required this.over25,
    required this.winOrDraw,
    required this.cleanSheets,
    required this.goalsForAvg,
    required this.goalsAgainstAvg,
  });

  factory OutcomeStats.fromGames(List<FormGame> games) {
    if (games.isEmpty) {
      return const OutcomeStats(
          games: 0, wins: 0, draws: 0, losses: 0, btts: 0, over25: 0,
          winOrDraw: 0, cleanSheets: 0, goalsForAvg: 0, goalsAgainstAvg: 0);
    }
    var w = 0, d = 0, l = 0, b = 0, o = 0, cs = 0, gf = 0, ga = 0;
    for (final g in games) {
      if (g.result == 'W') w++;
      if (g.result == 'D') d++;
      if (g.result == 'L') l++;
      if (g.scoreFor > 0 && g.scoreAgainst > 0) b++;
      if (g.scoreFor + g.scoreAgainst > 2) o++;
      if (g.scoreAgainst == 0) cs++;
      gf += g.scoreFor;
      ga += g.scoreAgainst;
    }
    final n = games.length;
    return OutcomeStats(
      games: n,
      wins: w,
      draws: d,
      losses: l,
      btts: b,
      over25: o,
      winOrDraw: w + d,
      cleanSheets: cs,
      goalsForAvg: gf / n,
      goalsAgainstAvg: ga / n,
    );
  }
}

class MatchDetail {
  final List<MatchEvent> events;
  final List<TeamStatLine> stats;
  final String h2hSummary;
  final List<H2HGame> h2hGames;
  final List<String> homeForm; // e.g. [W, D, L] newest last
  final List<String> awayForm;
  final List<FormGame> homeFormGames;
  final List<FormGame> awayFormGames;
  final TeamStandingInfo? homeStanding;
  final TeamStandingInfo? awayStanding;
  final String homeFormation;
  final String awayFormation;
  final List<LineupPlayer> homeLineup;
  final List<LineupPlayer> awayLineup;
  final String venue; // stadium name (+ city)
  final String referee; // empty when not confirmed yet

  const MatchDetail({
    required this.events,
    required this.stats,
    required this.h2hSummary,
    required this.h2hGames,
    required this.homeForm,
    required this.awayForm,
    this.homeFormGames = const [],
    this.awayFormGames = const [],
    this.homeStanding,
    this.awayStanding,
    this.homeFormation = '',
    this.awayFormation = '',
    this.homeLineup = const [],
    this.awayLineup = const [],
    this.venue = '',
    this.referee = '',
  });
}

class TeamPick {
  final String id;
  final String name;
  final String nameAr;
  final String? logo;
  final String leagueSlug;

  const TeamPick({
    required this.id,
    required this.name,
    required this.nameAr,
    this.logo,
    required this.leagueSlug,
  });
}
