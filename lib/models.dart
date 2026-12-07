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
  /// The provider's own clock in seconds when it sends one (ESPN sends the
  /// elapsed seconds, aligned to the minute; 365 sends real seconds). 0 when
  /// the provider gives only the minute - never invented here.
  final int clockSeconds;
  final String detail; // shortDetail from provider
  final DateTime startUtc;
  final String? homeLogo;
  final String? awayLogo;
  final bool fromEgyptApi;
  final String sport; // 'football', 'basketball'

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
    this.clockSeconds = 0,
    required this.detail,
    required this.startUtc,
    this.homeLogo,
    this.awayLogo,
    this.fromEgyptApi = false,
    this.sport = 'football',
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
  /// The source's own id for the club. A row is tappable only when it has
  /// one: a club page is looked up by id, never by its name.
  final String id;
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
    this.id = '',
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
  final String sport; // 'football', 'basketball', 'tennis'

  const LeagueDef(this.slug, this.nameAr,
      {this.viaEgyptApi = false,
      this.logoUrl,
      this.group = '',
      this.sport = 'football'});
}

/// A top-level sport section of the app. Each one should feel like a
/// standalone app: its own competitions, matches, standings and detail pages.
class SportDef {
  final String id; // 'football', 'basketball', 'tennis'
  final String nameAr;
  final String emoji;
  final String espnSport; // soccer / basketball / tennis

  const SportDef(this.id, this.nameAr, this.emoji, this.espnSport);
}

const sports = <SportDef>[
  SportDef('football', 'كورة قدم', '⚽', 'soccer'),
  SportDef('basketball', 'سلة', '🏀', 'basketball'),
  SportDef('tennis', 'تنس', '🎾', 'tennis'),
];

SportDef sportById(String id) =>
    sports.firstWhere((s) => s.id == id, orElse: () => sports.first);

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
  final String homeLogo;
  final String awayLogo;

  const H2HGame({
    this.id = '',
    this.date,
    required this.homeTeam,
    required this.awayTeam,
    required this.homeScore,
    required this.awayScore,
    this.leagueAr = '',
    this.homeLogo = '',
    this.awayLogo = '',
  });
}

/// One thing that happened in a match, as the provider records it.
class H2HEvent {
  final String minute;
  final String kind; // the provider's own label, in Arabic where we know it
  final String player;
  final String team;
  final String text;
  final bool goal;
  const H2HEvent({
    this.minute = '',
    this.kind = '',
    this.player = '',
    this.team = '',
    this.text = '',
    this.goal = false,
  });
}

class LineupPlayer {
  final String name;
  final String position; // the provider's own role label: G, RB, CD-L, AM-R ...
  final String number;
  final bool starter;
  final String photo; // headshot URL, '' = monogram fallback

  /// The provider's pitch slot for this starter (1 = keeper, then out to 11).
  /// 0 when the fixture does not carry one.
  final int place;

  const LineupPlayer({
    required this.name,
    required this.position,
    required this.number,
    required this.starter,
    this.photo = '',
    this.place = 0,
  });
}

class TeamStandingInfo {
  final String rank;
  final String points;
  final String record; // e.g. 9-2-1 (W-D-L as provider gives)
  final String played;

  /// The group this standing belongs to, exactly as the provider names it.
  /// Empty when the competition is one flat table.
  final String group;

  const TeamStandingInfo({
    required this.rank,
    required this.points,
    required this.record,
    required this.played,
    this.group = '',
  });
}

/// One table of a competition: a league's single table, or one group of a
/// group stage. Never merged, because a group table only means anything on
/// its own.
class StandingGroup {
  final String name;
  final List<StandingRow> rows;
  const StandingGroup({required this.name, required this.rows});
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
  final String photo; // server-provided headshot, '' = monogram fallback

  const KeyPlayer({
    this.id = '',
    required this.name,
    this.goals = 0,
    this.assists = 0,
    this.apps = 0,
    this.photo = '',
  });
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
  /// Live status as the summary reports it now, so a page open for a while
  /// re-anchors its clock instead of trusting the minute it was opened with.
  final int liveClock; // seconds, 0 = provider gave no clock
  final String liveMinute; // displayClock, e.g. 63' or HT
  final bool liveHalftime;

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
    this.liveClock = 0,
    this.liveMinute = '',
    this.liveHalftime = false,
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

// ─────────────────────────── basketball ───────────────────────────

class BBPlayerLine {
  final String name;
  final String jersey;
  final bool starter;
  final String minutes;
  final String points;
  final String rebounds;
  final String assists;

  const BBPlayerLine({
    required this.name,
    this.jersey = '',
    this.starter = false,
    this.minutes = '',
    this.points = '',
    this.rebounds = '',
    this.assists = '',
  });
}

class BBStandRow {
  final int seed;
  final String team;
  final String? logo;
  final int wins;
  final int losses;
  final String pct;
  final String gamesBehind;

  const BBStandRow({
    required this.seed,
    required this.team,
    this.logo,
    required this.wins,
    required this.losses,
    this.pct = '',
    this.gamesBehind = '',
  });
}

class BBSummary {
  final List<String> homeQuarters;
  final List<String> awayQuarters;
  final List<BBPlayerLine> homeBox;
  final List<BBPlayerLine> awayBox;
  final List<TeamStatLine> teamStats;
  final String venue;
  final List<H2HGame> h2hGames;

  const BBSummary({
    this.homeQuarters = const [],
    this.awayQuarters = const [],
    this.homeBox = const [],
    this.awayBox = const [],
    this.teamStats = const [],
    this.venue = '',
    this.h2hGames = const [],
  });
}

// ─────────────────────────── tennis ───────────────────────────

class TennisMatch {
  final String id;
  final String tour; // 'atp' | 'wta'
  final String tournament; // English tournament name from the provider
  final String round; // e.g. 'Final', 'Semi-finals' ('' when unknown)
  final String player1;
  final String player2;
  final String flag1; // country flag URL, '' when missing
  final String flag2;
  final int rank1; // 0 = unranked/unknown
  final int rank2;
  final List<String> sets1; // games per set, e.g. ['6','3']
  final List<String> sets2;
  final bool winner1;
  final bool winner2;
  final String state; // pre, in, post
  final String detail; // shortDetail from the provider
  final DateTime startUtc;

  const TennisMatch({
    required this.id,
    required this.tour,
    required this.tournament,
    this.round = '',
    required this.player1,
    required this.player2,
    this.flag1 = '',
    this.flag2 = '',
    this.rank1 = 0,
    this.rank2 = 0,
    this.sets1 = const [],
    this.sets2 = const [],
    this.winner1 = false,
    this.winner2 = false,
    this.state = 'pre',
    this.detail = '',
    required this.startUtc,
  });
}

/// One match in a team's season within a competition (schedule endpoint).
class SeasonGame {
  final String id;
  final DateTime dateUtc;
  final String opponent;
  final String opponentLogo;
  final bool isHome;
  final String scoreFor; // '' when not played
  final String scoreAgainst;
  final String state; // pre, in, post
  final String result; // W, D, L, '' when not played

  const SeasonGame({
    required this.id,
    required this.dateUtc,
    required this.opponent,
    this.opponentLogo = '',
    this.isHome = true,
    this.scoreFor = '',
    this.scoreAgainst = '',
    this.state = 'pre',
    this.result = '',
  });
}
