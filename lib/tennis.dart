import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'api.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets.dart';

/// A tennis match row: players with flags + ranks, set scores, status.
class TennisMatchCard extends StatelessWidget {
  final TennisMatch m;
  const TennisMatchCard({super.key, required this.m});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => TennisDetailPage(match: m))),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0x14FFFFFF)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            m.round.isNotEmpty
                ? '${m.tournament} • ${_roundAr(m.round)}'
                : m.tournament,
            style: const TextStyle(color: Ms10Colors.textMuted, fontSize: 11.5),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          _playerRow(m.player1, m.flag1, m.rank1, m.sets1, m.winner1),
          const SizedBox(height: 6),
          _playerRow(m.player2, m.flag2, m.rank2, m.sets2, m.winner2),
          const SizedBox(height: 6),
          Row(children: [
            if (m.state == 'in') ...[
              const LiveDot(),
              const SizedBox(width: 5),
              const Text('مباشر',
                  style: TextStyle(
                      color: Ms10Colors.liveRed,
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5)),
            ] else if (m.state == 'post')
              const Text('انتهت',
                  style:
                      TextStyle(color: Ms10Colors.textMuted, fontSize: 11.5))
            else
              Text(
                  '${DateFormat('EEEE', 'ar').format(m.startUtc.toLocal())} ${DateFormat('HH:mm').format(m.startUtc.toLocal())}',
                  style: const TextStyle(
                      color: Ms10Colors.cyan, fontSize: 11.5)),
          ]),
        ]),
      ),
    );
  }

  Widget _playerRow(String name, String flag, int rank, List<String> sets,
      bool winner) {
    return Row(children: [
      _flag(flag),
      const SizedBox(width: 8),
      Expanded(
        child: Row(children: [
          Flexible(
            child: Text(name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: Ms10Colors.textPrimary,
                    fontWeight: winner ? FontWeight.bold : FontWeight.normal,
                    fontSize: 13.5)),
          ),
          if (rank > 0) ...[
            const SizedBox(width: 6),
            Text('($rank)',
                style:
                    const TextStyle(color: Ms10Colors.textMuted, fontSize: 11)),
          ],
        ]),
      ),
      for (final s in sets)
        Container(
          width: 26,
          alignment: Alignment.center,
          child: Text(s,
              style: TextStyle(
                  color: winner ? Ms10Colors.cyan : Ms10Colors.textPrimary,
                  fontWeight: winner ? FontWeight.bold : FontWeight.normal,
                  fontSize: 13)),
        ),
    ]);
  }

  static Widget _flag(String url) {
    if (url.isEmpty) {
      return Container(
        width: 20,
        height: 14,
        decoration: BoxDecoration(
          color: Ms10Colors.surface,
          borderRadius: BorderRadius.circular(3),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: Image.network(url,
          width: 20,
          height: 14,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
              width: 20, height: 14, color: Ms10Colors.surface)),
    );
  }
}

String _roundAr(String round) {
  final r = round.toLowerCase();
  if (r.contains('final') && !r.contains('semi') && !r.contains('quarter')) {
    if (r.contains('semi')) return 'نصف النهائي';
    return 'النهائي';
  }
  if (r.contains('semi')) return 'نصف النهائي';
  if (r.contains('quarter')) return 'ربع النهائي';
  if (r.contains('round of 16')) return 'دور الـ16';
  if (r.contains('round of 32')) return 'دور الـ32';
  if (r.contains('round of 64')) return 'دور الـ64';
  if (r.contains('first round') || r.contains('1st round')) return 'الدور الأول';
  if (r.contains('second round') || r.contains('2nd round')) {
    return 'الدور الثاني';
  }
  if (r.contains('third round') || r.contains('3rd round')) {
    return 'الدور الثالث';
  }
  if (r.contains('fourth round') || r.contains('4th round')) {
    return 'الدور الرابع';
  }
  if (r.contains('group')) return 'دور المجموعات';
  return round;
}

/// Tennis match detail: players face-off + set-by-set table + info.
class TennisDetailPage extends StatelessWidget {
  final TennisMatch match;
  const TennisDetailPage({super.key, required this.match});

