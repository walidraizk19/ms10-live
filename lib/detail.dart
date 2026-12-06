import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'api.dart';
import 'models.dart';
import 'theme.dart';
import 'leagues.dart' show teamNameAr;
import 'match_sheets.dart';
import 'widgets.dart';

/// Match detail in the 365Scores layout, MS10 identity:
/// countdown header with both crests, then tabs:
/// التفاصيل / التشكيلة / الإحصائيات / المواجهات / الترتيب.
class MatchDetailPage extends StatefulWidget {
  final FootyMatch match;
  final int? initialTab;
  final int initialLineup; // QA only: 0 = home, 1 = away
  const MatchDetailPage(
      {super.key,
      required this.match,
      this.initialTab,
      this.initialLineup = 0});

  @override
  State<MatchDetailPage> createState() => _MatchDetailPageState();
}

class _MatchDetailPageState extends State<MatchDetailPage> {
  MatchDetail? _detail;
  List<H2HScorer>? _h2hScorers;
  KeyPlayer? _homeKey;
  KeyPlayer? _awayKey;
  bool _keysLoaded = false;
  List<StandingRow>? _table;
  Map<String, String> _photos = {}; // player name -> TheSportsDB photo
  List<SeasonGame>? _homeSeason;
  List<SeasonGame>? _awaySeason;
  int _seasonTeam = 0; // 0 = home, 1 = away
  bool _failed = false;
  Timer? _refresh;
  Timer? _countdown;
  Duration _left = Duration.zero;
  int _lineupTeam = 0; // 0 = home, 1 = away
  int _h2hFilter = 0; // 0 = all, 1 = home, 2 = away

  @override
  void initState() {
    super.initState();
    _lineupTeam = widget.initialLineup == 1 ? 1 : 0;
    _load();
    _loadTable();
    _loadSeason();
    if (widget.match.isLive) {
      _refresh = Timer.periodic(const Duration(seconds: 60), (_) => _load());
    }
    if (widget.match.isPre) {
      _tick();
      _countdown = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
  }

  void _tick() {
    final d = widget.match.startUtc.difference(DateTime.now().toUtc());
    if (mounted) setState(() => _left = d.isNegative ? Duration.zero : d);
  }

  @override
  void dispose() {
    _refresh?.cancel();
    _countdown?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await EspnDetailApi.summary(
          widget.match.leagueSlug, widget.match.id);
      if (mounted) {
        setState(() {
          _detail = d;
          _failed = false;
        });
      }
      _loadScorers(d);
      _loadKeys();
      _loadPhotos(d);
    } catch (_) {
      if (mounted) setState(() => _failed = _detail == null);
    }
  }

  Future<void> _loadPhotos(MatchDetail d) async {
    final m = widget.match;
    if (m.sport != 'football') return;
    final homeNames = d.homeLineup.map((p) => p.name).toList();
    final awayNames = d.awayLineup.map((p) => p.name).toList();
    final results = await Future.wait([
      if (homeNames.isNotEmpty)
        EspnPlayerPhotos.playerPhotos(m.leagueSlug, m.home, homeNames)
            .catchError((_) => <String, String>{})
      else
        Future.value(<String, String>{}),
      if (awayNames.isNotEmpty)
        EspnPlayerPhotos.playerPhotos(m.leagueSlug, m.away, awayNames)
            .catchError((_) => <String, String>{})
      else
        Future.value(<String, String>{}),
    ]);
    if (!mounted) return;
    setState(() => _photos = {...results[0], ...results[1]});
    // Football photos come from 365 only. A photo is attached only when the
    // name itself matches (full name, or a surname that is unique on that
    // side): 365 and ESPN sometimes list different players for the same
    // fixture, and a face under someone else's name is worse than no face, so
    // there is no shirt-number shortcut here. No match means the monogram.
    try {
      final players =
          await S365Api.squad(m.home, m.away, m.startUtc.toIso8601String());
      if (players.isNotEmpty) {
        final add = <String, String>{};
        final sides = {'home': d.homeLineup, 'away': d.awayLineup};
        for (final e in sides.entries) {
          final byName = <String, String>{};
          final bySurname = <String, List<String>>{};
          for (final p in players) {
            if (p.side != e.key || p.photo.isEmpty) continue;
            final n = _normPlayer(p.name);
            if (n.isEmpty) continue;
            byName[n] = p.photo;
            bySurname.putIfAbsent(n.split(' ').last, () => []).add(p.photo);
          }
          for (final p in e.value) {
            final n = _normPlayer(p.name);
            if (n.isEmpty) continue;
            var url = byName[n];
            if (url == null) {
              final same = bySurname[n.split(' ').last];
              if (same != null && same.length == 1) url = same.first;
            }
            if (url != null && url.isNotEmpty) add[p.name] = url;
          }
        }
        if (add.isNotEmpty && mounted) {
          setState(() => _photos = {..._photos, ...add});
        }
      }
    } catch (_) {}
    // Enrich the H2H top scorers too once their photos are wanted.
    final scorers = _h2hScorers;
    if (scorers != null && scorers.isNotEmpty) {
      _loadH2HPhotos(scorers);
    }
  }

  Future<void> _loadH2HPhotos(List<H2HScorer> scorers) async {
    final byTeam = <String, List<String>>{};
    for (final s in scorers) {
      byTeam.putIfAbsent(s.team, () => []).add(s.name);
    }
    final m = widget.match;
    final add = <String, String>{};
    for (final e in byTeam.entries) {
      final r = await EspnPlayerPhotos.playerPhotos(m.leagueSlug, e.key, e.value)
          .catchError((_) => <String, String>{});
      add.addAll(r);
    }
    if (add.isNotEmpty && mounted) {
      setState(() => _photos = {..._photos, ...add});
    }
  }

  Future<void> _loadKeys() async {
    if (_keysLoaded) return;
    _keysLoaded = true;
    final m = widget.match;
    if (m.homeId.isEmpty || m.awayId.isEmpty) return;
    try {
      final r = await EspnDetailApi.keyPlayers(m.leagueSlug, m.homeId, m.awayId);
      if (mounted) {
        setState(() {
          _homeKey = r['home'];
          _awayKey = r['away'];
        });
      }
    } catch (_) {}
  }

  Future<void> _loadScorers(MatchDetail d) async {
    if (d.h2hGames.isEmpty) return;
    try {
      final s = await EspnDetailApi.h2hTopScorers(
          widget.match.leagueSlug, d.h2hGames);
      if (mounted) setState(() => _h2hScorers = s);
      _loadH2HPhotos(s);
    } catch (_) {}
  }

  Future<void> _loadSeason() async {
    final m = widget.match;
    if (m.sport != 'football') return;
    if (m.homeId.isEmpty || m.awayId.isEmpty) return;
    try {
      final results = await Future.wait([
        EspnSeasonSchedule.teamSchedule(m.leagueSlug, m.homeId)
            .catchError((_) => <SeasonGame>[]),
        EspnSeasonSchedule.teamSchedule(m.leagueSlug, m.awayId)
            .catchError((_) => <SeasonGame>[]),
      ]);
      if (mounted) {
        setState(() {
          _homeSeason = results[0];
          _awaySeason = results[1];
        });
      }
    } catch (_) {}
  }

