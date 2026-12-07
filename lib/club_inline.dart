import 'package:flutter/material.dart';

import 'api.dart';
import 'club_compare_page.dart';
import 'detail.dart' show proxiedImageUrl;
import 'leagues.dart';
import 'theme.dart';

/// The club page's four sections, drawn open on the page itself.
///
/// Each one is a header with a count and, when there is more than fits, a way
/// to the full screen that already exists. Nothing here is behind a tap to
/// open: the page is read top to bottom.
class ClubSectionHead extends StatelessWidget {
  final String title;
  final IconData icon;
  final String? trailing;
  final VoidCallback? onSeeAll;
  const ClubSectionHead({
    super.key,
    required this.title,
    required this.icon,
    this.trailing,
    this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 8),
      child: Row(children: [
        Icon(icon, size: 17, color: Ms10Colors.cyan),
        const SizedBox(width: 7),
        Text(title,
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Ms10Colors.textPrimary)),
        if (trailing != null && trailing!.isNotEmpty) ...[
          const SizedBox(width: 8),
          Text(trailing!,
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Ms10Colors.textFaint)),
        ],
        const Spacer(),
        if (onSeeAll != null)
          GestureDetector(
            onTap: onSeeAll,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('الكل',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Ms10Colors.cyan)),
                const SizedBox(width: 2),
                Icon(Icons.chevron_left, size: 16, color: Ms10Colors.cyan),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// An Arabic count: 1 is singular, 3 to 10 take the plural, and above that the
/// singular again. The number and its noun are one run so they cannot be
/// reordered by the paragraph's direction.
String arabicCount(int n, String one, String few, String many) {
  final noun = n == 1 ? one : (n >= 3 && n <= 10 ? few : many);
  return '$n $noun';
}

/// A line for a section that has nothing to show. It says the section is
/// empty, never that the club has none of the thing.
class ClubSectionNote extends StatelessWidget {
  final String text;
  const ClubSectionNote(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
        child: Text(text,
            style: TextStyle(
                fontSize: 12.5, height: 1.5, color: Ms10Colors.textMuted)),
      );
}

// ---------- matches -------------------------------------------------------

/// The club's matches in one direction, grouped under the competition they are
/// played in. Compact rows: the same positional rule as the full screen - home
/// on the right, away on the left, the score in the middle.
class ClubMatchesInline extends StatelessWidget {
  final ClubHit club;
  final List<ClubComp> comps;
  final bool upcoming;
  final int limit;
  final String title;
  final IconData icon;
  final VoidCallback onSeeAll;
  const ClubMatchesInline({
    super.key,
    required this.club,
    required this.comps,
    required this.upcoming,
    required this.limit,
    required this.title,
    required this.icon,
    required this.onSeeAll,
  });

  List<MapEntry<ClubComp, List<ClubGame>>> _grouped() {
    final out = <MapEntry<ClubComp, List<ClubGame>>>[];
    for (final c in comps) {
      final gs = c.games.where((g) => (g.state == 'post') != upcoming).toList();
      if (gs.isEmpty) continue;
      gs.sort((a, b) => upcoming
          ? a.dateUtc.compareTo(b.dateUtc)
          : b.dateUtc.compareTo(a.dateUtc));
      out.add(MapEntry(c, gs));
    }
    out.sort((a, b) {
      final x = a.value.first.dateUtc, y = b.value.first.dateUtc;
      return upcoming ? x.compareTo(y) : y.compareTo(x);
    });
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final groups = _grouped();
    if (groups.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClubSectionHead(title: title, icon: icon),
          ClubSectionNote(upcoming
              ? 'مفيش مباريات قادمة معروفة للنادي ده.'
              : 'مفيش مباريات سابقة معروفة للنادي ده.'),
        ],
      );
    }
    final total = groups.fold<int>(0, (n, e) => n + e.value.length);
    final rows = <Widget>[];
    var shown = 0;
    for (final e in groups) {
      if (shown >= limit) break;
      rows.add(_compLine(e.key));
      for (final g in e.value) {
        if (shown >= limit) break;
        rows.add(_InlineMatchRow(club: club, comp: e.key, game: g, upcoming: upcoming));
        shown++;
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClubSectionHead(
        title: title,
        icon: icon,
        trailing: arabicCount(total, 'مباراة', 'مباريات', 'مباراة'),
        onSeeAll: onSeeAll,
      ),
      ...rows,
    ]);
  }

