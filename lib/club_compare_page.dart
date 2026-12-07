import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'api.dart';
import 'theme.dart';

/// The two clubs in one fixture, side by side: the last meetings between them,
/// where each of them stands in the competition this fixture belongs to, and
/// each squad.
///
/// Every section answers for itself. When a source has nothing - a knockout cup
/// with no table, a club with no squad on the feed we read - the section says so
/// in Arabic rather than showing an empty box or another club's data.
class ClubComparePage extends StatefulWidget {
  final String compName;

  /// The competition the fixture belongs to, as the club page names it. It
  /// decides which table is asked for.
  final String slug;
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
    this.slug = '',
    this.date = '',
    this.time = '',
  });

  @override
  State<ClubComparePage> createState() => _ClubComparePageState();
}

/// The competitions whose table 365 carries, by the slug the club page uses.
/// A competition that is not here has no table to show: the two Egyptian cups
/// are knockouts, and the app says so instead of drawing an empty grid.
const _comp365 = <String, int>{'egy.c215': 552, 'egy.1': 552};

class _StandRow {
  final String name, logo, rank, played, points;
  /// The source's own club id, so the two clubs are found in a table by id and
  /// never by comparing an Arabic name with a Latin one.
  final String id;
  const _StandRow(this.name, this.logo, this.rank, this.played, this.points,
      [this.id = '']);
}

