import 'package:flutter/material.dart';
import 'api.dart';
import 'detail.dart' show playerPhoto;
import 'models.dart';
import 'theme.dart';
import 'widgets.dart';

/// One Egyptian fixture. Everything here comes from koraplus' own match page
/// through our server: the score and status he already tapped on, then the
/// events and both lineups with the players' own photos. When koraplus has no
/// detail for a fixture (second tier and some cup games) the page says so
/// plainly instead of drawing an empty pitch.
class EgyptMatchPage extends StatefulWidget {
  final EgyFixture fixture;
  final String competition;
  const EgyptMatchPage(
      {super.key, required this.fixture, required this.competition});

  @override
  State<EgyptMatchPage> createState() => _EgyptMatchPageState();
}

class _EgyptMatchPageState extends State<EgyptMatchPage> {
  EgyMatch? _match;
  bool _failed = false;
  int _team = 0; // 0 home, 1 away

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final m = await EgyptApi.match(widget.fixture.id);
      if (mounted) setState(() => _match = m);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.competition)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            _header(),
            if (_failed)
              _card(Column(children: [
                const Text('تعذر تحميل تفاصيل الماتش',
                    style: TextStyle(color: Ms10Colors.textMuted)),
                const SizedBox(height: 8),
                TextButton(onPressed: _load, child: const Text('حاول تاني')),
              ]))
            else if (_match == null)
              const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(
                      child: CircularProgressIndicator(color: Ms10Colors.cyan)))
            else ...[
              _eventsCard(_match!),
              _lineupsCard(_match!),
              if (_match!.venue.isNotEmpty) _venueCard(_match!.venue),
              _h2hCard(_match!),
            ],
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------- header

  Widget _header() {
    final f = widget.fixture;
    final live = f.isLiveNow;
    final done = f.state == 'post';
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      // A gold-filled header made the white team names and the score read
      // poorly on a phone in daylight. Dark card, gold edge, white text.
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Ms10Colors.gold.withValues(alpha: 0.35)),
      ),
      child: Column(children: [
        Text(
          _dateLine(f.date),
          style: const TextStyle(color: Ms10Colors.textMuted, fontSize: 11.5),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _side(f.homeName, f.homeLogo)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(children: [
              // Forced left-to-right: in an Arabic paragraph the neutral dash
              // between two digits can reorder, which would show the score the
              // wrong way round.
              Text(
                done || live ? '${f.homeScore} - ${f.awayScore}' : f.timeLabel,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 2),
              Text(
                live ? 'مباشر' : (done ? 'انتهت' : 'لم تبدأ'),
                style: TextStyle(
                    color: live ? Ms10Colors.liveRed : Ms10Colors.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600),
              ),
            ]),
          ),
          Expanded(child: _side(f.awayName, f.awayLogo)),
        ]),
      ]),
    );
  }

  Widget _side(String name, String logo) {
    return Column(children: [
      TeamLogo(url: logo, name: name, size: 46),
      const SizedBox(height: 6),
      Text(name,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12.5)),
    ]);
  }

  static String _dateLine(DateTime d) {
    const months = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
      'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
    ];
    final h = d.hour > 12 ? d.hour - 12 : (d.hour == 0 ? 12 : d.hour);
    final ampm = d.hour >= 12 ? 'م' : 'ص';
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${months[d.month - 1]} ${d.year} - $h:$mm $ampm';
  }

  Widget _card(Widget child) => Container(
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Ms10Colors.border),
        ),
        child: child,
      );

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(t,
            style: const TextStyle(
                color: Ms10Colors.cyan,
                fontWeight: FontWeight.bold,
                fontSize: 14)),
      );

  // --------------------------------------------------------------- events

  Widget _eventsCard(EgyMatch m) {
    if (m.events.isEmpty) return const SizedBox.shrink();
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('أحداث الماتش'),
      for (final e in m.events) _eventRow(e),
    ]));
  }

  Widget _eventRow(EgyMatchEvent e) {
    final (IconData icon, Color color, String label) = switch (e.type) {
      'goal' => (Icons.sports_soccer, Ms10Colors.cyan, 'هدف'),
      'yellow' => (Icons.square, Colors.amber, 'إنذار'),
      'red' => (Icons.square, Ms10Colors.liveRed, 'طرد'),
      'sub' => (Icons.swap_horiz, Ms10Colors.textMuted, 'تبديل'),
      _ => (Icons.circle, Ms10Colors.textMuted, ''),
    };
    final home = e.side == 'home';
    final detail = e.type == 'sub'
        ? '${e.player} ← ${e.player2}'
        : (e.player2.isNotEmpty ? '${e.player} (${e.player2})' : e.player);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        SizedBox(
          width: 34,
          child: Text(e.minute,
              style: const TextStyle(
                  color: Ms10Colors.textMuted, fontSize: 11.5)),
        ),
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(detail,
              textAlign: home ? TextAlign.left : TextAlign.right,
              style: const TextStyle(fontSize: 12.5)),
        ),
        if (e.score.isNotEmpty) ...[
          const SizedBox(width: 6),
          Text(e.score,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                  color: Ms10Colors.textMuted, fontSize: 11.5)),
        ],
        if (label.isEmpty) const SizedBox.shrink(),
      ]),
    );
  }

  // -------------------------------------------------------------- lineups

  Widget _lineupsCard(EgyMatch m) {
    if (!m.hasLineups) {
      return _card(Column(children: [
        const Icon(Icons.groups_outlined,
            color: Ms10Colors.textMuted, size: 32),
        const SizedBox(height: 8),
        const Text('التشكيلة مش متاحة للماتش ده',
            textAlign: TextAlign.center,
            style: TextStyle(color: Ms10Colors.textMuted)),
        const SizedBox(height: 4),
        Text(
          widget.fixture.state == 'pre'
              ? 'بتتأكد قبل الماتش بحوالي ساعة'
              : 'كورة بلس مابتغطيش تشكيلة الماتش ده',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Ms10Colors.textFaint, fontSize: 11.5),
        ),
      ]));
    }
    final home = _team == 0;
    final lineup = home ? m.homeLineup : m.awayLineup;
    final formation = home ? m.homeFormation : m.awayFormation;
    final starters = lineup.where((p) => p.starter).toList();
    final subs = lineup.where((p) => !p.starter).toList();
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('التشكيلة'),
      Row(children: [
        Expanded(
          child: _teamChip(widget.fixture.homeName, 0),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _teamChip(widget.fixture.awayName, 1),
        ),
      ]),
      if (formation.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                gradient: Ms10Colors.gradient,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(formation,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12)),
            ),
          ),
        ),
      const SizedBox(height: 6),
      for (final p in starters)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            playerPhoto(p.photo, p.name, 15, ring: false),
            const SizedBox(width: 8),
            Expanded(
                child: Text(p.name, style: const TextStyle(fontSize: 12.5))),
            if (p.position.isNotEmpty)
              Text(p.position,
                  style: const TextStyle(
                      color: Ms10Colors.textMuted, fontSize: 10.5)),
            const SizedBox(width: 8),
            SizedBox(
              width: 22,
              child: Text(p.number,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      color: Ms10Colors.textMuted, fontSize: 11.5)),
            ),
          ]),
        ),
      if (subs.isNotEmpty) ...[
        const SizedBox(height: 10),
        const Text('البدلاء',
            style: TextStyle(
                color: Ms10Colors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        for (final p in subs)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              playerPhoto(p.photo, p.name, 13, ring: false),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(p.name,
                      style: const TextStyle(
                          fontSize: 12, color: Ms10Colors.textPrimary))),
              SizedBox(
                width: 22,
                child: Text(p.number,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                        color: Ms10Colors.textFaint, fontSize: 11)),
              ),
            ]),
          ),
      ],
    ]));
  }

  Widget _teamChip(String name, int i) {
    final sel = _team == i;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _team = i),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: sel ? Ms10Colors.gradient : null,
          color: sel ? null : Ms10Colors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: sel ? Colors.transparent : Ms10Colors.borderStrong),
        ),
        child: Text(name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: sel ? Colors.white : Ms10Colors.textPrimary)),
      ),
    );
  }

  // ------------------------------------------------------------ venue, h2h

  Widget _venueCard(String venue) => _card(Row(children: [
        const Icon(Icons.stadium_outlined, size: 16, color: Ms10Colors.cyan),
        const SizedBox(width: 8),
        Expanded(child: Text(venue, style: const TextStyle(fontSize: 12.5))),
      ]));

  Widget _h2hCard(EgyMatch m) {
    if (m.h2h.isEmpty) return const SizedBox.shrink();
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('آخر المواجهات'),
      for (final g in m.h2h.take(6))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            SizedBox(
              width: 74,
              child: Text(g.date,
                  style: const TextStyle(
                      color: Ms10Colors.textFaint, fontSize: 10.5)),
            ),
            Expanded(
              child: Text(g.home,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 11.5)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text('${g.homeScore} - ${g.awayScore}',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                      fontSize: 11.5, fontWeight: FontWeight.bold)),
            ),
            Expanded(
              child: Text(g.away,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5)),
            ),
          ]),
        ),
    ]));
  }
}
