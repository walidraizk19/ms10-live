import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'theme.dart';
import 'models.dart';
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
  const TeamLogo({super.key, this.url, required this.name, this.size = 30});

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
        style: TextStyle(color: Colors.white, fontSize: size * 0.45),
      ),
    );
    final u = url;
    if (u == null || u.isEmpty) return fallback;
    return Image.network(
      proxiedImageUrl(u),
      width: size,
      height: size,
      errorBuilder: (_, __, ___) => fallback,
      loadingBuilder: (_, child, progress) =>
          progress == null ? child : SizedBox(width: size, height: size),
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
        decoration: const BoxDecoration(
          color: Ms10Colors.liveRed,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}


/// The in-match clock: minutes and seconds, ticking locally between polls.
///
/// The provider's clock is the anchor. ESPN sends elapsed seconds aligned to
/// the whole minute; 365 sends real seconds. Between polls the seconds are
/// counted here from the last fetched value and a new poll re-anchors it. It
/// never rolls into the next minute on its own - the provider decides when the
/// minute turns over - so the clock can lag the truth by under a minute but
/// can never run ahead of it. Half-time holds it still.
class LiveClock extends StatefulWidget {
  final int anchorSeconds; // 0 = the provider gave no clock
  final String fallback; // shown when there is no clock, e.g. 63'
  final bool frozen; // half-time
  final TextStyle? style;
  const LiveClock({
    super.key,
    required this.anchorSeconds,
    this.fallback = '',
    this.frozen = false,
    this.style,
  });

  @override
  State<LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<LiveClock> {
  Timer? _timer;
  DateTime _anchorAt = DateTime.now();
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    _anchor();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void didUpdateWidget(covariant LiveClock old) {
    super.didUpdateWidget(old);
    if (old.anchorSeconds != widget.anchorSeconds ||
        old.frozen != widget.frozen) {
      _anchor();
    }
  }

  void _anchor() {
    _anchorAt = DateTime.now();
    _shown = widget.anchorSeconds;
  }

  void _tick() {
    if (!mounted || widget.anchorSeconds <= 0 || widget.frozen) return;
    final elapsed = DateTime.now().difference(_anchorAt).inSeconds;
    final cap = (widget.anchorSeconds ~/ 60) * 60 + 59;
    final v = (widget.anchorSeconds + elapsed).clamp(0, cap);
    if (v != _shown) setState(() => _shown = v);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.anchorSeconds <= 0) {
      return Text(widget.fallback, style: widget.style);
    }
    final v = _shown <= 0 ? widget.anchorSeconds : _shown;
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
                  anchorSeconds: m.clockSeconds,
                  fallback: m.minute.isNotEmpty ? m.minute : 'مباشر',
                  frozen: isHalfTime(m),
                  style: const TextStyle(
                      color: Ms10Colors.liveRed,
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${m.homeScore} - ${m.awayScore}',
            // Forced left-to-right: in an Arabic paragraph the dash between
            // two digits reorders, which made "1 - 0" read as "0 - 1".
            textDirection: ui.TextDirection.ltr,
            style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: Ms10Colors.textPrimary),
          ),
        ],
      );
    } else if (m.isDone) {
      center = Column(
        children: [
          Text(
            '${m.homeScore} - ${m.awayScore}',
            textDirection: ui.TextDirection.ltr,
            style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: Ms10Colors.textPrimary),
          ),
          const SizedBox(height: 3),
          const Text('انتهت',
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
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Ms10Colors.kickoff,
                  letterSpacing: -0.3)),
          const SizedBox(height: 3),
          Text(dateFmt,
              style: const TextStyle(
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
                color: Ms10Colors.cardRaised,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Ms10Colors.borderStrong),
              ),
              child: Image.network(
                proxiedImageUrl(logo),
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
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
                style: const TextStyle(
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
  Widget build(BuildContext context) => const Center(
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
          const Icon(Icons.wifi_off, color: Ms10Colors.textMuted, size: 40),
          const SizedBox(height: 10),
          const Text('حصلت مشكلة في تحميل البيانات',
              style: TextStyle(color: Ms10Colors.textMuted)),
          const SizedBox(height: 10),
          TextButton(
            onPressed: onRetry,
            child: const Text('حاول تاني',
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
          Text(text, style: const TextStyle(color: Ms10Colors.textMuted)));
}
