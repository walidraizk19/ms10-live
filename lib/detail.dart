import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'api.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets.dart';

/// Match detail: live events, stats, head-to-head, recent form.
class MatchDetailPage extends StatefulWidget {
  final FootyMatch match;
  const MatchDetailPage({super.key, required this.match});

  @override
  State<MatchDetailPage> createState() => _MatchDetailPageState();
}

class _MatchDetailPageState extends State<MatchDetailPage> {
  MatchDetail? _detail;
  List<H2HScorer>? _h2hScorers;
  bool _failed = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    if (widget.match.isLive) {
      _timer = Timer.periodic(const Duration(seconds: 60), (_) => _load());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await EspnDetailApi.summary(
          widget.match.leagueSlug, widget.match.id);
      if (mounted) {
        setState(() {
          _detail = d;
          _failed = false;
        });
      }
      _loadScorers(d);
    } catch (_) {
      if (mounted) setState(() => _failed = _detail == null);
    }
  }

  Future<void> _loadScorers(MatchDetail d) async {
    if (d.h2hGames.isEmpty) return;
    try {
      final s = await EspnDetailApi.h2hTopScorers(
          widget.match.leagueSlug, d.h2hGames);
      if (mounted) setState(() => _h2hScorers = s);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.match;
    return Scaffold(
      appBar: AppBar(title: Text(m.leagueAr)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: [
            _scoreHeader(m),
            if (_failed)
              const Padding(
                padding: EdgeInsets.all(24),
                child: EmptyView(text: 'التفاصيل مش متاحة دلوقتي'),
              )
            else if (_detail == null)
              const Padding(
                padding: EdgeInsets.all(40),
                child: LoadingView(),
              )
            else ...[
              _standingSection(_detail!),
              _formSection(_detail!),
              _lineupSection(_detail!),
              _eventsSection(_detail!),
              _statsSection(_detail!),
              _h2hSection(_detail!),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _scoreHeader(FootyMatch m) {
    final time = DateFormat('HH:mm').format(m.startUtc.toLocal());
    final dateFmt = DateFormat('d/M/yyyy', 'ar').format(m.startUtc.toLocal());
    Widget status;
    if (m.isLive) {
      status = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const LiveDot(),
          const SizedBox(width: 6),
          Text(m.minute.isNotEmpty ? m.minute : 'مباشر',
              style: const TextStyle(
                  color: Ms10Colors.liveRed, fontWeight: FontWeight.bold)),
        ],
      );
    } else if (m.isDone) {
      status = const Text('انتهت',
          style: TextStyle(color: Ms10Colors.textMuted));
    } else {
      status = Text('$dateFmt • $time',
          style: const TextStyle(color: Ms10Colors.textMuted));
    }
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x1AFFFFFF)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    TeamLogo(url: m.homeLogo, name: m.homeAr, size: 44),
                    const SizedBox(height: 6),
                    Text(m.homeAr, textAlign: TextAlign.center),
                  ],
                ),
              ),
              Text(
                (m.isPre) ? 'VS' : '${m.homeScore} - ${m.awayScore}',
                style: const TextStyle(
                    fontSize: 26, fontWeight: FontWeight.bold),
              ),
              Expanded(
                child: Column(
                  children: [
                    TeamLogo(url: m.awayLogo, name: m.awayAr, size: 44),
                    const SizedBox(height: 6),
                    Text(m.awayAr, textAlign: TextAlign.center),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          status,
        ],
      ),
    );
  }

  Widget _formChip(String r) {
    Color c;
    String t;
    switch (r) {
      case 'W':
        c = const Color(0xFF00C853);
        t = 'ف';
        break;
      case 'D':
        c = Ms10Colors.textMuted;
        t = 'ت';
        break;
      default:
        c = Ms10Colors.liveRed;
        t = 'خ';
    }
    return Container(
      width: 22,
      height: 22,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(t,
          style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold)),
    );
  }

  Widget _standingSection(MatchDetail d) {
    final h = d.homeStanding;
    final a = d.awayStanding;
    if (h == null && a == null) return const SizedBox.shrink();
    Widget row(String team, TeamStandingInfo? s) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(child: Text(team, style: const TextStyle(fontSize: 13))),
            if (s != null) ...[
              _standChip('المركز ${s.rank}'),
              const SizedBox(width: 6),
              _standChip('${s.points} نقطة'),
              if (s.played.isNotEmpty) ...[
                const SizedBox(width: 6),
                _standChip('لعب ${s.played}'),
              ],
            ] else
              const Text('—',
                  style: TextStyle(color: Ms10Colors.textMuted)),
          ],
        ),
      );
    }

    return Column(
      children: [
        const LeagueHeader(title: 'ترتيب الدوري'),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              row(widget.match.homeAr, h),
              row(widget.match.awayAr, a),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _standChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Ms10Colors.purple.withValues(alpha: 0.4)),
      ),
      child: Text(text, style: const TextStyle(fontSize: 11)),
    );
  }

  Widget _lineupSection(MatchDetail d) {
    if (d.homeLineup.isEmpty && d.awayLineup.isEmpty) {
      if (!widget.match.isPre) return const SizedBox.shrink();
      return const Column(
        children: [
          LeagueHeader(title: 'التشكيلة'),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              'التشكيلة الرسمية بتتأكد قبل الماتش بحوالي ساعة',
              style: TextStyle(color: Ms10Colors.textMuted, fontSize: 12),
            ),
          ),
        ],
      );
    }
    Widget teamColumn(String team, String formation, List<LineupPlayer> ps) {
      final starters = ps.where((p) => p.starter).toList();
      final bench = ps.where((p) => !p.starter).toList();
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              formation.isNotEmpty ? '$team ($formation)' : team,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 6),
            ...starters.map((p) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '${p.number}. ${p.name}',
                    style: const TextStyle(fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                )),
            if (bench.isNotEmpty) ...[
              const SizedBox(height: 6),
              const Text('البدلاء',
                  style:
                      TextStyle(color: Ms10Colors.textMuted, fontSize: 11)),
              ...bench.map((p) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 1),
                    child: Text(
                      '${p.number}. ${p.name}',
                      style: const TextStyle(
                          color: Ms10Colors.textMuted, fontSize: 11),
                      overflow: TextOverflow.ellipsis,
                    ),
                  )),
            ],
          ],
        ),
      );
    }

    return Column(
      children: [
        const LeagueHeader(title: 'التشكيلة'),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                teamColumn(
                    widget.match.homeAr, d.homeFormation, d.homeLineup),
                const SizedBox(width: 12),
                teamColumn(
                    widget.match.awayAr, d.awayFormation, d.awayLineup),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _formSection(MatchDetail d) {
    if (d.homeForm.isEmpty && d.awayForm.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      children: [
        const LeagueHeader(title: 'الفورما (آخر المباريات)'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              Row(children: [
                Expanded(
                    child: Text(widget.match.homeAr,
                        style: const TextStyle(fontSize: 12))),
                ...d.homeForm.map(_formChip),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                    child: Text(widget.match.awayAr,
                        style: const TextStyle(fontSize: 12))),
                ...d.awayForm.map(_formChip),
              ]),
            ],
          ),
        ),
      ],
    );
  }

  IconData _eventIcon(MatchEvent e) {
    switch (e.type) {
      case 'goal':
        return Icons.sports_soccer;
      case 'yellow':
      case 'red':
        return Icons.rectangle;
      case 'sub':
        return Icons.swap_horiz;
      case 'penalty':
        return Icons.sports;
      case 'whistle':
        return Icons.flag;
      default:
        return Icons.circle;
    }
  }

  Color _eventColor(MatchEvent e) {
    switch (e.type) {
      case 'goal':
        return Ms10Colors.cyan;
      case 'yellow':
        return Ms10Colors.gold;
      case 'red':
        return Ms10Colors.liveRed;
      default:
        return Ms10Colors.textMuted;
    }
  }

  Widget _eventsSection(MatchDetail d) {
    if (d.events.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LeagueHeader(title: 'أحداث المباراة'),
        ...d.events.map((e) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 40,
                    child: Text(e.minute,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Ms10Colors.textMuted, fontSize: 12)),
                  ),
                  Icon(_eventIcon(e), color: _eventColor(e), size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.typeEn,
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: _eventColor(e))),
                        if (e.text.isNotEmpty)
                          Text(e.text,
                              style: const TextStyle(
                                  color: Ms10Colors.textMuted, fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
            )),
      ],
    );
  }

  Widget _statsSection(MatchDetail d) {
    if (d.stats.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        const LeagueHeader(title: 'الإحصائيات'),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: d.stats
                  .map((s) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            SizedBox(
                                width: 44,
                                child: Text(s.homeVal,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold))),
                            Expanded(
                              child: Text(s.labelAr,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      color: Ms10Colors.textMuted,
                                      fontSize: 12)),
                            ),
                            SizedBox(
                                width: 44,
                                child: Text(s.awayVal,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold))),
                          ],
                        ),
                      ))
                  .toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _h2hSection(MatchDetail d) {
    if (d.h2hGames.isEmpty) return const SizedBox.shrink();
    final fmt = DateFormat('yyyy/M/d', 'ar');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LeagueHeader(title: 'المواجهات المباشرة'),
        if (d.h2hSummary.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Text(d.h2hSummary,
                style:
                    const TextStyle(color: Ms10Colors.textMuted, fontSize: 12)),
          ),
        if (_h2hScorers != null && _h2hScorers!.isNotEmpty)
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('هداف المواجهات',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  ..._h2hScorers!.map((s) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text('${s.name} (${s.team})',
                                  style: const TextStyle(fontSize: 12),
                                  overflow: TextOverflow.ellipsis),
                            ),
                            Text('⚽ ${s.goals}',
                                style: const TextStyle(
                                    color: Ms10Colors.cyan,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12)),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ),
        ...d.h2hGames.take(6).map((g) => Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Ms10Colors.card,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 76,
                    child: Text(
                        g.date != null ? fmt.format(g.date!.toLocal()) : '',
                        style: const TextStyle(
                            color: Ms10Colors.textMuted, fontSize: 11)),
                  ),
                  Expanded(
                    child: Text('${g.homeTeam} × ${g.awayTeam}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12)),
                  ),
                  Text('${g.homeScore} - ${g.awayScore}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            )),
      ],
    );
  }
}
