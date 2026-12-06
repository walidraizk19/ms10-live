import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'api.dart';
import 'club_sections.dart';
import 'detail.dart' show proxiedImageUrl;
import 'egypt_squad_page.dart';
import 'leagues.dart';
import 'models.dart';
import 'theme.dart';

/// A club page: its crest, who it is, and everything it has this season.
///
/// Layout is the same from every entry point - the crest big and centred, the
/// name under it, the biography under that, then the club's upcoming matches,
/// its previous ones, its squad and its news, each grouped under the
/// competition it belongs to.
class ClubPage extends StatefulWidget {
  final ClubHit club;
  const ClubPage({super.key, required this.club});
  @override
  State<ClubPage> createState() => _ClubPageState();
}

class _ClubPageState extends State<ClubPage> with SingleTickerProviderStateMixin {
  bool _loading = true;
  bool _failed = false;
  bool _noCompetition = false;
  String _slug = '';
  List<ClubComp> _comps = const [];
  ClubBio? _bio;
  AnimationController? _typer;
  String _bioText = '';
  int _shown = 0;
  String _newsImage = '';

  @override
  void initState() {
    super.initState();
    _slug = widget.club.slug;
    _load();
    _loadBio();
  }

  @override
  void dispose() {
    _typer?.dispose();
    super.dispose();
  }

