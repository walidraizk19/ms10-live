import 'dart:convert';
import 'package:http/http.dart' as http;
import 'models.dart';
import 'leagues.dart';

const kServerBase = String.fromEnvironment('SERVER_BASE',
    defaultValue: 'https://ms10-live-server.onrender.com');

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class EspnApi {
  static const _base = String.fromEnvironment('ESPN_BASE',
      defaultValue: 'https://site.api.espn.com/apis/site/v2/sports/soccer');

  /// Fetch scoreboard for one league. [date] is YYYYMMDD, null means today.
  static Future<List<FootyMatch>> scoreboard(String slug, {String? date}) async {
    var url = '$_base/$slug/scoreboard?limit=200';
    if (date != null) url += '&dates=$date';
    final res = await http
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ApiException('scoreboard $slug: HTTP ${res.statusCode}');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final leagueAr =
        leagueNameAr(slug, fallback: (data['leagues'] as List?)?.firstOrNull?['name'] as String? ?? slug);
    final events = (data['events'] as List?) ?? const [];
    final out = <FootyMatch>[];
    for (final e in events) {
      final m = _parseEvent(e as Map<String, dynamic>, slug, leagueAr);
      if (m != null) out.add(m);
    }
    return out;
  }

  /// All configured ESPN leagues for one date. Failures per league are skipped.
  static Future<List<FootyMatch>> allScoreboards({String? date}) async {
    final targets = leagues.where((l) => !l.viaEgyptApi).toList();
    final results = await Future.wait(targets.map(
        (l) => scoreboard(l.slug, date: date).then((v) => v).catchError((_) => <FootyMatch>[])));
    final out = <FootyMatch>[];
    for (final r in results) {
      out.addAll(r);
    }
    return out;
  }

  static FootyMatch? _parseEvent(
      Map<String, dynamic> e, String slug, String leagueAr) {
    try {
      final comps = (e['competitions'] as List).first as Map<String, dynamic>;
      final competitors = comps['competitors'] as List;
      Map<String, dynamic>? home;
      Map<String, dynamic>? away;
      for (final c in competitors) {
        final m = c as Map<String, dynamic>;
        if (m['homeAway'] == 'home') {
          home = m;
        } else {
          away = m;
        }
      }
      if (home == null || away == null) return null;
      final status = e['status'] as Map<String, dynamic>;
      final type = status['type'] as Map<String, dynamic>;
      final homeTeam = home['team'] as Map<String, dynamic>;
      final awayTeam = away['team'] as Map<String, dynamic>;
      final homeName = homeTeam['displayName'] as String? ?? '';
      final awayName = awayTeam['displayName'] as String? ?? '';
      return FootyMatch(
        id: e['id'].toString(),
        leagueSlug: slug,
        leagueAr: leagueAr,
        home: homeName,
        away: awayName,
        homeAr: teamNameAr(homeName),
        awayAr: teamNameAr(awayName),
        homeScore: (home['score'] ?? '').toString(),
        awayScore: (away['score'] ?? '').toString(),
        state: type['state'] as String? ?? 'pre',
        minute: status['displayClock'] as String? ?? '',
        detail: type['shortDetail'] as String? ?? '',
        startUtc: DateTime.parse(e['date'] as String),
        homeLogo: homeTeam['logo'] as String?,
        awayLogo: awayTeam['logo'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  /// Standings via ESPN CDN endpoint (the site v2 standings route 404s).
  static Future<List<StandingRow>> standings(String slug) async {
    final url = 'https://cdn.espn.com/core/soccer/standings?xhr=1&league=$slug';
    final res = await http
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ApiException('standings $slug: HTTP ${res.statusCode}');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final groups = (((data['content'] as Map?)?['standings'] as Map?)?['groups']
            as List?) ??
        const [];
    final out = <StandingRow>[];
    var offset = 0;
    for (final g in groups) {
      final entries =
          (((g as Map)['standings'] as Map?)?['entries'] as List?) ?? const [];
      for (var i = 0; i < entries.length; i++) {
        final e = entries[i] as Map<String, dynamic>;
        final team = e['team'] as Map<String, dynamic>? ?? {};
        final name = team['displayName'] as String? ?? '';
        String? logo;
        final logos = team['logos'] as List?;
        if (logos != null && logos.isNotEmpty) {
          logo = (logos.first as Map)['href'] as String?;
        }
        final stats = <String, String>{};
        for (final s in (e['stats'] as List? ?? const [])) {
          final sm = s as Map<String, dynamic>;
          final n = sm['name'] as String?;
          if (n != null) stats[n] = (sm['displayValue'] ?? '').toString();
        }
        int iv(String k) => int.tryParse(stats[k] ?? '') ?? 0;
        out.add(StandingRow(
          pos: offset + i + 1,
          team: name,
          teamAr: teamNameAr(name),
          logo: logo,
          played: iv('gamesPlayed'),
          won: iv('wins'),
          drawn: iv('ties'),
          lost: iv('losses'),
          gf: iv('pointsFor'),
          ga: iv('pointsAgainst'),
          diff: stats['pointDifferential'] ?? '',
          points: iv('points'),
        ));
      }
      offset += entries.length;
    }
    return out;
  }
}

class ServerApi {
  static Future<List<NewsItem>> news(String cat) async {
    final res = await http
        .get(Uri.parse('$kServerBase/api/news?cat=$cat'))
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw ApiException('news: HTTP ${res.statusCode}');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final items = (data['items'] as List?) ?? const [];
    return items.map((it) {
      final m = it as Map<String, dynamic>;
      return NewsItem(
        title: m['title'] as String? ?? '',
        source: m['source'] as String? ?? '',
        link: m['link'] as String? ?? '',
        published: m['published'] != null
            ? DateTime.tryParse(m['published'] as String)
            : null,
      );
    }).toList();
  }

  static Future<List<FootyMatch>> egyptFixtures({String? date}) async {
    var url = '$kServerBase/api/egypt/fixtures';
    if (date != null) url += '?date=$date';
    final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw ApiException('egypt fixtures: HTTP ${res.statusCode}');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    return _parseEgyptMatches((data['matches'] as List?) ?? const []);
  }

  static Future<List<FootyMatch>> egyptLive() async {
    final res = await http
        .get(Uri.parse('$kServerBase/api/egypt/live'))
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw ApiException('egypt live: HTTP ${res.statusCode}');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    return _parseEgyptMatches((data['matches'] as List?) ?? const []);
  }

  static List<FootyMatch> _parseEgyptMatches(List items) {
    final out = <FootyMatch>[];
    for (final it in items) {
      try {
        final m = it as Map<String, dynamic>;
        final home = m['home'] as String? ?? '';
        final away = m['away'] as String? ?? '';
        out.add(FootyMatch(
          id: 'egy-${m['id']}',
          leagueSlug: 'egy.1',
          leagueAr: leagueNameAr('egy.1'),
          home: home,
          away: away,
          homeAr: teamNameAr(home),
          awayAr: teamNameAr(away),
          homeScore: (m['homeScore'] ?? '').toString(),
          awayScore: (m['awayScore'] ?? '').toString(),
          state: m['state'] as String? ?? 'pre',
          minute: m['minute'] as String? ?? '',
          detail: m['detail'] as String? ?? '',
          startUtc: DateTime.parse(m['date'] as String),
          homeLogo: m['homeLogo'] as String?,
          awayLogo: m['awayLogo'] as String?,
          fromEgyptApi: true,
        ));
      } catch (_) {}
    }
    return out;
  }

  static Future<List<StandingRow>> egyptStandings() async {
    final res = await http
        .get(Uri.parse('$kServerBase/api/egypt/standings'))
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw ApiException('egypt standings: HTTP ${res.statusCode}');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final items = (data['rows'] as List?) ?? const [];
    final out = <StandingRow>[];
    for (var i = 0; i < items.length; i++) {
      final m = items[i] as Map<String, dynamic>;
      final name = m['team'] as String? ?? '';
      int iv(String k) => (m[k] as num?)?.toInt() ?? 0;
      out.add(StandingRow(
        pos: iv('pos') != 0 ? iv('pos') : i + 1,
        team: name,
        teamAr: teamNameAr(name),
        logo: m['logo'] as String?,
        played: iv('played'),
        won: iv('won'),
        drawn: iv('drawn'),
        lost: iv('lost'),
        gf: iv('gf'),
        ga: iv('ga'),
        diff: (m['diff'] ?? '').toString(),
        points: iv('points'),
      ));
    }
    return out;
  }

  static Future<Map<String, dynamic>?> manifest() async {
    try {
      final res = await http
          .get(Uri.parse('$kServerBase/api/manifest'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      return json.decode(res.body) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }
}