  @override
  Widget build(BuildContext context) {
    final m = match;
    final setsWon1 = _setsWon(m.sets1, m.sets2);
    final setsWon2 = _setsWon(m.sets2, m.sets1);
    return Scaffold(
      backgroundColor: Ms10Colors.bg,
      appBar: AppBar(title: Text(m.tournament, overflow: TextOverflow.ellipsis)),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        const SizedBox(height: 8),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Ms10Colors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0x1AFFFFFF)),
          ),
          child: Column(children: [
            Row(children: [
              Expanded(child: _playerSide(m.player1, m.flag1, m.rank1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: m.state == 'pre'
                    ? Text(
                        DateFormat('HH:mm').format(m.startUtc.toLocal()),
                        style: const TextStyle(
                            color: Ms10Colors.cyan,
                            fontWeight: FontWeight.bold,
                            fontSize: 20))
                    : Text('$setsWon1 - $setsWon2',
                        style: const TextStyle(
                            color: Ms10Colors.textPrimary,
                            fontSize: 30,
                            fontWeight: FontWeight.bold)),
              ),
              Expanded(child: _playerSide(m.player2, m.flag2, m.rank2)),
            ]),
            const SizedBox(height: 6),
            Text(
                m.state == 'in'
                    ? 'مباشر'
                    : m.state == 'post'
                        ? 'انتهت'
                        : '${DateFormat('EEEE', 'ar').format(m.startUtc.toLocal())} ${DateFormat('d/M').format(m.startUtc.toLocal())}',
                style: TextStyle(
                    color: m.state == 'in'
                        ? Ms10Colors.liveRed
                        : Ms10Colors.textMuted,
                    fontSize: 12)),
          ]),
        ),
        if (m.sets1.isNotEmpty && m.sets2.isNotEmpty) ...[
          const SizedBox(height: 10),
          _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _title('الأشواط'),
            const SizedBox(height: 6),
            Table(children: [
              TableRow(children: [
                _th('اللاعب'),
                for (var i = 0; i < m.sets1.length; i++) _th('ش${i + 1}'),
              ]),
              TableRow(children: [
                _playerCell(m.player1, m.winner1),
                for (var i = 0; i < m.sets1.length; i++)
                  _setCell(m.sets1[i], _setWin(m.sets1[i], m.sets2[i])),
              ]),
              TableRow(children: [
                _playerCell(m.player2, m.winner2),
                for (var i = 0; i < m.sets2.length; i++)
                  _setCell(m.sets2[i], _setWin(m.sets2[i], m.sets1[i])),
              ]),
            ]),
          ])),
        ],
        const SizedBox(height: 10),
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _title('معلومات الماتش'),
          const SizedBox(height: 6),
          _infoRow(Icons.emoji_events_outlined, 'البطولة', m.tournament),
          if (m.round.isNotEmpty)
            _infoRow(Icons.route_outlined, 'الدور', _roundAr(m.round)),
          _infoRow(
              Icons.schedule,
              'الموعد',
              '${DateFormat('EEEE', 'ar').format(m.startUtc.toLocal())} ${DateFormat('d/M/yyyy').format(m.startUtc.toLocal())} • ${DateFormat('HH:mm').format(m.startUtc.toLocal())}'),
        ])),
      ]),
    );
  }

  static int _setsWon(List<String> a, List<String> b) {
    var n = 0;
    for (var i = 0; i < a.length && i < b.length; i++) {
      if (_setWin(a[i], b[i])) n++;
    }
    return n;
  }

  static bool _setWin(String a, String b) =>
      (int.tryParse(a) ?? 0) > (int.tryParse(b) ?? 0);

  Widget _playerSide(String name, String flag, int rank) {
    return Column(children: [
      TennisMatchCard._flag(flag),
      const SizedBox(height: 6),
      Text(name,
          textAlign: TextAlign.center,
          style: const TextStyle(
              color: Ms10Colors.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 14)),
      if (rank > 0)
        Text('التصنيف $rank',
            style: const TextStyle(color: Ms10Colors.textMuted, fontSize: 11)),
    ]);
  }

  Widget _card(Widget child) => Container(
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

  Widget _title(String t) => Align(
        alignment: Alignment.centerRight,
        child: Text(t,
            style: const TextStyle(
                color: Ms10Colors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 15)),
      );

  Widget _th(String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(t,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Ms10Colors.textMuted, fontSize: 12)),
      );

  Widget _playerCell(String name, bool winner) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(name,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: Ms10Colors.textPrimary,
                fontWeight: winner ? FontWeight.bold : FontWeight.normal,
                fontSize: 12.5)),
      );

  Widget _setCell(String v, bool won) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(v,
            textAlign: TextAlign.center,
            style: TextStyle(
                color: won ? Ms10Colors.cyan : Ms10Colors.textPrimary,
                fontWeight: won ? FontWeight.bold : FontWeight.normal,
                fontSize: 13)),
      );

  Widget _infoRow(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icon, size: 16, color: Ms10Colors.cyan),
          const SizedBox(width: 8),
          Text('$label: ', style: const TextStyle(color: Ms10Colors.textMuted)),
          Expanded(
              child: Text(value,
                  style: const TextStyle(color: Ms10Colors.textPrimary))),
        ]),
      );
}

