import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'theme.dart';
import 'models.dart';
import 'api.dart' show kServerBase, ClubHit;
import 'club_page.dart';
import 'detail.dart';
import 'basketball_detail.dart';

/// Opens the right match detail page for the match's sport.
void openMatchDetail(BuildContext context, FootyMatch m) {
  final Widget page =
      m.sport == 'basketball' ? BasketballDetailPage(match: m) : MatchDetailPage(match: m);
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
}



class TeamLogo extends StatelessWidget {
  final String? url;
  final String name;
  final double size;
  /// Competition crests are drawn for white backgrounds and disappear on a
  /// light surface, so they sit on a themed tile instead of straight on the
  /// card. Team crests keep their own colours and do not need one.
  final bool tile;

  const TeamLogo(
      {super.key,
      this.url,
      required this.name,
      this.size = 30,
      this.tile = false});

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white24),
        gradient: Ms10Colors.gradient,
      ),
      alignment: Alignment.center,
      child: Text(
        name.isNotEmpty ? name.characters.first : '؟',
        style: TextStyle(color: Ms10Colors.chipLabel, fontSize: size * 0.45),
      ),
    );
    final u = url;
    if (u == null || u.isEmpty) return fallback;
    final img = Image.network(
      proxiedImageUrl(u),
      width: size,
      height: size,
      errorBuilder: (_, __, ___) => fallback,
      loadingBuilder: (_, child, progress) =>
          progress == null ? child : SizedBox(width: size, height: size),
    );
    if (!tile) return img;
    return Container(
      width: size + 6,
      height: size + 6,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Ms10Colors.crestTile,
        borderRadius: BorderRadius.circular(8),
      ),
      child: img,
    );
  }
}

class LiveDot extends StatefulWidget {
  const LiveDot({super.key});
  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 1))
        ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.25, end: 1.0).animate(_c),
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: Ms10Colors.liveRed,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}


/// One 365 live reading for a fixture, shared by every clock on screen.
class _Clock365 {
  final int seconds; // real game time, minutes*60+seconds, as 365 reports it
  final bool running; // 365 autoProgress: false when the clock is stopped
  final DateTime at; // when we received it
  const _Clock365(this.seconds, this.running, this.at);
}

class Live365Clock {
  static final Map<String, _Clock365?> _cache = {};
  static final Map<String, DateTime> _at = {};
  static final Map<String, Future<_Clock365?>> _inflight = {};

