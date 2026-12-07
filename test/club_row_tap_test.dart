import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ms10_live/api.dart';
import 'package:ms10_live/club_compare_page.dart';
import 'package:ms10_live/club_matches_page.dart';

void main() {
  testWidgets('tapping a club inside a match row opens the comparison screen',
      (tester) async {
    const club = ClubHit(id: 'kp3114', name: 'الأهلي');
    final game = ClubGame(
      id: 'kp200907502',
      dateUtc: DateTime.utc(2027, 1, 10, 15),
      state: 'pre',
      homeId: 'kp3114',
      homeName: 'الأهلي',
      awayId: 'kp3324',
      awayName: 'م.السويس بتروجت',
    );
    final comp = ClubComp('egy.c213', 'كأس مصر', [game]);

    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: ClubMatchesPage(club: club, comps: [comp], upcoming: true),
      ),
    ));

    expect(find.text('م.السويس بتروجت'), findsOneWidget);
    expect(find.text('الأهلي'), findsOneWidget);
    expect(find.textContaining('خارج'), findsNothing);
    expect(find.textContaining('ضد'), findsNothing);

    await tester.tap(find.text('م.السويس بتروجت'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(ClubComparePage), findsOneWidget);
  });
}
