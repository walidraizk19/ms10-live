import 'package:flutter/material.dart';

import 'api.dart';
import 'egypt_match_page.dart';
import 'egypt_squad_page.dart';
import 'theme.dart';

/// The Egyptian league and its competitions, from koraplus through our server.
/// One section per competition: its own logo, its real name (with koraplus's
/// label underneath when the sponsor name differs), and its fixtures.
/// True when the source sent no score for a match: empty, or a bare dash.
bool _noScore(String v) {
  final t = v.trim();
  return t.isEmpty || t == '-' || t == '\u2013' || t == '\u2014';
}

class EgyptLeaguePage extends StatefulWidget {
  /// QA: ?demo=egypt&cid=215 opens a single competition, which is how each one
  /// gets its own screenshot.
  final String onlyCid;
  /// The competition's own name, so the app bar never names a different cup
  /// from the one that was opened. Falls back to the loaded competition.
  final String title;
  const EgyptLeaguePage({super.key, this.onlyCid = '', this.title = ''});
  @override
  State<EgyptLeaguePage> createState() => _EgyptLeaguePageState();
}

class _EgyptLeaguePageState extends State<EgyptLeaguePage> {
  List<EgyCompetition>? _comps;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final cs = await EgyptApi.competitions();
      if (!mounted) return;
      setState(() {
        _comps = cs;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = _comps == null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: _body(),
    );
  }

  String get _title {
    if (widget.title.isNotEmpty) return widget.title;
    final cs = _comps;
    if (cs != null && widget.onlyCid.isNotEmpty) {
      for (final c in cs) {
        if (c.cid == widget.onlyCid) return c.title;
      }
    }
    return 'البطولات المصرية';
  }

  Widget _body() {
    if (_failed) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('تعذر تحميل المسابقات المصرية',
              style: TextStyle(color: Ms10Colors.textMuted)),
          const SizedBox(height: 12),
          TextButton(onPressed: _load, child: const Text('حاول تاني')),
        ]),
      );
    }
    var comps = _comps;
    if (comps == null) {
      return Center(
          child: CircularProgressIndicator(color: Ms10Colors.cyan));
    }
    if (widget.onlyCid.isNotEmpty) {
      comps = comps.where((c) => c.cid == widget.onlyCid).toList();
    }
    if (comps.isEmpty) {
      return Center(
          child: Text('مفيش مسابقات مصرية متاحة دلوقتي',
              style: TextStyle(color: Ms10Colors.textMuted)));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          for (final c in comps) ..._section(c),
        ],
      ),
    );
  }

  /// Upcoming fixtures first (soonest first), then the results (latest first),
  /// so the page opens on what is about to happen rather than on old rounds.
  static List<EgyFixture> _ordered(List<EgyFixture> fixtures) {
    final cutoff = DateTime.now().subtract(const Duration(hours: 3));
    final up = fixtures.where((f) => !f.date.isBefore(cutoff)).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final done = fixtures.where((f) => f.date.isBefore(cutoff)).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return [...up, ...done];
  }

  List<Widget> _section(EgyCompetition c) {
    final out = <Widget>[_header(c)];
    if (c.fixtures.isEmpty) {
      out.add(Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
        child: Text('مفيش مباريات في الفترة الحالية',
            style: TextStyle(color: Ms10Colors.textFaint, fontSize: 12)),
      ));
      return out;
    }
    String? lastDay;
    for (final f in _ordered(c.fixtures)) {
      final day = _dayLabel(f.date);
      if (day != lastDay) {
        out.add(Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
          child: Text(day,
              style: TextStyle(
                  color: Ms10Colors.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.bold)),
        ));
        lastDay = day;
      }
      out.add(_fixtureRow(f, c.title));
    }
    return out;
  }

  Widget _header(EgyCompetition c) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 14, 12, 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Ms10Colors.borderStrong),
      ),
      child: Row(children: [
        SizedBox(
          width: 44,
          height: 44,
          child: c.logo.isEmpty
              ? Icon(Icons.emoji_events, color: Ms10Colors.textFaint)
              : Image.network(c.logo,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) =>
                      Icon(Icons.emoji_events, color: Ms10Colors.textFaint)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.title,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold)),
            if (c.subtitle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(c.subtitle,
                    style: TextStyle(
                        fontSize: 11.5, color: Ms10Colors.textMuted)),
              ),
          ]),
        ),
        if (c.tier.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Ms10Colors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Ms10Colors.borderStrong),
            ),
            child: Text(c.tier,
                style: TextStyle(
                    fontSize: 10.5, color: Ms10Colors.textMuted)),
          ),
      ]),
    );
  }

  Widget _fixtureRow(EgyFixture f, String compTitle) {
    final live = f.isLiveNow;
    final done = f.state == 'post';
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => EgyptMatchPage(fixture: f, competition: compTitle))),
      child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: live ? Ms10Colors.liveRed.withValues(alpha: 0.5) : Ms10Colors.border),
      ),
      child: Row(children: [
        Expanded(child: _team(f.homeName, f.homeLogo, right: true)),
        SizedBox(
          width: 76,
          child: Column(children: [
            // Forced left-to-right: in an Arabic paragraph the dash between
            // two digits reorders, which made "1 - 0" read as "0 - 1".
            // A finished match the source sends no score for says so in
            // words: a bare dash reads as zero, or as a glitch. The words get
            // their own padding and a smaller size so they sit clear of the
            // crest beside them, and they read right-to-left like the rest of
            // the page.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
              done || live
                  ? (_noScore(f.homeScore) || _noScore(f.awayScore)
                      ? 'بدون نتيجة'
                      : '${f.homeScore} - ${f.awayScore}')
                  : f.timeLabel,
              textDirection: done && (_noScore(f.homeScore) || _noScore(f.awayScore))
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              style: TextStyle(
                fontSize: done || live
                    ? ((_noScore(f.homeScore) || _noScore(f.awayScore)) ? 12.5 : 15)
                    : 13,
                fontWeight: FontWeight.bold,
                color: live
                    ? Ms10Colors.liveRed
                    : (done ? Ms10Colors.textPrimary : Ms10Colors.kickoff),
              ),
            ),
            ),
            const SizedBox(height: 2),
            Text(
              live ? 'مباشر' : (done ? 'انتهت' : ''),
              style: TextStyle(
                  fontSize: 10,
                  color: live ? Ms10Colors.liveRed : Ms10Colors.textFaint),
            ),
          ]),
        ),
        Expanded(child: _team(f.awayName, f.awayLogo, right: false)),
      ]),
      ),
    );
  }

  Widget _team(String name, String logo, {required bool right}) {
    final pic = SizedBox(
      width: 22,
      height: 22,
      child: logo.isEmpty
          ? const SizedBox.shrink()
          : Image.network(logo,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox.shrink()),
    );
    final label = Expanded(
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => EgyptSquadPage(clubName: name))),
        child: Text(name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: right ? TextAlign.right : TextAlign.left,
          style: const TextStyle(fontSize: 13)),
      ),
    );
    return Row(
      children: right
          ? [label, const SizedBox(width: 6), pic]
          : [pic, const SizedBox(width: 6), label],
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
