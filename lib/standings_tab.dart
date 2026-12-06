import 'package:flutter/material.dart';
import 'models.dart';
import 'leagues.dart';
import 'widgets.dart';
import 'theme.dart';
import 'tournament.dart';
import 'tennis.dart';
import 'api.dart';
import 'egypt_league_page.dart';
import 'caf_pages.dart';

/// Tab 4: grid of tournament icons; tapping opens the tournament page.
/// The مصر section is built from the real Egyptian competitions (koraplus,
/// each with its own crest) instead of one placeholder tile.
class TournamentsTab extends StatefulWidget {
  final String sport;
  const TournamentsTab({super.key, this.sport = 'football'});

  @override
  State<TournamentsTab> createState() => _TournamentsTabState();
}

class _TournamentsTabState extends State<TournamentsTab> {
  List<EgyComp>? _egy;
  bool _egyFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.sport == 'football') _loadEgy();
  }

  Future<void> _loadEgy() async {
    setState(() => _egyFailed = false);
    try {
      final c = await EgyptApi.comps();
      if (mounted) setState(() => _egy = c);
    } catch (_) {
      if (mounted) setState(() => _egyFailed = true);
    }
  }

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
        child: Text(t,
            style: TextStyle(
                color: Ms10Colors.cyan,
                fontWeight: FontWeight.bold,
                fontSize: 14)),
      );

  Widget _egySection() {
    final comps = _egy;
    Widget body;
    if (comps == null && !_egyFailed) {
      body = Padding(
          padding: EdgeInsets.all(24),
          child: Center(
              child: CircularProgressIndicator(color: Ms10Colors.cyan)));
    } else if (comps == null || comps.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Expanded(
              child: Text('تعذر تحميل المسابقات المصرية',
                  style: TextStyle(color: Ms10Colors.textMuted))),
          TextButton(onPressed: _loadEgy, child: const Text('حاول تاني')),
        ]),
      );
    } else {
      body = GridView.count(
        crossAxisCount: 2,
        childAspectRatio: 1.35,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: comps.map((c) => _EgyTile(comp: c)).toList(),
      );
    }
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [_sectionTitle('مصر'), body]);
  }

  @override
  Widget build(BuildContext context) {
    final football = widget.sport == 'football';
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (football) _egySection(),
        for (final section in leagueGroups(sport: widget.sport)) ...[
          if (football && section.key == 'إفريقيا') ...[
            _sectionTitle(section.key),
            GridView.count(
              crossAxisCount: 2,
              childAspectRatio: 1.35,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [for (final t in cafTiles) _CafTile(id: t.$1, name: t.$2)],
            ),
          ] else if (!(football && section.key == 'مصر')) ...[
            _sectionTitle(section.key),
            GridView.count(
              crossAxisCount: 2,
              childAspectRatio: 1.35,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children:
                  section.value.map((l) => _LeagueTile(league: l)).toList(),
            ),
          ],
        ],
      ],
    );
  }
}

class _EgyTile extends StatelessWidget {
  final EgyComp comp;
  const _EgyTile({required this.comp});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => EgyptLeaguePage(onlyCid: comp.cid, title: comp.title))),
      child: Container(
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x1AFFFFFF)),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Ms10Colors.textPrimary.withValues(alpha: 0.06),
                shape: BoxShape.circle,
              ),
              child: TeamLogo(url: comp.logo, name: comp.title, size: 44),
            ),
            const SizedBox(height: 10),
            Text(comp.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 13)),
            if (comp.subtitle.isNotEmpty)
              Text(comp.subtitle,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Ms10Colors.textMuted, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

class _LeagueTile extends StatelessWidget {
  final LeagueDef league;
  const _LeagueTile({required this.league});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => league.sport == 'tennis'
                ? TennisTourPage(league: league)
                : TournamentPage(league: league)));
      },
      child: Container(
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x1AFFFFFF)),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Ms10Colors.textPrimary.withValues(alpha: 0.06),
                shape: BoxShape.circle,
              ),
              child: TeamLogo(url: league.logoUrl, name: league.nameAr, size: 44),
            ),
            const SizedBox(height: 10),
            Text(
              league.nameAr,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// An African competition tile: opens the 365 competition page.
class _CafTile extends StatelessWidget {
  final int id;
  final String name;
  const _CafTile({required this.id, required this.name});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => CafCompetitionPage(id: id, nameAr: name))),
      child: Container(
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x1AFFFFFF)),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Ms10Colors.textPrimary.withValues(alpha: 0.06),
                shape: BoxShape.circle,
              ),
              child: TeamLogo(url: cafLogo(id), name: name, size: 44),
            ),
            const SizedBox(height: 10),
            Text(name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}
