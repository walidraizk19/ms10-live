import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'api.dart';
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
    final rows = _grouped();
    return Scaffold(
      appBar: AppBar(
        title: Text(upcoming ? 'المباريات القادمة' : 'المباريات السابقة'),
      ),
      body: rows.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(
                  upcoming
                      ? 'مفيش مباريات قادمة معروفة للنادي ده'
                      : 'مفيش مباريات سابقة معروفة للنادي ده',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Ms10Colors.textMuted),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(top: 8, bottom: 28),
              children: rows,
            ),
    );
  }

  /// Group the club's matches by competition. Upcoming: soonest first, and the
  /// competition whose next match is soonest comes first. Previous: the most
  /// recent first, in the same way.
  List<Widget> _grouped() {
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
        out.add(_matchRow(g));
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

  /// One match. The club's own score is always the left number and a win, draw
  /// or loss tag says whose it is, so "2-1" never leaves you guessing.
  Widget _matchRow(ClubGame g) {
    final isHome = _isHome(g);
    // ESPN names African and South American opponents in Latin script. The
    // Arabic table turns the ones it knows into Arabic; a name it does not
    // know stays as the provider gave it rather than being guessed.
    final oppRaw = isHome ? g.awayName : g.homeName;
    final oppName = teamNameAr(oppRaw);
    final oppCrest = isHome ? g.awayLogo : g.homeLogo;
    final sf = isHome ? g.homeScore : g.awayScore;
    final sa = isHome ? g.awayScore : g.homeScore;
    final d = g.dateUtc.toLocal();
    final date = '${d.day}/${d.month}';
    final time =
        d.hour.toString().padLeft(2, '0') + ':' + d.minute.toString().padLeft(2, '0');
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
    // ESPN leaves the logo empty for a lot of African clubs; 365 answers by
    // name, and when neither has one the monogram stands in - never another
    // club's badge.
    // 365 answers a crest for the name it uses, which is the provider's own
    // Latin name: asking with the Arabic form it does not know returns nothing
    // and the row falls back to a monogram for a club that has a crest.
    final badge = oppCrest.isNotEmpty
        ? oppCrest
        : '$kServerBase/api/crest365?team=${Uri.encodeComponent(oppRaw)}';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: g.state == 'in'
                ? Ms10Colors.liveRed.withValues(alpha: 0.5)
                : Ms10Colors.border),
      ),
      child: Row(children: [
        _crest(proxiedImageUrl(badge), oppName),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${isHome ? 'ضد' : 'خارج'} $oppName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Ms10Colors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(
                  g.state == 'in'
                      ? 'مباشر'
                      : (upcoming ? '$date • $time' : date),
                  // "8/1" reads as "1/8" inside an Arabic paragraph: the slash
                  // lets the two numbers swap places. The date is Latin text,
                  // so it is laid out left to right on its own.
                  textDirection: g.state == 'in' ? null : ui.TextDirection.ltr,
                  style: TextStyle(color: Ms10Colors.textFaint, fontSize: 11)),
            ],
          ),
        ),
        if (played)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$sf - $sa',
                // The dash between two digits reorders them in an Arabic
                // paragraph; the club's own score is always the left number.
                textDirection: ui.TextDirection.ltr,
                style: TextStyle(
                    color: Ms10Colors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 14),
              ),
              if (tag.isNotEmpty)
                Text(tag,
                    style: TextStyle(
                        color: tagColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700)),
            ],
          ),
      ]),
    );
  }
}
