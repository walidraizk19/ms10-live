import 'package:flutter/material.dart';
import 'api.dart';
import 'models.dart';
import 'prefs.dart';
import 'widgets.dart';
import 'theme.dart';
import 'tennis.dart';
import 'leagues.dart';

/// Tab 2: fixtures by date (yesterday / today / tomorrow and arrows),
/// grouped by league, including the Egyptian league via our server.
class MatchesTab extends StatefulWidget {
  final String sport;
  const MatchesTab({super.key, this.sport = 'football'});
  @override
  State<MatchesTab> createState() => _MatchesTabState();
}

class _MatchesTabState extends State<MatchesTab>
    with AutomaticKeepAliveClientMixin {
  DateTime _date = DateTime.now();
  List<FootyMatch>? _matches;
  List<TennisMatch>? _tennis;
  bool _failed = false;
  List<String> _favLeagues = const [];
  TeamPick? _favTeam;
  bool _favOnly = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _init();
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
    if (m.fromEgyptApi) return;
    openMatchDetail(context, m);
  }

  String get _espnDate =>
      '${_date.year}${_date.month.toString().padLeft(2, '0')}${_date.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    setState(() {
      _matches = null;
      _tennis = null;
      _failed = false;
    });
    if (widget.sport == 'tennis') {
      try {
        final all = await EspnTennisApi.allScoreboards(date: _espnDate);
        if (mounted) setState(() => _tennis = all);
      } catch (_) {
        if (mounted) setState(() => _failed = true);
      }
      return;
    }
    try {
      final all =
          await EspnApi.allScoreboards(date: _espnDate, sport: widget.sport);
      all.sort((a, b) => a.startUtc.compareTo(b.startUtc));
      if (mounted) setState(() => _matches = all);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _shift(int days) {
    setState(() => _date = _date.add(Duration(days: days)));
    _load();
  }

  String get _label {
    final now = DateTime.now();
    final d = DateTime(_date.year, _date.month, _date.day);
    final today = DateTime(now.year, now.month, now.day);
    if (d == today) return 'النهاردة';
    if (d == today.subtract(const Duration(days: 1))) return 'إمبارح';
    if (d == today.add(const Duration(days: 1))) return 'بكرة';
    return '${_date.day}/${_date.month}/${_date.year}';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ms = _matches;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_right, color: Ms10Colors.cyan),
                onPressed: () => _shift(-1),
              ),
              Text(_label,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
              IconButton(
                icon: const Icon(Icons.chevron_left, color: Ms10Colors.cyan),
                onPressed: () => _shift(1),
              ),
              if (_favTeam != null || _favLeagues.isNotEmpty)
                FilterChip(
                  label: const Text('المفضلة'),
                  selected: _favOnly,
                  onSelected: (v) => setState(() => _favOnly = v),
                  selectedColor: Ms10Colors.purple,
                  backgroundColor: Ms10Colors.card,
                  labelStyle: TextStyle(
                      color: _favOnly ? Colors.white : Ms10Colors.textMuted),
                  side: BorderSide.none,
                ),
            ],
          ),
        ),
        Expanded(child: _body(ms)),
      ],
    );
  }

  Widget _body(List<FootyMatch>? ms) {
    if (_failed) return ErrorView(message: 'load', onRetry: _load);
    if (widget.sport == 'tennis') return _tennisBody();
    if (ms == null) return const LoadingView();
    var shown = ms;
    if (_favOnly) {
      shown = ms.where(_isFavorite).toList();
    }
    if (shown.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: const [
          SizedBox(height: 160),
          EmptyView(text: 'مفيش مباريات في اليوم ده'),
        ]),
      );
    }
    final byLeague = <String, List<FootyMatch>>{};
    final names = <String, String>{};
    for (final m in shown) {
      byLeague.putIfAbsent(m.leagueSlug, () => []).add(m);
      names[m.leagueSlug] = m.leagueAr;
    }
    final children = <Widget>[];
    for (final slug in byLeague.keys) {
      children.add(LeagueHeader(
          title: names[slug] ?? slug,
          logoUrl: leagueBySlug(slug)?.logoUrl));
      children.addAll(byLeague[slug]!
          .map((m) => MatchCard(m: m, onTap: () => _openDetail(m))));
    }
    children.add(const SizedBox(height: 20));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(children: children),
    );
  }

  Widget _tennisBody() {
    final ms = _tennis;
    if (ms == null) return const LoadingView();
    if (ms.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: const [
          SizedBox(height: 160),
          EmptyView(text: 'مفيش ماتشات تنس في اليوم ده'),
        ]),
      );
    }
    final byTournament = <String, List<TennisMatch>>{};
    for (final m in ms) {
      byTournament.putIfAbsent(m.tournament, () => []).add(m);
    }
    final children = <Widget>[];
    for (final t in byTournament.keys) {
      children.add(LeagueHeader(title: t));
      children.addAll(byTournament[t]!.map((m) => TennisMatchCard(m: m)));
    }
    children.add(const SizedBox(height: 20));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(children: children),
    );
  }
}