  Widget _compLine(ClubComp c) {
    final def = leagueDef(c.slug);
    final logo = c.logo.isNotEmpty ? c.logo : (def?.logoUrl ?? '');
    final name = c.nameAr.isNotEmpty ? c.nameAr : leagueNameAr(c.slug);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      child: Row(children: [
        if (logo.isEmpty)
          const SizedBox.shrink()
        else
          Container(
            width: 18,
            height: 18,
            padding: const EdgeInsets.all(1.5),
            decoration: BoxDecoration(
              color: Ms10Colors.crestTile,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Image.network(logo,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Ms10Colors.textMuted)),
        ),
      ]),
    );
  }
}

class _InlineMatchRow extends StatelessWidget {
  final ClubHit club;
  final ClubComp comp;
  final ClubGame game;
  final bool upcoming;
  const _InlineMatchRow({
    required this.club,
    required this.comp,
    required this.game,
    required this.upcoming,
  });

  bool get _isHome {
    final ids = <String>{
      club.id,
      'kp${club.id}',
      if (club.espnId.isNotEmpty) club.espnId,
    };
    if (ids.contains(game.homeId)) return true;
    if (ids.contains(game.awayId)) return false;
    final n = club.name;
    if (n.isEmpty) return false;
    if (game.homeName.contains(n) ||
        (n.contains(game.homeName) && game.homeName.isNotEmpty)) {
      return true;
    }
    if (game.awayName.contains(n) ||
        (n.contains(game.awayName) && game.awayName.isNotEmpty)) {
      return false;
    }
    return false;
  }

  String _ar(String raw) {
    final t = teamNameAr(raw);
    return t.isNotEmpty ? t : raw;
  }

  /// A crest comes from the club's own record first, then the provider that
  /// owns the club; a monogram stands in rather than another club's badge.
  String _crestFor(String logo, String raw, bool ours) {
    if (logo.isNotEmpty) return logo;
    if (ours && club.logo.isNotEmpty) return club.logo;
    if (raw.isEmpty) return '';
    return '$kServerBase/api/crest365?team=${Uri.encodeComponent(raw)}';
  }

  void _openCompare(BuildContext ctx) {
    Navigator.of(ctx).push(MaterialPageRoute(
        builder: (_) => ClubComparePage(
              compName: comp.nameAr.isNotEmpty
                  ? comp.nameAr
                  : leagueNameAr(comp.slug),
              slug: comp.slug,
              fixtureId: game.id,
              homeId: game.homeId,
              homeName: _ar(game.homeName),
              awayId: game.awayId,
              awayName: _ar(game.awayName),
            )));
  }

