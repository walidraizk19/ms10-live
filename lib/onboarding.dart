import 'package:flutter/material.dart';
import 'api.dart';
import 'leagues.dart';
import 'models.dart';
import 'prefs.dart';
import 'notifications.dart';
import 'theme.dart';
import 'widgets.dart';

/// First-run setup: pick favorite tournaments, then a favorite team.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;

  /// QA only: open on the team step with these leagues already chosen.
  final int debugStartStep;
  final List<String> debugLeagues;

  const OnboardingScreen({
    super.key,
    required this.onDone,
    this.debugStartStep = 0,
    this.debugLeagues = const [],
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  final Set<String> _leagues = {};
  List<TeamPick>? _teams;
  TeamPick? _team;
  bool _loadingTeams = false;
  /// The Egyptian league has no crest in the leagues table: it comes from our
  /// own competitions route, the same crest the البطولات tab shows.
  String _egyLogo = '';

  @override
  void initState() {
    super.initState();
    _loadEgyLogo();
    if (widget.debugStartStep == 1) {
      _step = 1;
      _leagues.addAll(widget.debugLeagues);
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadTeams());
    }
  }

  /// Clubs for the second step. Egyptian clubs come first and are always
  /// listed: they come from our own koraplus route, so a fresh install with no
  /// account still has teams to pick. Egypt used to be skipped in this loop,
  /// which left anyone who picked only the Egyptian league on an empty screen.
  Future<void> _loadEgyLogo() async {
    try {
      final comps = await EgyptApi.comps();
      final hit = comps.where((c) => c.cid == '215');
      if (hit.isNotEmpty && mounted) setState(() => _egyLogo = hit.first.logo);
    } catch (_) {}
  }

  /// The crest for a league tile: the leagues table's own logo, or the
  /// Egyptian competition's crest from our route.
  String _logoFor(LeagueDef l) =>
      l.logoUrl != null && l.logoUrl!.isNotEmpty
          ? l.logoUrl!
          : (l.slug == 'egy.1' ? _egyLogo : '');

  Future<void> _loadTeams() async {
    setState(() => _loadingTeams = true);
    final out = <TeamPick>[];
    try {
      out.addAll(await EgyptApi.teams());
    } catch (_) {
      out.addAll(_egyptFallback);
    }
    // One club is one entry. The Egyptian list already has Al Ahly, Zamalek
    // and the rest; a CAF competition's ESPN list names the same clubs in
    // English. The Arabic name table is the identity, so "Al Ahly" collapses
    // into الأهلي while a club with no Arabic name on record (Al Ahli Tripoli)
    // stays its own entry instead of being merged by a shared word.
    final egyptAr = <String>{for (final t in out) t.nameAr};
    for (final slug in _leagues) {
      final def = leagues.firstWhere((l) => l.slug == slug);
      if (def.viaEgyptApi) continue;
      try {
        for (final t in await EspnDetailApi.teams(slug)) {
          if (t.nameAr != t.name && egyptAr.contains(t.nameAr)) continue;
          out.add(t);
        }
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _teams = out;
        _loadingTeams = false;
      });
    }
  }

  /// Last resort when our Egyptian route cannot be reached, so the picker can
  /// never dead-end. Crests fill in from the route when it answers.
  static const _egyptFallback = <TeamPick>[
    TeamPick(id: 'kp3114', name: 'Al Ahly', nameAr: 'الأهلي', leagueSlug: 'egy.1'),
    TeamPick(id: 'kp3178', name: 'Zamalek', nameAr: 'الزمالك', leagueSlug: 'egy.1'),
    TeamPick(id: 'kp3145', name: 'Pyramids', nameAr: 'بيراميدز', leagueSlug: 'egy.1'),
    TeamPick(id: 'kp3323', name: 'Ismaily', nameAr: 'الإسماعيلي', leagueSlug: 'egy.1'),
    TeamPick(id: 'kp3198', name: 'Al Masry', nameAr: 'المصري', leagueSlug: 'egy.1'),
    TeamPick(id: 'kp3308', name: 'Ittihad Alexandria', nameAr: 'الاتحاد السكندري', leagueSlug: 'egy.1'),
    TeamPick(id: 'kp3311', name: 'Smouha', nameAr: 'سموحة', leagueSlug: 'egy.1'),
    TeamPick(id: 'kp3291', name: 'Ceramica Cleopatra', nameAr: 'سيراميكا كليوباترا', leagueSlug: 'egy.1'),
  ];

  Future<void> _finish() async {
    await Prefs.save(leagueSlugs: _leagues.toList(), team: _team);
    NotificationsService.syncSubscriptions();
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _step == 0 ? _leagueStep() : _teamStep(),
        ),
      ),
    );
  }

  Widget _header(String title, String sub) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShaderMask(
          shaderCallback: (b) => Ms10Colors.gradient.createShader(b),
          child: const Text('MS10 Live',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 16),
        Text(title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(sub, style: TextStyle(color: Ms10Colors.textMuted)),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _leagueStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header('اختار بطولاتك المفضلة', 'هنظهرهملك الأول في كل مرة تفتح'),
        Expanded(
          child: ListView(
            children: [
              for (final section in leagueGroups()) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
                  child: Text(section.key,
                      style: TextStyle(
                          color: Ms10Colors.cyan,
                          fontWeight: FontWeight.bold,
                          fontSize: 14)),
                ),
                GridView.count(
                  crossAxisCount: 2,
                  childAspectRatio: 2.4,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: section.value.map((l) {
                    final sel = _leagues.contains(l.slug);
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() {
                        if (sel) {
                          _leagues.remove(l.slug);
                        } else {
                          _leagues.add(l.slug);
                        }
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        decoration: BoxDecoration(
                          gradient: sel ? Ms10Colors.gradient : null,
                          color: sel ? null : Ms10Colors.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: sel
                                  ? Colors.transparent
                                  : Ms10Colors.border),
                        ),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              height: 30,
                              child: TeamLogo(
                                url: _logoFor(l),
                                name: l.nameAr,
                                size: 26,
                                tile: true,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l.nameAr,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color:
                                    sel ? Ms10Colors.chipLabel : Ms10Colors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _leagues.isEmpty
                ? null
                : () async {
                    setState(() => _step = 1);
                    await _loadTeams();
                  },
            child: const Text('التالي'),
          ),
        ),
      ],
    );
  }

  Widget _teamStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header('اختار فريقك المفضل', 'هنثبته فوق في تبويبة المباشر'),
        Expanded(
          child: _loadingTeams
              ? const LoadingView()
              : (_teams == null || _teams!.isEmpty)
                  ? const EmptyView(text: 'مش قادرين نجيب الفرق دلوقتي')
                  : GridView.count(
                      crossAxisCount: 3,
                      childAspectRatio: 0.85,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      children: _teams!.map((t) {
                        final sel = _team?.id == t.id;
                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(() => _team = t),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            decoration: BoxDecoration(
                              color: Ms10Colors.card,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: sel
                                    ? Ms10Colors.cyan
                                    : Ms10Colors.border,
                                width: sel ? 2 : 1,
                              ),
                            ),
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                TeamLogo(url: t.logo, name: t.nameAr, size: 40),
                                const SizedBox(height: 6),
                                Text(t.nameAr,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11)),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
        ),
        Row(
          children: [
            TextButton(
              onPressed: _finish,
              child: Text('تخطي',
                  style: TextStyle(color: Ms10Colors.textMuted)),
            ),
            const Spacer(),
            FilledButton(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                    vertical: 12, horizontal: 32),
              ),
              onPressed: _team == null ? null : _finish,
              child: const Text('ابدأ'),
            ),
          ],
        ),
      ],
    );
  }
}
