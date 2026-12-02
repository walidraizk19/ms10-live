import 'package:flutter_test/flutter_test.dart';
import 'package:ms10_live/leagues.dart';

void main() {
  test('team name mapping covers variants', () {
    expect(teamNameAr('Arsenal'), 'أرسنال');
    expect(teamNameAr('Real Madrid'), 'ريال مدريد');
    expect(teamNameAr('Paris Saint-Germain'), 'باريس سان جيرمان');
    expect(teamNameAr('Al Ahly'), 'الأهلي');
    expect(teamNameAr('Zamalek'), 'الزمالك');
    expect(teamNameAr('Unknown FC XYZ'), 'Unknown FC XYZ');
  });

  test('league arabic names', () {
    expect(leagueNameAr('eng.1'), 'الدوري الإنجليزي');
    expect(leagueNameAr('uefa.champions'), 'دوري أبطال أوروبا');
    expect(leagueNameAr('egy.1'), 'الدوري المصري');
  });
}