  Future<void> _loadTable() async {
    try {
      final t = await EspnApi.standings(widget.match.leagueSlug);
      if (mounted) setState(() => _table = t);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.match;
    return DefaultTabController(
      length: 5,
      initialIndex: widget.initialTab ?? 0,
      child: Scaffold(
        backgroundColor: Ms10Colors.bg,
        body: SafeArea(
          child: Column(
            children: [
              _topBar(m),
              _header(m),
              _tabBar(),
              Expanded(
                child: TabBarView(
                  children: [
                    _detailsTab(m),
                    _lineupsTab(m),
                    _statsTab(m),
                    _h2hTab(m),
                    _standingsTab(m),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- header

  Widget _topBar(FootyMatch m) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: Ms10Colors.textPrimary),
            onPressed: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Column(
              children: [
                Text(m.leagueAr,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Ms10Colors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 14)),
                if (_detail != null && _detail!.h2hSummary.isEmpty)
                  const SizedBox.shrink(),
              ],
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _header(FootyMatch m) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Ms10Colors.cardRaised,
            Ms10Colors.surface,
          ],
        ),
        border: Border.all(color: Ms10Colors.borderStrong),
        boxShadow: Ms10Colors.cardShadow,
      ),
      child: Row(
        children: [
          Expanded(child: _teamBlock(m.homeAr, m.homeLogo)),
          _centerBlock(m),
          Expanded(child: _teamBlock(m.awayAr, m.awayLogo)),
        ],
      ),
    );
  }

  Widget _teamBlock(String name, String? logo) {
    return Column(
      children: [
        TeamLogo(url: logo, name: name, size: 52),
        const SizedBox(height: 8),
        Text(name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: Ms10Colors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.25)),
      ],
    );
  }

  /// The minute text to show when the provider sends no clock at all.
  String _liveFallback(FootyMatch m) {
    final fromSummary = _detail?.liveMinute ?? '';
    if (fromSummary.isNotEmpty) return fromSummary;
    return m.minute.isNotEmpty ? m.minute : 'مباشر';
  }

  Widget _centerBlock(FootyMatch m) {
    // Weekday in Arabic, digits always Western (user's standing ask).
    final dateFmt =
        '${DateFormat('EEEE', 'ar').format(m.startUtc.toLocal())} ${DateFormat('d/M').format(m.startUtc.toLocal())}';
    final timeFmt = DateFormat('HH:mm').format(m.startUtc.toLocal());
    if (m.isLive) {
      return Column(
        children: [
          Text('${m.homeScore} - ${m.awayScore}',
              style: const TextStyle(
                  color: Ms10Colors.textPrimary,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  height: 1)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: Ms10Colors.liveRed.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: Ms10Colors.liveRed.withValues(alpha: 0.35)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const LiveDot(),
              const SizedBox(width: 5),
              // The summary re-anchors this every poll, so a page left open
              // keeps counting instead of freezing on the minute it opened.
              LiveClock(
                  match: m,
                  fallback: _liveFallback(m),
                  frozen: (_detail?.liveHalftime ?? false) || isHalfTime(m),
                  style: const TextStyle(
                      color: Ms10Colors.liveRed,
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5)),
            ]),
          ),
        ],
      );
    }
    if (m.isDone) {
      return Column(
        children: [
          Text('${m.homeScore} - ${m.awayScore}',
              style: const TextStyle(
                  color: Ms10Colors.textPrimary,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  height: 1)),
          const SizedBox(height: 6),
          const Text('انتهت',
              style: TextStyle(
                  color: Ms10Colors.textFaint,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600)),
        ],
      );
    }
    // pre-match: countdown
    final h = _left.inHours;
    final mm = (_left.inMinutes % 60).toString().padLeft(2, '0');
    final ss = (_left.inSeconds % 60).toString().padLeft(2, '0');
    return Column(
      children: [
        Text(dateFmt,
            style: const TextStyle(
                color: Ms10Colors.textMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        ShaderMask(
          shaderCallback: (r) => Ms10Colors.gradient.createShader(r),
          child: Text('$h:$mm:$ss',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  height: 1)),
        ),
        const SizedBox(height: 3),
        Text(timeFmt,
            style: const TextStyle(
                color: Ms10Colors.kickoff,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2)),
      ],
    );
  }

  Widget _tabBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Ms10Colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Ms10Colors.border),
      ),
      child: const TabBar(
        isScrollable: true,
        indicatorSize: TabBarIndicatorSize.label,
        tabs: [
          Tab(text: 'التفاصيل'),
          Tab(text: 'التشكيلة'),
          Tab(text: 'الإحصائيات'),
          Tab(text: 'المواجهات'),
          Tab(text: 'الترتيب'),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- details

  Widget _detailsTab(FootyMatch m) {
    final d = _detail;
    return _tabBody(
      children: [
        if (_failed) const EmptyView(text: 'التفاصيل مش متاحة دلوقتي'),
        if (!_failed && d == null)
          const Padding(
              padding: EdgeInsets.all(40), child: LoadingView()),
        if (d != null) ...[
          _prevMeetingsCard(m, d),
          const SizedBox(height: 10),
          _tablePositionsCard(m, d),
          if (_homeKey != null || _awayKey != null) ...[
            const SizedBox(height: 10),
            _keyPlayersCard(m),
          ],
          if (_h2hScorers != null && _h2hScorers!.isNotEmpty) ...[
            const SizedBox(height: 10),
            _top3H2HCard(),
          ],
          const SizedBox(height: 10),
          _matchInfoCard(m),
          if (_homeSeason != null || _awaySeason != null) ...[
            const SizedBox(height: 10),
            _seasonCard(m),
          ],
          if (d.events.isNotEmpty) ...[
            const SizedBox(height: 10),
            _eventsCard(d),
          ],
        ],
      ],
    );
  }

  int _countWins(MatchDetail d, String teamName) {
    var n = 0;
    for (final g in d.h2hGames) {
      final hs = int.tryParse(g.homeScore);
      final as_ = int.tryParse(g.awayScore);
      if (hs == null || as_ == null) continue;
      final homeWon = hs > as_;
      final thisIsHome = g.homeTeam.toLowerCase() == teamName.toLowerCase();
      if (hs != as_ && homeWon == thisIsHome) n++;
    }
    return n;
  }

  int _countDraws(MatchDetail d) {
    var n = 0;
    for (final g in d.h2hGames) {
      final hs = int.tryParse(g.homeScore);
      final as_ = int.tryParse(g.awayScore);
      if (hs != null && as_ != null && hs == as_) n++;
    }
    return n;
  }

  Widget _prevMeetingsCard(FootyMatch m, MatchDetail d) {
    final homeWins = _countWins(d, m.home);
    final awayWins = _countWins(d, m.away);
    final draws = _countDraws(d);
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader('المواجهات السابقة', onSeeAll: () {
            Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => H2HMeetingsPage(
                      homeAr: m.homeAr,
                      awayAr: m.awayAr,
                      games: d.h2hGames,
                    )));
          }),
          const SizedBox(height: 12),
          Row(
            children: [
              TeamLogo(url: m.homeLogo, name: m.homeAr, size: 30),
              _wdwNumber(homeWins, 'فوز'),
              _wdwNumber(draws, 'تعادل'),
              _wdwNumber(awayWins, 'فوز'),
              TeamLogo(url: m.awayLogo, name: m.awayAr, size: 30),
            ],
          ),
          if (d.h2hSummary.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(d.h2hSummary,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(color: Ms10Colors.textMuted, fontSize: 12)),
          ],
        ],
      ),
    );
  }

  Widget _wdwNumber(int n, String label) {
    return Expanded(
      child: Column(
        children: [
          Text('$n',
              style: const TextStyle(
                  color: Ms10Colors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.bold)),
          Text(label,
              style:
                  const TextStyle(color: Ms10Colors.textMuted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _tablePositionsCard(FootyMatch m, MatchDetail d) {
    final rows = <Widget>[];
    for (final s in [d.homeStanding, d.awayStanding]) {
      if (s == null) continue;
      final isHome = identical(s, d.homeStanding);
      rows.add(_miniTableRow(
        s.rank,
        isHome ? m.homeAr : m.awayAr,
        isHome ? m.homeLogo : m.awayLogo,
        s.played,
        s.points,
      ));
    }
    if (rows.isEmpty) {
      return _card(const Text('الترتيب مش متاح للبطولة دي',
          style: TextStyle(color: Ms10Colors.textMuted)));
    }
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader('الترتيب الحالي', onSeeAll: () {
            Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => LeagueTablePage(
                      slug: m.leagueSlug,
                      titleAr: m.leagueAr,
                    )));
          }),
          const SizedBox(height: 10),
          ...rows,
        ],
      ),
    );
  }

  Widget _miniTableRow(
      String rank, String name, String? logo, String played, String pts) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
              width: 26,
              child: Text(rank,
                  style: const TextStyle(
                      color: Ms10Colors.cyan, fontWeight: FontWeight.bold))),
          TeamLogo(url: logo, name: name, size: 22),
          const SizedBox(width: 8),
          Expanded(
              child: Text(name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Ms10Colors.textPrimary))),
          Text('لعب $played',
              style:
                  const TextStyle(color: Ms10Colors.textMuted, fontSize: 12)),
          const SizedBox(width: 12),
          Text('$pts نقطة',
              style: const TextStyle(
                  color: Ms10Colors.textPrimary,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _matchInfoCard(FootyMatch m) {
    final d = _detail;
    // Arabic weekday, Western digits for date + time (user preference)
    final local = m.startUtc.toLocal();
    final weekday = DateFormat('EEEE', 'ar').format(local);
    final dateNum = DateFormat('d/M/yyyy').format(local);
    final timeNum = DateFormat('HH:mm').format(local);
    return _card(
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const _SectionTitle('معلومات الماتش'),
        const SizedBox(height: 10),
        _infoRow(Icons.emoji_events_outlined, 'البطولة', m.leagueAr),
        _infoRow(Icons.schedule, 'الموعد', '$weekday $dateNum • $timeNum'),
        if (d != null && d.venue.isNotEmpty)
          _infoRow(Icons.stadium_outlined, 'الاستاد', d.venue),
        if (d != null && d.referee.isNotEmpty)
          _infoRow(Icons.sports, 'الحكم', d.referee),
      ]),
    );
  }

  /// Season matches of one of the two teams in this competition.
  Widget _seasonCard(FootyMatch m) {
    final games = _seasonTeam == 0 ? _homeSeason : _awaySeason;
    if (games == null) {
      return _card(const Padding(
          padding: EdgeInsets.all(24), child: LoadingView()));
    }
    if (games.isEmpty) return const SizedBox.shrink();
    final played = games.where((g) => g.state == 'post').toList();
    final upcoming = games.where((g) => g.state != 'post').toList();
    final shown = <SeasonGame>[
      ...played.length > 5 ? played.sublist(played.length - 5) : played,
      ...upcoming.length > 3 ? upcoming.sublist(0, 3) : upcoming,
    ];
    return _card(
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const _SectionTitle('ماتشاتهم في البطولة الموسم ده'),
        const SizedBox(height: 10),
        _teamChips(
          home: m.homeAr,
          away: m.awayAr,
          selected: _seasonTeam,
          onPick: (i) => setState(() => _seasonTeam = i),
        ),
        const SizedBox(height: 8),
        for (final g in shown) _seasonRow(g),
      ]),
    );
  }

  Widget _seasonRow(SeasonGame g) {
    final local = g.dateUtc.toLocal();
    final isCurrent = g.id == widget.match.id;
    Color rc;
    String rt;
    switch (g.result) {
      case 'W':
        rc = const Color(0xFF2ECC71);
        rt = 'ف';
        break;
      case 'L':
        rc = Ms10Colors.liveRed;
        rt = 'خ';
        break;
      case 'D':
        rc = Ms10Colors.textMuted;
        rt = 'ت';
        break;
      default:
        rc = Ms10Colors.surface;
        rt = '';
    }
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isCurrent
            ? Ms10Colors.purple.withValues(alpha: 0.25)
            : Ms10Colors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: isCurrent
                ? Ms10Colors.cyan.withValues(alpha: 0.5)
                : const Color(0x14FFFFFF)),
      ),
      child: Row(children: [
        SizedBox(
          width: 40,
          child: Text(DateFormat('d/M').format(local),
              style: const TextStyle(
                  color: Ms10Colors.textMuted, fontSize: 11.5))),
        TeamLogo(url: g.opponentLogo, name: g.opponent, size: 20),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '${g.isHome ? 'ضد' : 'عند'} ${g.opponent}',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: Ms10Colors.textPrimary, fontSize: 12.5),
          ),
        ),
        if (g.state == 'post')
          Text('${g.scoreFor} - ${g.scoreAgainst}',
              style: const TextStyle(
                  color: Ms10Colors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5))
        else
          Text(DateFormat('HH:mm').format(local),
              style: const TextStyle(
                  color: Ms10Colors.kickoff,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
        if (rt.isNotEmpty) ...[
          const SizedBox(width: 6),
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: rc, shape: BoxShape.circle),
            child: Text(rt,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 11)),
          ),
        ],
      ]),
    );
  }

  Widget _infoRow(IconData icon, String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Icon(icon, color: Ms10Colors.cyan, size: 18),
        const SizedBox(width: 8),
        Text('$k: ', style: const TextStyle(color: Ms10Colors.textMuted)),
        Expanded(
            child: Text(v, style: const TextStyle(color: Ms10Colors.textPrimary))),
      ]),
    );
  }

  Widget _eventsCard(MatchDetail d) {
    return _card(
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const _SectionTitle('أحداث الماتش'),
        const SizedBox(height: 4),
        EventsTimeline(match: widget.match, events: d.events),
      ]),
    );
  }

  // ------------------------------------------------------------- lineups

  Widget _lineupsTab(FootyMatch m) {
    final d = _detail;
    return _tabBody(children: [
      if (_failed) const EmptyView(text: 'التشكيلة مش متاحة دلوقتي'),
      if (!_failed && d == null)
        const Padding(padding: EdgeInsets.all(40), child: LoadingView()),
      if (d != null) ...[
        _teamChips(
          home: m.homeAr,
          away: m.awayAr,
          selected: _lineupTeam,
          onPick: (i) => setState(() => _lineupTeam = i),
        ),
        const SizedBox(height: 10),
        _lineupBody(m, d),
      ],
    ]);
  }

  Widget _lineupBody(FootyMatch m, MatchDetail d) {
    final home = _lineupTeam == 0;
    final formation = home ? d.homeFormation : d.awayFormation;
    final lineup = home ? d.homeLineup : d.awayLineup;
    final teamName = home ? m.homeAr : m.awayAr;
    if (lineup.where((p) => p.starter).isEmpty) {
      return _card(Column(children: [
        const Icon(Icons.groups_outlined, color: Ms10Colors.textMuted, size: 34),
        const SizedBox(height: 8),
        Text(
            m.isPre
                ? 'تشكيلة $teamName بتتأكد قبل الماتش بحوالي ساعة'
                : 'تشكيلة $teamName مش متاحة',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Ms10Colors.textMuted)),
      ]));
    }
    final starters = lineup.where((p) => p.starter).toList();
    final bench = lineup.where((p) => !p.starter).toList();
    return Column(children: [
      _card(Column(children: [
        if (formation.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              gradient: Ms10Colors.gradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(formation,
                style: const TextStyle(
                    color: Ms10Colors.onGold, fontWeight: FontWeight.bold)),
          ),
        const SizedBox(height: 8),
        LineupPitch(players: starters, formation: formation, photos: _photos),
      ])),
      if (bench.isNotEmpty) ...[
        const SizedBox(height: 10),
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const _SectionTitle('البدلاء'),
          const SizedBox(height: 6),
          for (final p in bench)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                playerPortrait(_photos[p.name] ?? p.photo, p.name, 26,
                    h: 30, radius: 7),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(p.name,
                        style:
                            const TextStyle(color: Ms10Colors.textPrimary))),
                Text(
                    p.position == 'SUB'
                        ? p.number
                        : '${p.position} • ${p.number}',
                    style: const TextStyle(
                        color: Ms10Colors.textMuted, fontSize: 12)),
              ]),
            ),
        ])),
      ],
    ]);
  }

  // ------------------------------------------------------------- stats

  Widget _statsTab(FootyMatch m) {
    final d = _detail;
    return _tabBody(children: [
      if (_failed) const EmptyView(text: 'الإحصائيات مش متاحة دلوقتي'),
      if (!_failed && d == null)
        const Padding(padding: EdgeInsets.all(40), child: LoadingView()),
      if (d != null) ...[
        _outcomeCard(m, d),
        if (d.stats.isNotEmpty) ...[
          const SizedBox(height: 10),
          _matchStatsCard(d),
        ],
      ],
    ]);
  }

  Widget _outcomeCard(FootyMatch m, MatchDetail d) {
    final hs = OutcomeStats.fromGames(d.homeFormGames);
    final as_ = OutcomeStats.fromGames(d.awayFormGames);
    if (hs.games == 0 && as_.games == 0) {
      return _card(const Text('إحصائيات الفورما مش متاحة للماتش ده',
          style: TextStyle(color: Ms10Colors.textMuted)));
    }
    Widget row(String label, int hv, int hg, int av, int ag) {
      String fmt(int v, int g) =>
          g == 0 ? '-' : '$v (${((v / g) * 100).round()}%)';
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          SizedBox(
              width: 74,
              child: Text(fmt(hv, hg),
                  style: const TextStyle(color: Ms10Colors.textPrimary))),
          Expanded(
              child: Text(label,
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(color: Ms10Colors.textMuted, fontSize: 12.5))),
          SizedBox(
              width: 74,
              child: Text(fmt(av, ag),
                  textAlign: TextAlign.end,
                  style: const TextStyle(color: Ms10Colors.textPrimary))),
        ]),
      );
    }

    Widget avgRow(String label, double hv, double av) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          SizedBox(
              width: 74,
              child: Text(hv.toStringAsFixed(2),
                  style: const TextStyle(color: Ms10Colors.textPrimary))),
          Expanded(
              child: Text(label,
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(color: Ms10Colors.textMuted, fontSize: 12.5))),
          SizedBox(
              width: 74,
              child: Text(av.toStringAsFixed(2),
                  textAlign: TextAlign.end,
                  style: const TextStyle(color: Ms10Colors.textPrimary))),
        ]),
      );
    }

    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const _SectionTitle('إحصائيات النتائج'),
      const SizedBox(height: 4),
      Row(children: [
        SizedBox(
            width: 74,
            child: Text('آخر ${hs.games} مباريات',
                style: const TextStyle(
                    color: Ms10Colors.textMuted, fontSize: 11))),
        const Spacer(),
        SizedBox(
            width: 74,
            child: Text('آخر ${as_.games} مباريات',
                textAlign: TextAlign.end,
                style: const TextStyle(
                    color: Ms10Colors.textMuted, fontSize: 11))),
      ]),
      const Divider(color: Colors.white10),
      row('فاز الماتش', hs.wins, hs.games, as_.wins, as_.games),
      row('الاتنين سجّلوا', hs.btts, hs.games, as_.btts, as_.games),
      row('أكتر من 2.5 جون', hs.over25, hs.games, as_.over25, as_.games),
      row('فاز أو تعادل', hs.winOrDraw, hs.games, as_.winOrDraw, as_.games),
      row('شباك نضيفة', hs.cleanSheets, hs.games, as_.cleanSheets, as_.games),
      const Divider(color: Colors.white10),
      const _SectionTitle('متوسط الأهداف'),
      avgRow('سجّل', hs.goalsForAvg, as_.goalsForAvg),
      avgRow('استقبل', hs.goalsAgainstAvg, as_.goalsAgainstAvg),
    ]));
  }

  Widget _matchStatsCard(MatchDetail d) {
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const _SectionTitle('إحصائيات الماتش'),
      const SizedBox(height: 6),
      for (final s in d.stats)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            SizedBox(
                width: 48,
                child: Text(s.homeVal,
                    style: const TextStyle(
                        color: Ms10Colors.textPrimary,
                        fontWeight: FontWeight.bold))),
            Expanded(
                child: Text(s.labelAr,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Ms10Colors.textMuted, fontSize: 12.5))),
            SizedBox(
                width: 48,
                child: Text(s.awayVal,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                        color: Ms10Colors.textPrimary,
                        fontWeight: FontWeight.bold))),
          ]),
        ),
    ]));
  }

  // ------------------------------------------------------------- h2h

  Widget _h2hTab(FootyMatch m) {
    final d = _detail;
    return _tabBody(children: [
      if (_failed) const EmptyView(text: 'المواجهات مش متاحة دلوقتي'),
      if (!_failed && d == null)
        const Padding(padding: EdgeInsets.all(40), child: LoadingView()),
      if (d != null) ...[
        if ((_h2hScorers ?? []).isNotEmpty) ...[
          _topScorersCard(_h2hScorers!),
          const SizedBox(height: 10),
        ],
        _teamChips3(
          all: 'الكل',
          home: m.homeAr,
          away: m.awayAr,
          selected: _h2hFilter,
          onPick: (i) => setState(() => _h2hFilter = i),
        ),
        const SizedBox(height: 10),
        if (_h2hFilter == 0) _h2hList(d),
        if (_h2hFilter == 1) _formList(m, d.homeFormGames, true),
        if (_h2hFilter == 2) _formList(m, d.awayFormGames, false),
      ],
    ]);
  }

  Widget _keyPlayersCard(FootyMatch m) {
    final home = _homeKey;
    final away = _awayKey;
    Widget side(KeyPlayer? p, String teamAr) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: Ms10Colors.cardRaised,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Ms10Colors.borderStrong),
        ),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: Ms10Colors.gradient,
            ),
            child: playerPhoto(p?.photo ?? '', p?.name ?? teamAr, 40),
          ),
          const SizedBox(height: 8),
          Text(p?.name ?? teamAr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Ms10Colors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5)),
          const SizedBox(height: 1),
          Text(teamAr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Ms10Colors.textFaint,
                  fontSize: 10,
                  fontWeight: FontWeight.w600)),
        ]),
      );
    }

    return _card(
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const _SectionTitle('هدافين الفرقين'),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: side(home, m.homeAr)),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(children: [
              _midStat('أهداف', '${home?.goals ?? 0}', '${away?.goals ?? 0}'),
              _midStat(
                  'أسيست', '${home?.assists ?? 0}', '${away?.assists ?? 0}'),
              _midStat(
                  'مباريات', '${home?.apps ?? 0}', '${away?.apps ?? 0}'),
            ]),
          ),
          Expanded(child: side(away, m.awayAr)),
        ]),
        const SizedBox(height: 8),
        const Center(
          child: Text('إحصائيات الموسم في الدوري',
              style: TextStyle(color: Ms10Colors.textFaint, fontSize: 10.5)),
        ),
      ]),
    );
  }

  Widget _midStat(String label, String hv, String av) {
    Widget v(String t) => SizedBox(
        width: 22,
        child: Text(t,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: Ms10Colors.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 13.5)));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: SizedBox(
        width: 88,
        child: Row(children: [
          v(hv),
          Expanded(
              child: Text(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Ms10Colors.textFaint,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600))),
          v(av),
        ]),
      ),
    );
  }

  Widget _top3H2HCard() {
    final top = _h2hScorers!.take(3).toList();
    return _card(
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const _SectionTitle('أفضل 3 هدافين في مواجهاتهم'),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < top.length; i++)
            Expanded(
              child: Column(children: [
                Stack(clipBehavior: Clip.none, children: [
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: i == 0
                          ? const LinearGradient(
                              colors: [Color(0xFFFFE29A), Color(0xFFD9A420)],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter)
                          : Ms10Colors.gradient,
                      boxShadow: i == 0
                          ? Ms10Colors.glow(Ms10Colors.gold, alpha: 0.4)
                          : null,
                    ),
                    child: playerPhoto(_photos[top[i].name] ?? top[i].photo,
                        top[i].name, i == 0 ? 42 : 34),
                  ),
                  PositionedDirectional(
                    bottom: -3,
                    start: -3,
                    child: Container(
                      width: 18,
                      height: 18,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == 0
                            ? Ms10Colors.gold
                            : Ms10Colors.cardRaised,
                        border:
                            Border.all(color: Ms10Colors.bg, width: 1.5),
                      ),
                      child: Text('${i + 1}',
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: i == 0
                                  ? const Color(0xFF3A2A00)
                                  : Ms10Colors.textMuted)),
                    ),
                  ),
                ]),
                const SizedBox(height: 9),
                Text(top[i].name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Ms10Colors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12)),
                Text(teamNameAr(top[i].team),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Ms10Colors.textFaint,
                        fontSize: 10,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 5),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: Ms10Colors.gold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: Ms10Colors.gold.withValues(alpha: 0.45)),
                  ),
                  child: Text('${top[i].goals} جون',
                      style: const TextStyle(
                          color: Ms10Colors.gold,
                          fontWeight: FontWeight.w800,
                          fontSize: 11)),
                ),
              ]),
            ),
        ]),
      ]),
    );
  }

  Widget _topScorersCard(List<H2HScorer> scorers) {
    final top = scorers.take(3).toList();
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const _SectionTitle('هداف مواجهات الفرقتين'),
      const SizedBox(height: 8),
      for (var i = 0; i < top.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: i == 0 ? Ms10Colors.gradient : null,
                color: i == 0 ? null : Ms10Colors.surface,
              ),
              child: Text('${i + 1}',
                  style: const TextStyle(
                      color: Ms10Colors.onGold, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Text(top[i].name,
                    style: const TextStyle(color: Ms10Colors.textPrimary))),
            Text('${top[i].goals} جون',
                style: const TextStyle(
                    color: Ms10Colors.gold, fontWeight: FontWeight.bold)),
          ]),
        ),
    ]));
  }

  Widget _h2hList(MatchDetail d) {
    if (d.h2hGames.isEmpty) {
      return _card(const Text('مفيش مواجهات سابقة مسجلة بينهم',
          style: TextStyle(color: Ms10Colors.textMuted)));
    }
    return _card(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('آخر المواجهات المباشرة'),
        const SizedBox(height: 6),
        for (final g in d.h2hGames) _h2hRow(g),
      ],
    ));
  }

  Widget _h2hRow(H2HGame g) {
    final date =
        g.date == null ? '' : DateFormat('d/M/yy').format(g.date!.toLocal());
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(date,
              style:
                  const TextStyle(color: Ms10Colors.textMuted, fontSize: 11)),
          const SizedBox(width: 8),
          if (g.leagueAr.isNotEmpty)
            Expanded(
                child: Text(g.leagueAr,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Ms10Colors.textMuted, fontSize: 11))),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          Expanded(
              child: Text(g.homeTeam,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Ms10Colors.textPrimary))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text('${g.homeScore} - ${g.awayScore}',
                style: const TextStyle(
                    color: Ms10Colors.cyan, fontWeight: FontWeight.bold)),
          ),
          Expanded(
              child: Text(g.awayTeam,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Ms10Colors.textPrimary))),
        ]),
        const Divider(color: Colors.white10, height: 14),
      ]),
    );
  }

  Widget _formList(FootyMatch m, List<FormGame> games, bool home) {
    if (games.isEmpty) {
      return _card(Text(
          'آخر مباريات ${home ? m.homeAr : m.awayAr} مش متاحة',
          style: const TextStyle(color: Ms10Colors.textMuted)));
    }
    return _card(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle('آخر مباريات ${home ? m.homeAr : m.awayAr}'),
        const SizedBox(height: 6),
        for (final g in games) _formRow(g),
      ],
    ));
  }

  Widget _formRow(FormGame g) {
    final badgeColor = g.result == 'W'
        ? const Color(0xFF2ECC71)
        : g.result == 'L'
            ? Ms10Colors.liveRed
            : Ms10Colors.textMuted;
    final badgeText =
        g.result == 'W' ? 'ف' : g.result == 'L' ? 'خ' : 'ت';
    final date =
        g.date == null ? '' : DateFormat('d/M/yy').format(g.date!.toLocal());
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(date,
              style:
                  const TextStyle(color: Ms10Colors.textMuted, fontSize: 11)),
          const SizedBox(width: 8),
          if (g.competition.isNotEmpty)
            Expanded(
                child: Text(g.competition,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Ms10Colors.textMuted, fontSize: 11))),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          TeamLogo(url: g.opponentLogo, name: g.opponent, size: 22),
          const SizedBox(width: 8),
          Expanded(
              child: Text(
                  g.atHome ? 'ضد ${g.opponent}' : 'أمام ${g.opponent} (خارج ملعبه)',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Ms10Colors.textPrimary))),
          Text('${g.scoreFor} - ${g.scoreAgainst}',
              style: const TextStyle(
                  color: Ms10Colors.textPrimary,
                  fontWeight: FontWeight.bold)),
          const SizedBox(width: 8),
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: badgeColor, borderRadius: BorderRadius.circular(6)),
            child: Text(badgeText,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold)),
          ),
        ]),
        const Divider(color: Colors.white10, height: 14),
      ]),
    );
  }

  // ------------------------------------------------------------- standings

  Widget _standingsTab(FootyMatch m) {
    final t = _table;
    return _tabBody(children: [
      if (t == null)
        const Padding(padding: EdgeInsets.all(40), child: LoadingView())
      else if (t.isEmpty)
        const EmptyView(text: 'جدول الترتيب مش متاح للبطولة دي')
      else
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _SectionTitle('ترتيب ${m.leagueAr}'),
          const SizedBox(height: 8),
          _tableHeader(),
          for (final r in t) _tableRow(r, m),
        ])),
    ]);
  }

  Widget _tableHeader() {
    const st = TextStyle(color: Ms10Colors.textMuted, fontSize: 11);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        const SizedBox(width: 22, child: Text('#', style: st)),
        const SizedBox(width: 8),
        const Expanded(child: Text('الفريق', style: st)),
        _tcol('لعب', st),
        _tcol('س:ع', st, w: 52),
        _tcol('+/-', st),
        _tcol('نقاط', st),
      ]),
    );
  }

  Widget _tcol(String s, TextStyle st, {double w = 40}) => SizedBox(
      width: w,
      child: Text(s, textAlign: TextAlign.center, style: st));

  bool _isMatchTeam(StandingRow r, FootyMatch m) {
    bool eq(String a, String b) =>
        a.trim().toLowerCase() == b.trim().toLowerCase();
    return eq(r.team, m.home) ||
        eq(r.team, m.away) ||
        (r.teamAr.isNotEmpty && (eq(r.teamAr, m.homeAr) || eq(r.teamAr, m.awayAr)));
  }

  Widget _tableRow(StandingRow r, FootyMatch m) {
    final hi = _isMatchTeam(r, m);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: hi ? Ms10Colors.gold.withValues(alpha: 0.10) : Colors.transparent,
        border: hi
            ? Border.all(color: Ms10Colors.gold.withValues(alpha: 0.30))
            : null,
      ),
      child: Row(children: [
        SizedBox(
            width: 22,
            child: Text('${r.pos}',
                style: TextStyle(
                    color: hi
                        ? Ms10Colors.textPrimary
                        : (r.pos <= 4 ? Ms10Colors.cyan : Ms10Colors.textPrimary),
                    fontSize: 12,
                    fontWeight: r.pos <= 4
                        ? FontWeight.w800
                        : FontWeight.normal))),
        TeamLogo(url: r.logo, name: r.team, size: 20),
        const SizedBox(width: 4),
        Expanded(
            child: Text(r.teamAr.isNotEmpty ? r.teamAr : r.team,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Ms10Colors.textPrimary, fontSize: 12))),
        _tcell('${r.played}'),
        _tcell('${r.gf}:${r.ga}', w: 52),
        _tcell(r.diff),
        _tcell('${r.points}', bold: true, color: Ms10Colors.gold),
      ]),
    );
  }

  Widget _tcell(String s, {bool bold = false, double w = 40, Color? color}) =>
      SizedBox(
      width: w,
      child: Text(s,
          textAlign: TextAlign.center,
          style: TextStyle(
              color: color ?? Ms10Colors.textPrimary,
              fontSize: 12,
              fontWeight: bold ? FontWeight.w800 : FontWeight.normal)));

  // ------------------------------------------------------------- shared

  Widget _tabBody({required List<Widget> children}) {
    return RefreshIndicator(
      onRefresh: () async {
        await _load();
        await _loadTable();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
        children: children,
      ),
    );
  }

  Widget _card(Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: Ms10Colors.cardDeco(radius: 16),
      child: child,
    );
  }

  Widget _cardHeader(String title, {VoidCallback? onSeeAll}) {
    return Row(children: [
      _SectionTitle(title),
      const Spacer(),
      if (onSeeAll != null)
        GestureDetector(
          onTap: onSeeAll,
          child: const Text('عرض الكل',
              style: TextStyle(
                  color: Ms10Colors.cyan,
                  fontSize: 12,
                  fontWeight: FontWeight.bold)),
        ),
    ]);
  }

  Widget _teamChips(
      {required String home,
      required String away,
      required int selected,
      required ValueChanged<int> onPick}) {
    return Row(children: [
      Expanded(child: _chip(home, selected == 0, () => onPick(0))),
      const SizedBox(width: 8),
      Expanded(child: _chip(away, selected == 1, () => onPick(1))),
    ]);
  }

  Widget _teamChips3(
      {required String all,
      required String home,
      required String away,
      required int selected,
      required ValueChanged<int> onPick}) {
    return Row(children: [
      Expanded(child: _chip(all, selected == 0, () => onPick(0))),
      const SizedBox(width: 8),
      Expanded(child: _chip(home, selected == 1, () => onPick(1))),
      const SizedBox(width: 8),
      Expanded(child: _chip(away, selected == 2, () => onPick(2))),
    ]);
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: selected ? Ms10Colors.gradient : null,
          color: selected ? null : Ms10Colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white10),
        ),
        child: Text(label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: selected ? Ms10Colors.onGold : Ms10Colors.textMuted,
                fontWeight: FontWeight.bold,
                fontSize: 12.5)),
      ),
    );
  }

}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);
  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(
          color: Ms10Colors.textPrimary,
          fontWeight: FontWeight.bold,
          fontSize: 15));
}