  static const _fold = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'é': 'e',
    'è': 'e', 'ê': 'e', 'ë': 'e', 'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ú': 'u',
    'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', 'ñ': 'n', 'ş': 's', 'ğ': 'g',
    'ı': 'i', 'ł': 'l', 'ž': 'z', 'š': 's', 'č': 'c',
  };
  static const _form = {'ac', 'ad', 'afc', 'ca', 'cd', 'cf', 'club', 'cp', 'fc', 'rcd', 'sc', 'sd', 'ud'};
  // Generic club words that providers add or drop ("Leeds United" / "Leeds").
  static const _gen = {'1', 'academico', 'albion', 'alexandra', 'argyle', 'as', 'athinon', 'athletic', 'bb', 'bk', 'boldklub', 'city', 'county', 'da', 'de', 'deportes', 'fk', 'fodbold', 'fsv', 'harriers', 'hotspur', 'hove', 'if', 'ik', 'la', 'og', 'ogc', 'rc', 'rovers', 'salonica', 'sk', 'ss', 'sv', 'town', 'tsg', 'tunis', 'united', 'us', 'utd', 'vfb', 'vfl', 'wanderers'};
  // Names whose first word is shared by different clubs: never reduced.
  static const _ambig = {'athletic', 'bristol', 'dynamo', 'inter', 'manchester', 'newcastle', 'real', 'sheffield', 'spartak'};
  // Specific naming differences found by measuring ESPN against 365.
  static const _alias = {
    'athletic club': 'athletic bilbao',
    'internazionale': 'inter milan',
    'marseille': 'olympique marseille',
    'olympique de marseille': 'olympique marseille',
    'estrela': 'estrela amadora',
    'deportivo': 'deportivo coruna',
    'deportivo a coruna': 'deportivo coruna',
    'hamburg': 'hamburger',
    'hamburg sv': 'hamburger sv',
    'erzurum bb': 'erzurumspor',
    'erzurumspor fk': 'erzurumspor',
    'asteras tripoli': 'asteras tripolis',
    'avispa fukuoka': 'fukuoka',
    'fagiano okayama': 'okayama',
    'istanbul basaksehir': 'basaksehir',
    'west bromwich albion': 'west brom',
    'red star fc 93': 'red star 93',
    'red star fc93': 'red star 93',
    'union la calera': 'u la calera',
    'universidad de concepcion': 'u concepcion',
    'universidad de chile': 'u chile',
    'universidad catolica': 'u catolica',
    'real sociedad ii': 'real sociedad b',
    'mainz': 'mainz 05',
    'preston north end': 'preston',
  };

  static String _n(String raw) {
    final b = StringBuffer();
    for (final r in raw.toLowerCase().runes) {
      final ch = String.fromCharCode(r);
      b.write(_fold[ch] ?? ch);
    }
    var s = b
        .toString()
        .replaceAll('.', '')
        .replaceAll('&', ' ')
        .replaceAll(RegExp(r'[^a-z0-9 ]+'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .join(' ');
    s = _alias[s] ?? s;
    var w = s.split(' ').where((x) => x.isNotEmpty && !_form.contains(x)).toList();
    s = w.join(' ');
    s = _alias[s] ?? s;
    w = s.split(' ').where((x) => x.isNotEmpty).toList();
    if (w.isNotEmpty && _ambig.contains(w.first)) return w.join(' ');
    final r = w
        .where((x) =>
            !_gen.contains(x) &&
            !(RegExp(r'^[0-9]{2,}$').hasMatch(x)))
        .toList();
    return (r.isEmpty ? w : r).join(' ');
  }

  static bool _same(String a, String b) {
    final x = _n(a), y = _n(b);
    return x.isNotEmpty && x == y;
  }

  static int _espnMinute(String m) {
    // "90'+3'" is minute 93: add the stoppage part.
    final r = RegExp(r"(\d+)").allMatches(m).toList();
    if (r.isEmpty) return -1;
    return r.fold<int>(0, (a, x) => a + int.parse(x.group(0)!));
  }

  /// A real-seconds reading, or null when 365 has no game that resolves
  /// cleanly to this fixture. A reading is accepted only when 365's two team
  /// names equal ours in the same home/away order AND its minute agrees with
  /// the minute ESPN is showing (within 3). Anything else is unresolved:
  /// the caller shows the minute only.
  static Future<_Clock365?> read(FootyMatch m) {
    final key = m.id;
    final at = _at[key];
    if (at != null && DateTime.now().difference(at).inSeconds < 10) {
      return Future.value(_cache[key]);
    }
    return _inflight[key] ??= _fetch(m).whenComplete(() {
      _inflight.remove(key);
    });
  }

  static Future<_Clock365?> _fetch(FootyMatch m) async {
    _Clock365? out;
    try {
      final url = '$kServerBase/api/live365'
          '?home=${Uri.encodeQueryComponent(m.home)}'
          '&away=${Uri.encodeQueryComponent(m.away)}'
          '&start=${Uri.encodeQueryComponent(m.startUtc.toUtc().toIso8601String())}';
      final res =
          await http.get(Uri.parse(url)).timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final d = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final c = d['clock'];
        if (d['ok'] == true &&
            c is Map &&
            _same((d['home'] ?? '').toString(), m.home) &&
            _same((d['away'] ?? '').toString(), m.away)) {
          final mi = ((c['minutes'] as num?) ?? -1).toInt();
          final se = ((c['seconds'] as num?) ?? -1).toInt();
          final em = _espnMinute(m.minute);
          final ok = mi >= 0 && se >= 0 && se < 60 &&
              (em < 0 || (mi - em).abs() <= 3);
          if (ok) {
            out = _Clock365(mi * 60 + se, c['autoProgress'] != false,
                DateTime.now());
          }
        }
      }
    } catch (_) {}
    _cache[m.id] = out;
    _at[m.id] = DateTime.now();
    return out;
  }
}

