import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'api.dart' show kServerBase;
import 'theme.dart';
import 'widgets.dart' show TeamLogo, LiveDot;

/// African competitions from 365. Every crest and squad here is looked up by
/// 365's own competitor id, taken from the same payload as the fixture, so a
/// crest or a player can never belong to a different club. Where 365 has no
/// crest the page draws the monogram; where it has no photo, a silhouette.

class CafComp {
  final int id;
  final String nameAr;
  final String logo;
  final int fixtures;
  final bool standings;
  const CafComp(this.id, this.nameAr, this.logo, this.fixtures, this.standings);
}

class CafSide {
  final int id;
  final String name;
  final String crest;
  final int? score;
  const CafSide(this.id, this.name, this.crest, this.score);
  factory CafSide.fromJson(Map<String, dynamic> j) => CafSide(
      (j['id'] as num?)?.toInt() ?? 0,
      (j['name'] ?? '').toString(),
      (j['crest'] ?? '').toString(),
      (j['score'] as num?)?.toInt());
}

class CafFixture {
  final DateTime start;
  final String state; // pre / in / post
  final String minute;
  final String stage;
  final CafSide home;
  final CafSide away;
  const CafFixture(
      this.start, this.state, this.minute, this.stage, this.home, this.away);
}

class CafRow {
  final int pos, id, p, w, d, l, gf, ga, pts;
  final String name, crest;
  const CafRow(this.pos, this.id, this.name, this.crest, this.p, this.w,
      this.d, this.l, this.gf, this.ga, this.pts);
}

class CafGroup {
  final String name;
  final List<CafRow> rows;
  const CafGroup(this.name, this.rows);
}

class CafCompetition {
  final int id;
  final String nameAr;
  final String logo;
  final String stage;
  final List<CafFixture> fixtures;
  final List<CafGroup> standings;
  const CafCompetition(this.id, this.nameAr, this.logo, this.stage,
      this.fixtures, this.standings);
}

class CafPlayer {
  final String name, jersey, photo;
  final int age;
  const CafPlayer(this.name, this.jersey, this.photo, this.age);
}

class CafSquadGroup {
  final String title;
  final List<CafPlayer> players;
  const CafSquadGroup(this.title, this.players);
}