  @override
  Widget build(BuildContext context) {
    final isHome = _isHome;
    final played = !upcoming && game.homeScore.isNotEmpty && game.awayScore.isNotEmpty;
    final score = played ? '${game.awayScore} - ${game.homeScore}' : '';
    final d = game.dateUtc.toLocal();
    final time =
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final middle = game.state == 'in'
        ? (score.isNotEmpty ? score : 'مباشر')
        : (played ? score : time);
    return GestureDetector(
      onTap: () => _openCompare(context),
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2.5),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
              color: game.state == 'in'
                  ? Ms10Colors.liveRed.withValues(alpha: 0.5)
                  : Ms10Colors.border),
        ),
        child: Row(
          textDirection: TextDirection.rtl,
          children: [
            Expanded(
                child: _side(_ar(game.homeName),
                    proxiedImageUrl(_crestFor(game.homeLogo, game.homeName, isHome)),
                    right: true)),
            const SizedBox(width: 6),
            SizedBox(
              width: 54,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(middle,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: game.state == 'in'
                            ? Ms10Colors.liveRed
                            : Ms10Colors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5)),
                Text('${d.day}/${d.month}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                        color: Ms10Colors.textFaint,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
            const SizedBox(width: 6),
            Expanded(
                child: _side(_ar(game.awayName),
                    proxiedImageUrl(_crestFor(game.awayLogo, game.awayName, !isHome)),
                    right: false)),
          ],
        ),
      ),
    );
  }

  Widget _side(String name, String crest, {required bool right}) {
    var n = name.trim();
    if (n.startsWith('ال') && n.length > 3) n = n.substring(2);
    final letter = n.isEmpty ? '?' : n.substring(0, 1);
    final badge = Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: Ms10Colors.surface,
        borderRadius: BorderRadius.circular(7),
      ),
      clipBehavior: Clip.antiAlias,
      child: crest.isEmpty
          ? Center(
              child: Text(letter,
                  style: TextStyle(
                      color: Ms10Colors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.bold)))
          : Image.network(crest,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Center(
                  child: Text(letter,
                      style: TextStyle(
                          color: Ms10Colors.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.bold)))),
    );
    final label = Flexible(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: right ? Alignment.centerRight : Alignment.centerLeft,
        child: Text(name,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
                color: Ms10Colors.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w700)),
      ),
    );
    return Row(
      textDirection: TextDirection.rtl,
      mainAxisAlignment: right ? MainAxisAlignment.start : MainAxisAlignment.end,
      children: right
          ? [badge, const SizedBox(width: 5), label]
          : [label, const SizedBox(width: 5), badge],
    );
  }
}

// ---------- squad ---------------------------------------------------------

/// The club's squad as it stands on the page: the coach, then the players in
/// the order the source groups them. The full screen carries everyone.
class ClubSquadInline extends StatefulWidget {
  final ClubHit club;
  final String slug;
  final int limit;
  final VoidCallback onSeeAll;
  const ClubSquadInline({
    super.key,
    required this.club,
    required this.slug,
    required this.limit,
    required this.onSeeAll,
  });
  @override
  State<ClubSquadInline> createState() => _ClubSquadInlineState();
}

class _Row {
  final String group, name, jersey, photo;
  const _Row(this.group, this.name, this.jersey, this.photo);
}

