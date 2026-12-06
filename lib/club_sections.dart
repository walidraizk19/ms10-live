import 'package:flutter/material.dart';

import 'api.dart';
import 'theme.dart';

/// A club's full squad and its coaching staff. Players come from the club's
/// league roster; the coach comes from the server's own record. When a club has
/// no squad we say so instead of drawing an empty block.
class ClubSquadPage extends StatefulWidget {
  final String id;
  final String name;
  final String slug;
  const ClubSquadPage(
      {super.key, required this.id, required this.name, required this.slug});
  @override
  State<ClubSquadPage> createState() => _ClubSquadPageState();
}

class _ClubSquadPageState extends State<ClubSquadPage> {
  bool _loading = true;
  bool _failed = false;
  ClubSquad? _squad;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await ClubApi.squadOf(widget.id, widget.name, [widget.slug]);
      if (!mounted) return;
      setState(() {
        _squad = s;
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
    final s = _squad;
    return Scaffold(
      appBar: AppBar(title: Text('فريق ${widget.name}')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Ms10Colors.cyan))
          : _failed
              ? _note('تعذر تحميل الفريق')
              : s == null || (s.groups.isEmpty && s.coachName.isEmpty)
                  ? _note('مفيش قايمة فريق متاحة للنادي ده')
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 24),
                      children: [
                        _coaches(s),
                        for (final g in s.groups) ...[
                          _title(g.title),
                          for (final p in g.players) _player(p),
                        ],
                      ],
                    ),
    );
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
        child: Text(t,
            style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Ms10Colors.textPrimary)),
      );

  Widget _coaches(ClubSquad s) {
    final name = s.coachNameAr.isNotEmpty ? s.coachNameAr : s.coachName;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _title('الجهاز الفني'),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Ms10Colors.border),
        ),
        child: Row(children: [
          const Icon(Icons.sports_outlined, size: 18, color: Ms10Colors.cyan),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name.isEmpty ? 'مفيش بيانات مدرب متاحة للنادي ده' : name,
              style: TextStyle(
                  color: name.isEmpty
                      ? Ms10Colors.textMuted
                      : Ms10Colors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700),
            ),
          ),
          if (s.coachName.isNotEmpty && s.coachNameAr.isNotEmpty)
            Text(s.coachName,
                style: const TextStyle(
                    color: Ms10Colors.textFaint, fontSize: 11)),
        ]),
      ),
    ]);
  }

  Widget _player(ClubPlayer p) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Ms10Colors.border),
        ),
        child: Row(children: [
          // The face comes from 365, through our own photo route. A player 365
          // has no photo for keeps the neutral circle with his initial - never
          // someone else's face.
          SizedBox(
            width: 34,
            height: 34,
            child: ClipOval(
              child: p.photo.isEmpty
                  ? _monogram(p.name)
                  : Image.network(p.photo,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _monogram(p.name)),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 34,
            child: Text(p.jersey,
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                    color: Ms10Colors.textFaint,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Ms10Colors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600)),
          ),
          if (p.nat.isNotEmpty)
            Text(p.nat,
                style:
                    const TextStyle(color: Ms10Colors.textFaint, fontSize: 11)),
        ]),
      );

  Widget _monogram(String name) => Container(
        color: Ms10Colors.surface,
        alignment: Alignment.center,
        child: Text(
          name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
          style: const TextStyle(
              color: Ms10Colors.textMuted,
              fontSize: 14,
              fontWeight: FontWeight.bold),
        ),
      );

  Widget _note(String t) => Padding(
        padding: const EdgeInsets.all(28),
        child: Text(t,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Ms10Colors.textMuted)),
      );
}

/// The club's latest news, from every source the server reaches: the Arabic
/// news feed first, then ESPN's own feed for the club's league, deduplicated by
/// headline and sorted newest first. Each row names its source and its time.
class ClubNewsPage extends StatefulWidget {
  final String id;
  final String name;
  final String slug;
  const ClubNewsPage(
      {super.key, required this.id, required this.name, required this.slug});
  @override
  State<ClubNewsPage> createState() => _ClubNewsPageState();
}

class _ClubNewsPageState extends State<ClubNewsPage> {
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
          await ClubApi.newsOf(widget.id, widget.name, [widget.slug]);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('أخبار ${widget.name}')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Ms10Colors.cyan))
          : _failed
              ? _note('تعذر تحميل الأخبار')
              : _items.isEmpty
                  ? _note('مفيش أخبار متاحة للنادي ده دلوقتي')
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 24, top: 8),
                      itemCount: _items.length,
                      itemBuilder: (_, i) => _card(_items[i]),
                    ),
    );
  }

  Widget _card(ClubNewsItem n) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Ms10Colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (n.image.isNotEmpty)
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(n.image,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(n.title,
                  style: const TextStyle(
                      color: Ms10Colors.textPrimary,
                      fontSize: 14,
                      height: 1.45,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Row(children: [
                Text(n.source,
                    style: const TextStyle(
                        color: Ms10Colors.cyan,
                        fontSize: 11,
                        fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                Text(_when(n.published),
                    style: const TextStyle(
                        color: Ms10Colors.textFaint, fontSize: 11)),
              ]),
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
}