/// A tour page (ATP / WTA): this period's matches grouped by tournament.
class TennisTourPage extends StatefulWidget {
  final LeagueDef league;
  const TennisTourPage({super.key, required this.league});

  @override
  State<TennisTourPage> createState() => _TennisTourPageState();
}

class _TennisTourPageState extends State<TennisTourPage> {
  List<TennisMatch>? _matches;
  bool _failed = false;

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
      // Tennis scoreboards are per-day; pull a 7-day window around a base
      // date (today; ?tdate=YYYYMMDD overrides, used for verification).
      var now = DateTime.now();
      final td = Uri.base.queryParameters['tdate'];
      if (td != null && td.length == 8) {
        now = DateTime(int.parse(td.substring(0, 4)),
            int.parse(td.substring(4, 6)), int.parse(td.substring(6, 8)));
      }
      final futures = <Future<List<TennisMatch>>>[];
      for (var d = -2; d <= 4; d++) {
        final day = now.add(Duration(days: d));
        final ds =
            '${day.year}${day.month.toString().padLeft(2, '0')}${day.day.toString().padLeft(2, '0')}';
        futures.add(EspnTennisApi.scoreboard(widget.league.slug, date: ds)
            .catchError((_) => <TennisMatch>[]));
      }
      final results = await Future.wait(futures);
      final all = <TennisMatch>[];
      final seen = <String>{};
      for (final r in results) {
        for (final m in r) {
          if (seen.add(m.id)) all.add(m);
        }
      }
      if (mounted) setState(() => _matches = all);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Ms10Colors.bg,
      appBar: AppBar(title: Text(widget.league.nameAr)),
      body: Builder(builder: (_) {
        if (_failed) return ErrorView(message: 'load', onRetry: _load);
        final matches = _matches;
        if (matches == null) return const LoadingView();
        if (matches.isEmpty) {
          return RefreshIndicator(
            onRefresh: _load,
            child: ListView(children: const [
              SizedBox(height: 140),
              EmptyView(text: 'مفيش ماتشات في الفترة دي'),
            ]),
          );
        }
        // group by tournament, keep order
        final order = <String>[];
        final byTournament = <String, List<TennisMatch>>{};
        for (final m in matches) {
          byTournament.putIfAbsent(m.tournament, () {
            order.add(m.tournament);
            return [];
          }).add(m);
        }
        return RefreshIndicator(
          onRefresh: _load,
          child: ListView(children: [
            for (final t in order) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
                child: Text(t,
                    style: const TextStyle(
                        color: Ms10Colors.cyan,
                        fontWeight: FontWeight.bold,
                        fontSize: 14)),
              ),
              for (final m in byTournament[t]!) TennisMatchCard(m: m),
            ],
            const SizedBox(height: 20),
          ]),
        );
      }),
    );
  }
}