class _ClubSquadInlineState extends State<ClubSquadInline> {
  bool _loading = true;
  bool _failed = false;
  String _coach = '';
  int _total = 0;
  List<_Row> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      if (widget.club.egypt) {
        final res = await EgyptApi.squad(widget.club.name);
        final rows = <_Row>[];
        for (final g in res.groups) {
          for (final p in g.players) {
            rows.add(_Row(g.title, p.name, p.jersey, p.photo));
          }
        }
        if (!mounted) return;
        setState(() {
          _rows = rows;
          _total = rows.length;
          _loading = false;
        });
        return;
      }
      final s = await ClubApi.squadOf(widget.club.id, widget.club.name, [widget.slug]);
      final rows = <_Row>[];
      for (final g in s.groups) {
        for (final p in g.players) {
          rows.add(_Row(g.title, p.name, p.jersey, p.photo));
        }
      }
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _total = rows.length;
        _coach = s.coachNameAr.isNotEmpty ? s.coachNameAr : s.coachName;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  Widget _headed(String? count, Widget body) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClubSectionHead(
              title: 'الفريق',
              icon: Icons.groups_outlined,
              trailing: count,
              onSeeAll: widget.onSeeAll),
          body,
        ],
      );

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return _headed(null, const _SectionLoading());
    }
    if (_failed) {
      return _headed(null, const ClubSectionNote('تعذر تحميل الفريق.'));
    }
    if (_rows.isEmpty && _coach.isEmpty) {
      return _headed(
          null, const ClubSectionNote('مفيش قايمة فريق متاحة للنادي ده.'));
    }
    final shown = _rows.take(widget.limit).toList();
    final out = <Widget>[];
    if (_coach.isNotEmpty) {
      out.add(Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2.5),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: Ms10Colors.cardRaised,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: Ms10Colors.borderStrong),
        ),
        child: Row(children: [
          Icon(Icons.sports_outlined, size: 16, color: Ms10Colors.cyan),
          const SizedBox(width: 8),
          Text('المدرب',
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Ms10Colors.textFaint)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_coach,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Ms10Colors.textPrimary)),
          ),
        ]),
      ));
    }
    String lastGroup = _coach.isNotEmpty ? 'الجهاز الفني' : '';
    for (final r in shown) {
      if (r.group.isNotEmpty && r.group != lastGroup) {
        lastGroup = r.group;
        out.add(Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 3),
          child: Text(r.group,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Ms10Colors.textMuted)),
        ));
      }
      out.add(_playerRow(r));
    }
    return _headed(
        arabicCount(_total, 'لاعب', 'لاعبين', 'لاعب'),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: out));
  }

  Widget _playerRow(_Row r) {
    final initial = r.name.isEmpty ? '?' : r.name.substring(0, 1);
    final fallback = Container(
      color: Ms10Colors.surface,
      alignment: Alignment.center,
      child: Text(initial,
          style: TextStyle(
              color: Ms10Colors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.bold)),
    );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2.5),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: Ms10Colors.border),
      ),
      child: Row(children: [
        SizedBox(
          width: 28,
          height: 28,
          child: ClipOval(
            child: r.photo.isEmpty
                ? fallback
                : Image.network(r.photo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => fallback),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 26,
          child: Text(r.jersey,
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                  color: Ms10Colors.textFaint,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(r.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: Ms10Colors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

// ---------- news ----------------------------------------------------------

class ClubNewsInline extends StatefulWidget {
  final ClubHit club;
  final String slug;
  final int limit;
  final VoidCallback onSeeAll;
  const ClubNewsInline({
    super.key,
    required this.club,
    required this.slug,
    required this.limit,
    required this.onSeeAll,
  });
  @override
  State<ClubNewsInline> createState() => _ClubNewsInlineState();
}

class _ClubNewsInlineState extends State<ClubNewsInline> {
  bool _loading = true;
  bool _failed = false;
  List<ClubNewsItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items =
          await ClubApi.newsOf(widget.club.id, widget.club.name, [widget.slug]);
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  String _when(String iso) {
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '';
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 60) return 'دلوقتي';
    if (diff.inHours < 24) return 'من ${diff.inHours} ساعة';
    if (diff.inDays < 7) return 'من ${diff.inDays} يوم';
    return '${d.day}/${d.month}/${d.year}';
  }

  Widget _headed(String? count, Widget body) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClubSectionHead(
              title: 'الأخبار',
              icon: Icons.newspaper_outlined,
              trailing: count,
              onSeeAll: widget.onSeeAll),
          body,
        ],
      );

  @override
  Widget build(BuildContext context) {
    if (_loading) return _headed(null, const _SectionLoading());
    if (_failed) {
      return _headed(null, const ClubSectionNote('تعذر تحميل الأخبار.'));
    }
    if (_items.isEmpty) {
      return _headed(
          null, const ClubSectionNote('مفيش أخبار متاحة للنادي ده دلوقتي.'));
    }
    final shown = _items.take(widget.limit).toList();
    return _headed(
        arabicCount(_items.length, 'خبر', 'أخبار', 'خبر'),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final n in shown) _card(n),
        ]));
  }

  Widget _card(ClubNewsItem n) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Ms10Colors.border),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (n.image.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 84,
                height: 56,
                child: Image.network(n.image,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                        color: Ms10Colors.surface,
                        child: Icon(Icons.newspaper_outlined,
                            size: 16, color: Ms10Colors.textFaint))),
              ),
            ),
          if (n.image.isNotEmpty) const SizedBox(width: 9),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(n.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: Ms10Colors.textPrimary,
                          fontSize: 12.5,
                          height: 1.4,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  Row(children: [
                    Flexible(
                      child: Text(n.source,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: Ms10Colors.cyan,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 6),
                    Text(_when(n.published),
                        style: TextStyle(
                            color: Ms10Colors.textFaint, fontSize: 10.5)),
                  ]),
                ]),
          ),
        ]),
      );
}

class _SectionLoading extends StatelessWidget {
  const _SectionLoading();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: Ms10Colors.cyan),
          ),
        ),
      );
}