/// The in-match clock for football. When 365 has the game and it resolves
/// cleanly, shows 365's real mm:ss, counted forward between polls from the
/// value 365 sent and re-synced on every poll (about every 15 s). When it does
/// not resolve, shows the provider's minute only: no seconds, no tick, and it
/// never switches to an estimate. Half-time holds still.
class LiveClock extends StatefulWidget {
  final FootyMatch match;
  final String fallback; // minute text, e.g. 63'
  final bool frozen; // half-time
  final TextStyle? style;
  const LiveClock({
    super.key,
    required this.match,
    this.fallback = '',
    this.frozen = false,
    this.style,
  });

  @override
  State<LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<LiveClock> {
  Timer? _tick, _poll;
  _Clock365? _c;
  int _shown = 0;

  bool get _football =>
      widget.match.sport == 'football' && !widget.match.fromEgyptApi;

  @override
  void initState() {
    super.initState();
    if (!_football) return;
    _sync();
    _poll = Timer.periodic(const Duration(seconds: 15), (_) => _sync());
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _step());
  }

  Future<void> _sync() async {
    final c = await Live365Clock.read(widget.match);
    if (!mounted) return;
    setState(() {
      _c = c;
      _shown = c?.seconds ?? 0;
    });
  }

  void _step() {
    final c = _c;
    if (!mounted || c == null || widget.frozen || !c.running) return;
    final v = c.seconds + DateTime.now().difference(c.at).inSeconds;
    if (v != _shown) setState(() => _shown = v);
  }

  @override
  void dispose() {
    _tick?.cancel();
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (!_football || c == null || widget.frozen) {
      return Text(widget.fallback, style: widget.style);
    }
    final v = _shown <= 0 ? c.seconds : _shown;
    final mm = (v ~/ 60).toString();
    final ss = (v % 60).toString().padLeft(2, '0');
    return Text('$mm:$ss',
        textDirection: ui.TextDirection.ltr, style: widget.style);
  }
}

/// True when the provider is telling us the match is at half-time.
bool isHalfTime(FootyMatch m) {
  final min = m.minute.trim().toUpperCase();
  final det = m.detail.trim().toUpperCase();
  return min == 'HT' || min == 'نصف' || det == 'HT' || det == 'HALFTIME' || det == 'HALF TIME';
}

class MatchCard extends StatelessWidget {
  final FootyMatch m;
  final VoidCallback? onTap;
  const MatchCard({super.key, required this.m, this.onTap});

