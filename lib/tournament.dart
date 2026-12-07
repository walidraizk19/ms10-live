import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'club_page.dart';
import 'models.dart';
import 'widgets.dart';
import 'theme.dart';

/// Tournament page: matches by date, standings, and Arabic news for one league.
/// Nothing from the source for this competition right now, said plainly and
/// with nothing invented: no dates, no teams, no table we do not have.
Widget noDataView() => Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('مفيش بيانات للبطولة دي دلوقتي',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Ms10Colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text('المصدر مش ناقل مباريات ولا ترتيب للبطولة دي حاليًا.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Ms10Colors.textMuted, fontSize: 12.5, height: 1.4)),
          ],
        ),
      ),
    );

class TournamentPage extends StatefulWidget {
  final LeagueDef league;
  const TournamentPage({super.key, required this.league});

  @override
  State<TournamentPage> createState() => _TournamentPageState();
}

class _TournamentPageState extends State<TournamentPage> {
  int _section = 0; // 0 matches, 1 standings, 2 news

  @override
  Widget build(BuildContext context) {
    final l = widget.league;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TeamLogo(url: l.logoUrl, name: l.nameAr, size: 26),
            const SizedBox(width: 8),
            Flexible(
                child:
                    Text(l.nameAr, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
      // The Club World Cup has no current data at the source: the page keeps
      // its crest and title and says what is missing, so an empty screen cannot
      // be read as a broken one. Take this out when it kicks off.
      body: l.slug == 'fifa.cwc'
          ? noDataView()
          : Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: widget.league.viaEgyptApi
                  ? [
                      _seg('مباشر', 0),
                      _seg('الأخبار', 1),
                    ]
                  : widget.league.sport == 'basketball'
                      ? [
                          _seg('المباريات', 0),
                          _seg('الترتيب', 1),
                        ]
                      : [
                          _seg('المباريات', 0),
                          _seg('الترتيب', 1),
                          _seg('الأخبار', 2),
                        ],
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _seg(String t, int i) {
    final sel = _section == i;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        label: Text(t),
        selected: sel,
        onSelected: (_) => setState(() => _section = i),
        selectedColor: Ms10Colors.purple,
        backgroundColor: Ms10Colors.card,
        labelStyle:
            TextStyle(
                color: sel ? Ms10Colors.onGold : Ms10Colors.textMuted),
        side: BorderSide.none,
      ),
    );
  }

  Widget _body() {
    if (widget.league.viaEgyptApi) {
      return _section == 1
          ? TournamentNews(league: widget.league)
          : const EgyptLiveSection();
    }
    if (widget.league.sport == 'basketball') {
      return _section == 1
          ? BasketballStandingsSection(slug: widget.league.slug)
          : TournamentMatches(league: widget.league);
    }
    switch (_section) {
      case 1:
        return TournamentStandings(league: widget.league);
      case 2:
        return TournamentNews(league: widget.league);
      default:
        return TournamentMatches(league: widget.league);
    }
  }
}

class TournamentMatches extends StatefulWidget {
  final LeagueDef league;
  const TournamentMatches({super.key, required this.league});
  @override
  State<TournamentMatches> createState() => _TournamentMatchesState();
}

class _TournamentMatchesState extends State<TournamentMatches>
    with AutomaticKeepAliveClientMixin {
  DateTime _date = DateTime.now();
  List<FootyMatch>? _matches;
  bool _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _matches = null;
      _failed = false;
    });
    try {
      final l = widget.league;
      final d =
          '${_date.year}${_date.month.toString().padLeft(2, '0')}${_date.day.toString().padLeft(2, '0')}';
      final out = await EspnApi.scoreboard(l.slug, date: d);
      out.sort((a, b) => a.startUtc.compareTo(b.startUtc));
      if (mounted) setState(() => _matches = out);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  String get _label {
    final now = DateTime.now();
    final d = DateTime(_date.year, _date.month, _date.day);
    final today = DateTime(now.year, now.month, now.day);
    if (d == today) return 'النهاردة';
    if (d == today.subtract(const Duration(days: 1))) return 'إمبارح';
    if (d == today.add(const Duration(days: 1))) return 'بكرة';
    return '${_date.day}/${_date.month}/${_date.year}';
  }

  void _openDetail(FootyMatch m) {
    if (m.fromEgyptApi) return;
    openMatchDetail(context, m);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ms = _matches;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              icon: Icon(Icons.chevron_right, color: Ms10Colors.cyan),
              onPressed: () {
                setState(() => _date = _date.add(const Duration(days: -1)));
                _load();
              },
            ),
            Text(_label,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            IconButton(
              icon: Icon(Icons.chevron_left, color: Ms10Colors.cyan),
              onPressed: () {
                setState(() => _date = _date.add(const Duration(days: 1)));
                _load();
              },
            ),
          ],
        ),
        Expanded(child: _list(ms)),
      ],
    );
  }

  Widget _list(List<FootyMatch>? ms) {
    // The Club World Cup opens empty with this line and nothing else, even
    // though the source still carries the old edition's fixtures. Take this
    // out when the next edition actually kicks off.
    if (widget.league.slug == 'fifa.cwc') return noDataView();
    if (_failed) return ErrorView(message: 'load', onRetry: _load);
    if (ms == null) return const LoadingView();
    if (ms.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: const [
          SizedBox(height: 140),
          EmptyView(text: 'مفيش مباريات في اليوم ده'),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(children: [
        ...ms.map((m) => MatchCard(m: m, onTap: () => _openDetail(m))),
        const SizedBox(height: 20),
      ]),
    );
  }
}

