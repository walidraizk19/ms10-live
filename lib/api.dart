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
    var url = '$_base/scoreboard?slug=$slug${_sportQ(slug)}';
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
  static Future<List<FootyMatch>> allScoreboards(
      {String? date, String sport = 'football'}) async {
    final targets =
        leagues.where((l) => !l.viaEgyptApi && l.sport == sport).toList();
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
        sport: sportOfLeague(slug),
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
        clockSeconds: ((status['clock'] as num?) ?? 0).toInt(),
        detail: type['shortDetail'] as String? ?? '',
        startUtc: DateTime.parse(e['date'] as String),
        homeLogo: homeTeam['logo'] as String?,
        awayLogo: awayTeam['logo'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  /// Standings via the server proxy (ESPN CDN endpoint upstream), one table
  /// per group. A group stage comes back as four tables, not one merged list:
  /// positions inside a group only mean something inside that group.
  /// Leagues whose table comes from 365, keyed to 365's competition id. The
  /// 365 route is asked first; the provider table is used whenever that call
  /// fails, so a table can never go blank because one source is down. No
  /// compile-time switch: a flag that has to be passed to every build is how a
  /// change silently misses the artifact.
  static const _comp365 = <String, int>{'bra.1': 113, 'arg.1': 72};

  static Future<List<StandingGroup>> standingsGroups(String slug) async {
    final c365 = _comp365[slug];
    Map<String, dynamic>? data;
    var from365 = false;
    if (c365 != null) {
      try {
        final r365 = await http
            .get(Uri.parse('$kServerBase/api/standings365?comp=$c365'))
            .timeout(const Duration(seconds: 15));
        if (r365.statusCode == 200) {
          data = json.decode(r365.body) as Map<String, dynamic>;
          from365 = true;
        }
      } catch (_) {
        data = null;
      }
    }
    if (data == null) {
      final res = await http
          .get(Uri.parse('$_base/standings?slug=$slug${_sportQ(slug)}'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        throw ApiException('standings $slug: HTTP ${res.statusCode}');
      }
      data = json.decode(res.body) as Map<String, dynamic>;
    }
    final groups = (((data['content'] as Map?)?['standings'] as Map?)?['groups']
            as List?) ??
        const [];
    final out = <StandingGroup>[];
    for (final g in groups) {
      final gm = g as Map;
      final name = (gm['name'] ?? '').toString();
      final entries = ((gm['standings'] as Map?)?['entries'] as List?) ?? const [];
      final rows = <StandingRow>[];
      // A provider may answer partly in Arabic (365 does for some Argentine
      // clubs). Keep its Arabic name when it has one, fall back to our own name
      // map when it does not, then decide the table's script once.
      final names = [
        for (final e in entries)
          _resolveTeamName(((e as Map)['team'] as Map?)?['displayName']?.toString() ?? '')
      ];
      final useArabic = names.isNotEmpty && names.every(hasArabic);
      for (var i = 0; i < entries.length; i++) {
        final e = entries[i] as Map<String, dynamic>;
        final team = e['team'] as Map<String, dynamic>? ?? {};
        final nm = team['displayName'] as String? ?? '';
        String? logo;
        final logos = team['logos'] as List?;
        if (logos != null && logos.isNotEmpty) {
          logo = (logos.first as Map)['href'] as String?;
        }
        final stats = <String, String>{};
        for (final st in (e['stats'] as List? ?? const [])) {
          final sm = st as Map<String, dynamic>;
          final n = sm['name'] as String?;
          if (n != null) stats[n] = (sm['displayValue'] ?? '').toString();
        }
        int iv(String k) => int.tryParse(stats[k] ?? '') ?? 0;
        rows.add(StandingRow(
          pos: iv('rank') > 0 ? iv('rank') : i + 1,
          id: (team['id'] ?? '').toString(),
          team: nm,
          // One source of truth per league: when the table came from 365 the
          // route's own name wins, because a stale entry in our local table
          // must never silently override a name fixed on the server.
          teamAr: from365 ? nm : (useArabic ? names[i] : nm),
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
      if (rows.isNotEmpty) out.add(StandingGroup(name: name, rows: rows));
    }
    return out;
  }

  /// Every row of every group, in provider order. Only for callers that cannot
  /// show groups at all; the table screens use [standingsGroups].
  static Future<List<StandingRow>> standings(String slug) async {
    final groups = await standingsGroups(slug);
    return [for (final g in groups) ...g.rows];
  }

  /// The crest to draw for a standings row: the provider's own image when it
  /// has one, otherwise our 365 lookup by club name - the same route the
  /// African pages use, which answers 404 when 365 has no crest for the club
  /// and lets the app draw its neutral monogram. Never a second source.
  static String? standingCrest(StandingRow r) {
    final own = r.logo;
    if (own != null && own.isNotEmpty) return own;
    final nm = r.team.isEmpty ? r.teamAr : r.team;
    if (nm.isEmpty) return null;
    return '$kServerBase/api/crest365?team=${Uri.encodeComponent(nm)}';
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
String _sportQ(String slug) {
  final espn = espnSportOf(sportOfLeague(slug));
  return espn == 'soccer' ? '' : '&sport=$espn';
}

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

/// The name to draw for a provider row: its own Arabic name when it has one,
/// otherwise our Arabic name for that club, otherwise the provider's name.
String _resolveTeamName(String name) {
  if (hasArabic(name)) return name;
  final ar = teamNameAr(name);
  return hasArabic(ar) ? ar : name;
}

class EspnDetailApi {
  static const _base = String.fromEnvironment('ESPN_BASE',
      defaultValue: '$kServerBase/api/espn');

  static Future<List<TeamPick>> teams(String slug) async {
    final res = await http
        .get(Uri.parse('$_base/teams?slug=$slug${_sportQ(slug)}'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ApiException('teams $slug: HTTP ${res.statusCode}');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    var out = <TeamPick>[];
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
    if (!allHaveArabic(out.map((t) => t.name))) {
      out = [
        for (final t in out)
          TeamPick(
              id: t.id,
              name: t.name,
              nameAr: t.name,
              logo: t.logo,
              leagueSlug: t.leagueSlug)
      ];
    }
    out.sort((a, b) => a.nameAr.compareTo(b.nameAr));
    return out;
  }

  static Future<MatchDetail> summary(String slug, String eventId) async {
    final res = await http
        .get(Uri.parse('$_base/summary?slug=$slug&event=$eventId${_sportQ(slug)}'))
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
        String homeT = '', awayT = '', hs = '', as = '', homeL = '', awayL = '';
        for (final c in (comps ?? const [])) {
          final cm = c as Map<String, dynamic>;
          final tm = (cm['team'] as Map?) ?? const {};
          final nm = (tm['displayName'] ?? '').toString();
          final lg = (tm['logo'] ??
                  (((tm['logos'] as List?) ?? const []).isNotEmpty
                      ? (((tm['logos'] as List).first as Map)['href'] ?? '')
                      : ''))
              .toString();
          if (cm['homeAway'] == 'home') {
            homeT = nm;
            hs = (cm['score'] ?? '').toString();
            homeL = lg;
          } else {
            awayT = nm;
            as = (cm['score'] ?? '').toString();
            awayL = lg;
          }
        }
        h2hGames.add(H2HGame(
          id: (gm['id'] ?? '').toString(),
          leagueAr: H2HApi.compAr((gm['competitionName'] ?? '').toString()),
          date: DateTime.tryParse((gm['date'] ?? gm['gameDate'] ?? '').toString()),
          homeTeam: homeT,
          awayTeam: awayT,
          homeScore: hs,
          awayScore: as,
          homeLogo: homeL,
          awayLogo: awayL,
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
            group: (g['name'] ?? '').toString(),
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
          final athleteId =
              ((pm['athlete'] as Map?)?['id'] ?? '').toString();
          out.add(LineupPlayer(
            name: ((pm['athlete'] as Map?)?['displayName'] ?? '').toString(),
            position: ((pm['position'] as Map?)?['abbreviation'] ?? '').toString(),
            number: (pm['jersey'] ?? '').toString(),
            starter: pm['starter'] == true,
            // The server re-serialises ESPN's JSON, so formationPlace can
            // arrive as a string ("1") or a number (1). Casting it as num is
            // what took the whole summary down; parse either form.
            place: int.tryParse('${pm['formationPlace'] ?? ''}'.trim()) ?? 0,
            photo: athleteId.isEmpty
                ? ''
                : 'https://a.espncdn.com/i/headshots/soccer/players/full/$athleteId.png',
          ));
        }
      }
      // Starters go out in the provider's own pitch order (formationPlace),
      // never by shirt number: sorting by number is what scrambled the XI.
      // When a fixture carries no formationPlace the provider's own row order
      // is kept as-is; the shirt number is only ever a bench sort.
      final indexed = <MapEntry<int, LineupPlayer>>[
        for (var i = 0; i < out.length; i++) MapEntry(i, out[i])
      ];
      indexed.sort((a, b) {
        final pa = a.value, pb = b.value;
        if (pa.starter != pb.starter) return pa.starter ? -1 : 1;
        if (pa.starter) {
          final aHas = pa.place > 0, bHas = pb.place > 0;
          if (aHas && bHas && pa.place != pb.place) {
            return pa.place.compareTo(pb.place);
          }
          if (aHas != bHas) return aHas ? -1 : 1;
          return a.key.compareTo(b.key); // provider row order, never the shirt
        }
        final c = pa.number.compareTo(pb.number);
        return c != 0 ? c : a.key.compareTo(b.key);
      });
      out
        ..clear()
        ..addAll(indexed.map((e) => e.value));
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

    // Live status, straight from the summary header.
    int liveClock = 0;
    String liveMinute = '';
    bool liveHalftime = false;
    {
      final comps = ((data['header'] as Map?)?['competitions'] as List?);
      if (comps != null && comps.isNotEmpty) {
        final st = ((comps.first as Map)['status'] as Map?) ?? const {};
        liveClock = ((st['clock'] as num?) ?? 0).toInt();
        liveMinute = (st['displayClock'] ?? '').toString();
        final t = (st['type'] as Map?) ?? const {};
        final nm = '${t['name'] ?? ''} ${t['description'] ?? ''}';
        liveHalftime = nm.toLowerCase().contains('halftime') ||
            liveMinute.toUpperCase() == 'HT';
      }
    }

    return MatchDetail(
      liveClock: liveClock,
      liveMinute: liveMinute,
      liveHalftime: liveHalftime,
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
            .get(Uri.parse('$_base/summary?slug=$slug&event=${g.id}${_sportQ(slug)}'))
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
    // Goals first, then name, then id: a tie must not depend on the order the
    // provider happened to return, or the list reshuffles between loads.
    final out = counts.values.toList()
      ..sort((a, b) {
        final g = b.goals.compareTo(a.goals);
        if (g != 0) return g;
        final n = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        if (n != 0) return n;
        return a.id.compareTo(b.id);
      });
    return out.take(3).toList();
  }

  /// Season top scorer per team via the server proxy (ESPN roster + core
  /// athlete statistics). Returns null values when a team has no data.
  static Future<Map<String, KeyPlayer?>> keyPlayers(
      String slug, String homeId, String awayId) async {
    final res = await http
        .get(Uri.parse(
            '$_base/scorers?slug=$slug&home=$homeId&away=$awayId${_sportQ(slug)}'))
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
          apps: n('apps'),
          photo: (v['photo'] ?? '').toString());
    }

    final d = json.decode(res.body) as Map<String, dynamic>;
    return {'home': parse(d['home']), 'away': parse(d['away'])};
  }
}

// ─────────────────────────── basketball ───────────────────────────
class EspnBasketballApi {
  static const _base = String.fromEnvironment('ESPN_BASE',
      defaultValue: '$kServerBase/api/espn');

  static const _statLabels = <String, String>{
    'fieldGoalPct': 'نسبة التسجيل %',
    'threePointFieldGoalPct': 'نسبة الثلاثيات %',
    'freeThrowPct': 'نسبة الرميات الحرة %',
    'totalRebounds': 'الريباوند',
    'assists': 'الأسيست',
    'steals': 'السرقات',
    'blocks': 'البلوكات',
    'turnovers': 'فقدان الكرة',
  };

  static Future<BBSummary> summary(String slug, String eventId) async {
    final res = await http
        .get(Uri.parse('$_base/summary?slug=$slug&event=$eventId&sport=basketball'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ApiException('bb summary $slug/$eventId: HTTP ${res.statusCode}');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;

    // quarters from the header competitors
    var homeQ = <String>[];
    var awayQ = <String>[];
    final comps = (((data['header'] as Map?)?['competitions'] as List?)
            ?.firstOrNull as Map?)?['competitors'] as List? ??
        const [];
    for (final c in comps) {
      final ls = ((c as Map)['linescores'] as List? ?? const [])
          .map((l) => (((l as Map)['displayValue']) ?? (l['value'] ?? ''))
              .toString())
          .toList();
      if (c['homeAway'] == 'home') {
        homeQ = ls;
      } else {
        awayQ = ls;
      }
    }

    // box score players
    List<BBPlayerLine> box(Map<String, dynamic> teamGroup) {
      final out = <BBPlayerLine>[];
      for (final grp in (teamGroup['statistics'] as List? ?? const [])) {
        final keys =
            ((grp as Map)['keys'] as List? ?? const []).cast<String>();
        int idx(String k) => keys.indexOf(k);
        for (final a in (grp['athletes'] as List? ?? const [])) {
          final am = a as Map<String, dynamic>;
          final athlete = am['athlete'] as Map? ?? const {};
          final stats =
              (am['stats'] as List? ?? const []).map((e) => e.toString()).toList();
          String v(String k) {
            final i = idx(k);
            return i >= 0 && i < stats.length ? stats[i] : '';
          }

          if ((am['didNotPlay'] as bool?) == true) continue;
          out.add(BBPlayerLine(
            name: (athlete['displayName'] ?? '').toString(),
            jersey: (athlete['jersey'] ?? '').toString(),
            starter: am['starter'] as bool? ?? false,
            minutes: v('minutes'),
            points: v('points'),
            rebounds: v('rebounds'),
            assists: v('assists'),
          ));
        }
        break; // first statistics group carries the full line
      }
      out.sort((a, b) {
        if (a.starter != b.starter) return a.starter ? -1 : 1;
        final p = (int.tryParse(b.points) ?? 0) - (int.tryParse(a.points) ?? 0);
        if (p != 0) return p;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      return out;
    }

    final players = (data['boxscore'] as Map?)?['players'] as List? ?? const [];
    var homeBox = <BBPlayerLine>[];
    var awayBox = <BBPlayerLine>[];
    // boxscore.players order matches header competitors order (home first in
    // ESPN payloads); fall back to comparing team names if needed.
    if (players.isNotEmpty) {
      final homeName = comps
          .where((c) => (c as Map)['homeAway'] == 'home')
          .map((c) =>
              (((c as Map)['team'] as Map?)?['displayName'] ?? '').toString())
          .firstOrNull;
      for (final pg in players) {
        final name =
            ((((pg as Map)['team']) as Map?)?['displayName'] ?? '').toString();
        if (name == homeName) {
          homeBox = box(pg as Map<String, dynamic>);
        } else {
          awayBox = box(pg as Map<String, dynamic>);
        }
      }
    }

    // team stats
    final teamStats = <TeamStatLine>[];
    final teams = (data['boxscore'] as Map?)?['teams'] as List? ?? const [];
    if (teams.length == 2) {
      Map<String, String> read(Map t) => {
            for (final s in (t['statistics'] as List? ?? const []))
              (s as Map)['name'] as String? ?? '':
                  (s['displayValue'] ?? '').toString(),
          };
      final t0 = read(teams[0] as Map);
      final t1 = read(teams[1] as Map);
      for (final e in _statLabels.entries) {
        if (t0.containsKey(e.key) || t1.containsKey(e.key)) {
          teamStats.add(TeamStatLine(
              name: e.key,
              labelAr: e.value,
              homeVal: t0[e.key] ?? '',
              awayVal: t1[e.key] ?? ''));
        }
      }
    }

    // head-to-head via seasonseries (same flat-competitors shape as soccer)
    final h2h = <H2HGame>[];
    final ss = (data['seasonseries'] as List?) ?? const [];
    if (ss.isNotEmpty) {
      for (final g in ((ss.first as Map)['events'] as List? ?? const [])) {
        final gm = g as Map<String, dynamic>;
        List? gc = gm['competitors'] as List?;
        if (gc == null) {
          final nested = gm['competitions'] as List?;
          if (nested != null && nested.isNotEmpty) {
            gc = (nested.first as Map)['competitors'] as List?;
          }
        }
        String homeT = '', awayT = '', hs = '', as = '';
        for (final c in (gc ?? const [])) {
          final cm = c as Map<String, dynamic>;
          final name =
              ((cm['team'] as Map?)?['displayName'] ?? '').toString();
          final score = (cm['score'] ?? '').toString();
          if (cm['homeAway'] == 'home') {
            homeT = name;
            hs = score;
          } else {
            awayT = name;
            as = score;
          }
        }
        if (homeT.isEmpty || awayT.isEmpty) continue;
        h2h.add(H2HGame(
          id: (gm['id'] ?? '').toString(),
          date: DateTime.tryParse((gm['date'] ?? '').toString()),
          homeTeam: homeT,
          awayTeam: awayT,
          homeScore: hs,
          awayScore: as,
          leagueAr: leagueNameAr(slug),
        ));
      }
    }

    return BBSummary(
      homeQuarters: homeQ,
      awayQuarters: awayQ,
      homeBox: homeBox,
      awayBox: awayBox,
      teamStats: teamStats,
      venue: (((data['gameInfo'] as Map?)?['venue'] as Map?)?['fullName'] ?? '')
          .toString(),
      h2hGames: h2h,
    );
  }

  /// Conference standings for basketball leagues (v2 endpoint upstream).
  /// Returns (conference name, rows) sections.
  static Future<List<MapEntry<String, List<BBStandRow>>>> standings(
      String slug) async {
    final res = await http
        .get(Uri.parse('$_base/standings?slug=$slug&sport=basketball'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ApiException('bb standings $slug: HTTP ${res.statusCode}');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final out = <MapEntry<String, List<BBStandRow>>>[];
    for (final child in (data['children'] as List? ?? const [])) {
      final conf = ((child as Map)['name'] ?? '').toString();
      final entries =
          ((child['standings'] as Map?)?['entries'] as List? ?? const []);
      final rows = <BBStandRow>[];
      for (final en in entries) {
        final em = en as Map<String, dynamic>;
        final team = em['team'] as Map? ?? const {};
        String stat(String n) {
          for (final s in (em['stats'] as List? ?? const [])) {
            if ((s as Map)['name'] == n) {
              return (s['displayValue'] ?? s['value'] ?? '').toString();
            }
          }
          return '';
        }

        rows.add(BBStandRow(
          seed: int.tryParse(stat('playoffSeed')) ?? rows.length + 1,
          team: (team['displayName'] ?? '').toString(),
          logo: ((team['logos'] as List?)?.firstOrNull as Map?)?['href']
              as String?,
          wins: int.tryParse(stat('wins')) ?? 0,
          losses: int.tryParse(stat('losses')) ?? 0,
          pct: stat('winPercent'),
          gamesBehind: stat('gamesBehind'),
        ));
      }
      rows.sort((a, b) => a.seed.compareTo(b.seed));
      out.add(MapEntry(conf, rows));
    }
    return out;
  }
}

// ─────────────────────────── tennis ───────────────────────────
class EspnTennisApi {
  static const _base = String.fromEnvironment('ESPN_BASE',
      defaultValue: '$kServerBase/api/espn');

  /// One tour's scoreboard: tournaments -> draws -> matches, flattened.
  static Future<List<TennisMatch>> scoreboard(String tour,
      {String? date}) async {
    var url = '$_base/scoreboard?slug=$tour&sport=tennis';
    if (date != null) url += '&dates=$date';
    final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ApiException('tennis $tour: HTTP ${res.statusCode}');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final out = <TennisMatch>[];
    for (final ev in (data['events'] as List? ?? const [])) {
      final tournament = ((ev as Map)['name'] ?? '').toString();
      for (final g in (ev['groupings'] as List? ?? const [])) {
        final draw = (((g as Map)['grouping'] as Map?)?['displayName'] ?? '')
            .toString();
        for (final c in (g['competitions'] as List? ?? const [])) {
          final m = _parseMatch(
              c as Map<String, dynamic>, tour, tournament, draw);
          if (m != null) out.add(m);
        }
      }
    }
    out.sort((a, b) => a.startUtc.compareTo(b.startUtc));
    return out;
  }

  /// Both tours for one date.
  static Future<List<TennisMatch>> allScoreboards({String? date}) async {
    final results = await Future.wait(['atp', 'wta'].map((t) =>
        scoreboard(t, date: date)
            .then((v) => v)
            .catchError((_) => <TennisMatch>[])));
    return [...results[0], ...results[1]];
  }

  static TennisMatch? _parseMatch(Map<String, dynamic> c, String tour,
      String tournament, String draw) {
    try {
      final comps = (c['competitors'] as List?) ?? const [];
      if (comps.length < 2) return null;
      String name(Map cm) {
        final athlete = cm['athlete'] as Map?;
        if (athlete != null) return (athlete['displayName'] ?? '').toString();
        final roster = cm['roster'] as Map?;
        if (roster != null) return (roster['displayName'] ?? '').toString();
        return '';
      }

      String flag(Map cm) {
        final athlete = cm['athlete'] as Map?;
        final f = (athlete?['flag'] as Map?)?['href'];
        if (f != null) return f.toString();
        final athletes = (cm['roster'] as Map?)?['athletes'] as List?;
        if (athletes != null && athletes.isNotEmpty) {
          return ((((athletes.first as Map)['flag'] as Map?)?['href']) ?? '')
              .toString();
        }
        return '';
      }

      List<String> sets(Map cm) =>
          ((cm['linescores'] as List?) ?? const [])
              .map((l) => (((l as Map)['displayValue']) ??
                      (l['value'] ?? ''))
                  .toString())
              .where((v) => v.isNotEmpty && v != '0.0' || v == '0')
              .map((v) => v.endsWith('.0')
                  ? v.substring(0, v.length - 2)
                  : v)
              .toList();

      final status = (c['status'] as Map?)?['type'] as Map? ?? const {};
      final round = (((c['round'] as Map?)?['displayName']) ??
              (c['notes'] as List?)?.firstOrNull?['headline'] ??
              '')
          .toString();
      final c1 = comps[0] as Map<String, dynamic>;
      final c2 = comps[1] as Map<String, dynamic>;
      return TennisMatch(
        id: (c['id'] ?? '').toString(),
        tour: tour,
        tournament: tournament,
        round: round.isNotEmpty ? round : draw,
        player1: name(c1),
        player2: name(c2),
        flag1: flag(c1),
        flag2: flag(c2),
        rank1: ((c1['curatedRank'] as Map?)?['current'] as num? ?? 0).toInt(),
        rank2: ((c2['curatedRank'] as Map?)?['current'] as num? ?? 0).toInt(),
        sets1: sets(c1),
        sets2: sets(c2),
        winner1: c1['winner'] == true,
        winner2: c2['winner'] == true,
        state: (status['state'] ?? 'pre').toString(),
        detail: (status['shortDetail'] ?? '').toString(),
        startUtc:
            DateTime.tryParse((c['date'] ?? '').toString())?.toUtc() ??
                DateTime.now().toUtc(),
      );
    } catch (_) {
      return null;
    }
  }
}

extension EspnSeasonSchedule on EspnApi {
  /// A team's season matches inside one competition (server-proxied).
  static Future<List<SeasonGame>> teamSchedule(String slug, String teamId,
      {String sport = 'football'}) async {
    final espnSport = espnSportOf(sport);
    final res = await http
        .get(Uri.parse(
            '${EspnApi._base}/teamSchedule?slug=$slug&team=$teamId${espnSport == 'soccer' ? '' : '&sport=$espnSport'}'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ApiException('teamSchedule $slug/$teamId: HTTP ${res.statusCode}');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final out = <SeasonGame>[];
    for (final ev in (data['events'] as List? ?? const [])) {
      final e = ev as Map<String, dynamic>;
      final comp = ((e['competitions'] as List?)?.firstOrNull ?? const {})
          as Map<String, dynamic>;
      final comps = (comp['competitors'] as List? ?? const [])
          .cast<Map<String, dynamic>>();
      if (comps.length < 2) continue;
      Map<String, dynamic>? us;
      Map<String, dynamic>? them;
      for (final c in comps) {
        final tid = ((c['team'] as Map?)?['id'] ?? c['id'] ?? '').toString();
        if (tid == teamId) {
          us = c;
        } else {
          them = c;
        }
      }
      if (us == null || them == null) continue;
      final state =
          (((comp['status'] as Map?)?['type'] as Map?)?['state'] ?? 'pre')
              .toString();
      final sf = ((us['score'] as Map?)?['displayValue'] ?? '').toString();
      final sa = ((them['score'] as Map?)?['displayValue'] ?? '').toString();
      var result = '';
      if (state == 'post') {
        final f = int.tryParse(sf) ?? 0;
        final a = int.tryParse(sa) ?? 0;
        result = f > a ? 'W' : (f < a ? 'L' : 'D');
      }
      final logos = ((them['team'] as Map?)?['logos'] as List?) ?? const [];
      out.add(SeasonGame(
        id: (e['id'] ?? '').toString(),
        dateUtc: DateTime.tryParse((e['date'] ?? '').toString())?.toUtc() ??
            DateTime.now().toUtc(),
        opponent: ((them['team'] as Map?)?['shortDisplayName'] ??
                (them['team'] as Map?)?['displayName'] ??
                '')
            .toString(),
        opponentLogo: logos.isNotEmpty
            ? (((logos.first as Map)['href']) ?? '').toString()
            : '',
        isHome: us['homeAway'] == 'home',
        scoreFor: state == 'pre' ? '' : sf,
        scoreAgainst: state == 'pre' ? '' : sa,
        state: state,
        result: result,
      ));
    }
    out.sort((a, b) => a.dateUtc.compareTo(b.dateUtc));
    return out;
  }
}

extension EspnPlayerPhotos on EspnApi {
  /// Batch soccer player photos via the server (TheSportsDB cutouts,
  /// cached 24h per player). ESPN soccer headshots mostly 404.
  static Future<Map<String, String>> playerPhotos(
      String slug, String team, List<String> names) async {
    if (names.isEmpty) return {};
    final q = Uri.encodeComponent(names.join('|'));
    final res = await http
        .get(Uri.parse(
            '${EspnApi._base}/playerPhotos?slug=$slug&team=${Uri.encodeComponent(team)}&names=$q'))
        .timeout(const Duration(seconds: 25));
    if (res.statusCode != 200) return {};
    final data = json.decode(res.body) as Map<String, dynamic>;
    final photos = <String, String>{};
    (data['photos'] as Map? ?? {}).forEach((k, v) {
      final url = (v ?? '').toString();
      if (url.isNotEmpty) photos[k.toString()] = url;
    });
    return photos;
  }
}

/// One match of a club's season, from the club's own competition list.
class ClubGame {
  final String id;
  final DateTime dateUtc;
  final String state; // pre, in, post
  final String detail;
  final String homeId, homeName, homeLogo, homeScore;
  final String awayId, awayName, awayLogo, awayScore;
  const ClubGame({
    required this.id,
    required this.dateUtc,
    required this.state,
    this.detail = '',
    this.homeId = '',
    this.homeName = '',
    this.homeLogo = '',
    this.homeScore = '',
    this.awayId = '',
    this.awayName = '',
    this.awayLogo = '',
    this.awayScore = '',
  });
}

/// A competition a club plays in, with the club's matches in it.
class ClubPageData {
  final String nameAr;
  final bool egypt;
  final List<ClubComp> comps;
  const ClubPageData(this.nameAr, this.egypt, this.comps);
}

class ClubComp {
  final String slug;
  final String nameAr;
  final List<ClubGame> games;

  /// The competition's own crest, when the source that owns the competition
  /// sends one. The Egyptian feed does; ESPN's slugs are looked up in the
  /// app's league table instead.
  final String logo;
  const ClubComp(this.slug, this.nameAr, this.games, [this.logo = '']);
}

class ClubPlayer {
  final String name;
  final String jersey;
  final String nat;
  final String photo;
  const ClubPlayer(
      {required this.name,
      this.jersey = '',
      this.nat = '',
      this.photo = ''});
}

class ClubSquadGroup {
  final String title;
  final List<ClubPlayer> players;
  const ClubSquadGroup(this.title, this.players);
}

class ClubSquad {
  final List<ClubSquadGroup> groups;
  final String coachName;
  final String coachNameAr;
  const ClubSquad({
    required this.groups,
    this.coachName = '',
    this.coachNameAr = '',
  });
}

class ClubNewsItem {
  final String title;
  final String source;
  final String published;
  final String image;
  final String link;
  const ClubNewsItem({
    required this.title,
    this.source = '',
    this.published = '',
    this.image = '',
    this.link = '',
  });
}

/// A club returned by the server's search. `slug` is the competition the club
/// plays in; the server leaves it empty when it cannot name one honestly, and
/// `egypt` marks the clubs that come from the Egyptian league's own list.
class ClubHit {
  final String id;
  final String name;
  final String slug;
  final String logo;
  final bool egypt;
  /// ESPN's own record of the same club. The Egyptian league numbers its clubs
  /// its own way (kp3114), so the continental competitions, which only ESPN
  /// carries, need the other id to be asked for.
  final String espnId;
  /// Every competition the club plays in this season, by slug. One club is one
  /// entry in the search however many of these it has.
  final List<String> comps;
  const ClubHit({
    required this.id,
    required this.name,
    this.slug = '',
    this.logo = '',
    this.egypt = false,
    this.espnId = '',
    this.comps = const [],
  });
}

class EgyFixture {
  final String id;
  final DateTime date;
  final String state; // pre, in, post
  final String homeName, homeLogo, homeScore;
  final String awayName, awayLogo, awayScore;
  const EgyFixture({
    required this.id,
    required this.date,
    required this.state,
    required this.homeName,
    required this.homeLogo,
    required this.homeScore,
    required this.awayName,
    required this.awayLogo,
    required this.awayScore,
  });

  /// The source can leave a fixture flagged live long after it ended -
  /// koraplus still calls an 18 November cup tie "in" in December. A fixture
  /// is only treated as live when its kickoff is close to now, so the app
  /// never shows a red LIVE badge on a match that finished weeks ago.
  bool get isLiveNow {
    if (state != 'in') return false;
    final diff = DateTime.now().difference(date.toLocal()).inMinutes;
    return diff > -180 && diff < 240;
  }

  String get timeLabel {
    final d = date.toLocal();
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour < 12 ? 'ص' : 'م'}';
  }
}

/// One Egyptian competition: its own logo, the name to show, koraplus's own
/// label when that differs, and the fixtures it carries.
class EgyCompetition {
  final String cid;
  final String title;
  final String subtitle;
  final String tier;
  final String logo;
  final List<EgyFixture> fixtures;
  const EgyCompetition({
    required this.cid,
    required this.title,
    required this.subtitle,
    required this.tier,
    required this.logo,
    required this.fixtures,
  });
}

class EgyPlayer {
  final String id, name, jersey, pos, photo;
  final int age;
  const EgyPlayer({
    required this.id,
    required this.name,
    required this.jersey,
    required this.pos,
    required this.photo,
    required this.age,
  });
}

class EgySquadGroup {
  final String title;
  final List<EgyPlayer> players;
  const EgySquadGroup({required this.title, required this.players});
}

class EgySquad {
  final List<EgySquadGroup> groups;
  final int total;
  const EgySquad({required this.groups, required this.total});
}

/// ESPN's own club data, through the server: a competition's table, a club's
/// roster, and two clubs' previous meetings. This is the source for the clubs
/// whose competitions have no Egyptian or CAF feed behind them.
class EspnClubApi {
  /// One row per club in the competition's table. Empty when the source has no
  /// table for this slug (a knockout has none).
  static Future<List<Map<String, dynamic>>> standings(String slug) async {
    if (slug.isEmpty) return const [];
    try {
      final res = await http
          .get(Uri.parse('$kServerBase/api/espn/standings'
              '?slug=${Uri.encodeQueryComponent(slug)}'))
          .timeout(const Duration(seconds: 25));
      if (res.statusCode != 200) return const [];
      final d = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final out = <Map<String, dynamic>>[];
      for (final g in (d['groups'] as List? ?? const [])) {
        for (final r in ((g as Map)['rows'] as List? ?? const [])) {
          out.add(Map<String, dynamic>.from(r as Map));
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// A club's squad grouped by line of the pitch. Names are the source's own
  /// spelling; a player the source has no shirt number for carries none.
  static Future<EgySquad?> squad(String slug, String id) async {
    if (slug.isEmpty || id.isEmpty) return null;
    try {
      final res = await http
          .get(Uri.parse('$kServerBase/api/espn/squad'
              '?slug=${Uri.encodeQueryComponent(slug)}'
              '&id=${Uri.encodeQueryComponent(id)}'))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) return null;
      final d = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final groups = <EgySquadGroup>[];
      var total = 0;
      for (final g in (d['groups'] as List? ?? const [])) {
        final m = g as Map;
        final players = <EgyPlayer>[];
        for (final p in (m['players'] as List? ?? const [])) {
          final x = p as Map;
          players.add(EgyPlayer(
            id: '',
            name: (x['name'] ?? '').toString(),
            jersey: (x['jersey'] ?? '').toString(),
            pos: (x['pos'] ?? '').toString(),
            photo: (x['photo'] ?? '').toString(),
            age: 0,
          ));
        }
        if (players.isEmpty) continue;
        total += players.length;
        groups.add(EgySquadGroup(
            title: (m['name'] ?? '').toString(), players: players));
      }
      if (groups.isEmpty) return null;
      return EgySquad(groups: groups, total: total);
    } catch (_) {
      return null;
    }
  }

  /// The two clubs' previous meetings in this competition, newest first. The
  /// server looks back thirteen seasons; a pair that has not met in that time
  /// comes back empty and the screen says so.
  static Future<List<EgyH2H>> h2h(String slug, String a, String b) async {
    if (slug.isEmpty || a.isEmpty || b.isEmpty || a == b) return const [];
    try {
      final res = await http
          .get(Uri.parse('$kServerBase/api/espn/h2h'
              '?slug=${Uri.encodeQueryComponent(slug)}'
              '&a=${Uri.encodeQueryComponent(a)}'
              '&b=${Uri.encodeQueryComponent(b)}'))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) return const [];
      final d = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final out = <EgyH2H>[];
      for (final g in (d['games'] as List? ?? const [])) {
        final m = g as Map;
        final h = (m['home'] as Map?) ?? const {};
        final aw = (m['away'] as Map?) ?? const {};
        final date = (m['date'] ?? '').toString();
        out.add(EgyH2H(
          date: date.length >= 10 ? date.substring(0, 10) : date,
          home: (h['name'] ?? '').toString(),
          away: (aw['name'] ?? '').toString(),
          homeScore: (h['score'] ?? '').toString(),
          awayScore: (aw['score'] ?? '').toString(),
        ));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }
}

class ClubBio {
  /// The article's own title. Empty when the source has none (the caller then
  /// shows the club's name instead).
  final String title;
  final String text;
  const ClubBio({this.title = '', required this.text});
}

class EgyptApi {
  /// Egyptian competitions from koraplus through our server. The server maps
  /// the top flight to "الدوري المصري" and keeps koraplus's own label as the
  /// subtitle, and serves every logo through our own image route.
  static Future<List<EgyCompetition>> competitions() async {
    final res = await http
        .get(Uri.parse('$kServerBase/api/egy/competitions'))
        .timeout(const Duration(seconds: 45));
    if (res.statusCode != 200) {
      throw ApiException('egyCompetitions: HTTP ${res.statusCode}');
    }
    final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final out = <EgyCompetition>[];
    for (final it in (data['competitions'] as List? ?? const [])) {
      final m = it as Map<String, dynamic>;
      final fixtures = <EgyFixture>[];
      for (final e in (m['events'] as List? ?? const [])) {
        final ev = e as Map<String, dynamic>;
        final home = (ev['home'] as Map?) ?? const {};
        final away = (ev['away'] as Map?) ?? const {};
        final when = DateTime.tryParse((ev['date'] ?? '').toString());
        if (when == null) continue;
        fixtures.add(EgyFixture(
          id: (ev['id'] ?? '').toString(),
          date: when,
          state: (ev['state'] ?? 'pre').toString(),
          homeName: (home['name'] ?? '').toString(),
          homeLogo: _proxied((home['logo'] ?? '').toString()),
          homeScore: (home['score'] ?? '').toString(),
          awayName: (away['name'] ?? '').toString(),
          awayLogo: _proxied((away['logo'] ?? '').toString()),
          awayScore: (away['score'] ?? '').toString(),
        ));
      }
      out.add(EgyCompetition(
        cid: (m['cid'] ?? '').toString(),
        title: (m['title'] ?? m['name'] ?? '').toString(),
        subtitle: (m['subtitle'] ?? '').toString(),
        tier: (m['tier'] ?? '').toString(),
        logo: (m['logo'] ?? '').toString(),
        fixtures: fixtures,
      ));
    }
    return out;
  }

  /// Egyptian clubs for the first-run picker. Same source as the competitions
  /// page: koraplus names and crests through our server, so a fresh install
  /// with no account still has clubs to pick from.
  static Future<List<TeamPick>> teams() async {
    final res = await http
        .get(Uri.parse('$kServerBase/api/egy/teams'))
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw ApiException('egyTeams: HTTP ${res.statusCode}');
    }
    final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final out = <TeamPick>[];
    for (final it in (data['teams'] as List? ?? const [])) {
      final m = it as Map<String, dynamic>;
      final nameAr = (m['nameAr'] ?? m['name'] ?? '').toString();
      if (nameAr.isEmpty) continue;
      final logo = (m['logo'] ?? '').toString();
      out.add(TeamPick(
        id: (m['id'] ?? '').toString(),
        name: (m['name'] ?? nameAr).toString(),
        nameAr: nameAr,
        logo: logo.isEmpty ? null : _proxied(logo),
        leagueSlug: 'egy.1',
      ));
    }
    return out;
  }

  /// The Egyptian competitions with their own crests, for the البطولات tab.
  static Future<List<EgyComp>> comps() async {
    final res = await http
        .get(Uri.parse('$kServerBase/api/egy/comps'))
        .timeout(const Duration(seconds: 40));
    if (res.statusCode != 200) {
      throw ApiException('egyComps: HTTP ${res.statusCode}');
    }
    final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final out = <EgyComp>[];
    for (final it in (data['comps'] as List? ?? const [])) {
      final m = it as Map<String, dynamic>;
      final title = (m['title'] ?? '').toString();
      if (title.isEmpty) continue;
      out.add(EgyComp(
        cid: (m['cid'] ?? '').toString(),
        title: title,
        subtitle: (m['subtitle'] ?? '').toString(),
        tier: (m['tier'] ?? '').toString(),
        logo: _proxied((m['logo'] ?? '').toString()),
      ));
    }
    return out;
  }

  /// One Egyptian fixture, from koraplus' own match page. The page carries the
  /// events and both lineups with the players' own photos; a fixture koraplus
  /// has no detail for comes back ok with empty lists, never with invented data.
  static Future<EgyMatch> match(String id) async {
    final num = id.replaceAll(RegExp(r'[^0-9]'), '');
    final res = await http
        .get(Uri.parse('$kServerBase/api/egy/match?id=$num'))
        .timeout(const Duration(seconds: 25));
    if (res.statusCode != 200) {
      throw ApiException('egyMatch: HTTP ${res.statusCode}');
    }
    final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final events = <EgyMatchEvent>[];
    for (final e in (data['events'] as List? ?? const [])) {
      final m = e as Map<String, dynamic>;
      events.add(EgyMatchEvent(
        type: (m['type'] ?? '').toString(),
        minute: (m['minute'] ?? '').toString(),
        player: (m['player'] ?? '').toString(),
        player2: (m['player2'] ?? '').toString(),
        side: (m['side'] ?? '').toString(),
        score: (m['score'] ?? '').toString(),
      ));
    }
    List<EgyLineupPlayer> lineup(String key) {
      final out = <EgyLineupPlayer>[];
      for (final e in (data[key] as List? ?? const [])) {
        final m = e as Map<String, dynamic>;
        out.add(EgyLineupPlayer(
          name: (m['name'] ?? '').toString(),
          number: (m['number'] ?? '').toString(),
          role: (m['role'] ?? '').toString(),
          position: (m['position'] ?? '').toString(),
          photo: _proxied((m['photo'] ?? '').toString()),
          starter: m['starter'] == true,
        ));
      }
      return out;
    }

    final h2h = <EgyH2H>[];
    for (final e in (data['h2hGames'] as List? ?? const [])) {
      final m = e as Map<String, dynamic>;
      h2h.add(EgyH2H(
        date: (m['date'] ?? '').toString(),
        home: (m['home'] ?? '').toString(),
        away: (m['away'] ?? '').toString(),
        homeScore: (m['homeScore'] ?? '').toString(),
        awayScore: (m['awayScore'] ?? '').toString(),
        league: (m['league'] ?? '').toString(),
      ));
    }
    return EgyMatch(
      ok: data['ok'] == true,
      status: (data['status'] ?? '').toString(),
      venue: (data['venue'] ?? '').toString(),
      homeFormation: (data['homeFormation'] ?? '').toString(),
      awayFormation: (data['awayFormation'] ?? '').toString(),
      events: events,
      homeLineup: lineup('homeLineup'),
      awayLineup: lineup('awayLineup'),
      h2h: h2h,
    );
  }

  /// An Egyptian club's squad. Photos are 365's own, served through our photo
  /// route; a player 365 has no picture for 404s and the app draws a circle.
  static Future<EgySquad> squad(String clubName) async {
    final res = await http
        .get(Uri.parse(
            '$kServerBase/api/egy/squad?name=${Uri.encodeQueryComponent(clubName)}'))
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) {
      throw ApiException('egySquad: HTTP ${res.statusCode}');
    }
    final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final groups = <EgySquadGroup>[];
    for (final g in (data['groups'] as List? ?? const [])) {
      final m = g as Map<String, dynamic>;
      final players = <EgyPlayer>[];
      for (final p in (m['players'] as List? ?? const [])) {
        final pl = p as Map<String, dynamic>;
        players.add(EgyPlayer(
          id: (pl['id'] ?? '').toString(),
          name: (pl['name'] ?? '').toString(),
          jersey: (pl['jersey'] ?? '').toString(),
          pos: (pl['pos'] ?? '').toString(),
          photo: (pl['photo'] ?? '').toString(),
          age: (pl['age'] as num?)?.toInt() ?? 0,
        ));
      }
      groups.add(EgySquadGroup(
          title: (m['title'] ?? '').toString(), players: players));
    }
    return EgySquad(
        groups: groups, total: (data['total'] as num?)?.toInt() ?? 0);
  }

  /// koraplus team logos go through our image proxy, never hotlinked.
  static String _proxied(String url) {
    if (url.isEmpty) return '';
    if (url.startsWith(kServerBase)) return url;
    return '$kServerBase/api/img?u=${Uri.encodeQueryComponent(url)}';
  }
}

class EgyMatchEvent {
  final String type; // goal, yellow, red, sub
  final String minute;
  final String player;
  final String player2; // assist, or the player going off
  final String side; // home / away
  final String score;
  const EgyMatchEvent({
    required this.type,
    required this.minute,
    required this.player,
    this.player2 = '',
    this.side = '',
    this.score = '',
  });
}

class EgyLineupPlayer {
  final String name;
  final String number;
  final String role;
  final String position;
  final String photo;
  final bool starter;
  const EgyLineupPlayer({
    required this.name,
    this.number = '',
    this.role = '',
    this.position = '',
    this.photo = '',
    this.starter = false,
  });
}

class EgyH2H {
  final String date;
  final String home;
  final String away;
  final String homeScore;
  final String awayScore;
  final String league;
  const EgyH2H({
    required this.date,
    required this.home,
    required this.away,
    required this.homeScore,
    required this.awayScore,
    this.league = '',
  });
}

/// One Egyptian fixture as koraplus' match page describes it.
class EgyMatch {
  final bool ok;
  final String status;
  final String venue;
  final String homeFormation;
  final String awayFormation;
  final List<EgyMatchEvent> events;
  final List<EgyLineupPlayer> homeLineup;
  final List<EgyLineupPlayer> awayLineup;
  final List<EgyH2H> h2h;
  const EgyMatch({
    required this.ok,
    this.status = '',
    this.venue = '',
    this.homeFormation = '',
    this.awayFormation = '',
    this.events = const [],
    this.homeLineup = const [],
    this.awayLineup = const [],
    this.h2h = const [],
  });

  bool get hasLineups => homeLineup.isNotEmpty || awayLineup.isNotEmpty;
}

/// One Egyptian competition, as the البطولات tab shows it.
class EgyComp {
  final String cid;
  final String title;
  final String subtitle;
  final String tier;
  final String logo;
  const EgyComp({
    required this.cid,
    required this.title,
    this.subtitle = '',
    this.tier = '',
    this.logo = '',
  });
}

/// One member of a 365 lineup.
class S365Player {
  final String name;
  final String number;
  final String side; // home / away
  final String photo;
  final String position;
  final bool starter;
  const S365Player({
    required this.name,
    this.number = '',
    this.side = '',
    this.photo = '',
    this.position = '',
    this.starter = false,
  });
}

/// 365's own squad and lineup for one fixture. Football photos come from here
/// and nowhere else: ESPN's soccer headshots are not used.
class S365Api {
  static Future<List<S365Player>> squad(
      String home, String away, String start) async {
    var url = '$kServerBase/api/s365/squad'
        '?home=${Uri.encodeQueryComponent(home)}'
        '&away=${Uri.encodeQueryComponent(away)}';
    if (start.isNotEmpty) url += '&start=${Uri.encodeQueryComponent(start)}';
    final res =
        await http.get(Uri.parse(url)).timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw ApiException('s365 squad: HTTP ${res.statusCode}');
    }
    final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final out = <S365Player>[];
    for (final it in (data['players'] as List? ?? const [])) {
      final m = it as Map<String, dynamic>;
      final athleteId = (m['athleteId'] ?? '').toString();
      out.add(S365Player(
        name: (m['name'] ?? '').toString(),
        number: (m['number'] ?? '').toString(),
        side: (m['side'] ?? '').toString(),
        // Served by our own photo route, never hotlinked from 365.
        photo: athleteId.isEmpty ? '' : '$kServerBase/api/photo365?id=$athleteId',
        position: (m['position'] ?? '').toString(),
        starter: m['starter'] == true,
      ));
    }
    return out;
  }
}

/// One past meeting's own timeline, for the H2H list. Nothing else from the
/// match page is read: no tabs, no stats, no lineups.
class H2HApi {
  static Future<List<H2HEvent>> events(String eventId, String slug) async {
    if (eventId.isEmpty || slug.isEmpty) return const [];
    final res = await http
        .get(Uri.parse(
            '$kServerBase/api/espn/summary?event=$eventId&slug=$slug'))
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) return const [];
    final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final out = <H2HEvent>[];
    for (final e in (data['keyEvents'] as List? ?? const [])) {
      final m = e as Map<String, dynamic>;
      final type = ((m['type'] as Map?)?['text'] ?? '').toString();
      final clock = ((m['clock'] as Map?)?['displayValue'] ?? '').toString();
      final team = ((m['team'] as Map?)?['displayName'] ?? '').toString();
      var player = '';
      final ps = m['participants'] as List?;
      if (ps != null && ps.isNotEmpty) {
        player =
            (((ps.first as Map)['athlete'] as Map?)?['displayName'] ?? '')
                .toString();
      }
      out.add(H2HEvent(
        minute: clock,
        kind: _kindAr(type),
        player: player,
        team: teamNameAr(team),
        text: (m['text'] ?? '').toString(),
        goal: m['scoringPlay'] == true,
      ));
    }
    return out;
  }

  /// The provider writes the label in English. The kinds that matter are
  /// mapped; anything else keeps the provider's own words rather than being
  /// invented.
  static String _kindAr(String t) {
    final s = t.toLowerCase();
    if (s.contains('own goal')) return 'هدف عكسي';
    if (s.contains('goal') && s.contains('penalty')) return 'هدف من ركلة جزاء';
    if (s.contains('penalty') && s.contains('miss')) return 'ركلة جزاء ضائعة';
    if (s.contains('goal')) return 'هدف';
    if (s.contains('red card')) return 'طرد';
    if (s.contains('yellow card')) return 'إنذار';
    if (s.contains('substitution')) return 'تبديل';
    if (s.contains('var')) return 'تقنية الفيديو';
    if (s.contains('kickoff') || s.contains('kick off')) return 'بداية المباراة';
    // The provider names both halves and both breaks, so match them before the
    // generic "half" branch: "Start 2nd Half" is not the end of a half.
    if (s.contains('start') && s.contains('half')) return 'بداية الشوط الثاني';
    if (s.contains('end') && s.contains('2nd half')) return 'نهاية المباراة';
    if (s.contains('halftime') || s.contains('half time')) {
      return 'نهاية الشوط الأول';
    }
    if (s.contains('full') || s.contains('end of')) return 'نهاية المباراة';
    if (s.contains('half')) return 'نهاية الشوط';
    return t;
  }

  /// Competitions come from the provider in English with the season glued on
  /// the front ("2025-26 English Premier League"). The row prints the Arabic
  /// name the rest of the app uses; anything unrecognised keeps the provider's
  /// own words rather than an invented translation.
  static String compAr(String raw) {
    final t = raw.replaceFirst(
        RegExp(r'^\s*(\d{4}(\s*[-/]\s*\d{2,4})?)\s+'), '');
    final k = t.trim().toLowerCase();
    const map = {
      'english premier league': 'الدوري الإنجليزي',
      'english fa cup': 'كأس الاتحاد الإنجليزي',
      'english league cup': 'كأس الرابطة الإنجليزية',
      'english carabao cup': 'كأس الرابطة الإنجليزية',
      'spanish laliga': 'الدوري الإسباني',
      'spanish copa del rey': 'كأس ملك إسبانيا',
      'italian serie a': 'الدوري الإيطالي',
      'italian coppa italia': 'كأس إيطاليا',
      'german bundesliga': 'الدوري الألماني',
      'german dfb pokal': 'كأس ألمانيا',
      'french ligue 1': 'الدوري الفرنسي',
      'french coupe de france': 'كأس فرنسا',
      'uefa champions league': 'دوري أبطال أوروبا',
      'uefa europa league': 'الدوري الأوروبي',
      'uefa europa conference league': 'دوري المؤتمر الأوروبي',
      'uefa conference league': 'دوري المؤتمر الأوروبي',
      'caf champions league': 'دوري أبطال إفريقيا',
      'caf confederation cup': 'كأس الكونفيدرالية الإفريقية',
      'club friendly': 'مباراة ودية',
      'club friendlies': 'مباراة ودية',
      'fifa club world cup': 'كأس العالم للأندية',
      'saudi pro league': 'الدوري السعودي',
      'egyptian premier league': 'الدوري المصري',
    };
    return map[k] ?? t;
  }
}

class ClubApi {
  /// The club's biography ("السيرة الذاتية"). Takes the club name as the user
  /// knows it: the server maps an Arabic name to the article's English title
  /// before looking it up, so "الأهلي" and "Al Ahly" reach the same article.
  /// Returns null when there is no bio, which is not an error.
  static Future<ClubBio?> bio(String name) async {
    final res = await http
        .get(Uri.parse(
            '$kServerBase/api/club/bio?name=${Uri.encodeQueryComponent(name)}'))
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) return null;
    final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final b = data['bio'];
    if (b is! Map) return null;
    final text = (b['text'] ?? '').toString().trim();
    if (text.isEmpty) return null;
    return ClubBio(title: (b['name'] ?? '').toString().trim(), text: text);
  }

  /// The competition a club actually plays in, when the search could not name
  /// one: ESPN files plenty of African clubs under a friendly, so the server
  /// reads the club's own league list and answers with the one to open on.
  /// Empty means the club genuinely has no competition we can show.
  static Future<String> leagues(String id) async {
    if (id.isEmpty) return '';
    try {
      final res = await http
          .get(Uri.parse(
              '$kServerBase/api/club/leagues?id=${Uri.encodeQueryComponent(id)}'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return '';
      final data =
          json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      return (data['slug'] ?? '').toString();
    } catch (_) {
      return '';
    }
  }

  /// Every competition the club plays in this season, with its matches in each.
  /// One call for the whole club page: the app groups them itself.
  static Future<List<ClubComp>> competitions(
      String id, List<String> slugs) async {
    if (id.isEmpty || slugs.isEmpty) return const [];
    final url = '$kServerBase/api/club?id=${Uri.encodeQueryComponent(id)}'
        '&slugs=${Uri.encodeQueryComponent(slugs.join(','))}';
    final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 25));
    if (res.statusCode != 200) {
      throw ApiException('club comps: HTTP ${res.statusCode}');
    }
    final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final out = <ClubComp>[];
    for (final c in (data['competitions'] as List? ?? const [])) {
      final m = c as Map<String, dynamic>;
      final slug = (m['slug'] ?? '').toString();
      final games = <ClubGame>[];
      for (final e in (m['events'] as List? ?? const [])) {
        final g = e as Map<String, dynamic>;
        final h = (g['home'] as Map?) ?? const {};
        final a = (g['away'] as Map?) ?? const {};
        games.add(ClubGame(
          id: (g['id'] ?? '').toString(),
          dateUtc: DateTime.tryParse((g['date'] ?? '').toString())?.toUtc() ??
              DateTime.now().toUtc(),
          state: (g['state'] ?? 'pre').toString(),
          detail: (g['detail'] ?? '').toString(),
          homeId: (h['id'] ?? '').toString(),
          homeName: (h['name'] ?? '').toString(),
          homeLogo: (h['logo'] ?? '').toString(),
          homeScore: (h['score'] ?? '').toString(),
          awayId: (a['id'] ?? '').toString(),
          awayName: (a['name'] ?? '').toString(),
          awayLogo: (a['logo'] ?? '').toString(),
          awayScore: (a['score'] ?? '').toString(),
        ));
      }
      out.add(ClubComp(slug, leagueNameAr(slug), games));
    }
    return out;
  }

  /// The club as the server knows it. One id space: the server resolves
  /// whichever id the app is holding (the search id, the Egyptian feed's id or
  /// ESPN's) to one record, so the page draws the same club from any entry
  /// point and its name is the Arabic one the server owns.
  /// [name] is the club the app is asking about. The server uses it to check
  /// that an id really is that club: an id from another provider's id space can
  /// land on an ESPN team that is a different club, and a wrong page is worse
  /// than an honest gap.
  static Future<ClubPageData> page(String id, List<String> slugs,
      {String name = ''}) async {
    if (id.isEmpty) return const ClubPageData('', false, const []);
    final url = '$kServerBase/api/club?id=${Uri.encodeQueryComponent(id)}'
        '${name.isEmpty ? '' : '&name=${Uri.encodeQueryComponent(name)}'}'
        '&slugs=${Uri.encodeQueryComponent(slugs.join(','))}';
    final res =
        await http.get(Uri.parse(url)).timeout(const Duration(seconds: 25));
    if (res.statusCode != 200) {
      throw ApiException('club page: HTTP ${res.statusCode}');
    }
    final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final out = <ClubComp>[];
    for (final c in (data['competitions'] as List? ?? const [])) {
      final m = c as Map<String, dynamic>;
      final slug = (m['slug'] ?? '').toString();
      final given = (m['name'] ?? '').toString();
      final games = <ClubGame>[];
      for (final e in (m['events'] as List? ?? const [])) {
        final g = e as Map<String, dynamic>;
        final h = (g['home'] as Map?) ?? const {};
        final a = (g['away'] as Map?) ?? const {};
        games.add(ClubGame(
          id: (g['id'] ?? '').toString(),
          dateUtc: DateTime.tryParse((g['date'] ?? '').toString())?.toUtc() ??
              DateTime.now().toUtc(),
          state: (g['state'] ?? 'pre').toString(),
          detail: (g['detail'] ?? '').toString(),
          homeId: (h['id'] ?? '').toString(),
          homeName: (h['name'] ?? '').toString(),
          homeLogo: (h['logo'] ?? '').toString(),
          homeScore: (h['score'] ?? '').toString(),
          awayId: (a['id'] ?? '').toString(),
          awayName: (a['name'] ?? '').toString(),
          awayLogo: (a['logo'] ?? '').toString(),
          awayScore: (a['score'] ?? '').toString(),
        ));
      }
      out.add(ClubComp(slug, given.isNotEmpty ? given : leagueNameAr(slug), games,
          (m['logo'] ?? '').toString()));
    }
    final team = (data['team'] as Map?) ?? const {};
    final nameAr = (data['nameAr'] ?? '').toString().isNotEmpty
        ? (data['nameAr'] ?? '').toString()
        : (team['name'] ?? '').toString();
    return ClubPageData(nameAr, data['egypt'] == true, out);
  }

  /// Every competition ESPN lists the club in, friendlies and women's sides
  /// already dropped by the server.
  static Future<List<String>> leagueList(String id, {String name = ''}) async {
    if (id.isEmpty) return const [];
    try {
      final res = await http
          .get(Uri.parse('$kServerBase/api/club/leagues'
              '?id=${Uri.encodeQueryComponent(id)}'
              '${name.isEmpty ? '' : '&name=${Uri.encodeQueryComponent(name)}'}'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return const [];
      final data =
          json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      return [
        for (final l in (data['leagues'] as List? ?? const []))
          l.toString()
      ];
    } catch (_) {
      return const [];
    }
  }

  static String _clubQ(String name, List<String> slugs) =>
      'name=${Uri.encodeQueryComponent(name)}'
      '&q=${Uri.encodeQueryComponent(name)}'
      '&keys=${Uri.encodeQueryComponent(name)}'
      '&slugs=${Uri.encodeQueryComponent(slugs.join(','))}';

  /// The club's squad grouped by position, plus its coach when the server has
  /// one it trusts.
  static Future<ClubSquad> squadOf(
      String id, String name, List<String> slugs) async {
    final url = '$kServerBase/api/club/squad?id=${Uri.encodeQueryComponent(id)}'
        '&${_clubQ(name, slugs)}';
    final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 25));
    if (res.statusCode != 200) {
      throw ApiException('club squad: HTTP ${res.statusCode}');
    }
    final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final groups = <ClubSquadGroup>[];
    for (final g in (data['groups'] as List? ?? const [])) {
      final m = g as Map<String, dynamic>;
      final players = <ClubPlayer>[];
      for (final p in (m['players'] as List? ?? const [])) {
        final q = p as Map<String, dynamic>;
        players.add(ClubPlayer(
          name: (q['name'] ?? '').toString(),
          jersey: (q['jersey'] ?? '').toString(),
          nat: (q['nat'] ?? '').toString(),
          photo: (q['photo'] ?? '').toString(),
        ));
      }
      if (players.isNotEmpty) {
        groups.add(ClubSquadGroup((m['title'] ?? '').toString(), players));
      }
    }
    final coach = (data['coach'] as Map?) ?? const {};
    return ClubSquad(
      groups: groups,
      coachName: (coach['name'] ?? '').toString(),
      coachNameAr: (coach['nameAr'] ?? '').toString(),
    );
  }

  /// The club's latest news from every source the server reaches, already
  /// deduplicated by headline and sorted newest first.
  static Future<List<ClubNewsItem>> newsOf(
      String id, String name, List<String> slugs) async {
    final url = '$kServerBase/api/club/news?id=${Uri.encodeQueryComponent(id)}'
        '&${_clubQ(name, slugs)}';
    final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 25));
    if (res.statusCode != 200) {
      throw ApiException('club news: HTTP ${res.statusCode}');
    }
    final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final out = <ClubNewsItem>[];
    for (final n in (data['items'] as List? ?? const [])) {
      final m = n as Map<String, dynamic>;
      final title = (m['title'] ?? '').toString();
      if (title.isEmpty) continue;
      out.add(ClubNewsItem(
        title: title,
        source: (m['source'] ?? '').toString(),
        published: (m['published'] ?? '').toString(),
        image: (m['image'] ?? '').toString(),
        link: (m['link'] ?? '').toString(),
      ));
    }
    return out;
  }

  /// Club search. Answers without a token, so it works before any sign-in.
  static Future<List<ClubHit>> search(String q) async {
    final res = await http
        .get(Uri.parse('$kServerBase/api/club/search?q=${Uri.encodeQueryComponent(q)}'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ApiException('clubSearch: HTTP ${res.statusCode}');
    }
    final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final out = <ClubHit>[];
    for (final it in (data['items'] as List? ?? const [])) {
      final m = it as Map<String, dynamic>;
      final comps = <String>[];
      for (final c in (m['comps'] as List? ?? const [])) {
        final s = ((c as Map)['slug'] ?? '').toString();
        if (s.isNotEmpty && !comps.contains(s)) comps.add(s);
      }
      out.add(ClubHit(
        id: (m['id'] ?? '').toString(),
        name: (m['name'] ?? '').toString(),
        slug: (m['slug'] ?? '').toString(),
        logo: (m['logo'] ?? '').toString(),
        egypt: m['egypt'] == true,
        espnId: (m['espnId'] ?? '').toString(),
        comps: comps,
      ));
    }
    return out;
  }
}
