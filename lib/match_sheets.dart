import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import 'h2h_events_page.dart';
import 'models.dart';
import 'theme.dart';
import 'tournament.dart';
import 'widgets.dart';

/// The last five meetings between the two teams, opened from عرض الكل on the
/// match page. Rows come straight from the summary the two-row card already
/// uses; nothing is invented and a short list says so instead of padding.
class H2HMeetingsPage extends StatelessWidget {
  final String homeAr;
  final String awayAr;

  /// The provider's own names for the two teams, so a row can be shown with the
  /// Arabic name the rest of the app uses without guessing which is which.
  final String homeEn;
  final String awayEn;

  /// The competition the match page was opened on, so a past meeting's events
  /// are asked for in the same competition.
  final String slug;
  final List<H2HGame> games;

  const H2HMeetingsPage({
    super.key,
    required this.homeAr,
    required this.awayAr,
    this.homeEn = '',
    this.awayEn = '',
    this.slug = '',
    required this.games,
  });

  /// The Arabic name when the row is one of these two teams, else the
  /// provider's own name: never an invented translation.
  String _name(String en) {
    final n = en.trim().toLowerCase();
    if (homeEn.trim().toLowerCase() == n) return homeAr;
    if (awayEn.trim().toLowerCase() == n) return awayAr;
    return en;
  }

  static const _wanted = 5;

  /// Newest first, undated rows last, at most [_wanted].
  List<H2HGame> get _latest {
    final sorted = [...games]..sort((a, b) {
        final ad = a.date;
        final bd = b.date;
        if (ad == null && bd == null) return 0;
        if (ad == null) return 1;
        if (bd == null) return -1;
        return bd.compareTo(ad);
      });
    return sorted.take(_wanted).toList();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _latest;
    return Scaffold(
      backgroundColor: Ms10Colors.bg,
      appBar: AppBar(title: const Text('المواجهات السابقة')),
      body: rows.isEmpty
          ? Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('مفيش مواجهات سابقة مسجلة بينهم',
                    style: TextStyle(color: Ms10Colors.textMuted)),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
              children: [
                Text('$homeAr × $awayAr',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Ms10Colors.textMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                for (final g in rows) _row(context, g),
                if (rows.length < _wanted)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                        'المصدر رجع ${rows.length} مواجهات بس، مفيش غيرهم مسجل',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Ms10Colors.textFaint, fontSize: 11.5)),
                  ),
              ],
            ),
    );
  }

  Widget _row(BuildContext context, H2HGame g) {
    final date =
        g.date == null ? '' : DateFormat('d/M/yyyy').format(g.date!.toLocal());
    final hs = int.tryParse(g.homeScore);
    final as_ = int.tryParse(g.awayScore);
    // The winner is read off the same two numbers the row prints, so the gold
    // name and the score can never tell different stories.
    String? winner;
    if (hs != null && as_ != null) {
      if (hs > as_) {
        winner = g.homeTeam;
      } else if (as_ > hs) {
        winner = g.awayTeam;
      }
    }
    final drawn = hs != null && as_ != null && hs == as_;
    final caption = drawn
        ? 'تعادل'
        : (winner == null ? '' : 'فوز ${_name(winner)}');
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => H2HEventsPage(
                homeAr: _name(g.homeTeam),
                awayAr: _name(g.awayTeam),
                homeLogo: g.homeLogo,
                awayLogo: g.awayLogo,
                score: '${g.homeScore} - ${g.awayScore}',
                leagueAr: g.leagueAr,
                date: g.date,
                eventId: g.id,
                slug: slug,
              ))),
      child: Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: Ms10Colors.cardDeco(radius: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(date,
              style:
                  TextStyle(color: Ms10Colors.textMuted, fontSize: 11)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(g.leagueAr,
                textAlign: TextAlign.end,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: Ms10Colors.textMuted, fontSize: 11)),
          ),
        ]),
        const SizedBox(height: 6),
        // Home on the left and away on the right, score in between in that same
        // order: an Arabic paragraph would mirror "0 - 1" into "1 - 0" and turn
        // a real result into a lie.
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(children: [
            // Each crest sits 6px from its own name, so the badge can never be
            // read against the other club: a wide gap in the middle was doing
            // exactly that.
            Expanded(
              child: Row(children: [
                TeamLogo(url: g.homeLogo, name: _name(g.homeTeam), size: 24),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(_name(g.homeTeam),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: winner == g.homeTeam
                              ? Ms10Colors.gold
                              : Ms10Colors.textPrimary,
                          fontWeight: winner == g.homeTeam
                              ? FontWeight.w800
                              : FontWeight.normal)),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text('${g.homeScore} - ${g.awayScore}',
                  style: TextStyle(
                      color: Ms10Colors.cyan, fontWeight: FontWeight.bold)),
            ),
            Expanded(
              child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                Flexible(
                  child: Text(_name(g.awayTeam),
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: winner == g.awayTeam
                              ? Ms10Colors.gold
                              : Ms10Colors.textPrimary,
                          fontWeight: winner == g.awayTeam
                              ? FontWeight.w800
                              : FontWeight.normal)),
                ),
                const SizedBox(width: 6),
                TeamLogo(url: g.awayLogo, name: _name(g.awayTeam), size: 24),
              ]),
            ),
          ]),
        ),
        if (caption.isNotEmpty) ...[
          const SizedBox(height: 4),
          Center(
            child: Text(caption,
                style:
                    TextStyle(color: Ms10Colors.textFaint, fontSize: 10)),
          ),
        ],
      ]),
      ),
    );
  }
}

/// The whole league table for the competition the match belongs to, opened
/// from عرض الكل on الترتيب الحالي. It is the same table the competition page
/// draws, from the same standings source, not a second opinion.
class LeagueTablePage extends StatelessWidget {
  final String slug;
  final String titleAr;

  /// The group the match is being played in, so the screen opens on it. The
  /// other groups stay below it: عرض الكل is still the whole competition.
  final String groupName;

  const LeagueTablePage({
    super.key,
    required this.slug,
    required this.titleAr,
    this.groupName = '',
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Ms10Colors.bg,
      appBar: AppBar(
          title: Text(titleAr.isEmpty ? 'الترتيب' : 'ترتيب $titleAr')),
      body: TournamentStandings(
          league: LeagueDef(slug, titleAr), initialGroup: groupName),
    );
  }
}
