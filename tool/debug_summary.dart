import '../lib/api.dart';

Future<void> main() async {
  try {
    final d = await EspnDetailApi.summary('eng.1', '401879222');
    print('OK events=${d.events.length} stats=${d.stats.length} h2h=${d.h2hGames.length} formH=${d.homeForm} formA=${d.awayForm} standingH=${d.homeStanding?.rank} lineupH=${d.homeLineup.length}');
    final s = await EspnDetailApi.h2hTopScorers('eng.1', d.h2hGames);
    print('scorers: ${s.map((x) => "${x.name}(${x.team}):${x.goals}").join(", ")}');
  } catch (e, st) {
    print('THREW: $e');
    print(st.toString().split('\n').take(6).join('\n'));
  }
}