class CafApi {
  static Future<Map<String, dynamic>> _get(String path) async {
    final res = await http
        .get(Uri.parse('$kServerBase$path'))
        .timeout(const Duration(seconds: 25));
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  static Future<CafCompetition> competition(int id) async {
    final j = await _get('/api/caf/comp?id=$id');
    final fx = <CafFixture>[];
    for (final f in (j['fixtures'] as List? ?? const [])) {
      final m = f as Map<String, dynamic>;
      fx.add(CafFixture(
          DateTime.tryParse((m['start'] ?? '').toString()) ?? DateTime.now(),
          (m['state'] ?? 'pre').toString(),
          (m['minute'] ?? '').toString(),
          (m['stage'] ?? '').toString(),
          CafSide.fromJson(m['home'] as Map<String, dynamic>),
          CafSide.fromJson(m['away'] as Map<String, dynamic>)));
    }
    final groups = <CafGroup>[];
    for (final g in (j['standings'] as List? ?? const [])) {
      final m = g as Map<String, dynamic>;
      final rows = <CafRow>[];
      for (final r in (m['rows'] as List? ?? const [])) {
        final x = r as Map<String, dynamic>;
        int n(String k) => (x[k] as num?)?.toInt() ?? 0;
        rows.add(CafRow(n('pos'), n('id'), (x['name'] ?? '').toString(),
            (x['crest'] ?? '').toString(), n('p'), n('w'), n('d'), n('l'),
            n('gf'), n('ga'), n('pts')));
      }
      groups.add(CafGroup((m['group'] ?? '').toString(), rows));
    }
    return CafCompetition(id, (j['nameAr'] ?? '').toString(),
        (j['logo'] ?? '').toString(), (j['stage'] ?? '').toString(), fx, groups);
  }

  static Future<List<CafSquadGroup>> squad(int competitorId) async {
    final j = await _get('/api/caf/squad?competitor=$competitorId');
    final out = <CafSquadGroup>[];
    for (final g in (j['groups'] as List? ?? const [])) {
      final m = g as Map<String, dynamic>;
      out.add(CafSquadGroup(
          (m['title'] ?? '').toString(),
          [
            for (final p in (m['players'] as List? ?? const []))
              CafPlayer(
                  ((p as Map)['name'] ?? '').toString(),
                  (p['jersey'] ?? '').toString(),
                  (p['photo'] ?? '').toString(),
                  (p['age'] as num?)?.toInt() ?? 0)
          ]));
    }
    return out;
  }
}

/// The tiles in البطولات > إفريقيا. Ids are 365's.
const cafTiles = <(int, String)>[
  (624, 'دوري أبطال إفريقيا'),
  (627, 'كأس الكونفيدرالية الإفريقية'),
  (588, 'تصفيات كأس أمم إفريقيا'),
  (6265, 'بطولة الأمم الإفريقية (الشان)'),
  (5581, 'السوبر الإفريقي'),
  (7984, 'الدوري الإفريقي لكرة القدم'),
];

String cafLogo(int id) =>
    'https://imagecache.365scores.com/image/upload/f_png,w_100/v1/Competitions/$id';

class CafCompetitionPage extends StatefulWidget {
  final int id;
  final String nameAr;
  const CafCompetitionPage({super.key, required this.id, required this.nameAr});
  @override
  State<CafCompetitionPage> createState() => _CafCompetitionPageState();
}

class _CafCompetitionPageState extends State<CafCompetitionPage> {
  CafCompetition? _c;
  bool _failed = false;
  int _section = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await CafApi.competition(widget.id);
      if (!mounted) return;
      setState(() {
        _c = c;
        _failed = false;
        if (_section == 1 && c.standings.isEmpty) _section = 0;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = _c == null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          TeamLogo(url: cafLogo(widget.id), name: widget.nameAr, size: 26),
          const SizedBox(width: 8),
          Flexible(child: Text(widget.nameAr, overflow: TextOverflow.ellipsis)),
        ]),
      ),
      body: _body(),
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
            TextStyle(color: sel ? Ms10Colors.onGold : Ms10Colors.textMuted),
        side: BorderSide.none,
      ),
    );
  }

  Widget _body() {
    if (_failed) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('تعذر تحميل المسابقة',
              style: TextStyle(color: Ms10Colors.textMuted)),
          const SizedBox(height: 12),
          TextButton(onPressed: _load, child: const Text('حاول تاني')),
        ]),
      );
    }
    final c = _c;
    if (c == null) {
      return const Center(
          child: CircularProgressIndicator(color: Ms10Colors.cyan));
    }
    if (c.fixtures.isEmpty && c.standings.isEmpty) {
      // 365 has nothing for this competition: say so, invent nothing.
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: const [
            Icon(Icons.hourglass_empty, color: Ms10Colors.textFaint, size: 40),
            SizedBox(height: 14),
            Text('مفيش بيانات للمسابقة دي دلوقتي',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Text(
                '٣٦٥ مفيهاش مباريات ولا ترتيب للمسابقة دي حاليًا. هتظهر هنا أول ما تتوفر.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Ms10Colors.textMuted, fontSize: 13)),
          ]),
        ),
      );
    }
    return Column(children: [
      if (c.standings.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _seg('المباريات', 0),
            _seg('الترتيب', 1),
          ]),
        ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _load,
          child: _section == 1 && c.standings.isNotEmpty
              ? _standings(c)
              : _fixtures(c),
        ),
      ),
    ]);
  }

  // ---- fixtures ----
  Widget _fixtures(CafCompetition c) {
    final cutoff = DateTime.now().subtract(const Duration(hours: 3));
    final up = c.fixtures
        .where((f) => f.state != 'post' || !f.start.isBefore(cutoff))
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    final done = c.fixtures
        .where((f) => f.state == 'post' && f.start.isBefore(cutoff))
        .toList()
      ..sort((a, b) => b.start.compareTo(a.start));
    final all = [...up, ...done];
    final kids = <Widget>[];
    String? last;
    for (final f in all) {
      final day = _dayLabel(f.start);
      if (day != last) {
        kids.add(Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
          child: Text(day,
              style: const TextStyle(
                  color: Ms10Colors.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.bold)),
        ));
        last = day;
      }
      kids.add(_row(f));
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: kids,
    );
  }

  Widget _row(CafFixture f) {
    final live = f.state == 'in';
    final done = f.state == 'post';
    final hh = f.start.toLocal();
    final time =
        '${hh.hour.toString().padLeft(2, '0')}:${hh.minute.toString().padLeft(2, '0')}';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: live
                ? Ms10Colors.liveRed.withValues(alpha: 0.5)
                : Ms10Colors.border),
      ),
      child: Row(children: [
        Expanded(child: _team(f.home, right: true)),
        SizedBox(
          width: 76,
          child: Column(children: [
            Text(
              done || live
                  ? '${f.home.score ?? 0} - ${f.away.score ?? 0}'
                  : time,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontSize: done || live ? 15 : 13,
                fontWeight: FontWeight.bold,
                color: live
                    ? Ms10Colors.liveRed
                    : (done ? Ms10Colors.textPrimary : Ms10Colors.kickoff),
              ),
            ),
            const SizedBox(height: 2),
            if (live)
              Row(mainAxisSize: MainAxisSize.min, children: [
                const LiveDot(),
                const SizedBox(width: 4),
                Text(f.minute.isNotEmpty ? f.minute : 'مباشر',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                        fontSize: 10, color: Ms10Colors.liveRed)),
              ])
            else
              Text(done ? 'انتهت' : '',
                  style: const TextStyle(
                      fontSize: 10, color: Ms10Colors.textFaint)),
          ]),
        ),
        Expanded(child: _team(f.away, right: false)),
      ]),
    );
  }

  void _openClub(CafSide s) {
    if (s.id == 0) return;
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => CafClubPage(id: s.id, name: s.name, crest: s.crest)));
  }

  Widget _team(CafSide s, {required bool right}) {
    final pic = TeamLogo(url: s.crest, name: s.name, size: 26);
    final label = Expanded(
      child: Text(s.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: right ? TextAlign.right : TextAlign.left,
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontSize: 12.5)),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openClub(s),
      child: Row(
        children: right
            ? [label, const SizedBox(width: 6), pic]
            : [pic, const SizedBox(width: 6), label],
      ),
    );
  }

  // ---- standings ----
  Widget _standings(CafCompetition c) {
    final kids = <Widget>[];
    for (final g in c.standings) {
      kids.add(Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
        child: Text(g.name.isEmpty ? 'الترتيب' : _groupAr(g.name),
            style: const TextStyle(
                color: Ms10Colors.cyan,
                fontWeight: FontWeight.bold,
                fontSize: 14)),
      ));
      kids.add(Container(
        margin: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Ms10Colors.border),
        ),
        child: Column(children: [
          _hdr(),
          for (final r in g.rows) _stRow(r),
        ]),
      ));
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: kids,
    );
  }

  static String _groupAr(String n) {
    final m = RegExp(r'^Group\s+(\w+)$').firstMatch(n);
    return m == null ? n : 'المجموعة ${m.group(1)}';
  }

  Widget _cell(String t, double w,
      {bool bold = false, Color? color, TextAlign a = TextAlign.center}) {
    return SizedBox(
      width: w,
      child: Text(t,
          textAlign: a,
          textDirection: TextDirection.ltr,
          style: TextStyle(
              fontSize: 12,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              color: color ?? Ms10Colors.textMuted)),
    );
  }

  Widget _hdr() => Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
        child: Row(children: [
          _cell('#', 22),
          const Expanded(
              child: Text('الفريق',
                  style: TextStyle(fontSize: 11.5, color: Ms10Colors.textFaint))),
          _cell('لعب', 28),
          _cell('+/-', 34),
          _cell('نقاط', 34, bold: true),
        ]),
      );

  Widget _stRow(CafRow r) {
    return InkWell(
      onTap: () => _openClub(CafSide(r.id, r.name, r.crest, null)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
        child: Row(children: [
          _cell('${r.pos}', 22, color: Ms10Colors.textPrimary),
          TeamLogo(url: r.crest, name: r.name, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(r.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.left,
                style: const TextStyle(fontSize: 13)),
          ),
          _cell('${r.p}', 28),
          _cell('${r.gf - r.ga}', 34),
          _cell('${r.pts}', 34,
              bold: true, color: Ms10Colors.textPrimary),
        ]),
      ),
    );
  }

  static const _months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
  ];

  String _dayLabel(DateTime utc) {
    final d = utc.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    if (day == today) return 'النهاردة';
    if (day == today.add(const Duration(days: 1))) return 'بكرة';
    if (day == today.subtract(const Duration(days: 1))) return 'إمبارح';
    return '${d.day} ${_months[d.month - 1]}';
  }
}

