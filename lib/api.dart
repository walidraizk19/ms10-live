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
  // All ESPN data goes through our server: browsers get CORS-blocked on some
  // direct ESPN responses, so the server proxies whitelisted endpoints.
  static const _base = String.fromEnvironment('ESPN_BASE',
      defaultValue: '$kServerBase/api/espn');

  /// Fetch scoreboard for one league. [date] is YYYYMMDD, null means today.
  static Future<List<FootyMatch>> scoreboard(String slug, {String? date}) async {
    var url = '$_base/scoreboard?slug=$slug';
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
        homeId: (homeTeam['id'] ?? '').toString(),
        awayId: (awayTeam['id'] ?? '').toString(),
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

  /// Standings via the server proxy (ESPN CDN endpoint upstream).
  static Future<List<StandingRow>> standings(String slug) async {
    final url = '$_base/standings?slug=$slug';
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
  static Future<List<NewsItem>> news(String cat, {String? q}) async {
    var url = '$kServerBase/api/news?cat=$cat';
    if (q != null && q.isNotEmpty) url += '&q=${Uri.encodeComponent(q)}';
    final res = await http
        .get(Uri.parse(url))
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

// ---- match detail (summary endpoint) + team list ----

const _statLabelsAr = <String, String>{
  'possessionPct': 'الاستحواذ %',
  'totalShots': 'التسديدات',
  'shotsOnTarget': 'على المرمى',
  'foulsCommitted': 'الأخطاء',
  'yellowCards': 'كروت صفراء',
  'redCards': 'كروت حمراء',
  'cornerKicks': 'ركنيات',
  'wonCorners': 'ركنيات',
  'offsides': 'تسلل',
  'saves': 'تصديات',
  'shotsInsideBox': 'تسديدات داخل المنطقة',
  'shotsOutsideBox': 'تسديدات خارج المنطقة',
  'blockedShots': 'تسديدات متصدى لها',
  'passes': 'تمريرات',
  'passAccuracy': 'دقة التمرير %',
  'totalThrows': 'رميات تماس',
  'goalKicks': 'ضربات مرمى',
};

/// 'IPS leads series 5-0' -> 'إيبسويتش تاون متقدم في المواجهات 5-0';
/// 'Series tied 2-2' -> 'المواجهات متعادلة 2-2'. Unknown shapes pass through.
String _seriesAr(String raw) {
  final lead =
      RegExp(r'^([A-Z]{2,4}) leads series ([0-9-]+)').firstMatch(raw);
  if (lead != null) {
    return 'متقدم في المواجهات ${lead.group(2)}';
  }
  final tied = RegExp(r'^[Ss]eries tied ([0-9-]+)').firstMatch(raw);
  if (tied != null) return 'المواجهات متعادلة ${tied.group(1)}';
  return raw;
}

String _eventTypeAr(String typeEn, String typeType) {
  final t = '$typeEn $typeType'.toLowerCase();
  if (t.contains('penalty') && t.contains('goal')) return 'هدف ضربة جزاء';
  if (t.contains('goal')) return 'هدف';
  if (t.contains('yellow')) return 'كارت أصفر';
  if (t.contains('red')) return 'كارت أحمر';
  if (t.contains('substitution')) return 'تبديل';
  if (t.contains('penalty') && t.contains('miss')) return 'ضربة جزاء ضائعة';
  if (t.contains('penalty')) return 'ضربة جزاء';
  if (t.contains('var')) return 'مراجعة VAR';
  if (t.contains('delay')) return 'توقف';
  if (t.contains('kickoff') || t.contains('start')) return 'بداية';
  if (t.contains('halftime')) return 'نهاية الشوط الأول';
  if (t.contains('end') && t.contains('1st')) return 'نهاية الشوط الأول';
  if (t.contains('end') || t.contains('fulltime')) return 'نهاية الماتش';
  if (t.contains('delay')) return 'توقف';
  return typeEn;
}

String _eventCategory(String typeEn, String typeType) {
  final t = '$typeEn $typeType'.toLowerCase();
  if (t.contains('goal')) return 'goal';
  if (t.contains('yellow')) return 'yellow';
  if (t.contains('red')) return 'red';
  if (t.contains('substitution')) return 'sub';
  if (t.contains('penalty')) return 'penalty';
  if (t.contains('delay')) return 'other';
  if (t.contains('half') || t.contains('start') || t.contains('end') || t.contains('kick')) {
    return 'whistle';
  }
  return 'other';
}

class EspnDetailApi {
  static const _base = String.fromEnvironment('ESPN_BASE',
      defaultValue: '$kServerBase/api/espn');

  static Future<List<TeamPick>> teams(String slug) async {
    final res = await http
        .get(Uri.parse('$_base/teams?slug=$slug'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ApiException('teams $slug: HTTP ${res.statusCode}');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final out = <TeamPick>[];
    void walk(dynamic o) {
      if (o is Map) {
        final t = o['team'];
        if (t is Map && t['displayName'] is String) {
          String? logo;
          final logos = t['logos'] as List?;
          if (logos != null && logos.isNotEmpty) {
            logo = (logos.first as Map)['href'] as String?;
          }
          final name = t['displayName'] as String;
          out.add(TeamPick(
            id: t['id'].toString(),
            name: name,
            nameAr: teamNameAr(name),
            logo: logo,
            leagueSlug: slug,
          ));
          return;
        }
        o.forEach((_, v) => walk(v));
      } else if (o is List) {
        for (final v in o) {
          walk(v);
        }
      }
    }

    walk(data);
    final seen = <String>{};
    out.retainWhere((t) => seen.add(t.id));
    out.sort((a, b) => a.nameAr.compareTo(b.nameAr));
    return out;
  }

  static Future<MatchDetail> summary(String slug, String eventId) async {
    final res = await http
        .get(Uri.parse('$_base/summary?slug=$slug&event=$eventId'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ApiException('summary $eventId: HTTP ${res.statusCode}');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;

    // events
    final events = <MatchEvent>[];
    for (final e in (data['keyEvents'] as List? ?? const [])) {
      final em = e as Map<String, dynamic>;
      final typeEn = (em['type'] as Map?)?['text'] as String? ?? '';
      final typeType = (em['type'] as Map?)?['type'] as String? ?? '';
      String partName(int i) {
        final parts = (em['participants'] as List?) ?? const [];
        if (i >= parts.length) return '';
        return ((((parts[i] as Map)['athlete'] as Map?)?['displayName']) ?? '')
            .toString();
      }
      events.add(MatchEvent(
        type: _eventCategory(typeEn, typeType),
        typeEn: _eventTypeAr(typeEn, typeType),
        minute: ((em['clock'] as Map?)?['displayValue'] ?? '').toString(),
        text: em['text'] as String? ?? '',
        scoring: em['scoringPlay'] == true,
        player: partName(0),
        player2: partName(1),
        team: ((em['team'] as Map?)?['displayName'] ?? '').toString(),
      ));
    }

    // stats
    final stats = <TeamStatLine>[];
    final teams = (data['boxscore'] as Map?)?['teams'] as List? ?? const [];
    if (teams.length == 2) {
      final homeStats = <String, String>{};
      final awayStats = <String, String>{};
      for (final s in ((teams[0] as Map)['statistics'] as List? ?? const [])) {
        final sm = s as Map;
        homeStats[sm['name'] as String? ?? ''] =
            (sm['displayValue'] ?? '').toString();
      }
      for (final s in ((teams[1] as Map)['statistics'] as List? ?? const [])) {
        final sm = s as Map;
        awayStats[sm['name'] as String? ?? ''] =
            (sm['displayValue'] ?? '').toString();
      }
      final order = <String>[
        'possessionPct',
        'totalShots',
        'shotsOnTarget',
        'cornerKicks',
        'foulsCommitted',
        'offsides',
        'yellowCards',
        'redCards',
        'saves',
      ];
      for (final n in order) {
        final hv = homeStats[n];
        final av = awayStats[n];
        if (hv != null || av != null) {
          stats.add(TeamStatLine(
            name: n,
            labelAr: _statLabelsAr[n] ?? n,
            homeVal: hv ?? '-',
            awayVal: av ?? '-',
          ));
        }
      }
      // any extra known labels not in order
      homeStats.forEach((n, hv) {
        if (!order.contains(n) && _statLabelsAr.containsKey(n)) {
          stats.add(TeamStatLine(
            name: n,
            labelAr: _statLabelsAr[n]!,
            homeVal: hv,
            awayVal: awayStats[n] ?? '-',
          ));
        }
      });
    }

    // head-to-head
    var h2hSummary = '';
    final h2hGames = <H2HGame>[];
    final ss = (data['seasonseries'] as List?) ?? const [];
    if (ss.isNotEmpty) {
      final s0 = ss.first as Map<String, dynamic>;
      final rawSummary = (s0['summary'] ?? '').toString();
      h2hSummary = _seriesAr(rawSummary.isNotEmpty
          ? rawSummary
          : (s0['shortSummary'] ?? '').toString());
      for (final g in (s0['events'] as List? ?? const [])) {
        final gm = g as Map<String, dynamic>;
        // ESPN puts competitors directly on the game; keep a fallback for the nested shape
        List? comps = gm['competitors'] as List?;
        if (comps == null) {
          final nested = gm['competitions'] as List?;
          if (nested != null && nested.isNotEmpty) {
            comps = (nested.first as Map)['competitors'] as List?;
          }
        }
        String homeT = '', awayT = '', hs = '', as = '';
        for (final c in (comps ?? const [])) {
          final cm = c as Map<String, dynamic>;
          final nm = ((cm['team'] as Map?)?['displayName'] ?? '').toString();
          if (cm['homeAway'] == 'home') {
            homeT = nm;
            hs = (cm['score'] ?? '').toString();
          } else {
            awayT = nm;
            as = (cm['score'] ?? '').toString();
          }
        }
        h2hGames.add(H2HGame(
          id: (gm['id'] ?? '').toString(),
          leagueAr: (gm['competitionName'] ?? '').toString(),
          date: DateTime.tryParse((gm['date'] ?? gm['gameDate'] ?? '').toString()),
          homeTeam: homeT,
          awayTeam: awayT,
          homeScore: hs,
          awayScore: as,
        ));
      }
    }

    // form: last five games -> W/D/L from team perspective.
    // ESPN lastFiveGames events carry a ready gameResult plus flat score fields.
    List<String> parseForm(int idx, String teamId) {
      final l5 = (data['lastFiveGames'] as List?) ?? const [];
      for (final entry in l5) {
        final em = entry as Map<String, dynamic>;
        final tid = ((em['team'] as Map?)?['id'] ?? '').toString();
        if (tid != teamId) continue;
        final out = <String>[];
        for (final ev in (em['events'] as List? ?? const [])) {
          final vm = ev as Map<String, dynamic>;
          var result = (vm['gameResult'] ?? '').toString().toUpperCase();
          if (!['W', 'D', 'L'].contains(result)) {
            // fallback: compute from flat scores
            final hs = num.tryParse((vm['homeTeamScore'] ?? '').toString());
            final as_ = num.tryParse((vm['awayTeamScore'] ?? '').toString());
            final isHome = (vm['homeTeamId'] ?? '').toString() == teamId;
            if (hs != null && as_ != null) {
              if (hs == as_) {
                result = 'D';
              } else if ((hs > as_) == isHome) {
                result = 'W';
              } else {
                result = 'L';
              }
            } else {
              result = '';
            }
          }
          if (result.isNotEmpty) out.add(result);
        }
        return out;
      }
      return <String>[];
    }

    // detailed recent games per team (opponent, score, competition)
    List<FormGame> parseFormGames(String teamId) {
      final l5 = (data['lastFiveGames'] as List?) ?? const [];
      for (final entry in l5) {
        final em = entry as Map<String, dynamic>;
        final tid = ((em['team'] as Map?)?['id'] ?? '').toString();
        if (tid != teamId) continue;
        final out = <FormGame>[];
        for (final ev in (em['events'] as List? ?? const [])) {
          final vm = ev as Map<String, dynamic>;
          final hs = num.tryParse((vm['homeTeamScore'] ?? '').toString());
          final as_ = num.tryParse((vm['awayTeamScore'] ?? '').toString());
          if (hs == null || as_ == null) continue;
          final atHome = (vm['atVs'] ?? '').toString() != '@';
          var result = (vm['gameResult'] ?? '').toString().toUpperCase();
          if (!['W', 'D', 'L'].contains(result)) {
            if (hs == as_) {
              result = 'D';
            } else if ((hs > as_) == atHome) {
              result = 'W';
            } else {
              result = 'L';
            }
          }
          out.add(FormGame(
            id: (vm['id'] ?? '').toString(),
            date: DateTime.tryParse((vm['gameDate'] ?? '').toString()),
            opponent: ((vm['opponent'] as Map?)?['displayName'] ?? '').toString(),
            opponentLogo: (vm['opponent'] as Map?)?['logo']?.toString(),
            atHome: atHome,
            result: result,
            scoreFor: atHome ? hs.toInt() : as_.toInt(),
            scoreAgainst: atHome ? as_.toInt() : hs.toInt(),
            competition: (vm['competitionName'] ?? '').toString(),
          ));
        }
        return out;
      }
      return <FormGame>[];
    }

    // team ids and names from header
    var homeId = '';
    var awayId = '';
    var homeName = '';
    var awayName = '';
    final comps0 = ((data['header'] as Map?)?['competitions'] as List?);
    if (comps0 != null && comps0.isNotEmpty) {
      for (final c in ((comps0.first as Map)['competitors'] as List? ?? const [])) {
        final cm = c as Map<String, dynamic>;
        final id = (cm['id'] ?? (cm['team'] as Map?)?['id'] ?? '').toString();
        final nm = ((cm['team'] as Map?)?['displayName'] ?? '').toString();
        if (cm['homeAway'] == 'home') {
          homeId = id;
          homeName = nm;
        } else {
          awayId = id;
          awayName = nm;
        }
      }
    }

    // league standing for each team (from the summary's standings group)
    TeamStandingInfo? findStanding(String teamId, String teamName) {
      final groups = ((data['standings'] as Map?)?['groups'] as List?) ?? const [];
      for (final g in groups) {
        final entries = (((g as Map)['standings'] as Map?)?['entries'] as List?) ?? const [];
        for (final e in entries) {
          final em = e as Map<String, dynamic>;
          final eid = (em['id'] ?? '').toString();
          final ename = (em['team'] ?? '').toString();
          final idHit = teamId.isNotEmpty && eid == teamId;
          final nameHit = teamName.isNotEmpty &&
              ename.toLowerCase() == teamName.toLowerCase();
          if (!idHit && !nameHit) continue;
          String stat(String n) {
            for (final s in (em['stats'] as List? ?? const [])) {
              final sm = s as Map;
              if (sm['name'] == n) return (sm['displayValue'] ?? '').toString();
            }
            return '';
          }
          return TeamStandingInfo(
            rank: stat('rank'),
            points: stat('points'),
            record: stat('overall'),
            played: stat('gamesPlayed'),
          );
        }
      }
      return null;
    }

    // lineups from rosters (available once the provider confirms them)
    List<LineupPlayer> parseLineup(String homeAway) {
      final out = <LineupPlayer>[];
      for (final r in (data['rosters'] as List? ?? const [])) {
        final rm = r as Map<String, dynamic>;
        if (rm['homeAway'] != homeAway) continue;
        for (final p in (rm['roster'] as List? ?? const [])) {
          final pm = p as Map<String, dynamic>;
          out.add(LineupPlayer(
            name: ((pm['athlete'] as Map?)?['displayName'] ?? '').toString(),
            position: ((pm['position'] as Map?)?['abbreviation'] ?? '').toString(),
            number: (pm['jersey'] ?? '').toString(),
            starter: pm['starter'] == true,
          ));
        }
      }
      out.sort((a, b) {
        if (a.starter != b.starter) return a.starter ? -1 : 1;
        return a.number.compareTo(b.number);
      });
      return out;
    }

    String formationOf(String homeAway) {
      for (final r in (data['rosters'] as List? ?? const [])) {
        final rm = r as Map<String, dynamic>;
        if (rm['homeAway'] == homeAway) {
          return (rm['formation'] ?? '').toString();
        }
      }
      return '';
    }

    // stadium + referee (referee usually confirmed near kickoff)
    String parseVenue() {
      final v = ((data['gameInfo'] as Map?)?['venue'] as Map?);
      if (v == null) return '';
      final name = (v['fullName'] ?? '').toString();
      final city = ((v['address'] as Map?)?['city'] ?? '').toString();
      if (name.isEmpty) return '';
      return city.isNotEmpty && !name.contains(city) ? '$name, $city' : name;
    }

    String parseReferee() {
      List? offs = (data['officials'] as List?);
      if (offs == null || offs.isEmpty) {
        final comps = ((data['header'] as Map?)?['competitions'] as List?);
        if (comps != null && comps.isNotEmpty) {
          offs = (comps.first as Map)['officials'] as List?;
        }
      }
      if (offs == null) return '';
      String first = '';
      for (final o in offs) {
        final om = o as Map<String, dynamic>;
        final name = (om['displayName'] ?? '').toString();
        if (name.isEmpty) continue;
        if (first.isEmpty) first = name;
        final pos = ((om['position'] as Map?)?['displayName'] ??
                (om['position'] ?? ''))
            .toString()
            .toLowerCase();
        if (pos.contains('referee') && !pos.contains('assistant')) return name;
      }
      return first;
    }

    return MatchDetail(
      events: events.reversed.toList(),
      stats: stats,
      h2hSummary: h2hSummary,
      h2hGames: h2hGames.reversed.toList(),
      homeForm: parseForm(0, homeId),
      awayForm: parseForm(1, awayId),
      homeFormGames: parseFormGames(homeId),
      awayFormGames: parseFormGames(awayId),
      homeStanding: findStanding(homeId, homeName),
      awayStanding: findStanding(awayId, awayName),
      homeFormation: formationOf('home'),
      awayFormation: formationOf('away'),
      homeLineup: parseLineup('home'),
      awayLineup: parseLineup('away'),
      venue: parseVenue(),
      referee: parseReferee(),
    );
  }

  /// Top scorers across the given head-to-head games, by fetching each
  /// game's summary and counting scoring-play participants. First
  /// participant is the scorer; own goals are skipped.
  static Future<List<H2HScorer>> h2hTopScorers(
      String slug, List<H2HGame> games) async {
    final counts = <String, H2HScorer>{};
    final futures = games
        .where((g) => g.id.isNotEmpty)
        .take(5)
        .map((g) => http
            .get(Uri.parse('$_base/summary?slug=$slug&event=${g.id}'))
            .timeout(const Duration(seconds: 15))
            .then((res) {
          if (res.statusCode != 200) return;
          final d = json.decode(res.body) as Map<String, dynamic>;
          for (final e in (d['keyEvents'] as List? ?? const [])) {
            final em = e as Map<String, dynamic>;
            if (em['scoringPlay'] != true) continue;
            final t = ((em['type'] as Map?)?['text'] ?? '')
                .toString()
                .toLowerCase();
            if (t.contains('own goal')) continue;
            final parts = (em['participants'] as List? ?? const []);
            if (parts.isEmpty) continue;
            final athlete = (parts.first as Map)['athlete'] as Map? ?? const {};
            final name = (athlete['displayName'] ?? '').toString();
            if (name.isEmpty) continue;
            final athleteId = (athlete['id'] ?? '').toString();
            final team = ((em['team'] as Map?)?['displayName'] ?? '').toString();
            final prev = counts[name];
            counts[name] = H2HScorer(
                id: athleteId,
                name: name,
                team: team,
                goals: (prev?.goals ?? 0) + 1);
          }
        }).catchError((_) {}));
    await Future.wait(futures);
    final out = counts.values.toList()
      ..sort((a, b) => b.goals.compareTo(a.goals));
    return out.take(3).toList();
  }

  /// Season top scorer per team via the server proxy (ESPN roster + core
  /// athlete statistics). Returns null values when a team has no data.
  static Future<Map<String, KeyPlayer?>> keyPlayers(
      String slug, String homeId, String awayId) async {
    final res = await http
        .get(Uri.parse('$_base/scorers?slug=$slug&home=$homeId&away=$awayId'))
        .timeout(const Duration(seconds: 25));
    if (res.statusCode != 200) {
      throw ApiException('scorers $slug: HTTP ${res.statusCode}');
    }
    KeyPlayer? parse(dynamic v) {
      if (v is! Map) return null;
      final name = (v['name'] ?? '').toString();
      if (name.isEmpty) return null;
      int n(String k) => (v[k] as num? ?? 0).toInt();
      return KeyPlayer(
          id: (v['id'] ?? '').toString(),
          name: name,
          goals: n('goals'),
          assists: n('assists'),
          apps: n('apps'));
    }

    final d = json.decode(res.body) as Map<String, dynamic>;
    return {'home': parse(d['home']), 'away': parse(d['away'])};
  }
}
