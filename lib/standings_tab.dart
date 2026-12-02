import 'package:flutter/material.dart';
import 'api.dart';
import 'models.dart';
import 'leagues.dart';
import 'widgets.dart';
import 'theme.dart';

/// Tab 4: standings per league.
class StandingsTab extends StatefulWidget {
  const StandingsTab({super.key});
  @override
  State<StandingsTab> createState() => _StandingsTabState();
}

class _StandingsTabState extends State<StandingsTab>
    with AutomaticKeepAliveClientMixin {
  LeagueDef _league = leagues.first;
  List<StandingRow>? _rows;
  bool _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _rows = null;
      _failed = false;
    });
    try {
      final rows = _league.viaEgyptApi
          ? await _egyptStandings()
          : await EspnApi.standings(_league.slug);
      if (mounted) setState(() => _rows = rows);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<List<StandingRow>> _egyptStandings() async {
    final res = await ServerApi.egyptStandings();
    return res;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            children: leagues.map((l) {
              final sel = l.slug == _league.slug;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(l.nameAr),
                  selected: sel,
                  onSelected: (_) {
                    setState(() => _league = l);
                    _load();
                  },
                  selectedColor: Ms10Colors.purple,
                  backgroundColor: Ms10Colors.card,
                  labelStyle: TextStyle(
                    color: sel ? Colors.white : Ms10Colors.textMuted,
                  ),
                  side: BorderSide.none,
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(child: _body()),
      ],
    );
  }

  Widget _body() {
    if (_failed) return ErrorView(message: 'load', onRetry: _load);
    final rows = _rows;
    if (rows == null) return const LoadingView();
    if (rows.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: const [
          SizedBox(height: 160),
          EmptyView(text: 'الترتيب مش متاح دلوقتي'),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        itemCount: rows.length + 1,
        itemBuilder: (_, i) {
          if (i == 0) return _header();
          final r = rows[i - 1];
          final top = r.pos <= 4;
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
            decoration: BoxDecoration(
              color: Ms10Colors.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: top
                      ? Ms10Colors.cyan.withValues(alpha: 0.35)
                      : const Color(0x14FFFFFF)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text('${r.pos}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: top ? Ms10Colors.cyan : Ms10Colors.textMuted,
                        )),
                  ),
                  TeamLogo(url: r.logo, name: r.teamAr, size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(r.teamAr,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13)),
                  ),
                  _stat('${r.played}'),
                  _stat('${r.won}'),
                  _stat('${r.drawn}'),
                  _stat('${r.lost}'),
                  _stat(r.diff),
                  SizedBox(
                    width: 34,
                    child: Text('${r.points}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Ms10Colors.gold)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _stat(String v) => SizedBox(
        width: 26,
        child: Text(v,
            textAlign: TextAlign.center,
            style:
                const TextStyle(fontSize: 12, color: Ms10Colors.textMuted)),
      );

  Widget _header() {
    const style = TextStyle(fontSize: 11, color: Ms10Colors.textMuted);
    Widget h(String t, [double w = 26]) =>
        SizedBox(width: w, child: Text(t, textAlign: TextAlign.center, style: style));
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 2),
      child: Row(
        children: [
          h('#', 24),
          const SizedBox(width: 32),
          const Expanded(child: Text('الفريق', style: style)),
          h('لعب'),
          h('فاز'),
          h('تعادل', 34),
          h('خسر'),
          h('فرق'),
          h('نقاط', 34),
        ],
      ),
    );
  }
}