class TournamentStandings extends StatefulWidget {
  final LeagueDef league;

  /// The group this table should open on: the one the match is being played
  /// in. It is moved to the top and marked; the other groups follow below, so
  /// the screen is still the whole competition.
  final String initialGroup;

  /// A table handed straight to the widget, for the tap test. Nothing in the
  /// app passes it; a screen always reads the live table.
  final List<StandingGroup>? debugGroups;

  TournamentStandings({super.key, required this.league, this.initialGroup = '',
      this.debugGroups});

  @override
  State<TournamentStandings> createState() => _TournamentStandingsState();
}

class _TournamentStandingsState extends State<TournamentStandings>
    with AutomaticKeepAliveClientMixin {
  List<StandingGroup>? _groups;
  bool _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (widget.debugGroups != null) {
      _groups = widget.debugGroups;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _groups = null;
      _failed = false;
    });
    try {
      final g = await EspnApi.standingsGroups(widget.league.slug);
      if (mounted) setState(() => _groups = g);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// "2026-27 CAF Confederation Cup - Group A" is the provider's name; the
  /// table header only needs the part that tells the groups apart.
  static String groupTitle(String raw) {
    final t = raw.contains(' - ') ? raw.split(' - ').last.trim() : raw.trim();
    final m = RegExp(r'^Group\s+([A-Za-z0-9]+)$').firstMatch(t);
    if (m != null) return 'المجموعة ${m.group(1)}';
    // Provider section labels that are not "Group X": MLS splits its table
    // into conferences, so an Arabic app must not print them in English.
    const known = <String, String>{
      'eastern conference': 'المؤتمر الشرقي',
      'western conference': 'المؤتمر الغربي',
      'regular season': 'الدوري المنتظم',
      'championship round': 'دور البطولة',
      'relegation round': 'دور الهبوط',
      'final series': 'السلسلة النهائية',
      'playoffs': 'الملحق',
      'group stage': 'دور المجموعات',
    };
    final hit = known[t.toLowerCase()];
    if (hit != null) return hit;
    return t.isEmpty ? 'الترتيب' : t;
  }

  int get _matchGroupIndex {
    final gs = _groups;
    if (gs == null || widget.initialGroup.isEmpty) return -1;
    final want = widget.initialGroup.trim().toLowerCase();
    for (var i = 0; i < gs.length; i++) {
      if (gs[i].name.trim().toLowerCase() == want) return i;
    }
    // A name that does not match exactly still identifies the group when it is
    // the only one carrying that label (the provider sometimes adds the season).
    for (var i = 0; i < gs.length; i++) {
      final have = gs[i].name.trim().toLowerCase();
      if (have.isNotEmpty && (have.contains(want) || want.contains(have))) {
        return i;
      }
    }
    return -1;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_failed) return ErrorView(message: 'load', onRetry: _load);
    final groups = _groups;
    if (groups == null) return LoadingView();
    if (groups.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: [
          SizedBox(height: 140),
          EmptyView(text: 'الترتيب مش متاح دلوقتي'),
        ]),
      );
    }
    final matchAt = _matchGroupIndex;
    final order = <int>[
      if (matchAt >= 0) matchAt,
      for (var i = 0; i < groups.length; i++)
        if (i != matchAt) i,
    ];
    final showTitles = groups.length > 1;
    final children = <Widget>[];
    for (final i in order) {
      final g = groups[i];
      if (showTitles) {
        children.add(_groupHeader(g.name, isMatchGroup: i == matchAt));
      }
      children.addAll(g.rows.map((r) => _row(r, i == matchAt)));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(children: [
        _header(),
        ...children,
        SizedBox(height: 16),
      ]),
    );
  }

  Widget _groupHeader(String name, {required bool isMatchGroup}) {
    return Container(
      margin: EdgeInsets.fromLTRB(12, 14, 12, 4),
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isMatchGroup
            ? Ms10Colors.gold.withValues(alpha: 0.10)
            : Ms10Colors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: isMatchGroup
                ? Ms10Colors.gold.withValues(alpha: 0.45)
                : Ms10Colors.border),
      ),
      child: Row(children: [
        Expanded(
          child: Text(groupTitle(name),
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: isMatchGroup
                      ? Ms10Colors.gold
                      : Ms10Colors.textPrimary)),
        ),
        if (isMatchGroup)
          Text('مجموعة الماتش',
              style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: Ms10Colors.gold)),
      ]),
    );
  }

  Widget _row(StandingRow r, bool matchGroup) {
    final top = matchGroup && r.pos <= 2;
    final clubName = r.teamAr.isNotEmpty ? r.teamAr : r.team;
    // A club in the table opens its own page. The row carries the source's own
    // id, so the page is looked up by id rather than by matching a name; a row
    // with no id is not tappable rather than guessing which club was meant.
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: r.id.isEmpty
          ? null
          : () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ClubPage(
                  club: ClubHit(
                id: r.id,
                name: clubName,
                slug: widget.league.slug,
                logo: r.logo ?? '',
                espnId: r.id,
              )))),
      child: Container(
      margin: EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      decoration: BoxDecoration(
        color: top
            ? Ms10Colors.cyan.withValues(alpha: 0.05)
            : Ms10Colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: top
                ? Ms10Colors.cyan.withValues(alpha: 0.22)
                : Ms10Colors.border),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 3.5,
              height: 20,
              margin: EdgeInsets.only(left: 6),
              decoration: BoxDecoration(
                gradient: top ? Ms10Colors.gradient : null,
                color: top ? null : Ms10Colors.borderStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            SizedBox(
              width: 22,
              child: Text('${r.pos}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: top ? Ms10Colors.cyan : Ms10Colors.textMuted,
                  )),
            ),
            TeamLogo(
                url: EspnApi.standingCrest(r),
                name: r.teamAr.isNotEmpty ? r.teamAr : r.team,
                size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(r.teamAr.isNotEmpty ? r.teamAr : r.team,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600)),
            ),
            _stat('${r.played}'),
            _stat('${r.won}'),
            _stat('${r.drawn}'),
            _stat('${r.lost}'),
            _stat(r.diff),
            SizedBox(
              width: 34,
              child: Text('${r.points}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: Ms10Colors.gold)),
            ),
          ],
        ),
      ),
    ),
    );
  }

  Widget _stat(String v) => SizedBox(
        width: 26,
        child: Text(v,
            textAlign: TextAlign.center,
            style:
                TextStyle(fontSize: 12, color: Ms10Colors.textMuted)),
      );

  Widget _header() {
    final style = TextStyle(fontSize: 11, color: Ms10Colors.textMuted);
    Widget h(String t, [double w = 26]) => SizedBox(
        width: w, child: Text(t, textAlign: TextAlign.center, style: style));
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 8, 22, 2),
      child: Row(
        children: [
          h('#', 24),
          SizedBox(width: 32),
          Expanded(child: Text('الفريق', style: style)),
          h('لعب'),
          h('فاز'),
          h('تعادل', 34),
          h('خسر'),
          h('فرق'),
          h('نقاط', 34),
        ],
      ),
    );
  }
}