/// Player names come from two feeds, so compare them without punctuation,
/// accents or case before deciding they are different people.
String _normPlayer(String s) {
  // Accents differ between the two feeds ("Rubén García" vs "Ruben García"),
  // so fold them before comparing. Nothing else is changed: a name either
  // matches or the player gets a monogram.
  const fold = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', 'ø': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ñ': 'n', 'ç': 'c', 'ý': 'y', 'ÿ': 'y', 'æ': 'ae', 'œ': 'oe', 'ß': 'ss'
  };
  final buf = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    buf.write(fold[ch] ?? ch);
  }
  final cleaned =
      buf.toString().replaceAll(RegExp(r"[^a-z0-9\u0600-\u06FF ]"), ' ');
  return cleaned
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .join(' ');
}

/// Football pitch with starters placed by formation (365-style).
class LineupPitch extends StatelessWidget {
  final List<LineupPlayer> players; // starters only
  final String formation; // e.g. "4-3-3"
  final Map<String, String> photos; // name -> TheSportsDB photo URL
  const LineupPitch(
      {super.key,
      required this.players,
      required this.formation,
      this.photos = const {}});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 0.72,
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth, h = c.maxHeight;
        final rows = _rows();
        final chips = <Widget>[];
        for (var ri = 0; ri < rows.length; ri++) {
          final row = rows[ri];
          // GK (row 0) at bottom, attackers at top
          final y = h * (0.92 - 0.82 * (ri / math.max(1, rows.length - 1)));
          for (var pi = 0; pi < row.length; pi++) {
            final x = w * ((pi + 1) / (row.length + 1));
            chips.add(Positioned(
              left: x - 38,
              top: y - 30,
              width: 76,
              child: _playerChip(row[pi]),
            ));
          }
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(children: [
            CustomPaint(size: Size(w, h), painter: _PitchPainter()),
            ...chips,
          ]),
        );
      }),
    );
  }

  /// Rows from GK (index 0) to attack. The provider's own role label decides
  /// which line a starter belongs to (AM-L / LM / CD-R ...), because
  /// formationPlace numbers the slots, they are not laid out row by row - the
  /// 4-2-3-1 chunking below put a centre back in the striker's row. Formation
  /// counts are only the fallback for a fixture whose roles say nothing.
  List<List<LineupPlayer>> _rows() {
    if (players.isEmpty) return const [];
    final byKind = <int, List<LineupPlayer>>{};
    for (final p in players) {
      byKind.putIfAbsent(_kindOf(p.position), () => []).add(p);
    }
    final gk = byKind[0] ?? const <LineupPlayer>[];
    final roleRows = [1, 2, 3, 4]
        .map((k) => byKind[k] ?? const <LineupPlayer>[])
        .where((r) => r.isNotEmpty)
        .map(_sortRow)
        .toList();
    final counted = roleRows.fold<int>(0, (a, r) => a + r.length);
    var parts = formation
        .split('-')
        .map((e) => int.tryParse(e.trim()) ?? 0)
        .where((e) => e > 0)
        .toList();
    // The role rows are only trusted when they add up to the formation the
    // provider printed. A fixture whose roles are all plain "D"/"M" would
    // otherwise show a 4-5-1 shape for a 4-2-3-1, so those fall through to
    // the formation counts in the provider's own row order.
    // Role rows are used only when they give exactly as many lines as the
    // provider printed. A fixture whose roles are all plain "D"/"M" cannot be
    // split into a 4-2-3-1 from them, so it falls through to the counts.
    final shapeOk = parts.isEmpty || roleRows.length == parts.length;
    if (gk.length == 1 && counted == players.length - 1 && shapeOk) {
      return [[gk.first], ...roleRows];
    }

    // Fallback: the formation string, in the provider's own row order.
    if (parts.isEmpty) {
      int countOf(String prefix) => players
          .where((p) => p.position.toUpperCase().startsWith(prefix))
          .length;
      final d = countOf('D'), m_ = countOf('M'), f = countOf('F');
      parts = [d, m_, f].where((e) => e > 0).toList();
    }
    final rows = <List<LineupPlayer>>[
      [players.first]
    ];
    var idx = 1;
    for (final n in parts) {
      if (idx >= players.length) break;
      final take = math.min(n, players.length - idx);
      rows.add(_sortRow(players.sublist(idx, idx + take)));
      idx += take;
    }
    if (idx < players.length) rows.add(_sortRow(players.sublist(idx)));
    return rows;
  }

  /// 0 keeper, 1 defence, 2 midfield, 3 attacking midfield, 4 forward.
  static int _kindOf(String role) {
    final r = role.toUpperCase().trim();
    if (r.startsWith('G')) return 0;
    if (r.startsWith('AM')) return 3;
    if (r == 'F' || r == 'CF' || r.startsWith('ST') || r.startsWith('FW')) return 4;
    if (r.startsWith('CD') ||
        r == 'D' ||
        r == 'SW' ||
        r == 'LB' ||
        r == 'RB' ||
        r == 'LWB' ||
        r == 'RWB') {
      return 1;
    }
    if (r.contains('M')) return 2;
    return 2;
  }

  /// Left to right by the role label, keeping the provider's order otherwise.
  static List<LineupPlayer> _sortRow(List<LineupPlayer> row) {
    final keyed = <MapEntry<int, LineupPlayer>>[
      for (var j = 0; j < row.length; j++) MapEntry(j, row[j])
    ];
    keyed.sort((a, b) {
      final c = _sideOf(a.value.position).compareTo(_sideOf(b.value.position));
      return c != 0 ? c : a.key.compareTo(b.key);
    });
    return keyed.map((e) => e.value).toList();
  }

  /// 0 = left, 1 = centre or unknown, 2 = right, from the role label.
  static double _sideOf(String role) {
    final r = role.toUpperCase();
    if (r.endsWith('-L') || r == 'LB' || r == 'LW' || r == 'LWB') return 0;
    // A centre back on the right sits inside the right back, not outside him.
    if (r == 'CD-R' || r == 'CB-R') return 1.4;
    if (r == 'CD-L' || r == 'CB-L') return 0.6;
    if (r.endsWith('-R') || r == 'RB' || r == 'RW' || r == 'RWB') return 2;
    return 1;
  }

  Widget _playerChip(LineupPlayer p) {
    // The name sits straight on the pitch, no plate behind it. The surname
    // alone is what fits at phone width; when two players in the XI share one
    // (the Williams brothers at Athletic, say) it falls back to F. Surname.
    final parts = p.name.trim().split(RegExp(r'\s+'));
    // "Vinícius Júnior" must not be drawn as just "Júnior": a generational
    // suffix is not a surname.
    var surname = parts.last;
    final low = surname.toLowerCase();
    if (parts.length > 1 &&
        (low == 'junior' ||
            low == 'júnior' ||
            low == 'jr' ||
            low == 'filho' ||
            low == 'neto')) {
      surname = '${parts[parts.length - 2]} Jr.';
    }
    final shared = players
            .where((q) =>
                q.name.trim().split(RegExp(r'\s+')).last.toLowerCase() ==
                surname.toLowerCase())
            .length >
        1;
    final short = (shared && parts.length > 1)
        ? '${parts.first.characters.first}. $surname'
        : surname;
    final url = photos[p.name] ?? p.photo;
    // Walid: the marker is the player's own photo, not a face inside a circle.
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Stack(clipBehavior: Clip.none, children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x99000000),
                  blurRadius: 5,
                  offset: Offset(0, 1)),
            ],
          ),
          child: playerPortrait(url, p.name, 34, h: 38, radius: 9),
        ),
        // The shirt number stays, but small and out of the way of the face.
        if (p.number.isNotEmpty)
          Positioned(
            left: -4,
            top: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xE60A0906),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                    color: Ms10Colors.gold.withValues(alpha: 0.7), width: 0.8),
              ),
              child: Text(p.number,
                  style: const TextStyle(
                      color: Ms10Colors.gold,
                      fontWeight: FontWeight.w800,
                      fontSize: 8,
                      height: 1.2)),
            ),
          ),
      ]),
      const SizedBox(height: 3),
      // No pill, no plate: a tight, light name with a soft shadow is enough
      // to read on the green without a dark block behind it.
      Text(short,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
            height: 1.15,
            shadows: [
              Shadow(
                  color: Color(0xF2000000),
                  blurRadius: 4,
                  offset: Offset(0, 1)),
              Shadow(color: Color(0x8C000000), blurRadius: 9),
            ],
          )),
    ]);
  }
}

