import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'api.dart';
import 'club_compare_page.dart';
import 'detail.dart' show proxiedImageUrl;
import 'leagues.dart';
import 'theme.dart';

/// The club's matches, grouped under the competition they are played in.
///
/// One screen for the upcoming ones and one for the ones already played: the
/// club page itself only carries the row of tiles that opens them, the way the
/// home screen keeps its sections behind a strip.
class ClubMatchesPage extends StatelessWidget {
  final ClubHit club;
  final List<ClubComp> comps;
  final bool upcoming;
  const ClubMatchesPage({
    super.key,
    required this.club,
    required this.comps,
    required this.upcoming,
  });

  @override
  Widget build(BuildContext context) {
    final rows = _grouped(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(upcoming ? 'المباريات القادمة' : 'المباريات السابقة'),
      ),
      body: rows.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(children: [
                  Text(
                    upcoming
                        ? 'مفيش مباريات قادمة معروفة للنادي ده'
                        : 'مفيش مباريات سابقة معروفة للنادي ده',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Ms10Colors.textMuted),
                  ),
                  // The second line names the source, so an empty list reads as
                  // "the feed has none" rather than "this club has none".
                  const SizedBox(height: 6),
                  Text('المصدر مش ناقل مباريات النادي ده في البطولات اللي بيلعب فيها حاليًا.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Ms10Colors.textMuted,
                          fontSize: 12,
                          height: 1.5)),
                ]),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(top: 8, bottom: 28),
              // No cache extent: a row that leaves the screen is disposed, and
              // its clock stops with it. Ten rows of spare cache would mean ten
              // clocks ticking where nobody can see them.
              cacheExtent: 0,
              itemCount: rows.length,
              itemBuilder: (_, i) => rows[i],
            ),
    );
  }

  /// Group the club's matches by competition. Upcoming: soonest first, and the
  /// competition whose next match is soonest comes first. Previous: the most
  /// recent first, in the same way.
  List<Widget> _grouped(BuildContext ctx) {
    final bySlug = <String, List<ClubGame>>{};
    for (final c in comps) {
      for (final g in c.games) {
        final past = g.state == 'post';
        if (past == upcoming) continue;
        bySlug.putIfAbsent(c.slug, () => []).add(g);
      }
    }
    final entries = bySlug.entries.toList();
    for (final e in entries) {
      e.value.sort((a, b) => upcoming
          ? a.dateUtc.compareTo(b.dateUtc)
          : b.dateUtc.compareTo(a.dateUtc));
    }
    entries.sort((a, b) {
      final x = a.value.first.dateUtc, y = b.value.first.dateUtc;
      return upcoming ? x.compareTo(y) : y.compareTo(x);
    });
    // The competition's own Arabic name and crest travel with it from the
    // server. A slug the app has no league for (the Egyptian cups) would
    // otherwise print as "egy.c213" on an Arabic screen.
    final compBySlug = {for (final c in comps) c.slug: c};
    final out = <Widget>[];
    for (final e in entries) {
      final c = compBySlug[e.key];
      out.add(_compHeader(e.key, c?.nameAr ?? '', c?.logo ?? ''));
      for (final g in e.value) {
        out.add(_matchRow(g, c, ctx));
      }
    }
    return out;
  }

  Widget _compHeader(String slug, [String nameAr = '', String crest = '']) {
    final def = leagueDef(slug);
    final logo = crest.isNotEmpty ? crest : (def?.logoUrl ?? '');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Row(children: [
        if (logo.isEmpty)
          const SizedBox.shrink()
        else
          // Competition crests are drawn for white backgrounds; give them the
          // same themed chip the league headers use.
          Container(
            width: 24,
            height: 24,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: Ms10Colors.crestTile,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Image.network(logo,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(nameAr.isNotEmpty ? nameAr : leagueNameAr(slug),
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Ms10Colors.textPrimary)),
        ),
      ]),
    );
  }

  /// The club answers to more than one id: the Egyptian league's own (kp…),
  /// the plain one the search carries, and ESPN's record of the same club,
  /// which is the one its continental fixtures are filed under.
  bool _isHome(ClubGame g) {
    final ids = <String>{
      club.id,
      'kp${club.id}',
      if (club.espnId.isNotEmpty) club.espnId,
    };
    if (ids.contains(g.homeId)) return true;
    if (ids.contains(g.awayId)) return false;
    final n = club.name;
    if (n.isEmpty) return false;
    if (g.homeName.contains(n) || n.contains(g.homeName) && g.homeName.isNotEmpty) {
      return true;
    }
    if (g.awayName.contains(n) || n.contains(g.awayName) && g.awayName.isNotEmpty) {
      return false;
    }
    return false;
  }

  /// A crest always sits in a shaped bed. Without one, an image that arrives
  /// taller or wider than the box draws as a sliver, and a missing crest leaves
  /// a bare letter floating in the row - both read as a broken widget rather
  /// than a club with no badge.
  Widget _crest(String url, String name) {
    // Arabic club names mostly start with the article, and a lone alef is a
    // bare vertical stroke that reads as a broken image rather than a letter.
    var n = name.trim();
    if (n.startsWith('ال') && n.length > 3) n = n.substring(2);
    final letter = n.isEmpty ? '?' : n.substring(0, 1);
    final style = TextStyle(
        color: Ms10Colors.textMuted, fontSize: 13, fontWeight: FontWeight.bold);
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: Ms10Colors.surface,
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: url.isEmpty
          ? Center(child: Text(letter, style: style))
          : Image.network(url,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Center(child: Text(letter, style: style))),
    );
  }

  /// One side of a match row: the crest at the outer edge, the name beside it,
  /// hugging the edge it belongs to so the two names never crowd the middle.
  /// A long name is allowed a second line rather than being cut: a truncated
  /// club name is the one thing that reads as broken here.
  Widget _side(String name, String crest,
      {required bool right, VoidCallback? onTap}) {
    // One line, scaled down when it would not fit. A club name that wraps
    // pushes the row taller and one that is cut reads as broken; a name a
    // little smaller than its neighbour reads as a long name.
    final label = Flexible(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: right ? Alignment.centerRight : Alignment.centerLeft,
        child: Text(
          name,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
              color: Ms10Colors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700),
        ),
      ),
    );
    final badge = _crest(crest, name);
    const gap = SizedBox(width: 6);
    return InkWell(
      // The club is the button: the crest and the name together open the
      // comparison screen, and the press highlight is what says so. The rest of
      // the row is left alone so the match keeps its own tap.
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      splashColor: Ms10Colors.cyan.withValues(alpha: 0.12),
      highlightColor: Ms10Colors.cyan.withValues(alpha: 0.08),
      child: Row(
        // The row is laid out right to left in both halves so the home side
        // keeps the right edge whatever the ambient direction is.
        textDirection: TextDirection.rtl,
        mainAxisAlignment:
            right ? MainAxisAlignment.start : MainAxisAlignment.end,
        children:
            right ? [badge, gap, label] : [label, gap, badge],
      ),
    );
  }

  /// Tapping a club opens the two clubs against each other for this fixture.
  void _openCompare(BuildContext ctx, ClubGame g, ClubComp? comp) {
    Navigator.of(ctx).push(MaterialPageRoute(
        builder: (_) => ClubComparePage(
              compName: comp?.nameAr.isNotEmpty == true
                  ? comp!.nameAr
                  : leagueNameAr(comp?.slug ?? ''),
              slug: comp?.slug ?? '',
              fixtureId: g.id,
              homeId: g.homeId,
              homeName: teamNameAr(g.homeName).isNotEmpty
                  ? teamNameAr(g.homeName)
                  : g.homeName,
              awayId: g.awayId,
              awayName: teamNameAr(g.awayName).isNotEmpty
                  ? teamNameAr(g.awayName)
                  : g.awayName,
            )));
  }

  /// One match, both clubs on the row: the home side on the right, the away
  /// side on the left, the time (or the score once it is played) in the middle
  /// and the date under it. Position now says who is home, so the row no
  /// longer carries a "ضد" or "خارج" prefix.
  Widget _matchRow(ClubGame g, ClubComp? comp, BuildContext ctx) {
    final isHome = _isHome(g);
    // ESPN names African and South American opponents in Latin script. The
    // Arabic table turns the ones it knows into Arabic; a name it does not
    // know stays as the provider gave it rather than being guessed.
    String ar(String raw) {
      final t = teamNameAr(raw);
      return t.isNotEmpty ? t : raw;
    }

    // A crest comes from the club's own record first. ESPN leaves it empty for
    // a lot of African clubs, 365 answers by the provider's Latin name, and a
    // monogram stands in when neither has one - never another club's badge.
    String crestFor(String logo, String raw, bool ours) {
      if (logo.isNotEmpty) return logo;
      if (ours && club.logo.isNotEmpty) return club.logo;
      if (raw.isEmpty) return '';
      return '$kServerBase/api/crest365?team=${Uri.encodeComponent(raw)}';
    }

    final homeName = ar(g.homeName);
    final awayName = ar(g.awayName);
    final sf = isHome ? g.homeScore : g.awayScore;
    final sa = isHome ? g.awayScore : g.homeScore;
    final d = g.dateUtc.toLocal();
    final date = '${d.day}/${d.month}';
    final time = d.hour.toString().padLeft(2, '0') +
        ':' +
        d.minute.toString().padLeft(2, '0');
    final played = !upcoming && sf.isNotEmpty && sa.isNotEmpty;
    final f = int.tryParse(sf);
    final a = int.tryParse(sa);
    String tag = '';
    Color tagColor = Ms10Colors.textMuted;
    if (played && f != null && a != null) {
      if (f > a) {
        tag = 'فوز';
        tagColor = Ms10Colors.cyan;
      } else if (f < a) {
        tag = 'خسارة';
        tagColor = Ms10Colors.liveRed;
      } else {
        tag = 'تعادل';
      }
    }
    // The score is positional: each number belongs to the club drawn on that
    // side, and the away side is the left one, so the left number is the away
    // club's goals. That also gives home-first ordering for free.
    final scoreLine = g.awayScore.isNotEmpty && g.homeScore.isNotEmpty
        ? '${g.awayScore} - ${g.homeScore}'
        : '';
    final middle = g.state == 'in'
        ? (scoreLine.isNotEmpty ? scoreLine : 'مباشر')
        : (played ? scoreLine : time);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: g.state == 'in'
                ? Ms10Colors.liveRed.withValues(alpha: 0.5)
                : Ms10Colors.border),
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
              child: _side(homeName,
                  proxiedImageUrl(crestFor(g.homeLogo, g.homeName, isHome)),
                  right: true, onTap: () => _openCompare(ctx, g, comp))),
          const SizedBox(width: 8),
          SizedBox(
            width: 62,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  middle,
                  // The dash between two digits reorders them in an Arabic
                  // paragraph; the club's own score stays the left number.
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: g.state == 'in'
                          ? Ms10Colors.liveRed
                          : Ms10Colors.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5),
                ),
                if (tag.isNotEmpty)
                  Text(tag,
                      style: TextStyle(
                          color: tagColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                // Scaled down rather than allowed to overflow: the clock and
                // the date together are wider than the column at a larger text
                // scale, and a striped overflow is worse than a smaller date.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const _TickingClock(),
                    const SizedBox(width: 4),
                    Text(
                      date,
                      // "8/1" reads as "1/8" inside an Arabic paragraph: the
                      // slash lets the two numbers swap places, so the date is
                      // laid out left to right on its own.
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                          color: Ms10Colors.textMuted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
              child: _side(awayName,
                  proxiedImageUrl(crestFor(g.awayLogo, g.awayName, !isHome)),
                  right: false, onTap: () => _openCompare(ctx, g, comp))),
        ],
      ),
    );
  }
}

