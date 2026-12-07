import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ms10_live/club_page.dart';
import 'package:ms10_live/widgets.dart';

void main() {
  testWidgets('tapping a club in the match header opens that club',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: TappableTeamHeader(
            id: '83',
            name: 'برشلونة',
            slug: 'uefa.champions',
          ),
        ),
      ),
    ));
    await tester.pump();

    expect(find.text('برشلونة'), findsOneWidget);
    await tester.tap(find.text('برشلونة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(ClubPage), findsOneWidget);
  });

  testWidgets('a header with no id is drawn but does not open anything',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: TappableTeamHeader(id: '', name: 'نادي مجهول')),
      ),
    ));
    await tester.pump();

    await tester.tap(find.text('نادي مجهول'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(ClubPage), findsNothing);
  });
}
