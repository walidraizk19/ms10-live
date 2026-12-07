import 'package:flutter/material.dart';
import 'notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'theme.dart';
import 'api.dart';
import 'prefs.dart';
import 'sound_settings.dart';
import 'search_page.dart';
import 'club_page.dart';
import 'club_sections.dart';
import 'egypt_league_page.dart';
import 'egypt_match_page.dart';
import 'egypt_squad_page.dart';
import 'onboarding.dart';
import 'detail.dart';
import 'basketball_detail.dart';
import 'models.dart';
import 'tournament.dart';
import 'caf_pages.dart';
import 'match_sheets.dart';
import 'leagues.dart';
import 'live_tab.dart';
import 'matches_tab.dart';
import 'news_tab.dart';
import 'standings_tab.dart';
import 'tennis.dart';
import 'theme_settings.dart';
import 'club_compare_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  NotificationsService.init();
  // The chosen theme has to be in place before the first frame, otherwise the
  // app flashes gold and then repaints into the user's palette.
  final qp = Uri.base.queryParameters['theme'];
  if (qp != null && ms10Palettes.containsKey(qp)) {
    ms10ThemeId.value = qp; // QA: ?theme=<id> opens the app in that palette
  } else {
    final saved = await Prefs.themeId();
    if (saved != null && ms10Palettes.containsKey(saved)) {
      ms10ThemeId.value = saved;
    }
  }
  runApp(const Ms10LiveApp());
}