class _PitchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF123B24), Color(0xFF0E2E1C)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bg);

    // mowing stripes
    final stripe = Paint()..color = Colors.white.withOpacity(0.03);
    for (var i = 0; i < 6; i++) {
      if (i.isEven) {
        canvas.drawRect(
            Rect.fromLTWH(0, size.height * i / 6, size.width, size.height / 6),
            stripe);
      }
    }

    final line = Paint()
      ..color = Colors.white.withOpacity(0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final inset = size.width * 0.045;
    canvas.drawRect(
        Rect.fromLTWH(
            inset, inset, size.width - inset * 2, size.height - inset * 2),
        line);
    canvas.drawLine(Offset(inset, size.height / 2),
        Offset(size.width - inset, size.height / 2), line);
    canvas.drawCircle(
        Offset(size.width / 2, size.height / 2), size.width * 0.13, line);
    // penalty boxes
    final bw = size.width * 0.5, bh = size.height * 0.12;
    canvas.drawRect(
        Rect.fromLTWH((size.width - bw) / 2, inset, bw, bh), line);
    canvas.drawRect(
        Rect.fromLTWH((size.width - bw) / 2, size.height - inset - bh, bw, bh),
        line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------- timeline
// FotMob-style central vertical timeline: home events on the right (RTL
// first side), away on the left, minute pill centered on the line. Goals
// carry ball + assist + running scoreline, subs green-up/red-down arrows,
// cards colored rectangles, period markers as pills on the line.
class _TimelineItem {
  final MatchEvent event;
  final String scoreAfter; // 'home - away' at this point, '' for cards/subs
  final bool isHome;
  final bool isPeriod;
  const _TimelineItem(this.event, this.scoreAfter, this.isHome, this.isPeriod);
}

class EventsTimeline extends StatelessWidget {
  final FootyMatch match;
  final List<MatchEvent> events; // stored newest-first
  const EventsTimeline({super.key, required this.match, required this.events});

  List<_TimelineItem> _items() {
    final out = <_TimelineItem>[];
    var hs = 0, as = 0;
    final chrono = events.reversed.toList();
    for (final e in chrono) {
      final isGoal = e.type == 'goal' || (e.type == 'penalty' && e.scoring);
      final isPeriod = e.type == 'whistle' &&
          (e.typeEn == 'نهاية الشوط الأول' || e.typeEn == 'نهاية الماتش');
      final isShow = isGoal ||
          e.type == 'yellow' ||
          e.type == 'red' ||
          e.type == 'sub' ||
          (e.type == 'penalty' && !e.scoring);
      if (!isShow && !isPeriod) continue;
      final isHome = e.team == match.away
          ? false
          : (e.team == match.home || e.team.isEmpty);
      if (isPeriod && out.isNotEmpty && out.last.isPeriod) continue;
      if (isGoal) {
        if (isHome) {
          hs++;
        } else {
          as++;
        }
      }
      out.add(_TimelineItem(
          e, isGoal || isPeriod ? '$hs - $as' : '', isHome, isPeriod));
    }
    return out.reversed.toList(); // newest on top, like the reference
  }

  @override
  Widget build(BuildContext context) {
    final items = _items();
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('لسه مفيش أحداث مهمة في الماتش',
            style: TextStyle(color: Ms10Colors.textMuted)),
      );
    }
    return Column(children: [
      for (final it in items) it.isPeriod ? _periodRow(it) : _eventRow(it),
    ]);
  }

  Widget _line({Color color = const Color(0x1AFFFFFF)}) =>
      Container(width: 1.5, color: color);

  Widget _minutePill(_TimelineItem it) {
    final isGoal = it.event.type == 'goal' ||
        (it.event.type == 'penalty' && it.event.scoring);
    return Container(
      constraints: const BoxConstraints(minWidth: 38),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Ms10Colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isGoal ? Ms10Colors.gold : const Color(0x33FFFFFF),
            width: isGoal ? 1.4 : 1),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Text(it.event.minute,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
                color: isGoal ? Ms10Colors.gold : Ms10Colors.cyan,
                fontWeight: FontWeight.bold,
                fontSize: 12)),
      ),
    );
  }

  Widget _eventRow(_TimelineItem it) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // right side (first in RTL) = home
          Expanded(
            child: it.isHome
                ? _eventContent(it, homeSide: true)
                : const SizedBox(),
          ),
          SizedBox(
            width: 46,
            child: Stack(children: [
              Positioned.fill(child: Center(child: _line())),
              Align(
                  alignment: Alignment.center,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: _minutePill(it),
                  )),
            ]),
          ),
          Expanded(
            child: it.isHome
                ? const SizedBox()
                : _eventContent(it, homeSide: false),
          ),
        ],
      ),
    );
  }

  Widget _eventContent(_TimelineItem it, {required bool homeSide}) {
    final e = it.event;
    // icon sits toward the center line: in RTL that is the last child on the
    // home (right) side and the first child on the away (left) side.
    final align =
        homeSide ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    switch (e.type) {
      case 'goal':
      case 'penalty':
        final icon = Icon(Icons.sports_soccer,
            size: 16, color: e.scoring ? Ms10Colors.gold : Ms10Colors.textMuted);
        final name = Text(
          e.player.isNotEmpty ? e.player : 'هدف',
          textAlign: homeSide ? TextAlign.left : TextAlign.right,
          style: const TextStyle(
              color: Ms10Colors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 13.5),
        );
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(crossAxisAlignment: align, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (!homeSide) ...[icon, const SizedBox(width: 6)],
              Flexible(child: name),
              if (homeSide) ...[const SizedBox(width: 6), icon],
            ]),
            if (e.player2.isNotEmpty)
              Text('أسيست: ${e.player2}',
                  style: const TextStyle(
                      color: Ms10Colors.textMuted, fontSize: 11.5)),
            if (it.scoreAfter.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 3),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Ms10Colors.gold.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: Ms10Colors.gold.withValues(alpha: 0.45)),
                ),
                child: Text(it.scoreAfter,
                    style: const TextStyle(
                        color: Ms10Colors.gold,
                        fontWeight: FontWeight.bold,
                        fontSize: 11.5)),
              ),
            if (!e.scoring && e.type == 'penalty')
              const Text('ضربة جزاء ضائعة',
                  style: TextStyle(color: Ms10Colors.textMuted, fontSize: 11.5)),
          ]),
        );
      case 'sub':
        Widget line(String player, IconData icon, Color color, bool bold) {
          final ic = Icon(icon, size: 15, color: color);
          final tx = Flexible(
            child: Text(player,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: color,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 12.5)),
          );
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 1.5),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (!homeSide) ...[ic, const SizedBox(width: 5)],
              tx,
              if (homeSide) ...[const SizedBox(width: 5), ic],
            ]),
          );
        }

        final inName = e.player.isNotEmpty ? e.player : 'لاعب داخل';
        final outName = e.player2.isNotEmpty ? e.player2 : 'لاعب خارج';
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(crossAxisAlignment: align, children: [
            line(inName, Icons.arrow_upward, const Color(0xFF2ECC71), true),
            line(outName, Icons.arrow_downward, Ms10Colors.liveRed, false),
          ]),
        );
      default: // yellow / red
        final color = e.type == 'red'
            ? Ms10Colors.liveRed
            : const Color(0xFFFFD54F);
        final icon = Container(
          width: 12,
          height: 16,
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(2.5)),
        );
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(crossAxisAlignment: align, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (!homeSide) ...[icon, const SizedBox(width: 6)],
              Flexible(
                child: Text(e.player.isNotEmpty ? e.player : e.typeEn,
                    style: const TextStyle(
                        color: Ms10Colors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
              ),
              if (homeSide) ...[const SizedBox(width: 6), icon],
            ]),
          ]),
        );
    }
  }

  Widget _periodRow(_TimelineItem it) {
    final label = it.event.typeEn;
    return SizedBox(
      height: 44,
      child: Stack(children: [
        Positioned.fill(child: Center(child: _line())),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: Ms10Colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x3300E5FF)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label,
                  style: const TextStyle(
                      color: Ms10Colors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 12)),
              if (it.scoreAfter.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(
                    gradient: Ms10Colors.gradient,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(it.scoreAfter,
                      style: const TextStyle(
                          color: Ms10Colors.onGold,
                          fontWeight: FontWeight.bold,
                          fontSize: 11)),
                ),
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}

// Photo with gradient ring + monogram fallback (no broken images).
/// A player's photo as the provider serves it: the portrait itself, cut to a
/// rounded rectangle - never a face inside a circle. With no photo it shows a
/// neutral silhouette, which does not pretend to be a photo.
Widget playerPortrait(String url, String name, double w,
    {double? h, double radius = 8}) {
  final height = h ?? w * 1.15;
  final target = proxiedImageUrl(url);
  Widget placeholder() => Container(
        width: w,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0x4D000000),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: const Color(0x33FFFFFF)),
        ),
        child: Icon(Icons.person_outline,
            size: w * 0.6, color: const Color(0x99FFFFFF)),
      );
  if (target.isEmpty) return placeholder();
  return SizedBox(
    width: w,
    height: height,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(target,
          width: w,
          height: height,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          errorBuilder: (_, __, ___) => placeholder()),
    ),
  );
}

