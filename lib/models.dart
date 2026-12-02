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

  const LeagueDef(this.slug, this.nameAr, {this.viaEgyptApi = false});
}