class Ms10LiveApp extends StatelessWidget {
  const Ms10LiveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: ms10ThemeId,
      builder: (context, themeId, _) => MaterialApp(
      key: ValueKey('ms10-$themeId'),
      title: 'MS10 Live',
      debugShowCheckedModeBanner: false,
      theme: buildMs10Theme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const HomeShell(),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  String _sport = 'football';
  bool _updateChecked = false;
  bool? _onboarded;
  bool _editingPrefs = false;
  int _prefsVersion = 0;

  @override
  void initState() {
    super.initState();
    final t = int.tryParse(Uri.base.queryParameters['tab'] ?? '');
    if (t != null && t >= 0 && t <= 3) _index = t;
    if (Uri.base.queryParameters['demo'] == 'caf') {
      // QA: ?demo=caf&id=624 opens an African competition; &club=ID&cname=..
      // opens that club's page.
      final qp = Uri.base.queryParameters;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final club = int.tryParse(qp['club'] ?? '');
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => club != null
                ? CafClubPage(
                    id: club,
                    name: qp['cname'] ?? '',
                    crest: '$kServerBase/api/crest365id?id=$club')
                : CafCompetitionPage(
                    id: int.tryParse(qp['id'] ?? '') ?? 624,
                    nameAr: qp['name'] ?? 'دوري أبطال إفريقيا')));
      });
    }
    if (Uri.base.queryParameters['demo'] == 'compare') {
      // QA: ?demo=compare&event=..&comp=..&hid=..&hname=..&aid=..&aname=..
      final qp = Uri.base.queryParameters;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ClubComparePage(
                  compName: qp['comp'] ?? '',
                  slug: qp['slug'] ?? '',
                  fixtureId: qp['event'] ?? '',
                  homeId: qp['hid'] ?? '',
                  homeName: qp['hname'] ?? '',
                  awayId: qp['aid'] ?? '',
                  awayName: qp['aname'] ?? '',
                  date: qp['date'] ?? '',
                  time: qp['time'] ?? '',
                )));
      });
    }
    if (Uri.base.queryParameters['demo'] == 'tournament') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => TournamentPage(league: leagues[int.tryParse(Uri.base.queryParameters['league'] ?? '0') ?? 0])));
      });
    }
    if (Uri.base.queryParameters['demo'] == 'detail') {
      final qp = Uri.base.queryParameters;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final tabIdx = int.tryParse(qp['tab'] ?? '');
        final lineupIdx = int.tryParse(qp['lteam'] ?? '') ?? 0;
        final dm = FootyMatch(
              id: qp['event'] ?? '401879222',
              homeId: qp['hid'] ?? '',
              awayId: qp['aid'] ?? '',
              sport: qp['sport'] ?? 'football',
              leagueSlug: qp['slug'] ?? 'eng.1',
              leagueAr: qp['leagueAr'] ?? 'الدوري الإنجليزي',
              home: qp['home'] ?? 'Chelsea',
              away: qp['away'] ?? 'Crystal Palace',
              homeAr: qp['homeAr'] ?? 'تشيلسي',
              awayAr: qp['awayAr'] ?? 'كريستال بالاس',
              // QA: the crests the fixture row on home would carry. Without
              // them the header draws its monogram fallback, which once cost
              // us a false "crests are broken" report.
              homeLogo: qp['hlogo'],
              awayLogo: qp['alogo'],
              homeScore: qp['hs'] ?? '0',
              awayScore: qp['as'] ?? '0',
              state: qp['state'] ?? 'pre',
              minute: qp['minute'] ?? '',
              detail: '',
              // QA: pass the real kickoff so a screenshot shows the real
              // time, not an invented one three hours out.
              startUtc: DateTime.tryParse(qp['start'] ?? '') ??
                  DateTime.now().add(const Duration(hours: 3)),
            );
        if (dm.sport == 'basketball') {
          Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => BasketballDetailPage(
                  match: dm, initialTab: tabIdx)));
        } else {
          Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => MatchDetailPage(
                  initialTab: tabIdx,
                  initialLineup: lineupIdx,
                  match: dm)));
        }
      });
    }
    if (Uri.base.queryParameters['demo'] == 'squad') {
      final nm = Uri.base.queryParameters['name'] ?? 'الأهلي';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => EgyptSquadPage(clubName: nm)));
      });
    }
    if (Uri.base.queryParameters['demo'] == 'egymatch') {
      // QA only: open one Egyptian match page straight from the query string.
      final qp = Uri.base.queryParameters;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => EgyptMatchPage(
                  competition: qp['comp'] ?? 'الدوري المصري',
                  fixture: EgyFixture(
                    id: qp['id'] ?? 'kp200901086',
                    date: DateTime.tryParse(qp['date'] ?? '') ?? DateTime.now(),
                    state: qp['state'] ?? 'post',
                    homeName: qp['home'] ?? 'الشرقية إنبي',
                    homeLogo: qp['hlogo'] ?? '',
                    homeScore: qp['hs'] ?? '1',
                    awayName: qp['away'] ?? 'سيراميكا كليوباترا',
                    awayLogo: qp['alogo'] ?? '',
                    awayScore: qp['as'] ?? '0',
                  ),
                )));
      });
    }
    if (Uri.base.queryParameters['demo'] == 'egypt') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => EgyptLeaguePage(
                onlyCid: Uri.base.queryParameters['cid'] ?? '')));
      });
    }
    if (Uri.base.queryParameters['demo'] == 'h2h') {
      // QA only: the last-meetings screen for one fixture, built from that
      // fixture's own summary so the rows are the real ones.
      final qp = Uri.base.queryParameters;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        MatchDetail? d;
        try {
          d = await EspnDetailApi.summary(
              qp['slug'] ?? 'esp.1', qp['event'] ?? '401879222');
        } catch (_) {}
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => H2HMeetingsPage(
                  homeAr: qp['homeAr'] ?? 'اتلتيكو مدريد',
                  awayAr: qp['awayAr'] ?? 'ريال بيتيس',
                  homeEn: qp['home'] ?? 'Atlético Madrid',
                  awayEn: qp['away'] ?? 'Real Betis',
                  slug: qp['slug'] ?? 'esp.1',
                  games: d?.h2hGames ?? const [],
                )));
      });
    }
    if (Uri.base.queryParameters['demo'] == 'theme') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => const ThemeSettingsPage()));
      });
    }
    if (Uri.base.queryParameters['demo'] == 'table') {
      final qp = Uri.base.queryParameters;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => LeagueTablePage(
                  slug: qp['slug'] ?? 'esp.1',
                  titleAr: qp['leagueAr'] ?? 'الدوري الإسباني',
                  groupName: qp['group'] ?? '',
                )));
      });
    }
    if (Uri.base.queryParameters['demo'] == 'club') {
      final qp = Uri.base.queryParameters;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ClubPage(
                  club: ClubHit(
                    id: qp['id'] ?? '83',
                    name: qp['name'] ?? 'Barcelona',
                    slug: qp['slug'] ?? 'esp.1',
                    logo: qp['logo'] ?? '',
                    egypt: qp['egypt'] == '1',
                  ),
                )));
      });
    }
    // Only when a slug is given: this block used to default to the Club World
    // Cup, so ?demo=tournament&league=N always ended up on that page no matter
    // which index was asked for.
    if (Uri.base.queryParameters['demo'] == 'tournament' &&
        (Uri.base.queryParameters['slug'] ?? '').isNotEmpty) {
      final qp = Uri.base.queryParameters;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final def = leagueDef(qp['slug']!);
        if (def == null) return;
        Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => TournamentPage(league: def)));
      });
    }
    if (Uri.base.queryParameters['demo'] == 'clubsquad' ||
        Uri.base.queryParameters['demo'] == 'clubnews') {
      final qp = Uri.base.queryParameters;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => qp['demo'] == 'clubsquad'
                ? ClubSquadPage(
                    id: qp['id'] ?? '10207',
                    name: qp['name'] ?? 'Al Ahly',
                    slug: qp['slug'] ?? 'caf.confed',
                  )
                : ClubNewsPage(
                    id: qp['id'] ?? '10207',
                    name: qp['name'] ?? 'Al Ahly',
                    slug: qp['slug'] ?? 'caf.confed',
                  )));
      });
    }
    if (Uri.base.queryParameters['demo'] == 'tennis') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => TennisTourPage(
                league: leagueBySlug(
                    Uri.base.queryParameters['slug'] ?? 'atp')!)));
        if (Uri.base.queryParameters['open'] == '1') {
          // Auto-open the first match detail for visual verification.
          EspnTennisApi
              .scoreboard(
                  Uri.base.queryParameters['slug'] ?? 'atp',
                  date: Uri.base.queryParameters['tdate'])
              .then((ms) {
            if (ms.isNotEmpty && mounted) {
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => TennisDetailPage(match: ms.first)));
            }
          });
        }
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdate());
  }

  Future<void> _checkUpdate() async {
    if (_updateChecked) return;
    _updateChecked = true;
    final man = await ServerApi.manifest();
    if (man == null || !mounted) return;
    int remoteCode = 0;
    try {
      remoteCode = (man['version_code'] as num).toInt();
    } catch (_) {
      return;
    }
    int localCode = 0;
    try {
      final info = await PackageInfo.fromPlatform();
      localCode = int.tryParse(info.buildNumber) ?? 0;
    } catch (_) {
      // web or platforms without package info: fallback baked in pubspec
      localCode = 1;
    }
    if (remoteCode > localCode && mounted) {
      final notes = man['notes'] as String? ?? '';
      final url = man['apk_url'] as String? ?? '';
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Ms10Colors.surface,
          title: const Text('متوفر تحديث'),
          content: Text(notes),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('لاحقاً'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                final uri = Uri.tryParse(url);
                if (uri != null) {
                  launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              child: const Text('حمّل التحديث'),
            ),
          ],
        ),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _checkOnboarding();
  }

  Future<void> _checkOnboarding() async {
    final demo = Uri.base.queryParameters['demo'];
    if (demo == 'home') {
      _onboarded = true;
    }
    if (demo == 'onboard') {
      _onboarded = false; // QA: show the first-run picker again
    }
    _onboarded ??= await Prefs.isOnboarded();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final onboarded = _onboarded;
    if (onboarded == null) {
      return Scaffold(
          body: Center(
              child: CircularProgressIndicator(color: Ms10Colors.cyan)));
    }
    if (!onboarded || _editingPrefs) {
      final qp = Uri.base.queryParameters;
      return OnboardingScreen(
          debugStartStep: int.tryParse(qp['step'] ?? '') ?? 0,
          debugLeagues: (qp['leagues'] ?? '')
              .split(',')
              .where((e) => e.isNotEmpty)
              .toList(),
          onDone: () {
        // tabs are created fresh below and read prefs in their initState
        setState(() {
          _onboarded = true;
          _editingPrefs = false;
          _index = 0;
          _prefsVersion++;
        });
      });
    }
    final tabs = [
      LiveTab(sport: _sport),
      MatchesTab(sport: _sport),
      const NewsTab(),
      TournamentsTab(sport: _sport),
    ];
    return Scaffold(
      appBar: AppBar(
        title: ShaderMask(
          shaderCallback: (bounds) => Ms10Colors.gradient.createShader(bounds),
          child: const Text(
            'MS10 Live',
            style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 22),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'ابحث عن نادي',
            icon: Icon(Icons.search, color: Ms10Colors.textMuted),
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SearchPage())),
          ),
          IconButton(
            tooltip: 'أصوات الإشعارات',
            icon: Icon(Icons.notifications_active_outlined,
                color: Ms10Colors.textMuted),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const SoundSettingsPage())),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: Ms10Colors.textMuted),
            tooltip: 'المزيد',
            onSelected: (v) {
              if (v == 'prefs') setState(() => _editingPrefs = true);
              if (v == 'theme') {
                Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const ThemeSettingsPage()));
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'prefs',
                child: Row(children: [
                  Icon(Icons.tune, size: 18, color: Ms10Colors.cyan),
                  SizedBox(width: 8),
                  Text('تعديل الفريق والبطولات'),
                ]),
              ),
              PopupMenuItem(
                value: 'theme',
                child: Row(children: [
                  Icon(Icons.palette_outlined, size: 18, color: Ms10Colors.cyan),
                  SizedBox(width: 8),
                  Text('المظهر'),
                ]),
              ),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: _sportBar(),
        ),
      ),
      body: IndexedStack(
          key: ValueKey('$_sport-$_prefsVersion'),
          index: _index,
          children: tabs),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.sports_soccer), label: 'مباشر'),
          BottomNavigationBarItem(
              icon: Icon(Icons.calendar_month), label: 'المباريات'),
          BottomNavigationBarItem(icon: Icon(Icons.newspaper), label: 'الأخبار'),
          BottomNavigationBarItem(
              icon: Icon(Icons.emoji_events), label: 'البطولات'),
        ],
      ),
    );
  }

  /// The sport switcher: each sport is a full standalone section.
  Widget _sportBar() {
    return SizedBox(
      height: 52,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final sp in sports)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: GestureDetector(
                onTap: () => setState(() => _sport = sp.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: _sport == sp.id ? Ms10Colors.gradient : null,
                    color: _sport == sp.id ? null : Ms10Colors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: _sport == sp.id
                        ? null
                        : Border.all(color: Ms10Colors.borderStrong),
                    boxShadow: _sport == sp.id
                        ? Ms10Colors.glow(Ms10Colors.purple, alpha: 0.45)
                        : null,
                  ),
                  child: Row(children: [
                    Text(sp.emoji, style: const TextStyle(fontSize: 15)),
                    const SizedBox(width: 6),
                    Text(sp.nameAr,
                        style: TextStyle(
                            color: _sport == sp.id
                                ? Ms10Colors.onGold
                                : Ms10Colors.textMuted,
                            fontWeight: FontWeight.bold,
                            fontSize: 13)),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
