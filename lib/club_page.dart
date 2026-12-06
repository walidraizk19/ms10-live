import 'package:flutter/material.dart';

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

  @override
  void initState() {
    super.initState();
    _load();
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
      final games = await ServerApi.teamSchedule(widget.club.slug, widget.club.id);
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
          ListTile(
            dense: true,
            title: Text('${m.homeAr} × ${m.awayAr}',
                style: const TextStyle(fontSize: 14)),
            subtitle: Text(
              m.state == 'in'
                  ? 'مباشر${m.minute.isEmpty ? '' : ' • ${m.minute}'}'
                  : '${m.startUtc.day}/${m.startUtc.month}',
              style: const TextStyle(color: Ms10Colors.textMuted, fontSize: 12),
            ),
            trailing: Text(
              m.homeScore.isEmpty ? '' : '${m.homeScore} - ${m.awayScore}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
      ];
    }
    return [
      for (final g in _games)
        ListTile(
          dense: true,
          leading: SizedBox(
            width: 28,
            height: 28,
            child: g.opponentLogo.isEmpty
                ? const SizedBox.shrink()
                : Image.network(g.opponentLogo,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          ),
          title: Text('${g.isHome ? 'ضد' : 'خارج'} ${g.opponent}',
              style: const TextStyle(fontSize: 14)),
          subtitle: Text('${g.dateUtc.day}/${g.dateUtc.month}',
              style: const TextStyle(color: Ms10Colors.textMuted, fontSize: 12)),
          trailing: Text(
            g.state == 'pre' ? '' : '${g.scoreFor} - ${g.scoreAgainst}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
    ];
  }
}
