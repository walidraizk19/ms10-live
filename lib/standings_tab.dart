import 'package:flutter/material.dart';
import 'models.dart';
import 'leagues.dart';
import 'widgets.dart';
import 'theme.dart';
import 'tournament.dart';
import 'tennis.dart';

/// Tab 4: grid of tournament icons; tapping opens the tournament page.
class TournamentsTab extends StatelessWidget {
  final String sport;
  const TournamentsTab({super.key, this.sport = 'football'});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        for (final section in leagueGroups(sport: sport)) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
            child: Text(section.key,
                style: const TextStyle(
                    color: Ms10Colors.cyan,
                    fontWeight: FontWeight.bold,
                    fontSize: 14)),
          ),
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
                color: Colors.white.withValues(alpha: 0.06),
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
