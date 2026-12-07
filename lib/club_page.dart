import 'package:flutter/material.dart';

import 'api.dart';
import 'club_matches_page.dart';
import 'club_sections.dart';
import 'detail.dart' show proxiedImageUrl;
import 'egypt_squad_page.dart';
import 'leagues.dart';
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

/// ESPN's own id for the Egyptian clubs that are in a continental competition
/// this season. The Egyptian league numbers them its own way, so the club page
/// needs the other id to ask for those fixtures; a club that is not in one
/// simply comes back with nothing and no section is drawn.
const _espnIds = <String, String>{
  'الأهلي': '10207',
  'الزمالك': '8392',
  'بيراميدز': '20220',
  'زد إف سي': '132883',
};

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
        // The Egyptian feed carries the domestic competitions only. The
        // continental ones - the Confederation Cup, the Champions League - are
        // ESPN's, filed under its own id for the same club, so they are
        // fetched and gathered inside the same page rather than making the
        // club look like two entries.
        final comps = <ClubComp>[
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
        // ESPN's id for the same club, and the continental competitions it is
        // in this season. The server sends both with the search result; the
        // table below is the same ids held here so the page gathers them even
        // before the server answers with them.
        final espnId = widget.club.espnId.isNotEmpty
            ? widget.club.espnId
            : (_espnIds[widget.club.name] ?? '');
        final extra = <String>[];
        void want(String s) {
          if (s.isEmpty || s == 'egy.1' || extra.contains(s)) return;
          extra.add(s);
        }

        for (final s in widget.club.comps) {
          want(s);
        }
        if (extra.isEmpty) {
          want('caf.confed');
          want('caf.champions');
        }
        if (espnId.isNotEmpty && extra.isNotEmpty) {
          try {
            final more = await ClubApi.competitions(espnId, extra);
            for (final c in more) {
              if (c.games.isNotEmpty) comps.add(c);
            }
          } catch (_) {
            // the domestic league still opens
          }
        }
        if (!mounted) return;
        setState(() {
          _comps = comps;
          _slug = 'egy.1';
          _loading = false;
        });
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
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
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
          _tileRow(),
          _bioCard(),
          if (_loading)
            Padding(
              padding: EdgeInsets.all(24),
              child:
                  Center(child: CircularProgressIndicator(color: Ms10Colors.cyan)),
            )
          else if (_failed)
            _note('تعذر تحميل مباريات النادي')
          else if (_noCompetition)
            _note('مش لاقيين مسابقة للنادي ده'),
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
            _compLine(),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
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

  /// The competitions the club actually has matches in, in one line under its
  /// name. It fills in as the competitions load, so the club never claims a
  /// competition it has nothing in.
  String _compLine() {
    final names = <String>[];
    for (final c in _comps) {
      final n = leagueNameAr(c.slug);
      if (n.isNotEmpty && !names.contains(n)) names.add(n);
    }
    if (names.isEmpty) {
      return widget.club.egypt ? 'الدوري المصري' : leagueNameAr(_slug);
    }
    return names.join(' · ');
  }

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

  // ---------- the row of tiles ---------------------------------------------

  /// Four tiles across, in the spirit of the home screen's strip: القادمة،
  /// السابقة، الفريق، الأخبار. The row is RTL like everything else, so it
  /// starts from the right, and each tile opens its own screen.
  Widget _tileRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
      child: Row(
        children: [
          Expanded(
              child: _tile('القادمة', Icons.event_available_outlined,
                  () => _openMatches(true))),
          const SizedBox(width: 8),
          Expanded(
              child: _tile('السابقة', Icons.history,
                  () => _openMatches(false))),
          const SizedBox(width: 8),
          Expanded(child: _tile('الفريق', Icons.groups_outlined, _openSquad)),
          const SizedBox(width: 8),
          Expanded(
              child: _tile('الأخبار', Icons.newspaper_outlined, _openNews)),
        ],
      ),
    );
  }

  Widget _tile(String label, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 74,
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Ms10Colors.borderStrong),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 21, color: Ms10Colors.cyan),
            const SizedBox(height: 5),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Ms10Colors.textPrimary)),
          ],
        ),
      ),
    );
  }

  void _openMatches(bool upcoming) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ClubMatchesPage(
        club: widget.club,
        comps: _comps,
        upcoming: upcoming,
      ),
    ));
  }

  void _openSquad() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => widget.club.egypt
          ? EgyptSquadPage(clubName: widget.club.name)
          : ClubSquadPage(
              id: widget.club.id,
              name: widget.club.name,
              slug: _slug,
            ),
    ));
  }

  void _openNews() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ClubNewsPage(
        id: widget.club.id,
        name: widget.club.name,
        slug: _slug,
      ),
    ));
  }

  Widget _note(String t) => Padding(
        padding: const EdgeInsets.all(28),
        child: Text(t,
            textAlign: TextAlign.center,
            style: TextStyle(color: Ms10Colors.textMuted)),
      );
}
