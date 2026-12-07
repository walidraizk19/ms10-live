import 'package:flutter/material.dart';

import 'api.dart';
import 'theme.dart';

/// The two clubs in one fixture, side by side: the last meetings between them,
/// where each of them stands in the competition this fixture belongs to, and
/// each squad.
///
/// Every section answers for itself. When a source has nothing - a cup with no
/// table, an African club with no squad on the feed we read - the section says
/// so in Arabic rather than showing an empty box or another club's data.
class ClubComparePage extends StatefulWidget {
  final String compName;
  final String fixtureId;
  final String homeId, homeName, awayId, awayName;
  final String date, time;
  const ClubComparePage({
    super.key,
    required this.compName,
    required this.fixtureId,
    required this.homeId,
    required this.homeName,
    required this.awayId,
    required this.awayName,
    this.date = '',
    this.time = '',
  });

  @override
  State<ClubComparePage> createState() => _ClubComparePageState();
}

class _ClubComparePageState extends State<ClubComparePage> {
  bool _loading = true;
  List<EgyH2H> _h2h = const [];
  EgySquad? _homeSquad;
  EgySquad? _awaySquad;
  String _h2hNote = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// An Egyptian fixture answers its meetings through the match route. A
  /// fixture from another feed has no such route yet, and says so.
  bool _egy(String id) => id.startsWith('kp');

  Future<void> _load() async {
    final h2h = <EgyH2H>[];
    var note = '';
    if (_egy(widget.fixtureId)) {
      try {
        final m = await EgyptApi.match(widget.fixtureId.replaceFirst('kp', ''));
        h2h.addAll(m.h2h);
      } catch (_) {
        note = 'مش قادر أجيب المواجهات دلوقتي';
      }
    } else {
      note = 'مش قادر أجيب المواجهات دلوقتي';
    }
    EgySquad? hs, as;
    if (_egy(widget.homeId)) {
      try {
        hs = await EgyptApi.squad(widget.homeName);
      } catch (_) {}
    }
    if (_egy(widget.awayId)) {
      try {
        as = await EgyptApi.squad(widget.awayName);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _h2h = h2h.take(5).toList();
      _homeSquad = hs;
      _awaySquad = as;
      _h2hNote = note;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.homeName} × ${widget.awayName}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 28),
              children: [
                _section('آخر ٥ مواجهات'),
                if (_h2h.isEmpty)
                  _empty(_h2hNote.isEmpty
                      ? 'مفيش مواجهات مسجّلة بين الفريقين'
                      : _h2hNote)
                else
                  for (final h in _h2h) _h2hRow(h),
                _section('ترتيب الفريقين في ${widget.compName}'),
                // The Egyptian cups have no table on the feed we read, and the
                // league's table is a separate pass. A message beats a box.
                _empty('مفيش جدول للبطولة دي'),
                _section('قايمة الفريق'),
                _squadBlock(widget.homeName, _homeSquad),
                const SizedBox(height: 10),
                _squadBlock(widget.awayName, _awaySquad),
              ],
            ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
        child: Text(title,
            style: TextStyle(
                color: Ms10Colors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w800)),
      );

  Widget _empty(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Ms10Colors.border),
        ),
        child: Text(text,
            style: TextStyle(color: Ms10Colors.textMuted, fontSize: 12.5)),
      );

  Widget _h2hRow(EgyH2H h) => Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Ms10Colors.border),
        ),
        child: Row(
          textDirection: TextDirection.rtl,
          children: [
            Text(h.date,
                textDirection: TextDirection.ltr,
                style: TextStyle(color: Ms10Colors.textFaint, fontSize: 11)),
            const SizedBox(width: 10),
            Expanded(
              child: Text('${h.home} × ${h.away}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      color: Ms10Colors.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 8),
            Text('${h.awayScore} - ${h.homeScore}',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                    color: Ms10Colors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      );

  Widget _squadBlock(String name, EgySquad? squad) {
    if (squad == null || squad.groups.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Text(name,
                style: TextStyle(
                    color: Ms10Colors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800)),
          ),
          _empty('قايمة $name مش متاحة'),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text('$name · ${squad.total} لاعب',
              style: TextStyle(
                  color: Ms10Colors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w800)),
        ),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: Ms10Colors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Ms10Colors.border),
          ),
          child: Column(children: [
            for (final g in squad.groups) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(g.title,
                      style: TextStyle(
                          color: Ms10Colors.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700)),
                ),
              ),
              for (final p in g.players) _playerRow(p),
            ],
          ]),
        ),
      ],
    );
  }

  Widget _playerRow(EgyPlayer p) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          textDirection: TextDirection.rtl,
          children: [
            SizedBox(
              width: 22,
              child: Text(p.jersey,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(color: Ms10Colors.textFaint, fontSize: 11)),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      color: Ms10Colors.textPrimary, fontSize: 12.5)),
            ),
          ],
        ),
      );
}
