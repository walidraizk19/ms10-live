import 'package:flutter/material.dart';

import 'api.dart';
import 'club_inline.dart';
import 'club_matches_page.dart';
import 'club_sections.dart';
import 'detail.dart' show proxiedImageUrl;
import 'egypt_squad_page.dart';
import 'leagues.dart';
import 'theme.dart';

/// A club page: its crest, who it is, and everything it has this season.
///
/// The page reads top to bottom. The crest and the name, the biography
/// straight under them, then the four labels - القادمة، السابقة، الفريق،
/// الأخبار - and under those the four sections themselves, open, one after
/// another. The labels are labels: nothing is hidden behind them, and tapping
/// one only scrolls the page to its section.
///
/// The competition the club plays in sits behind all of it as a watermark, and
/// every piece of text on the page sits either on the base colour or on an
/// opaque card, so the crest never comes between the reader and a word.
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

  /// One anchor per section, in the order of the labels.
  final List<GlobalKey> _secKeys = List.generate(4, (_) => GlobalKey());

  /// The squad and the news are asked for here, in initState, before the page
  /// has drawn a single crest. The calls that carry the words are in flight
  /// first; the badges queue behind them.
  late final Future<SquadData> _squadFuture =
      fetchSquadData(widget.club, widget.club.slug);
  late final Future<List<ClubNewsItem>> _newsFuture =
      ClubApi.newsOf(widget.club.id, widget.club.name, [widget.club.slug]);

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

  /// The crest that sits behind the page: the competition's own when the
  /// source that owns the competition sends one, otherwise the app's league
  /// table. Never a club crest - the club's own badge is in the header.
  String _bgLogo() {
    for (final c in _comps) {
      if (c.logo.isNotEmpty) return c.logo;
    }
    final def = leagueDef(_slug);
    return def?.logoUrl ?? '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_displayName)),
      body: Stack(
        children: [
          _background(),
          ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              _header(),
              _bioCard(),
              _tileRow(),
              _section(0, 'القادمة', Icons.event_available_outlined,
                  _matches(true), withHead: !_matchesInline),
              _section(1, 'السابقة', Icons.history, _matches(false),
                  withHead: !_matchesInline),
              _section(2, 'الفريق', Icons.groups_outlined, _squad()),
              _section(3, 'الأخبار', Icons.newspaper_outlined, _news()),
            ],
          ),
        ],
      ),
    );
  }

  /// The competition crest behind the page, faded into the base colour before
  /// any text arrives. It is a watermark, not a wall: the top of the page shows
  /// it, and by the time the sections start the page is the plain base colour
  /// again, so nothing is read through an image.
  Widget _background() {
    final logo = _bgLogo();
    if (logo.isEmpty) return const SizedBox.shrink();
    final bg = Ms10Colors.bg;
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          children: [
            Positioned(
              top: -16,
              left: 0,
              right: 0,
              child: Opacity(
                opacity: 0.26,
                child: Image.network(
                  logo,
                  height: 260,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      bg.withValues(alpha: 0.35),
                      bg.withValues(alpha: 0.80),
                      bg,
                      bg,
                    ],
                    stops: const [0.0, 0.20, 0.34, 1.0],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// True while the club's competitions are still loading, or when they could
  /// not be loaded: then the page draws the head itself and the inline section
  /// is not there to draw its own.
  bool get _matchesInline => !_loading && !_failed && !_noCompetition;

  Widget _section(int i, String title, IconData icon, Widget body,
      {bool withHead = false}) {
    return Column(
      key: _secKeys[i],
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (withHead) ClubSectionHead(title: title, icon: icon),
        body,
      ],
    );
  }

  Widget _matches(bool upcoming) {
    if (_loading) return const _SectionLoadingRow();
    if (_failed) return const ClubSectionNote('تعذر تحميل مباريات النادي.');
    if (_noCompetition) return _gapNote();
    return ClubMatchesInline(
      club: widget.club,
      comps: _comps,
      upcoming: upcoming,
      limit: upcoming ? 6 : 5,
      title: upcoming ? 'القادمة' : 'السابقة',
      icon: upcoming ? Icons.event_available_outlined : Icons.history,
      onSeeAll: () => _openMatches(upcoming),
    );
  }

  Widget _squad() => ClubSquadInline(
        future: _squadFuture,
        limit: 8,
        onSeeAll: _openSquad,
      );

  Widget _news() => ClubNewsInline(
        future: _newsFuture,
        limit: 3,
        onSeeAll: _openNews,
      );

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 8),
        child: Column(children: [
          // The crest sits in its own dark bed: the competition's watermark is
          // behind the header, and a badge drawn straight on top of it loses
          // its edge. The bed separates the two without hiding the watermark.
          Container(
            width: 108,
            height: 108,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Ms10Colors.surface,
              shape: BoxShape.circle,
              border: Border.all(color: Ms10Colors.borderStrong),
            ),
            child: SizedBox(
              width: 92,
              height: 92,
              child: widget.club.logo.isEmpty
                  ? _initial()
                  : Image.network(proxiedImageUrl(widget.club.logo),
                      width: 92,
                      height: 92,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => _initial()),
            ),
          ),
          const SizedBox(height: 10),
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
        margin: const EdgeInsets.fromLTRB(12, 2, 12, 10),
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
              padding: const EdgeInsets.only(top: 8),
              child: Text('اضغط لإظهار السيرة كاملة',
                  style: TextStyle(color: Ms10Colors.textFaint, fontSize: 11)),
            ),
        ]),
      ),
    );
  }

  // ---------- the row of labels --------------------------------------------

  /// The four labels across, in the same order they have always been in:
  /// القادمة، السابقة، الفريق، الأخبار. They are labels, not tabs - there is no
  /// selected one, because all four sections are already open below. A tap
  /// scrolls to the section it names and nothing else.
  Widget _tileRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: Row(
        children: [
          Expanded(
              child: _label('القادمة', Icons.event_available_outlined, 0)),
          const SizedBox(width: 8),
          Expanded(child: _label('السابقة', Icons.history, 1)),
          const SizedBox(width: 8),
          Expanded(child: _label('الفريق', Icons.groups_outlined, 2)),
          const SizedBox(width: 8),
          Expanded(child: _label('الأخبار', Icons.newspaper_outlined, 3)),
        ],
      ),
    );
  }

  Widget _label(String label, IconData icon, int section) {
    return GestureDetector(
      onTap: () => _scrollTo(section),
      child: Container(
        height: 66,
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Ms10Colors.borderStrong),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: Ms10Colors.cyan),
            const SizedBox(height: 4),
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

  void _scrollTo(int section) {
    final ctx = _secKeys[section].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx,
        duration: const Duration(milliseconds: 320), alignment: 0.02);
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
        padding: const EdgeInsets.fromLTRB(28, 20, 28, 8),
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
}

class _SectionLoadingRow extends StatelessWidget {
  const _SectionLoadingRow();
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