class TournamentNews extends StatefulWidget {
  final LeagueDef league;
  const TournamentNews({super.key, required this.league});
  @override
  State<TournamentNews> createState() => _TournamentNewsState();
}

class _TournamentNewsState extends State<TournamentNews>
    with AutomaticKeepAliveClientMixin {
  List<NewsItem>? _items;
  bool _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _items = null;
      _failed = false;
    });
    try {
      final items = widget.league.viaEgyptApi
          ? await ServerApi.news('egypt')
          : await ServerApi.news('all', q: widget.league.nameAr);
      if (mounted) setState(() => _items = items);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  String _ago(DateTime? p) {
    if (p == null) return '';
    final diff = DateTime.now().difference(p.toLocal());
    if (diff.inMinutes < 60) return 'من ${diff.inMinutes} دقيقة';
    if (diff.inHours < 24) return 'من ${diff.inHours} ساعة';
    return DateFormat('d/M').format(p.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_failed) return ErrorView(message: 'load', onRetry: _load);
    final items = _items;
    if (items == null) return const LoadingView();
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: const [
          SizedBox(height: 140),
          EmptyView(text: 'مفيش أخبار دلوقتي'),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        itemCount: items.length,
        itemBuilder: (_, i) {
          final n = items[i];
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: ListTile(
              title: Text(n.title,
                  style: const TextStyle(fontSize: 14, height: 1.4)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  [n.source, _ago(n.published)]
                      .where((s) => s.isNotEmpty)
                      .join(' • '),
                  style: TextStyle(
                      color: Ms10Colors.textMuted, fontSize: 12),
                ),
              ),
              onTap: () {
                final uri = Uri.tryParse(n.link);
                if (uri != null) {
                  launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
            ),
          );
        },
      ),
    );
  }
}