Widget playerPhoto(String url, String name, double r, {bool ring = true}) {
  url = proxiedImageUrl(url);
  final words = name.trim().split(RegExp(r'\s+'));
  final initials = words
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => w.characters.first.toUpperCase())
      .join();
  final monogram = Container(
    decoration: const BoxDecoration(
        shape: BoxShape.circle, gradient: Ms10Colors.gradient),
    alignment: Alignment.center,
    child: Text(initials.isEmpty ? '؟' : initials,
        style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: r * 0.7)),
  );
  // The monogram sits behind the photo rather than only in errorBuilder:
  // TheSportsDB sometimes answers with an image that loads but carries nothing,
  // which left an empty disc on the key-player card (Mbappe drew nothing while
  // Rodrygo drew an "R" on the same screen). With the initials underneath, a
  // photo covers them and an empty photo shows them.
  final img = url.isEmpty
      ? monogram
      : Stack(
          alignment: Alignment.center,
          children: [
            monogram,
            ClipOval(
              child: Image.network(url,
                  width: r * 2,
                  height: r * 2,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            ),
          ],
        );
  return Container(
    width: r * 2 + 5,
    height: r * 2 + 5,
    padding: const EdgeInsets.all(2.5),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: ring ? Ms10Colors.gradient : null,
      border: ring ? null : Border.all(color: const Color(0x33FFFFFF)),
    ),
    child: ClipOval(child: img),
  );
}

/// Routes image URLs through the server proxy when the host sends no CORS
/// headers (TheSportsDB) - Flutter web fetches image bytes with CORS, so
/// those fail without the proxy. ESPN CDN sends ACAO:*, loads directly.
String proxiedImageUrl(String url) {
  // TheSportsDB and koraplus send no CORS headers, so Flutter web cannot fetch
  // their bytes directly. Anything else (ESPN, 365 through our own route) is
  // either CORS-open or already proxied.
  // A URL that already points at our own server (the Egyptian data is proxied
  // when it is parsed) must never be wrapped a second time: /api/img refuses a
  // nested /api/img and answers 400, which is what blanked every Egyptian crest
  // and every koraplus player photo.
  if (url.startsWith(kServerBase)) return url;
  if (url.contains('thesportsdb.com') || url.contains('koraplus.com')) {
    return '$kServerBase/api/img?u=${Uri.encodeComponent(url)}';
  }
  return url;
}