  /// The bio writes itself out from the first character, the way someone would
  /// type it. It is driven by elapsed time, not by a tick counter, so a slow
  /// frame costs nothing: it still finishes on schedule. Tapping ends it at
  /// once, and reduced-motion shows the whole text immediately.
  void _startTyping(String text) {
    _bioText = text;
    if (!mounted) return;
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce || text.isEmpty) {
      setState(() => _shown = text.length);
      return;
    }
    _typer?.dispose();
    final ms = (text.length * 8).clamp(1200, 9000);
    final c = AnimationController(
        vsync: this, duration: Duration(milliseconds: ms));
    _typer = c;
    c.addListener(() {
      if (!mounted) return;
      final n = (c.value * text.length).floor();
      if (n != _shown) setState(() => _shown = n);
    });
    c.forward().whenComplete(() {
      if (mounted) setState(() => _shown = text.length);
    });
  }

  void _finishTyping() {
    _typer?.stop();
    if (_shown != _bioText.length) setState(() => _shown = _bioText.length);
  }

  Future<void> _loadBio() async {
    try {
      final b = await ClubApi.bio(widget.club.name);
      if (!mounted || b == null) return;
      // Wait for the crest so the page does not jump while the text runs.
      if (widget.club.logo.isNotEmpty) {
        try {
          await precacheImage(
              NetworkImage(proxiedImageUrl(widget.club.logo)), context);
        } catch (_) {}
        if (!mounted) return;
      }
      setState(() => _bio = b);
      _startTyping(b.text);
    } catch (_) {
      // keep the page as it is
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      if (widget.club.egypt) {
        final all = await ServerApi.egyptLive();
        final n = widget.club.name;
        final mine = all
            .where((m) =>
                m.homeAr.contains(n) ||
                m.awayAr.contains(n) ||
                m.home.toLowerCase().contains(n.toLowerCase()) ||
                m.away.toLowerCase().contains(n.toLowerCase()))
            .toList();
        if (!mounted) return;
        setState(() {
          _comps = [
            ClubComp(
              'egy.1',
              'الدوري المصري',
              [
                for (final m in mine)
                  ClubGame(
                    id: m.id,
                    dateUtc: m.startUtc.toUtc(),
                    state: m.state,
                    homeId: m.homeId,
                    homeName: m.homeAr,
                    homeLogo: m.homeLogo ?? '',
                    homeScore: m.homeScore,
                    awayId: m.awayId,
                    awayName: m.awayAr,
                    awayLogo: m.awayLogo ?? '',
                    awayScore: m.awayScore,
                  ),
              ],
            ),
          ];
          _slug = 'egy.1';
          _loading = false;
        });
        _loadNewsImage();
        return;
      }
      // The search names the competition when it can. When it cannot (ESPN
      // files a lot of African clubs under a friendly), ask the server for the
      // club's own league list instead of giving up on the club.
      if (_slug.isEmpty) {
        _slug = await ClubApi.leagues(widget.club.id);
      }
      final all = await ClubApi.leagueList(widget.club.id);
      if (_slug.isEmpty) {
        _slug = all.isNotEmpty
            ? (all.firstWhere((x) => RegExp(r'^[a-z]{2,6}\.1$').hasMatch(x),
                orElse: () => all.first))
            : '';
      }
      if (_slug.isEmpty) {
        if (!mounted) return;
        setState(() {
          _noCompetition = true;
          _loading = false;
        });
        return;
      }
      final slugs = <String>[
        _slug,
        for (final x in all)
          if (x != _slug) x,
      ];
      final comps = await ClubApi.competitions(widget.club.id, slugs);
      if (!mounted) return;
      setState(() {
        _comps = comps;
        _loading = false;
      });
      _loadNewsImage();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  /// One call for the news card's picture, so the card looks like news before
  /// it is opened. A club with no news keeps the plain card.
  Future<void> _loadNewsImage() async {
    try {
      final items = await ClubApi.newsOf(widget.club.id, widget.club.name, [_slug]);
      if (!mounted || items.isEmpty) return;
      final img = items.first.image;
      if (img.isNotEmpty) setState(() => _newsImage = img);
    } catch (_) {
      // the card still opens the news page
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.club.name)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          _header(),
          _bioCard(),
          if (_loading)
            Padding(
              padding: EdgeInsets.all(40),
              child:
                  Center(child: CircularProgressIndicator(color: Ms10Colors.cyan)),
            )
          else if (_failed)
            _note('تعذر تحميل مباريات النادي')
          else if (_noCompetition)
            _note('مش لاقيين مسابقة للنادي ده')
          else ...[
            ..._matchSections(),
            _squadCard(),
            _newsCard(),
          ],
        ],
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 10),
        child: Column(children: [
          SizedBox(
            width: 96,
            height: 96,
            child: widget.club.logo.isEmpty
                ? _initial()
                : Image.network(proxiedImageUrl(widget.club.logo),
                    width: 96,
                    height: 96,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => _initial()),
          ),
          const SizedBox(height: 12),
          Text(
            widget.club.name,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            widget.club.egypt ? 'الدوري المصري' : leagueNameAr(_slug),
            textAlign: TextAlign.center,
            style: TextStyle(color: Ms10Colors.textMuted, fontSize: 12),
          ),
        ]),
      );

  Widget _initial() => Center(
        child: Text(
          widget.club.name.isEmpty ? '?' : widget.club.name.substring(0, 1),
          style: TextStyle(
              color: Ms10Colors.textMuted,
              fontSize: 40,
              fontWeight: FontWeight.bold),
        ),
      );

  Widget _bioCard() {
    final bio = _bio;
    if (bio == null) return const SizedBox.shrink();
    final title = bio.title.isEmpty ? widget.club.name : bio.title;
    final text = bio.text;
    final shown = text.substring(0, _shown.clamp(0, text.length));
    final typing = _shown < text.trimRight().length;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finishTyping,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Ms10Colors.borderStrong),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.menu_book_outlined, size: 16, color: Ms10Colors.cyan),
            const SizedBox(width: 6),
            const Text('السيرة الذاتية',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          ]),
          const SizedBox(height: 8),
          Text(title,
              style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: Ms10Colors.textPrimary)),
          const SizedBox(height: 6),
          Text(
            shown,
            style: TextStyle(
                color: Ms10Colors.textMuted, fontSize: 12.5, height: 1.6),
          ),
          if (typing)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('اضغط لإظهار السيرة كاملة',
                  style: TextStyle(color: Ms10Colors.textFaint, fontSize: 11)),
            ),
        ]),
      ),
    );
  }

  // ---------- matches, grouped under the competition they are played in ----

  List<Widget> _matchSections() {
    final upcoming = _grouped(upcoming: true);
    final previous = _grouped(upcoming: false);
    return [
      _sectionTitle('مباريات الفريق القادمة'),
      if (upcoming.isEmpty)
        _emptyLine('مفيش مباريات قادمة معروفة للنادي ده')
      else
        ...upcoming,
      _sectionTitle('المباريات السابقة'),
      if (previous.isEmpty)
        _emptyLine('مفيش مباريات سابقة معروفة للنادي ده')
      else
        ...previous,
    ];
  }

  /// Group the club's matches by competition. Upcoming: soonest first, and the
  /// competition whose next match is soonest comes first. Previous: the most
  /// recent first, in the same way.
  List<Widget> _grouped({required bool upcoming}) {
    final bySlug = <String, List<ClubGame>>{};
    for (final c in _comps) {
      for (final g in c.games) {
        final past = g.state == 'post';
        if (past == upcoming) continue;
        bySlug.putIfAbsent(c.slug, () => []).add(g);
      }
    }
    final entries = bySlug.entries.toList();
    for (final e in entries) {
      e.value.sort((a, b) =>
          upcoming ? a.dateUtc.compareTo(b.dateUtc) : b.dateUtc.compareTo(a.dateUtc));
    }
    entries.sort((a, b) {
      final x = a.value.first.dateUtc, y = b.value.first.dateUtc;
      return upcoming ? x.compareTo(y) : y.compareTo(x);
    });
    final out = <Widget>[];
    for (final e in entries) {
      out.add(_compHeader(e.key));
      for (final g in e.value) {
        out.add(_matchRow(g, upcoming: upcoming));
      }
    }
    return out;
  }

  Widget _compHeader(String slug) {
    final def = leagueDef(slug);
    final logo = def?.logoUrl ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Row(children: [
        if (logo.isEmpty)
          const SizedBox.shrink()
        else
          // Competition crests are drawn for white backgrounds; give them the
          // same themed chip the league headers use.
          Container(
            width: 24,
            height: 24,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: Ms10Colors.crestTile,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Image.network(logo,
                errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(leagueNameAr(slug),
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Ms10Colors.textPrimary)),
        ),
      ]),
    );
  }

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
        child: Text(t,
            style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Ms10Colors.textPrimary)),
      );

  Widget _emptyLine(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        child: Text(t,
            style: TextStyle(color: Ms10Colors.textMuted, fontSize: 12.5)),
      );

  Widget _note(String t) => Padding(
        padding: const EdgeInsets.all(28),
        child: Text(t,
            textAlign: TextAlign.center,
            style: TextStyle(color: Ms10Colors.textMuted)),
      );

  /// One match. The club's own score is always the left number and a win, draw
  /// or loss tag says whose it is, so "2-1" never leaves you guessing.
  Widget _matchRow(ClubGame g, {required bool upcoming}) {
    final isHome = g.homeId == widget.club.id ||
        g.homeName == widget.club.name ||
        g.homeName.contains(widget.club.name) ||
        widget.club.name.contains(g.homeName) && g.homeName.isNotEmpty;
    final oppName = isHome ? g.awayName : g.homeName;
    final oppCrest = isHome ? g.awayLogo : g.homeLogo;
    final sf = isHome ? g.homeScore : g.awayScore;
    final sa = isHome ? g.awayScore : g.homeScore;
    final d = g.dateUtc.toLocal();
    final date = '${d.day}/${d.month}';
    final time = d.hour.toString().padLeft(2, '0') +
        ':' +
        d.minute.toString().padLeft(2, '0');
    final played = !upcoming && sf.isNotEmpty && sa.isNotEmpty;
    final f = int.tryParse(sf);
    final a = int.tryParse(sa);
    String tag = '';
    Color tagColor = Ms10Colors.textMuted;
    if (played && f != null && a != null) {
      if (f > a) {
        tag = 'فوز';
        tagColor = Ms10Colors.cyan;
      } else if (f < a) {
        tag = 'خسارة';
        tagColor = Ms10Colors.liveRed;
      } else {
        tag = 'تعادل';
      }
    }
    // ESPN leaves the logo empty for a lot of African clubs; 365 answers by
    // name, and when neither has one the monogram stands in - never another
    // club's badge.
    final badge = oppCrest.isNotEmpty
        ? oppCrest
        : '$kServerBase/api/crest365?team=${Uri.encodeComponent(oppName)}';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: g.state == 'in'
                ? Ms10Colors.liveRed.withValues(alpha: 0.5)
                : Ms10Colors.border),
      ),
      child: Row(children: [
        SizedBox(
          width: 28,
          height: 28,
          child: Image.network(proxiedImageUrl(badge),
              errorBuilder: (_, __, ___) => Center(
                    child: Text(
                      oppName.isEmpty ? '?' : oppName.substring(0, 1),
                      style: TextStyle(
                          color: Ms10Colors.textMuted,
                          fontSize: 13,
                          fontWeight: FontWeight.bold),
                    ),
                  )),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${isHome ? 'ضد' : 'خارج'} $oppName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Ms10Colors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(g.state == 'in' ? 'مباشر' : (upcoming ? '$date • $time' : date),
                  // "8/1" reads as "1/8" inside an Arabic paragraph: the slash
                  // lets the two numbers swap places. The date is Latin text,
                  // so it is laid out left to right on its own.
                  textDirection: g.state == 'in' ? null : ui.TextDirection.ltr,
                  style: TextStyle(
                      color: Ms10Colors.textFaint, fontSize: 11)),
            ],
          ),
        ),
        if (played)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$sf - $sa',
                // The dash between two digits reorders them in an Arabic
                // paragraph; the club's own score is always the left number.
                textDirection: ui.TextDirection.ltr,
                style: TextStyle(
                    color: Ms10Colors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 14),
              ),
              if (tag.isNotEmpty)
                Text(tag,
                    style: TextStyle(
                        color: tagColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700)),
            ],
          ),
      ]),
    );
  }

  // ---------- the club's own cards ----------------------------------------

  Widget _squadCard() => _bigCard(
        title: 'الفريق',
        subtitle: 'قايمة اللاعبين والجهاز الفني',
        image: widget.club.logo,
        roundImage: true,
        onTap: () {
          Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => widget.club.egypt
                ? EgyptSquadPage(clubName: widget.club.name)
                : ClubSquadPage(
                    id: widget.club.id,
                    name: widget.club.name,
                    slug: _slug,
                  ),
          ));
        },
      );

  Widget _newsCard() => _bigCard(
        title: 'أخبار الفريق',
        subtitle: 'آخر أخبار النادي من كل المصادر',
        image: _newsImage,
        roundImage: false,
        onTap: () {
          Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ClubNewsPage(
              id: widget.club.id,
              name: widget.club.name,
              slug: _slug,
            ),
          ));
        },
      );

  Widget _bigCard({
    required String title,
    required String subtitle,
    required String image,
    required bool roundImage,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Ms10Colors.borderStrong),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!roundImage && image.isNotEmpty)
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(image,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(height: 0)),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              if (roundImage)
                SizedBox(
                  width: 40,
                  height: 40,
                  child: image.isEmpty
                      ? Icon(Icons.groups_outlined,
                          color: Ms10Colors.textMuted)
                      : Image.network(proxiedImageUrl(image),
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => Icon(
                              Icons.groups_outlined,
                              color: Ms10Colors.textMuted)),
                ),
              if (roundImage) const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Ms10Colors.textPrimary)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(
                            fontSize: 11.5, color: Ms10Colors.textMuted)),
                  ],
                ),
              ),
              Icon(Icons.chevron_left, color: Ms10Colors.textMuted),
            ]),
          ),
        ]),
      ),
    );
  }
}