/// Live Egyptian Premier League matches, refreshed every minute.
class EgyptLiveSection extends StatefulWidget {
  const EgyptLiveSection({super.key});
  @override
  State<EgyptLiveSection> createState() => _EgyptLiveSectionState();
}

class _EgyptLiveSectionState extends State<EgyptLiveSection>
    with AutomaticKeepAliveClientMixin {
  List<FootyMatch>? _matches;
  bool _failed = false;
  Timer? _timer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final out = await ServerApi.egyptLive();
      if (mounted) {
        setState(() {
          _matches = out;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted && _matches == null) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_failed) return ErrorView(message: 'load', onRetry: _load);
    final ms = _matches;
    if (ms == null) return const LoadingView();
    if (ms.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: [
          SizedBox(height: 140),
          EmptyView(text: 'مفيش ماتشات مباشرة دلوقتي'),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(children: [
        ...ms.map((m) => MatchCard(
            m: m,
            onTap: () => openMatchDetail(context, m))),
        SizedBox(height: 20),
      ]),
    );
  }
}

/// Conference standings for basketball leagues (NBA/WNBA/NCAA).
class BasketballStandingsSection extends StatefulWidget {
  final String slug;
  BasketballStandingsSection({super.key, required this.slug});

  @override
  State<BasketballStandingsSection> createState() =>
      _BasketballStandingsSectionState();
}

class _BasketballStandingsSectionState
    extends State<BasketballStandingsSection> {
  List<MapEntry<String, List<BBStandRow>>>? _sections;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _sections = null;
      _failed = false;
    });
    try {
      final st = await EspnBasketballApi.standings(widget.slug);
      if (mounted) setState(() => _sections = st);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return ErrorView(message: 'load', onRetry: _load);
    final sections = _sections;
    if (sections == null) return LoadingView();
    if (sections.isEmpty) {
      return EmptyView(text: 'الترتيب مش متاح دلوقتي');
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(children: [
        for (final section in sections) ...[
          Padding(
            padding: EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Text(
                section.key
                    .replaceAll('Eastern Conference', 'المنطقة الشرقية')
                    .replaceAll('Western Conference', 'المنطقة الغربية'),
                style: TextStyle(
                    color: Ms10Colors.cyan,
                    fontWeight: FontWeight.bold,
                    fontSize: 14)),
          ),
          _headerRow(),
          for (final r in section.value)
            Container(
              margin: EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(
                color: Ms10Colors.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Ms10Colors.border),
              ),
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(children: [
                SizedBox(
                    width: 24,
                    child: Text('${r.seed}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Ms10Colors.textMuted))),
                TeamLogo(url: r.logo, name: r.team, size: 24),
                SizedBox(width: 8),
                Expanded(
                    child: Text(r.team,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13))),
                _cell('${r.wins}'),
                _cell('${r.losses}'),
                _cell(r.pct),
                _cell(r.gamesBehind),
              ]),
            ),
        ],
        SizedBox(height: 20),
      ]),
    );
  }

  Widget _cell(String v) => SizedBox(
      width: 34,
      child: Text(v,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Ms10Colors.textMuted)));

  Widget _headerRow() {
    final style = TextStyle(fontSize: 11, color: Ms10Colors.textMuted);
    Widget h(String t, [double w = 34]) => SizedBox(
        width: w, child: Text(t, textAlign: TextAlign.center, style: style));
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 4, 22, 0),
      child: Row(children: [
        h('#', 24),
        SizedBox(width: 32),
        Expanded(child: Text('الفريق', style: style)),
        h('فاز'),
        h('خسر'),
        h('%'),
        h('خلف'),
      ]),
    );
  }
}
