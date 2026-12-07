import 'dart:async';
import 'package:flutter/material.dart';
import 'api.dart';
import 'models.dart';
import 'prefs.dart';
import 'widgets.dart';
import 'theme.dart';
import 'tennis.dart';
import 'leagues.dart';
import 'home_sections.dart';

/// Tab 1: live matches right now + today's upcoming, auto-refresh every 60s.
/// Favorite team pinned on top; "المفضلة فقط" filter.
class LiveTab extends StatefulWidget {
  final String sport;
  const LiveTab({super.key, this.sport = 'football'});
  @override
  State<LiveTab> createState() => _LiveTabState();
}

class _LiveTabState extends State<LiveTab> with AutomaticKeepAliveClientMixin {
  List<FootyMatch>? _matches;
  List<TennisMatch>? _tennis;
  bool _failed = false;
  Timer? _timer;
  List<String> _favLeagues = const [];
  TeamPick? _favTeam;
  bool _favOnly = false;
  int _section = 0; // 0 = live now, 1 = today's fixtures, 2 = finished

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final sec = int.tryParse(Uri.base.queryParameters['section'] ?? '');
    if (sec != null && sec >= 0 && sec <= 2) _section = sec;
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
    if (widget.sport == 'tennis') {
      try {
        final all = await EspnTennisApi.allScoreboards();
        if (mounted) {
          setState(() {
            _tennis = all;
            _failed = false;
          });
        }
      } catch (_) {
        if (mounted) setState(() => _failed = _tennis == null);
      }
      return;
    }
    try {
      final football = widget.sport == 'football';
      final results = await Future.wait([
        EspnApi.allScoreboards(sport: widget.sport),
        if (football)
          ServerApi.egyptLive().catchError((_) => <FootyMatch>[])
        else
          Future.value(<FootyMatch>[]),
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

  /// A fixture that has not started and kicks off on today's local date.
  /// Tomorrow's and later fixtures never belong in مباريات اليوم.
  bool _isTodayPre(FootyMatch m) => m.isPre && _sameLocalDay(m.startUtc);

  /// Finished, and finished today: the provider keeps handing back yesterday's
  /// results with today's scoreboard, and the finished section is about today.
  bool _isTodayDone(FootyMatch m) => m.isDone && _sameLocalDay(m.startUtc);

  /// True when [utc] falls on today's date in the phone's own timezone.
  static bool _sameLocalDay(DateTime utc) {
    final k = utc.toLocal();
    final n = DateTime.now();
    return k.year == n.year && k.month == n.month && k.day == n.day;
  }

  /// Same rule for tennis: only today's not-yet-started matches.
  bool _isTodayPreTennis(TennisMatch m) =>
      m.state == 'pre' && _sameLocalDay(m.startUtc);

  bool _isTodayDoneTennis(TennisMatch m) =>
      m.state == 'post' && _sameLocalDay(m.startUtc);

  bool _isFavorite(FootyMatch m) =>
      _favLeagues.contains(m.leagueSlug) || _isFavTeamMatch(m);

  String get _emptyText {
    if (_favOnly) {
      return _section == 0
          ? 'مفيش مباريات شغالة لمفضلتك دلوقتي'
          : 'مفيش مباريات لمفضلتك في القسم ده';
    }
    if (_section == 0) return 'مفيش مباريات شغالة دلوقتي';
    if (_section == 1) return 'مفيش مباريات تانية النهاردة';
    return 'مفيش مباريات خلصت النهاردة';
  }

  void _openDetail(FootyMatch m) {
    if (m.fromEgyptApi) return; // Egypt detail arrives with the Egypt API key
    openMatchDetail(context, m);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (widget.sport == 'tennis') return _tennisBody();
    final all = _matches ?? const <FootyMatch>[];
    return Column(children: [
      HomeSectionBar(
        index: _section,
        liveCount: all.where((m) => m.isLive).length,
        todayCount: all.where(_isTodayPre).length,
        doneCount: all.where(_isTodayDone).length,
        onChanged: (i) => setState(() => _section = i),
      ),
      Expanded(child: _footballBody(_matches)),
    ]);
  }

  /// The live, today and finished sections are one scoreboard cut three ways:
  /// the provider marks every match pre, in or post.
  Widget _footballBody(List<FootyMatch>? ms) {
    if (_failed) {
      return ErrorView(message: 'load', onRetry: _load);
    }
    if (ms == null) return const LoadingView();

    var shown = _section == 0
        ? ms.where((m) => m.isLive).toList()
        : _section == 1
            ? ms.where(_isTodayPre).toList()
            : ms.where(_isTodayDone).toList();
    if (_section == 2) {
      shown = shown.reversed.toList(); // latest kickoff first once it is over
    }
    if (_favOnly) shown = shown.where(_isFavorite).toList();

    final favTeamMs = shown.where(_isFavTeamMatch).toList();
    final rest = shown.where((m) => !_isFavTeamMatch(m)).toList();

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
                color: _favOnly ? Ms10Colors.chipLabel : Ms10Colors.textMuted),
            side: BorderSide.none,
          ),
        ),
      ));
    }
    if (favTeamMs.isNotEmpty) {
      children.add(LeagueHeader(title: 'فريقك المفضل (${_favTeam!.nameAr})'));
      children.addAll(favTeamMs.map((m) => MatchCard(m: m, onTap: () => _openDetail(m))));
    }
    _addLeagueSections(children, rest);
    if (children.isEmpty ||
        (children.length == 1 && children.first is Padding)) {
      children.add(const SizedBox(height: 160));
      children.add(EmptyView(text: _emptyText));
    }
    children.add(const SizedBox(height: 20));

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(children: children),
    );
  }

  /// Group matches under their competition: name + logo per section.
  void _addLeagueSections(List<Widget> children, List<FootyMatch> list) {
    final byLeague = <String, List<FootyMatch>>{};
    for (final m in list) {
      byLeague.putIfAbsent(m.leagueSlug, () => []).add(m);
    }
    final slugs = byLeague.keys.toList()
      ..sort((a, b) {
        int rank(String s) {
          final l = byLeague[s]!;
          if (l.any((m) => m.isLive)) return 0;
          if (l.any((m) => m.isPre)) return 1;
          return 2;
        }
        final r = rank(a).compareTo(rank(b));
        if (r != 0) return r;
        int idx(String s) {
          final i = leagues.indexWhere((d) => d.slug == s);
          return i < 0 ? 999 : i;
        }
        return idx(a).compareTo(idx(b));
      });
    for (final slug in slugs) {
      final def = leagueBySlug(slug);
      final group = byLeague[slug]!
        ..sort((a, b) {
          int r(FootyMatch m) => m.isLive ? 0 : (m.isPre ? 1 : 2);
          final c = r(a).compareTo(r(b));
          if (c != 0) return c;
          return a.startUtc.compareTo(b.startUtc);
        });
      children.add(LeagueHeader(
          title: def?.nameAr ?? group.first.leagueAr,
          logoUrl: def?.logoUrl));
      children.addAll(
          group.map((m) => MatchCard(m: m, onTap: () => _openDetail(m))));
    }
  }

  Widget _tennisBody() {
    final all = _tennis ?? const <TennisMatch>[];
    return Column(children: [
      HomeSectionBar(
        index: _section,
        liveCount: all.where((m) => m.state == 'in').length,
        todayCount: all.where(_isTodayPreTennis).length,
        doneCount: all.where(_isTodayDoneTennis).length,
        onChanged: (i) => setState(() => _section = i),
      ),
      Expanded(child: _tennisList()),
    ]);
  }

  Widget _tennisList() {
    if (_failed) return ErrorView(message: 'load', onRetry: _load);
    final ms = _tennis;
    if (ms == null) return const LoadingView();
    final shown = _section == 0
        ? ms.where((m) => m.state == 'in').toList()
        : _section == 1
            ? ms.where(_isTodayPreTennis).toList()
            : ms.where(_isTodayDoneTennis).toList();
    final byTournament = <String, List<TennisMatch>>{};
    for (final m in shown) {
      byTournament.putIfAbsent(m.tournament, () => []).add(m);
    }
    final children = <Widget>[];
    for (final t in byTournament.keys) {
      children.add(LeagueHeader(title: t));
      children.addAll(byTournament[t]!.map((m) => TennisMatchCard(m: m)));
    }
    if (children.isEmpty) {
      children.add(const SizedBox(height: 160));
      children.add(EmptyView(
          text: _section == 0
              ? 'مفيش ماتشات تنس شغالة دلوقتي'
              : _section == 1
                  ? 'مفيش ماتشات تنس تانية النهاردة'
                  : 'مفيش ماتشات تنس خلصت النهاردة'));
    }
    children.add(const SizedBox(height: 20));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(children: children),
    );
  }
}
