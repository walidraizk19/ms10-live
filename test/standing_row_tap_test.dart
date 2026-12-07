import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ms10_live/club_page.dart';
import 'package:ms10_live/leagues.dart';
import 'package:ms10_live/models.dart';
import 'package:ms10_live/tournament.dart';

void main() {
  testWidgets('tapping a club in a league table opens that club',
      (tester) async {
    final def = leagueDef('uefa.champions')!;
    final groups = [
      StandingGroup(name: 'League Phase', rows: [
        const StandingRow(
          pos: 4,
          id: '83',
          team: 'Barcelona',
          teamAr: 'برشلونة',
          played: 5,
          won: 4,
          drawn: 0,
          lost: 1,
          gf: 0,
          ga: 0,
          diff: '',
          points: 12,
        ),
        const StandingRow(
          pos: 8,
          id: '382',
          team: 'Manchester City',
          teamAr: 'مانشستر سيتي',
          played: 5,
          won: 3,
          drawn: 1,
          lost: 1,
          gf: 0,
          ga: 0,
          diff: '',
          points: 10,
        ),
      ]),
    ];

    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: TournamentStandings(league: def, debugGroups: groups),
        ),
      ),
    ));
    await tester.pump();

    expect(find.text('برشلونة'), findsOneWidget);
    expect(find.text('مانشستر سيتي'), findsOneWidget);

    await tester.tap(find.text('برشلونة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(ClubPage), findsOneWidget);
  });
}
