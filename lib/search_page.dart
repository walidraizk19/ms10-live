import 'dart:async';

import 'package:flutter/material.dart';

import 'api.dart';
import 'club_page.dart';
import 'leagues.dart';
import 'theme.dart';

/// Club search: type a name, get the club, open it.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  bool _failed = false;
  String _query = '';
  List<ClubHit> _results = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    final q = v.trim();
    if (q.length < 2) {
      setState(() {
        _query = q;
        _results = const [];
        _failed = false;
        _loading = false;
      });
      return;
    }
    setState(() => _query = q);
    _debounce = Timer(const Duration(milliseconds: 350), () => _run(q));
  }

  Future<void> _run(String q) async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final hits = await ClubApi.search(q);
      if (!mounted || q != _query) return;
      setState(() {
        _results = hits;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
        _results = const [];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ابحث عن نادي')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              onSubmitted: (v) {
                final q = v.trim();
                if (q.length >= 2) _run(q);
              },
              style: TextStyle(color: Ms10Colors.textPrimary),
              decoration: InputDecoration(
                hintText: 'اكتب اسم النادي... (بالإنجليزي)',
                hintStyle: TextStyle(color: Ms10Colors.textMuted),
                prefixIcon: Icon(Icons.search, color: Ms10Colors.cyan),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        icon: Icon(Icons.close, color: Ms10Colors.textMuted),
                        onPressed: () {
                          _controller.clear();
                          _onChanged('');
                        },
                      ),
                filled: true,
                fillColor: Ms10Colors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Ms10Colors.borderStrong),
                ),
              ),
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: Ms10Colors.cyan));
    }
    if (_failed) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('تعذر البحث، جرب تاني',
              style: TextStyle(color: Ms10Colors.textMuted)),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => _run(_query),
            child: const Text('جرب تاني'),
          ),
        ]),
      );
    }
    if (_query.length < 2) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('اكتب حرفين على الأقل من اسم النادي',
              style: TextStyle(color: Ms10Colors.textMuted), textAlign: TextAlign.center),
        ),
      );
    }
    if (_results.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('مفيش نتايج للاسم ده. جرب اسم تاني.',
              style: TextStyle(color: Ms10Colors.textMuted), textAlign: TextAlign.center),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 6),
      itemCount: _results.length,
      separatorBuilder: (_, __) =>
          Divider(color: Ms10Colors.borderStrong, height: 1),
      itemBuilder: (ctx, i) {
        final c = _results[i];
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: Ms10Colors.surface,
            child: ClipOval(
              child: c.logo.isEmpty
                  ? _monogram(c.name)
                  : Image.network(
                      c.logo,
                      width: 40,
                      height: 40,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => _monogram(c.name),
                    ),
            ),
          ),
          title: Text(c.name,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          subtitle: Text(
            _competitions(c),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Ms10Colors.textMuted, fontSize: 12),
          ),
          trailing: Icon(Icons.chevron_left, color: Ms10Colors.textMuted),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => ClubPage(club: c)),
          ),
        );
      },
    );
  }

  /// One club, one row: the competitions it plays in are named on that row
  /// instead of the club being listed again for each of them.
  String _competitions(ClubHit c) {
    final names = <String>[];
    for (final slug in c.comps) {
      final n = leagueNameAr(slug);
      if (n.isNotEmpty && !names.contains(n)) names.add(n);
    }
    if (names.isEmpty) {
      return c.egypt
          ? 'الدوري المصري'
          : (c.slug.isEmpty ? 'المسابقة غير معروفة' : c.slug);
    }
    // The row names the club's own competition and the continental one, the
    // two the page is certain to have matches for. The rest of the list is
    // ESPN's affiliation list, which carries competitions that are not being
    // played this season, and a row must not advertise a section that opens
    // empty.
    return names.take(2).join(' · ');
  }

  Widget _monogram(String name) => Center(
        child: Text(
          name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
          style: TextStyle(color: Ms10Colors.textMuted, fontWeight: FontWeight.bold),
        ),
      );
}
