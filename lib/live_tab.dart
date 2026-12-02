import 'dart:async';
import 'package:flutter/material.dart';
import 'api.dart';
import 'models.dart';
import 'prefs.dart';
import 'widgets.dart';
import 'theme.dart';
import 'detail.dart';

/// Tab 1: live matches right now + today's upcoming, auto-refresh every 60s.
/// Favorite team pinned on top; "المفضلة فقط" filter.
class LiveTab extends StatefulWidget {
  const LiveTab({super.key});
  @override
  State<LiveTab> createState() => _LiveTabState();
}

class _LiveTabState extends State<LiveTab> with AutomaticKeepAliveClientMixin {
  List<FootyMatch>? _matches;
  bool _failed = false;
  Timer? _timer;
  List<String> _favLeagues = const [];
  TeamPick? _favTeam;
  bool _favOnly = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _init();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _load());
  }

  Future<void> _init() async {
    final ls = await Prefs.favoriteLeagues();
    final t = await Prefs.favoriteTeam();
    if (mounted) {
      setState(() {
        _favLeagues = ls;
        _favTeam = t;
        _favOnly = ls.isNotEmpty || t != null;
      });
    }
    await _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        EspnApi.allScoreboards(),
        ServerApi.egyptLive().catchError((_) => <FootyMatch>[]),
      ]);
      final all = <FootyMatch>[...results[0], ...results[1]];
      all.sort((a, b) => a.startUtc.compareTo(b.startUtc));
      if (mounted) {
        setState(() {
          _matches = all;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = _matches == null);
    }
  }

  bool _isFavTeamMatch(FootyMatch m) {
    final t = _favTeam;
    if (t == null) return false;
    return m.home == t.name ||
        m.away == t.name ||
        m.homeAr == t.nameAr ||
        m.awayAr == t.nameAr;
  }

  bool _isFavorite(FootyMatch m) =>
      _favLeagues.contains(m.leagueSlug) || _isFavTeamMatch(m);

  void _openDetail(FootyMatch m) {
    if (m.fromEgyptApi) return; // Egypt detail arrives with the Egypt API key
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => MatchDetailPage(match: m)));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ms = _matches;
    if (_failed) {
      return ErrorView(message: 'load', onRetry: _load);
    }
    if (ms == null) return const LoadingView();

    var shown = ms;
    if (_favOnly) shown = ms.where(_isFavorite).toList();

    final favTeamMs = shown.where(_isFavTeamMatch).toList();
    final live = shown.where((m) => m.isLive && !_isFavTeamMatch(m)).toList();
    final upcoming =
        shown.where((m) => m.isPre && !_isFavTeamMatch(m)).toList();
    final done =
        shown.where((m) => m.isDone && !_isFavTeamMatch(m)).toList();

    final children = <Widget>[];
    if (_favTeam != null || _favLeagues.isNotEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            label: const Text('المفضلة فقط'),
            selected: _favOnly,
            onSelected: (v) => setState(() => _favOnly = v),
            selectedColor: Ms10Colors.purple,
            backgroundColor: Ms10Colors.card,
            labelStyle: TextStyle(
                color: _favOnly ? Colors.white : Ms10Colors.textMuted),
            side: BorderSide.none,
          ),
        ),
      ));
    }
    if (favTeamMs.isNotEmpty) {
      children.add(LeagueHeader(title: 'فريقك المفضل (${_favTeam!.nameAr})'));
      children.addAll(favTeamMs.map((m) => MatchCard(m: m, onTap: () => _openDetail(m))));
    }
    if (live.isNotEmpty) {
      children.add(const LeagueHeader(title: 'مباشر دلوقتي'));
      children.addAll(live.map((m) => MatchCard(m: m, onTap: () => _openDetail(m))));
    }
    if (upcoming.isNotEmpty) {
      children.add(const LeagueHeader(title: 'مباريات النهاردة'));
      children.addAll(upcoming.map((m) => MatchCard(m: m, onTap: () => _openDetail(m))));
    }
    if (done.isNotEmpty) {
      children.add(const LeagueHeader(title: 'انتهت'));
      children.addAll(done.map((m) => MatchCard(m: m, onTap: () => _openDetail(m))));
    }
    if (children.isEmpty ||
        (children.length == 1 && children.first is Padding)) {
      children.add(const SizedBox(height: 160));
      children.add(EmptyView(
          text: _favOnly
              ? 'مفيش مباريات لمفضلتك النهاردة'
              : 'مفيش مباريات النهاردة في البطولات دي'));
    }
    children.add(const SizedBox(height: 20));

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(children: children),
    );
  }
}