/// An African club: crest and name from 365, and its squad with 365's own
/// photos. No squad on 365 means an honest empty state, never a guessed one.
class CafClubPage extends StatefulWidget {
  final int id;
  final String name;
  final String crest;
  const CafClubPage(
      {super.key, required this.id, required this.name, this.crest = ''});
  @override
  State<CafClubPage> createState() => _CafClubPageState();
}

class _CafClubPageState extends State<CafClubPage> {
  List<CafSquadGroup>? _groups;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final g = await CafApi.squad(widget.id);
      if (!mounted) return;
      setState(() {
        _groups = g;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = _groups == null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups;
    final total = groups == null
        ? 0
        : groups.fold<int>(0, (a, g) => a + g.players.length);
    return Scaffold(
      appBar: AppBar(title: Text(widget.name, textDirection: TextDirection.ltr)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(12, 14, 12, 6),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Ms10Colors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Ms10Colors.borderStrong),
              ),
              child: Column(children: [
                TeamLogo(url: widget.crest, name: widget.name, size: 72),
                const SizedBox(height: 10),
                Text(widget.name,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                if (groups != null && total > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('$total لاعب',
                        style: const TextStyle(
                            color: Ms10Colors.textMuted, fontSize: 12)),
                  ),
              ]),
            ),
            ..._squad(groups),
          ],
        ),
      ),
    );
  }

  List<Widget> _squad(List<CafSquadGroup>? groups) {
    if (_failed) {
      return [
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Text('تعذر تحميل قائمة اللاعبين',
                style: TextStyle(color: Ms10Colors.textMuted)),
            TextButton(onPressed: _load, child: const Text('حاول تاني')),
          ]),
        )
      ];
    }
    if (groups == null) {
      return const [
        Padding(
            padding: EdgeInsets.all(30),
            child: Center(
                child: CircularProgressIndicator(color: Ms10Colors.cyan)))
      ];
    }
    if (groups.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.all(28),
          child: Center(
              child: Text('٣٦٥ مفيهاش قائمة لاعبين للنادي ده دلوقتي',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Ms10Colors.textMuted))),
        )
      ];
    }
    return [
      for (final g in groups) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Text(g.title,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        ),
        for (final p in g.players) _player(p),
      ],
    ];
  }

  Widget _player(CafPlayer p) {
    // 365's photo or a plain silhouette: never a letter, never another source.
    final silhouette = Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
          color: Ms10Colors.surface, shape: BoxShape.circle),
      child: const Icon(Icons.person, color: Ms10Colors.textFaint, size: 24),
    );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Ms10Colors.border),
      ),
      child: Row(children: [
        p.photo.isEmpty
            ? silhouette
            : SizedBox(
                width: 38,
                height: 38,
                child: ClipOval(
                  child: Image.network(p.photo,
                      width: 38,
                      height: 38,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => silhouette),
                ),
              ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(p.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              style: const TextStyle(fontSize: 13.5)),
        ),
        if (p.age > 0)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text('${p.age}',
                style: const TextStyle(
                    fontSize: 11.5, color: Ms10Colors.textFaint)),
          ),
        const SizedBox(width: 10),
        SizedBox(
          width: 26,
          child: Text(
              (int.tryParse(p.jersey) ?? 0) > 0 ? p.jersey : '',
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: Ms10Colors.cyan)),
        ),
      ]),
    );
  }
}
