import 'dart:async';
import 'package:flutter/material.dart';
import 'api.dart';
import 'models.dart';
import 'widgets.dart';

/// Tab 1: live matches right now + today's upcoming, auto-refresh every 60s.
class LiveTab extends StatefulWidget {
  const LiveTab({super.key});
  @override
  State<LiveTab> createState() => _LiveTabState();
}

class _LiveTabState extends State<LiveTab> with AutomaticKeepAliveClientMixin {
  List<FootyMatch>? _matches;
  bool _failed = false;
  Timer? _timer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _load());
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ms = _matches;
    if (_failed) {
      return ErrorView(message: 'load', onRetry: _load);
    }
    if (ms == null) return const LoadingView();

    final live = ms.where((m) => m.isLive).toList();
    final upcoming = ms.where((m) => m.isPre).toList();
    final done = ms.where((m) => m.isDone).toList();

    if (live.isEmpty && upcoming.isEmpty && done.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: const [
          SizedBox(height: 200),
          EmptyView(text: 'مفيش مباريات النهاردة في البطولات دي'),
        ]),
      );
    }

    final children = <Widget>[];
    if (live.isNotEmpty) {
      children.add(const LeagueHeader(title: 'مباشر دلوقتي'));
      children.addAll(live.map((m) => MatchCard(m: m)));
    }
    if (upcoming.isNotEmpty) {
      children.add(const LeagueHeader(title: 'مباريات النهاردة'));
      children.addAll(upcoming.map((m) => MatchCard(m: m)));
    }
    if (done.isNotEmpty) {
      children.add(const LeagueHeader(title: 'انتهت'));
      children.addAll(done.map((m) => MatchCard(m: m)));
    }
    children.add(const SizedBox(height: 20));

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(children: children),
    );
  }
}
