class FootyMatch {
  final String id;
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

  const LeagueDef(this.slug, this.nameAr,
      {this.viaEgyptApi = false, this.logoUrl});
}

class MatchEvent {
  final String type; // goal, yellow, red, sub, penalty, whistle, other
  final String typeEn;
  final String minute;
  final String text;
  final bool scoring;

  const MatchEvent({
    required this.type,
    required this.typeEn,
    required this.minute,
    required this.text,
    required this.scoring,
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
  final String name;
  final String team;
  final int goals;

  const H2HScorer({required this.name, required this.team, required this.goals});
}

class MatchDetail {
  final List<MatchEvent> events;
  final List<TeamStatLine> stats;
  final String h2hSummary;
  final List<H2HGame> h2hGames;
  final List<String> homeForm; // e.g. [W, D, L] newest last
  final List<String> awayForm;
  final TeamStandingInfo? homeStanding;
  final TeamStandingInfo? awayStanding;
  final String homeFormation;
  final String awayFormation;
  final List<LineupPlayer> homeLineup;
  final List<LineupPlayer> awayLineup;

  const MatchDetail({
    required this.events,
    required this.stats,
    required this.h2hSummary,
    required this.h2hGames,
    required this.homeForm,
    required this.awayForm,
    this.homeStanding,
    this.awayStanding,
    this.homeFormation = '',
    this.awayFormation = '',
    this.homeLineup = const [],
    this.awayLineup = const [],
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