  /// A club's goals, drawn in that club's own column so the number can never
  /// belong to the other side. One digit, so no bidi can reorder it.
  Widget _goal(String s) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          s.isEmpty ? '0' : s,
          textDirection: ui.TextDirection.ltr,
          style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: Ms10Colors.textPrimary),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final time = DateFormat('HH:mm').format(m.startUtc.toLocal());
    final dateFmt = DateFormat('d/M', 'ar').format(m.startUtc.toLocal());
    Widget center;
    if (m.isLive) {
      center = Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: Ms10Colors.liveRed.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: Ms10Colors.liveRed.withValues(alpha: 0.35)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LiveDot(),
                const SizedBox(width: 5),
                LiveClock(
                  match: m,
                  fallback: m.minute.isNotEmpty ? m.minute : 'مباشر',
                  frozen: isHalfTime(m),
                  style: TextStyle(
                      color: Ms10Colors.liveRed,
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5),
                ),
              ],
            ),
          ),

        ],
      );
    } else if (m.isDone) {
      center = Column(
        children: [
          Text('انتهت',
              style: TextStyle(
                  color: Ms10Colors.textFaint,
                  fontSize: 11,
                  fontWeight: FontWeight.w600)),
        ],
      );
    } else {
      center = Column(
        children: [
          Text(time,
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Ms10Colors.kickoff,
                  letterSpacing: -0.3)),
          const SizedBox(height: 3),
          Text(dateFmt,
              style: TextStyle(
                  color: Ms10Colors.textFaint,
                  fontSize: 11,
                  fontWeight: FontWeight.w600)),
        ],
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: Ms10Colors.cardDeco(),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  TeamLogo(url: m.homeLogo, name: m.homeAr, size: 36),
                  const SizedBox(height: 7),
                  Text(m.homeAr,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          height: 1.25)),
                  if (m.isLive || m.isDone) _goal(m.homeScore),
                ],
              ),
            ),
            SizedBox(width: 96, child: center),
            Expanded(
              child: Column(
                children: [
                  TeamLogo(url: m.awayLogo, name: m.awayAr, size: 36),
                  const SizedBox(height: 7),
                  Text(m.awayAr,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          height: 1.25)),
                  if (m.isLive || m.isDone) _goal(m.awayScore),
                ],
              ),
            ),
            ],
          ),
        ),
      ),
    );
  }
}

class LeagueHeader extends StatelessWidget {
  final String title;
  final String? logoUrl;
  const LeagueHeader({super.key, required this.title, this.logoUrl});

  @override
  Widget build(BuildContext context) {
    final logo = logoUrl;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 6),
      child: Row(
        children: [
          if (logo != null && logo.isNotEmpty)
            Container(
              width: 26,
              height: 26,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Ms10Colors.crestTile,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Image.network(
                proxiedImageUrl(logo),
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(
                    Icons.emoji_events,
                    size: 16,
                    color: Ms10Colors.textMuted),
              ),
            )
          else
            Container(
              width: 4,
              height: 17,
              decoration: BoxDecoration(
                gradient: Ms10Colors.gradient,
                borderRadius: BorderRadius.circular(3),
                boxShadow: Ms10Colors.glow(Ms10Colors.purple, alpha: 0.5),
              ),
            ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(title,
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    letterSpacing: -0.2,
                    color: Ms10Colors.textPrimary)),
          ),
        ],
      ),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) => Center(
      child: CircularProgressIndicator(color: Ms10Colors.cyan));
}

class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorView({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.wifi_off, color: Ms10Colors.textMuted, size: 40),
          const SizedBox(height: 10),
          Text('حصلت مشكلة في تحميل البيانات',
              style: TextStyle(color: Ms10Colors.textMuted)),
          const SizedBox(height: 10),
          TextButton(
            onPressed: onRetry,
            child: Text('حاول تاني',
                style: TextStyle(color: Ms10Colors.cyan)),
          ),
        ],
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  final String text;
  const EmptyView({super.key, required this.text});
  @override
  Widget build(BuildContext context) => Center(
      child:
          Text(text, style: TextStyle(color: Ms10Colors.textMuted)));
}


/// A club's crest and name as the match header draws it, and a tap that opens
/// that club. The id is the source's own: a header with no id is drawn but is
/// not tappable, rather than opening whatever club a name happens to match.
class TappableTeamHeader extends StatelessWidget {
  final String id;
  final String name;
  final String slug;
  final String? logo;
  const TappableTeamHeader({
    super.key,
    required this.id,
    required this.name,
    this.slug = '',
    this.logo,
  });

  @override
  Widget build(BuildContext context) {
    final block = Column(
      children: [
        TeamLogo(url: logo, name: name, size: 52),
        const SizedBox(height: 8),
        Text(name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: Ms10Colors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.25)),
      ],
    );
    if (id.isEmpty) return block;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ClubPage(
                club: ClubHit(
                  id: id,
                  name: name,
                  slug: slug,
                  logo: logo ?? '',
                  espnId: id,
                ),
              ))),
      child: block,
    );
  }
}
