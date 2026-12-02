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
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const LiveDot(),
              const SizedBox(width: 6),
              Text(
                m.minute.isNotEmpty ? m.minute : 'مباشر',
                style: const TextStyle(
                    color: Ms10Colors.liveRed, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${m.homeScore} - ${m.awayScore}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ],
      );
    } else if (m.isDone) {
      center = Column(
        children: [
          Text(
            '${m.homeScore} - ${m.awayScore}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          const Text('انتهت',
              style: TextStyle(color: Ms10Colors.textMuted, fontSize: 11)),
        ],
      );
    } else {
      center = Column(
        children: [
          Text(time,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(dateFmt,
              style:
                  const TextStyle(color: Ms10Colors.textMuted, fontSize: 11)),
        ],
      );
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  TeamLogo(url: m.homeLogo, name: m.homeAr),
                  const SizedBox(height: 6),
                  Text(m.homeAr,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
            SizedBox(width: 92, child: center),
            Expanded(
              child: Column(
                children: [
                  TeamLogo(url: m.awayLogo, name: m.awayAr),
                  const SizedBox(height: 6),
                  Text(m.awayAr,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13)),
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
  const LeagueHeader({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 4),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              gradient: Ms10Colors.gradient,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(title,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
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