class _ClubComparePageState extends State<ClubComparePage> {
  bool _loading = true;
  List<EgyH2H> _h2h = const [];
  List<_StandRow> _table = const [];
  bool _tableAsked = false;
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
      // A fixture from another feed: ESPN's own record of the two clubs'
      // meetings. Empty here means they have not met, not that the call failed.
      h2h.addAll(await EspnClubApi.h2h(
          widget.slug, widget.homeId, widget.awayId));
    }

    final comp = _comp365[widget.slug];
    var table = <_StandRow>[];
    if (comp == null) {
      // No 365 table for this competition: ESPN's own table, the one the club
      // page's competitions come from. A knockout answers with no groups and
      // the screen says there is no table.
      for (final r in await EspnClubApi.standings(widget.slug)) {
        table.add(_StandRow(
          (r['name'] ?? '').toString(),
          (r['logo'] ?? '').toString(),
          (r['rank'] ?? '').toString(),
          (r['played'] ?? '').toString(),
          (r['points'] ?? '').toString(),
          (r['id'] ?? '').toString(),
        ));
      }
    }
    if (comp != null) {
      try {
        final r = await http
            .get(Uri.parse('$kServerBase/api/standings365?comp=$comp'))
            .timeout(const Duration(seconds: 25));
        if (r.statusCode == 200) {
          final d = json.decode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
          final groups = ((((d['content'] as Map?)?['standings'] as Map?)?['groups'])
                  as List?) ??
              const [];
          for (final g in groups) {
            final entries =
                (((g as Map)['standings'] as Map?)?['entries'] as List?) ?? const [];
            for (final e in entries) {
              final m = e as Map;
              final team = (m['team'] as Map?) ?? const {};
              String stat(String k) {
                for (final s in (m['stats'] as List? ?? const [])) {
                  if ((s as Map)['name'] == k) {
                    return (s['displayValue'] ?? '').toString();
                  }
                }
                return '';
              }

              final logos = (team['logos'] as List? ?? const []);
              table.add(_StandRow(
                (team['displayName'] ?? '').toString(),
                logos.isEmpty ? '' : ((logos.first as Map)['href'] ?? '').toString(),
                stat('rank'),
                stat('gamesPlayed'),
                stat('points'),
              ));
            }
          }
        }
      } catch (_) {}
    }

    EgySquad? hs, as;
    if (_egy(widget.homeId)) {
      try {
        hs = await EgyptApi.squad(widget.homeName);
      } catch (_) {}
    } else {
      hs = await _squadFor(widget.homeId, widget.homeName);
    }
    if (_egy(widget.awayId)) {
      try {
        as = await EgyptApi.squad(widget.awayName);
      } catch (_) {}
    } else {
      as = await _squadFor(widget.awayId, widget.awayName);
    }
    if (!mounted) return;
    setState(() {
      _h2h = h2h.take(5).toList();
      _table = table;
      _tableAsked = comp != null || table.isNotEmpty;
      _homeSquad = hs;
      _awaySquad = as;
      _h2hNote = note;
      _loading = false;
    });
  }

  /// A club's squad. The 365 route the Egyptian squads already use answers for
  /// a foreign club too, with the same Arabic group titles and with player
  /// photos; ESPN's own roster is the fallback when that route has nothing.
  /// Player names stay as the source spells them either way.
  Future<EgySquad?> _squadFor(String id, String name) async {
    try {
      final s = await ClubApi.squadOf(id, name, [widget.slug]);
      if (s.groups.isNotEmpty) {
        final groups = <EgySquadGroup>[];
        var total = 0;
        for (final g in s.groups) {
          final players = <EgyPlayer>[
            for (final p in g.players)
              EgyPlayer(
                id: '',
                name: p.name,
                jersey: p.jersey,
                pos: '',
                photo: p.photo,
                age: 0,
              ),
          ];
          if (players.isEmpty) continue;
          total += players.length;
          groups.add(EgySquadGroup(title: g.title, players: players));
        }
        if (groups.isNotEmpty) return EgySquad(groups: groups, total: total);
      }
    } catch (_) {}
    return EspnClubApi.squad(widget.slug, id);
  }

  /// The two clubs' own lines out of the table. Names come from two different
  /// feeds, so they are compared on letters that survive both spellings rather
  /// than on an exact string.
  String _key(String s) => s
      .replaceAll(RegExp(r'[\s\.\-]'), '')
      .replaceFirst(RegExp('^ال'), '')
      .toLowerCase();

  _StandRow? _rowForId(String id) {
    if (id.isEmpty) return null;
    for (final r in _table) {
      if (r.id == id) return r;
    }
    return null;
  }

  _StandRow? _rowFor(String name) {
    final k = _key(name);
    if (k.isEmpty) return null;
    for (final r in _table) {
      final rk = _key(r.name);
      if (rk.isEmpty) continue;
      if (rk == k || rk.contains(k) || k.contains(rk)) return r;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final homeRow = _rowForId(widget.homeId) ?? _rowFor(widget.homeName);
    final awayRow = _rowForId(widget.awayId) ?? _rowFor(widget.awayName);
    return Scaffold(
      appBar: AppBar(title: Text('${widget.homeName} × ${widget.awayName}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 28),
              children: [
                // Not "آخر ٥": a pair that has met four times in this
                // competition shows four, and the heading does not promise a
                // number the source never had.
                _section('آخر المواجهات'),
                if (_h2h.isEmpty)
                  _empty(_h2hNote.isEmpty
                      ? 'مفيش مواجهات مسجّلة بين الفريقين'
                      : _h2hNote)
                else
                  for (final h in _h2h) _h2hRow(h),
                _section('ترتيب الفريقين في ${widget.compName}'),
                if (homeRow == null && awayRow == null)
                  _empty(_tableAsked || _table.isEmpty
                      ? 'مفيش جدول للبطولة دي'
                      : 'الفريقين مش في جدول البطولة')
                else ...[
                  _standRow(widget.homeName, homeRow),
                  const SizedBox(height: 6),
                  _standRow(widget.awayName, awayRow),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                    child: Text('من جدول ${widget.compName}',
                        style: TextStyle(
                            color: Ms10Colors.textFaint, fontSize: 10.5)),
                  ),
                ],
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

  /// One club's line from the table: crest, name, then rank, played and points.
  Widget _standRow(String name, _StandRow? row) {
    final label = row?.name.isNotEmpty == true ? row!.name : name;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Ms10Colors.border),
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: Ms10Colors.crestTile,
              borderRadius: BorderRadius.circular(8),
            ),
            clipBehavior: Clip.antiAlias,
            child: (row?.logo ?? '').isEmpty
                ? const SizedBox.shrink()
                : Image.network(row!.logo,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(
                    color: Ms10Colors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700)),
          ),
          if (row == null)
            Text('مش في الجدول',
                style: TextStyle(color: Ms10Colors.textMuted, fontSize: 11))
          else ...[
            _stat('المركز', row.rank),
            _stat('لعب', row.played),
            _stat('نقاط', row.points),
          ],
        ],
      ),
    );
  }

  Widget _stat(String label, String value) => Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                    color: Ms10Colors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800)),
            Text(label,
                style: TextStyle(color: Ms10Colors.textFaint, fontSize: 9.5)),
          ],
        ),
      );

  /// One meeting. Each score sits beside its own club, the way the club page
  /// rows do it, so "3 - 2" never leaves you guessing whose goals are whose.
  Widget _h2hRow(EgyH2H h) => Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Ms10Colors.border),
        ),
        child: Column(
          children: [
            Row(
              textDirection: TextDirection.rtl,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Each score sits directly under the club that scored it, so
                // there is nothing to work out. Two numbers in the middle with
                // a club on either side was readable only if you already knew
                // the result.
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(h.home,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              color: Ms10Colors.textPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(h.homeScore,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                              color: Ms10Colors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(h.away,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.left,
                          style: TextStyle(
                              color: Ms10Colors.textPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(h.awayScore,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                              color: Ms10Colors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(h.date,
                textDirection: TextDirection.ltr,
                style: TextStyle(color: Ms10Colors.textFaint, fontSize: 10.5)),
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

  /// A jersey number only when the feed gives a real one: it hands out -1 for
  /// a player it does not know, and "-1" on a shirt reads as a bug.
  Widget _playerRow(EgyPlayer p) {
    final n = int.tryParse(p.jersey) ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          SizedBox(
            width: 22,
            child: n > 0
                ? Text('$n',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                        color: Ms10Colors.textFaint, fontSize: 11))
                : const SizedBox.shrink(),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style:
                    TextStyle(color: Ms10Colors.textPrimary, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}
