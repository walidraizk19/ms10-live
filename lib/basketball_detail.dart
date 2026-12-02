import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'api.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets.dart';

/// Basketball match detail: quarters, key players, team stats, box score,
/// head-to-head and conference standings. Same MS10 identity as football.
class BasketballDetailPage extends StatefulWidget {
  final FootyMatch match;
  final int? initialTab;
  const BasketballDetailPage({super.key, required this.match, this.initialTab});

  @override
  State<BasketballDetailPage> createState() => _BasketballDetailPageState();
}

class _BasketballDetailPageState extends State<BasketballDetailPage> {
  BBSummary? _summary;
  bool _failed = false;
  int _boxTeam = 0; // 0 home, 1 away
  KeyPlayer? _homeKey;
  KeyPlayer? _awayKey;
  List<MapEntry<String, List<BBStandRow>>>? _standings;
  Timer? _refresh;

  FootyMatch get m => widget.match;

  @override
  void initState() {
    super.initState();
    _load();
    if (m.state == 'in') {
      _refresh = Timer.periodic(const Duration(seconds: 60), (_) => _load());
    }
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await EspnBasketballApi.summary(m.leagueSlug, m.id);
      if (mounted) {
        setState(() {
          _summary = s;
          _failed = false;
        });
      }
      _loadKeys();
      _loadStandings();
    } catch (_) {
      if (mounted) setState(() => _failed = _summary == null);
    }
  }

  Future<void> _loadKeys() async {
    if (_homeKey != null || _awayKey != null) return;
    if (m.homeId.isEmpty || m.awayId.isEmpty) return;
    try {
      final r =
          await EspnDetailApi.keyPlayers(m.leagueSlug, m.homeId, m.awayId);
      if (mounted) {
        setState(() {
          _homeKey = r['home'];
          _awayKey = r['away'];
        });
      }
    } catch (_) {}
  }

  Future<void> _loadStandings() async {
    if (_standings != null) return;
    try {
      final st = await EspnBasketballApi.standings(m.leagueSlug);
      if (mounted) setState(() => _standings = st);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      initialIndex: widget.initialTab ?? 0,
      child: Scaffold(
        backgroundColor: Ms10Colors.bg,
        body: SafeArea(
          child: Column(children: [
            _header(),
            const TabBar(
              labelColor: Ms10Colors.cyan,
              unselectedLabelColor: Ms10Colors.textMuted,
              indicatorColor: Ms10Colors.cyan,
              labelStyle:
                  TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              tabs: [
                Tab(text: 'التفاصيل'),
                Tab(text: 'البوكس سكور'),
                Tab(text: 'المواجهات'),
                Tab(text: 'الترتيب'),
              ],
            ),
            Expanded(
              child: TabBarView(children: [
                _detailsTab(),
                _boxTab(),
                _h2hTab(),
                _standingsTab(),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  // ------------------------------------------------------------- header

  Widget _header() {
    final dateFmt =
        '${DateFormat('EEEE', 'ar').format(m.startUtc.toLocal())} ${DateFormat('d/M').format(m.startUtc.toLocal())}';
    final timeFmt = DateFormat('HH:mm').format(m.startUtc.toLocal());
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x1AFFFFFF)),
      ),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Column(children: [
              TeamLogo(url: m.homeLogo, name: m.homeAr, size: 44),
              const SizedBox(height: 4),
              Text(m.homeAr,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Ms10Colors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 13)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: m.state == 'pre'
                ? Column(children: [
                    Text(dateFmt,
                        style: const TextStyle(
                            color: Ms10Colors.textMuted, fontSize: 12)),
                    Text(timeFmt,
                        style: const TextStyle(
                            color: Ms10Colors.cyan,
                            fontWeight: FontWeight.bold,
                            fontSize: 20)),
                  ])
                : Column(children: [
                    Text('${m.homeScore} - ${m.awayScore}',
                        style: const TextStyle(
                            color: Ms10Colors.textPrimary,
                            fontSize: 30,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    if (m.state == 'in')
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        const LiveDot(),
                        const SizedBox(width: 5),
                        Text(m.minute.isNotEmpty ? m.minute : 'مباشر',
                            style: const TextStyle(
                                color: Ms10Colors.liveRed,
                                fontWeight: FontWeight.bold)),
                      ])
                    else
                      const Text('انتهت',
                          style: TextStyle(color: Ms10Colors.textMuted)),
                  ]),
          ),
          Expanded(
            child: Column(children: [
              TeamLogo(url: m.awayLogo, name: m.awayAr, size: 44),
              const SizedBox(height: 4),
              Text(m.awayAr,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Ms10Colors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 13)),
            ]),
          ),
        ]),
      ]),
    );
  }

  // ------------------------------------------------------------- helpers

  Widget _card(Widget child) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x1AFFFFFF)),
      ),
      child: child,
    );
  }

  Widget _title(String t) => Align(
        alignment: Alignment.centerRight,
        child: Text(t,
            style: const TextStyle(
                color: Ms10Colors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 15)),
      );

  Widget _tabBody({required List<Widget> children}) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const SizedBox(height: 4),
        if (_failed)
          const Padding(
              padding: EdgeInsets.all(40),
              child: EmptyView(text: 'البيانات مش متاحة دلوقتي')),
        if (!_failed && _summary == null)
          const Padding(
              padding: EdgeInsets.all(40), child: LoadingView()),
        if (_summary != null) ...children,
      ],
    );
  }

  // ------------------------------------------------------------- details

  Widget _detailsTab() {
    final s = _summary!;
    return _tabBody(children: [
      if (s.homeQuarters.isNotEmpty && s.awayQuarters.isNotEmpty) ...[
        _card(_quartersTable(s)),
        const SizedBox(height: 10),
      ],
      if (_homeKey != null || _awayKey != null) ...[
        _card(_keyPlayers()),
        const SizedBox(height: 10),
      ],
      if (s.teamStats.isNotEmpty) ...[
        _card(_teamStats(s)),
        const SizedBox(height: 10),
      ],
      _card(_info()),
    ]);
  }

  Widget _quartersTable(BBSummary s) {
    final qCount = s.homeQuarters.length;
    Widget cell(String t, {bool bold = false, Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Text(t,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: color ?? Ms10Colors.textPrimary,
                  fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                  fontSize: 13)),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('الأشواط'),
      const SizedBox(height: 6),
      Table(children: [
        TableRow(children: [
          cell('الفريق', bold: true, color: Ms10Colors.textMuted),
          for (var i = 0; i < qCount; i++)
            cell(i < 4 ? 'ش${i + 1}' : 'إضافي${qCount > 5 ? i - 3 : ''}',
                bold: true, color: Ms10Colors.textMuted),
          cell('نهائي', bold: true, color: Ms10Colors.textMuted),
        ]),
        TableRow(children: [
          cell(m.homeAr, bold: true),
          for (final q in s.homeQuarters) cell(q),
          cell(m.homeScore, bold: true, color: Ms10Colors.cyan),
        ]),
        TableRow(children: [
          cell(m.awayAr, bold: true),
          for (final q in s.awayQuarters) cell(q),
          cell(m.awayScore, bold: true, color: Ms10Colors.cyan),
        ]),
      ]),
    ]);
  }

  Widget _keyPlayers() {
    final home = _homeKey;
    final away = _awayKey;
    Widget side(KeyPlayer? p, String teamName) => Column(children: [
          _photo(p?.photo ?? '', p?.name ?? teamName, 34),
          const SizedBox(height: 6),
          Text(p?.name ?? teamName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Ms10Colors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 13)),
        ]);
    Widget chip(String v) => Container(
          width: 56,
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Ms10Colors.surface,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(v,
              style: const TextStyle(
                  color: Ms10Colors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 16)),
        );
    Widget statRow(String label, String hv, String av) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Center(child: chip(hv))),
            SizedBox(
                width: 92,
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Ms10Colors.textMuted, fontSize: 12.5))),
            Expanded(child: Center(child: chip(av))),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('نجوم الفريقين'),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: Center(child: side(home, m.homeAr))),
        const SizedBox(width: 92),
        Expanded(child: Center(child: side(away, m.awayAr))),
      ]),
      const SizedBox(height: 8),
      statRow('نقاط', '${home?.goals ?? 0}', '${away?.goals ?? 0}'),
      statRow('أسيست', '${home?.assists ?? 0}', '${away?.assists ?? 0}'),
      statRow('مباريات', '${home?.apps ?? 0}', '${away?.apps ?? 0}'),
      const SizedBox(height: 4),
      const Center(
        child: Text('إحصائيات الموسم',
            style: TextStyle(color: Ms10Colors.textMuted, fontSize: 10.5)),
      ),
    ]);
  }

  Widget _photo(String url, String name, double r) {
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
    return Container(
      width: r * 2 + 5,
      height: r * 2 + 5,
      padding: const EdgeInsets.all(2.5),
      decoration: const BoxDecoration(
          shape: BoxShape.circle, gradient: Ms10Colors.gradient),
      child: ClipOval(
        child: url.isEmpty
            ? monogram
            : Image.network(url,
                width: r * 2,
                height: r * 2,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => monogram),
      ),
    );
  }

  Widget _teamStats(BBSummary s) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('إحصائيات الفريقين'),
      const SizedBox(height: 6),
      for (final st in s.teamStats)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(
                child: Center(
                    child: Text(st.homeVal,
                        style: const TextStyle(
                            color: Ms10Colors.textPrimary,
                            fontWeight: FontWeight.bold)))),
            Expanded(
                flex: 2,
                child: Text(st.labelAr,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Ms10Colors.textMuted))),
            Expanded(
                child: Center(
                    child: Text(st.awayVal,
                        style: const TextStyle(
                            color: Ms10Colors.textPrimary,
                            fontWeight: FontWeight.bold)))),
          ]),
        ),
    ]);
  }

  Widget _info() {
    final local = m.startUtc.toLocal();
    final weekday = DateFormat('EEEE', 'ar').format(local);
    final dateNum = DateFormat('d/M/yyyy').format(local);
    final timeNum = DateFormat('HH:mm').format(local);
    Widget row(IconData icon, String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Icon(icon, size: 16, color: Ms10Colors.cyan),
            const SizedBox(width: 8),
            Text('$label: ',
                style: const TextStyle(color: Ms10Colors.textMuted)),
            Expanded(
                child: Text(value,
                    style: const TextStyle(color: Ms10Colors.textPrimary))),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('معلومات الماتش'),
      const SizedBox(height: 6),
      row(Icons.emoji_events_outlined, 'البطولة', m.leagueAr),
      row(Icons.schedule, 'الموعد', '$weekday $dateNum • $timeNum'),
      if (_summary!.venue.isNotEmpty)
        row(Icons.stadium_outlined, 'الصالة', _summary!.venue),
    ]);
  }

  // ------------------------------------------------------------- box score

  Widget _boxTab() {
    final s = _summary!;
    final players = _boxTeam == 0 ? s.homeBox : s.awayBox;
    final teamName = _boxTeam == 0 ? m.homeAr : m.awayAr;
    return _tabBody(children: [
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _teamChip(m.homeAr, 0),
        const SizedBox(width: 8),
        _teamChip(m.awayAr, 1),
      ]),
      const SizedBox(height: 10),
      if (players.isEmpty)
        _card(Text('البوكس سكور لـ$teamName مش متاح',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Ms10Colors.textMuted)))
      else
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _title('بوكس سكور $teamName'),
          const SizedBox(height: 6),
          _boxHeader(),
          for (final p in players) _boxRow(p),
        ])),
    ]);
  }

  Widget _teamChip(String name, int idx) {
    final sel = _boxTeam == idx;
    return GestureDetector(
      onTap: () => setState(() => _boxTeam = idx),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: sel ? Ms10Colors.gradient : null,
          color: sel ? null : Ms10Colors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(name,
            style: TextStyle(
                color: sel ? Colors.white : Ms10Colors.textMuted,
                fontWeight: FontWeight.bold,
                fontSize: 13)),
      ),
    );
  }

  Widget _boxHeader() {
    Widget h(String t, {int flex = 1}) => Expanded(
        flex: flex,
        child: Text(t,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Ms10Colors.textMuted, fontSize: 11)));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        h('اللاعب', flex: 4),
        h('د'),
        h('نقاط'),
        h('ريب'),
        h('أسيست'),
      ]),
    );
  }

  Widget _boxRow(BBPlayerLine p) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0x0DFFFFFF))),
      ),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Expanded(
          flex: 4,
          child: Row(children: [
            if (p.jersey.isNotEmpty)
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Ms10Colors.surface,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(p.jersey,
                    style: const TextStyle(
                        color: Ms10Colors.cyan,
                        fontSize: 11,
                        fontWeight: FontWeight.bold)),
              ),
            if (p.jersey.isNotEmpty) const SizedBox(width: 6),
            Expanded(
              child: Text(p.name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Ms10Colors.textPrimary,
                      fontWeight:
                          p.starter ? FontWeight.w600 : FontWeight.normal,
                      fontSize: 12.5)),
            ),
          ]),
        ),
        for (final v in [p.minutes, p.points, p.rebounds, p.assists])
          Expanded(
              child: Text(v,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: v == p.points
                          ? Ms10Colors.gold
                          : Ms10Colors.textPrimary,
                      fontWeight:
                          v == p.points ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12.5))),
      ]),
    );
  }

  // ------------------------------------------------------------- h2h

  Widget _h2hTab() {
    final games = _summary!.h2hGames;
    return _tabBody(children: [
      if (games.isEmpty)
        _card(const Text('مفيش مواجهات سابقة مسجلة بينهم',
            textAlign: TextAlign.center,
            style: TextStyle(color: Ms10Colors.textMuted)))
      else
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _title('آخر المواجهات المباشرة'),
          const SizedBox(height: 6),
          for (final g in games)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(children: [
                if (g.date != null)
                  Text(DateFormat('d/M/yy').format(g.date!.toLocal()),
                      style: const TextStyle(
                          color: Ms10Colors.textMuted, fontSize: 11)),
                Row(children: [
                  Expanded(
                      child: Text(g.homeTeam,
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                              color: Ms10Colors.textPrimary,
                              fontSize: 12.5))),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text('${g.homeScore} - ${g.awayScore}',
                        style: const TextStyle(
                            color: Ms10Colors.cyan,
                            fontWeight: FontWeight.bold)),
                  ),
                  Expanded(
                      child: Text(g.awayTeam,
                          style: const TextStyle(
                              color: Ms10Colors.textPrimary,
                              fontSize: 12.5))),
                ]),
              ]),
            ),
        ])),
    ]);
  }

  // ------------------------------------------------------------- standings

  Widget _standingsTab() {
    final st = _standings;
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      const SizedBox(height: 4),
      if (st == null)
        const Padding(padding: EdgeInsets.all(40), child: LoadingView())
      else if (st.isEmpty)
        const Padding(
            padding: EdgeInsets.all(40),
            child: EmptyView(text: 'الترتيب مش متاح دلوقتي'))
      else
        for (final conf in st) ...[
          _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _title(conf.key
                .replaceAll('Eastern Conference', 'المنطقة الشرقية')
                .replaceAll('Western Conference', 'المنطقة الغربية')),
            const SizedBox(height: 6),
            _standHeader(),
            for (final r in conf.value) _standRow(r),
          ])),
          const SizedBox(height: 10),
        ],
    ]);
  }

  Widget _standHeader() {
    Widget h(String t, {int flex = 1}) => Expanded(
        flex: flex,
        child: Text(t,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Ms10Colors.textMuted, fontSize: 11)));
    return Row(children: [
      h('#'),
      h('الفريق', flex: 4),
      h('فاز'),
      h('خسر'),
      h('%'),
      h('خلف'),
    ]);
  }

  Widget _standRow(BBStandRow r) {
    final highlight = r.team == m.home || r.team == m.away;
    return Container(
      decoration: BoxDecoration(
        gradient: highlight ? Ms10Colors.gradient : null,
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
      child: Row(children: [
        Expanded(
            child: Text('${r.seed}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white70, fontSize: 12))),
        Expanded(
          flex: 4,
          child: Row(children: [
            TeamLogo(url: r.logo, name: r.team, size: 18),
            const SizedBox(width: 6),
            Expanded(
                child: Text(r.team,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Ms10Colors.textPrimary, fontSize: 12))),
          ]),
        ),
        _sv('${r.wins}'),
        _sv('${r.losses}'),
        _sv(r.pct),
        _sv(r.gamesBehind),
      ]),
    );
  }

  Widget _sv(String v) => Expanded(
      child: Text(v,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Ms10Colors.textPrimary, fontSize: 12)));
}