/// One tick for every clock on the page. A row subscribes when it is built and
/// drops out when it is disposed, and the timer itself is cancelled when the
/// last one is gone, so a list nobody is looking at costs nothing at all.
class _ClockTick {
  _ClockTick._();
  static final ValueNotifier<int> seconds = ValueNotifier<int>(_now());
  static Timer? _timer;
  static int _listeners = 0;

  static int _now() {
    final n = DateTime.now();
    return n.hour * 3600 + n.minute * 60 + n.second;
  }

  static void subscribe() {
    _listeners++;
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      seconds.value = _now();
    });
  }

  static void unsubscribe() {
    _listeners--;
    if (_listeners <= 0) {
      _listeners = 0;
      _timer?.cancel();
      _timer = null;
    }
  }
}

/// The small clock beside the date. It listens to the shared tick, so only this
/// 12px box is rebuilt each second, not the row around it.
class _TickingClock extends StatefulWidget {
  const _TickingClock();

  @override
  State<_TickingClock> createState() => _TickingClockState();
}

class _TickingClockState extends State<_TickingClock> {
  @override
  void initState() {
    super.initState();
    _ClockTick.subscribe();
  }

  @override
  void dispose() {
    _ClockTick.unsubscribe();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _ClockTick.seconds,
      builder: (_, s, __) => SizedBox(
        width: 12,
        height: 12,
        child: CustomPaint(painter: _ClockFacePainter(s)),
      ),
    );
  }
}

class _ClockFacePainter extends CustomPainter {
  final int secondsOfDay;
  const _ClockFacePainter(this.secondsOfDay);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 0.5;
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Ms10Colors.textFaint);
    Offset hand(double angle, double len) =>
        Offset(math.cos(angle), math.sin(angle)) * len;
    final hour = (secondsOfDay / 43200) * 2 * math.pi - math.pi / 2;
    final minute = ((secondsOfDay % 3600) / 3600) * 2 * math.pi - math.pi / 2;
    final second = ((secondsOfDay % 60) / 60) * 2 * math.pi - math.pi / 2;
    canvas.drawLine(
        c,
        c + hand(hour, r * 0.48),
        Paint()
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round
          ..color = Ms10Colors.textMuted);
    canvas.drawLine(
        c,
        c + hand(minute, r * 0.76),
        Paint()
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round
          ..color = Ms10Colors.textMuted);
    canvas.drawLine(
        c,
        c + hand(second, r * 0.86),
        Paint()
          ..strokeWidth = 0.6
          ..strokeCap = StrokeCap.round
          ..color = Ms10Colors.textFaint);
  }

  @override
  bool shouldRepaint(_ClockFacePainter old) =>
      old.secondsOfDay != secondsOfDay;
}
