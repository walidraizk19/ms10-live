import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'detail.dart' show proxiedImageUrl;

import 'api.dart';
import 'models.dart';
import 'theme.dart';

/// A club: its crest and the matches it has in the competitions we carry.
/// Clubs from the Egyptian league are answered from that league's own feed,
/// everything else from the competition's season schedule.
class ClubPage extends StatefulWidget {
  final ClubHit club;
  const ClubPage({super.key, required this.club});
  @override
  State<ClubPage> createState() => _ClubPageState();
}

class _ClubPageState extends State<ClubPage> {
  bool _loading = true;
  bool _failed = false;
  List<SeasonGame> _games = const [];
  List<FootyMatch> _egypt = const [];
  ClubBio? _bio;
  bool _bioOpen = false;

  @override
  void initState() {
    super.initState();
    _load();
    _loadBio();
  }

  /// The bio loads on its own so a slow article never holds up the fixtures,
  /// and a missing bio is not an error: the card just does not show.
  Future<void> _loadBio() async {
    try {
      final b = await ClubApi.bio(widget.club.name);
      if (mounted) setState(() => _bio = b);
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
          _egypt = mine;
          _loading = false;
        });
        return;
      }
      if (widget.club.slug.isEmpty) {
        if (!mounted) return;
        setState(() => _loading = false);
        return;
      }
      // The season-schedule helper lives on the tennis API class but is
      // sport-agnostic: it takes a competition slug and a team id and defaults
      // to football.
      final games = await EspnSeasonSchedule.teamSchedule(widget.club.slug, widget.club.id);
      if (!mounted) return;
      setState(() {
        _games = games;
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
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _header(),
          _bioCard(),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator(color: Ms10Colors.cyan)),
            )
          else if (_failed)
            _note('تعذر تحميل مباريات النادي')
          else if (widget.club.slug.isEmpty && !widget.club.egypt)
            _note('مش لاقيين مسابقة للنادي ده')
          else if (widget.club.egypt && _egypt.isEmpty)
            _note('مفيش ماتشات للنادي ده دلوقتي')
          else if (!widget.club.egypt && _games.isEmpty)
            _note('مفيش مباريات متاحة للنادي ده')
          else
            ..._rows(),
        ],
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Row(children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: Ms10Colors.surface,
            child: ClipOval(
              child: widget.club.logo.isEmpty
                  ? Text(widget.club.name.substring(0, 1),
                      style: const TextStyle(color: Ms10Colors.textMuted, fontSize: 20))
                  : Image.network(widget.club.logo, width: 56, height: 56,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Text(
                          widget.club.name.substring(0, 1),
                          style: const TextStyle(color: Ms10Colors.textMuted, fontSize: 20))),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.club.name,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(
                widget.club.egypt
                    ? 'الدوري المصري'
                    : (widget.club.slug.isEmpty ? '' : widget.club.slug),
                style: const TextStyle(color: Ms10Colors.textMuted, fontSize: 12),
              ),
            ]),
          ),
        ]),
      );

  Widget _bioCard() {
    final bio = _bio;
    if (bio == null) return const SizedBox.shrink();
    final title = bio.title.isEmpty ? widget.club.name : bio.title;
    final long = bio.text.length > 260;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Ms10Colors.borderStrong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.menu_book_outlined, size: 16, color: Ms10Colors.cyan),
          const SizedBox(width: 6),
          const Text('السيرة الذاتية',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        ]),
        const SizedBox(height: 8),
        Text(title,
            style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: Ms10Colors.textPrimary)),
        const SizedBox(height: 6),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: Text(
            bio.text,
            maxLines: _bioOpen ? null : 5,
            overflow: _bioOpen ? TextOverflow.visible : TextOverflow.ellipsis,
            style: const TextStyle(
                color: Ms10Colors.textMuted, fontSize: 12.5, height: 1.6),
          ),
        ),
        if (long) ...[
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => setState(() => _bioOpen = !_bioOpen),
            child: Text(_bioOpen ? 'أقل' : 'اقرأ المزيد',
                style: const TextStyle(
                    color: Ms10Colors.cyan,
                    fontSize: 12,
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ]),
    );
  }

  Widget _note(String t) => Padding(
        padding: const EdgeInsets.all(28),
        child: Text(t,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Ms10Colors.textMuted)),
      );

  List<Widget> _rows() {
    if (widget.club.egypt) {
      return [
        for (final m in _egypt)
          _resultCard(
            crest: '',
            label: '${m.homeAr} × ${m.awayAr}',
            sub: m.state == 'in'
                ? 'مباشر${m.minute.isEmpty ? '' : ' • ${m.minute}'}'
                : '${m.startUtc.day}/${m.startUtc.month}',
            score: m.homeScore.isEmpty ? '' : '${m.homeScore} - ${m.awayScore}',
            live: m.state == 'in',
          ),
      ];
    }
    return [
      for (final g in _games)
        _resultCard(
          crest: g.opponentLogo,
          label: '${g.isHome ? 'ضد' : 'خارج'} ${g.opponent}',
          sub: '${g.dateUtc.day}/${g.dateUtc.month}',
          score: g.state == 'pre' ? '' : '${g.scoreFor} - ${g.scoreAgainst}',
          live: false,
        ),
    ];
  }

  /// One finished or upcoming match, in the same card language as the fixture
  /// rows elsewhere: dark card, crest, opponent, date, score on the far side.
  Widget _resultCard({
    required String crest,
    required String label,
    required String sub,
    required String score,
    required bool live,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: live
                ? Ms10Colors.liveRed.withValues(alpha: 0.5)
                : Ms10Colors.border),
      ),
      child: Row(children: [
        SizedBox(
          width: 26,
          height: 26,
          child: crest.isEmpty
              ? const SizedBox.shrink()
              : Image.network(proxiedImageUrl(crest),
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Ms10Colors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(sub,
                  style: const TextStyle(
                      color: Ms10Colors.textFaint, fontSize: 11)),
            ],
          ),
        ),
        if (score.isNotEmpty)
          Text(
            score,
            // Same RTL trap as the fixture rows: the dash between two digits
            // reorders them in an Arabic paragraph.
            textDirection: ui.TextDirection.ltr,
            style: const TextStyle(
                color: Ms10Colors.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 14),
          ),
      ]),
    );
  }
}
