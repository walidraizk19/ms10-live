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

class _ClubPageState extends State<ClubPage> with SingleTickerProviderStateMixin {
  bool _loading = true;
  bool _failed = false;
  bool _noCompetition = false;
  String _slug = '';
  List<ClubComp> _comps = const [];
  ClubBio? _bio;
  AnimationController? _typer;
  String _bioText = '';
  /// The club's own name from the server, when it has one: an Egyptian club
  /// must never be titled with ESPN's Latin spelling.
  String _serverName = '';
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
      // One call, one club. The server resolves whichever id the search handed
      // over and answers with the club's own name and every competition it is
      // in this season - the Egyptian ones from the feed that owns them, the
      // continental ones from ESPN. Nothing here decides what kind of club it
      // is; a client-side flag is what made the page depend on the entry point.
      final slugs = <String>[
        if (widget.club.slug.isNotEmpty) widget.club.slug,
        for (final x in widget.club.comps)
          if (x != widget.club.slug) x,
      ];
      final data =
          await ClubApi.page(widget.club.id, slugs, name: widget.club.name);
      if (!mounted) return;
      setState(() {
        if (data.nameAr.isNotEmpty) _serverName = data.nameAr;
        _comps = data.comps;
        if (data.comps.isNotEmpty) _slug = data.comps.first.slug;
        _noCompetition = data.comps.isEmpty;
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

  String get _displayName =>
      _serverName.isNotEmpty ? _serverName : widget.club.name;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_displayName)),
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
            _gapNote(),
        ],
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 14),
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
            _displayName,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
        ]),
      );

  Widget _initial() => Center(
        child: Text(
          _displayName.isEmpty ? '?' : _displayName.substring(0, 1),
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
    // The bio carries its own title from the encyclopedia, and for an Egyptian
    // club that title is the Latin spelling of the name. The Arabic name is
    // already above the card, so a title with no Arabic in it is dropped
    // rather than printed as the first line of an Arabic page.
    final rawTitle = bio.title.isEmpty ? _displayName : bio.title;
    final title =
        RegExp(r'[\u0600-\u06FF]').hasMatch(rawTitle) ? rawTitle : '';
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
          if (title.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(title,
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: Ms10Colors.textPrimary)),
          ],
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

  /// The honest gap: the club is real, the competition is not something we can
  /// source. Same idea as the empty competition state - name the gap, never
  /// fill it with a competition that may belong to someone else.
  Widget _gapNote() => Padding(
        padding: const EdgeInsets.fromLTRB(28, 28, 28, 8),
        child: Column(children: [
          Text('مش متاح',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Ms10Colors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('المصدر مش بيربط النادي ده ببطولة، ومش بنعرض بطولة مش متأكدين منها.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Ms10Colors.textMuted, height: 1.5)),
        ]),
      );

  Widget _note(String t) => Padding(
        padding: const EdgeInsets.all(28),
        child: Text(t,
            textAlign: TextAlign.center,
            style: TextStyle(color: Ms10Colors.textMuted)),
      );
}
