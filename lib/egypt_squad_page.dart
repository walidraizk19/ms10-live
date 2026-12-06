import 'package:flutter/material.dart';

import 'api.dart';
import 'theme.dart';

/// An Egyptian club's squad with 365's own athlete photos. A player 365 has no
/// picture for falls back to a letter circle; no other photo source is used, so
/// a wrong face can never appear here.
class EgyptSquadPage extends StatefulWidget {
  final String clubName;
  const EgyptSquadPage({super.key, required this.clubName});
  @override
  State<EgyptSquadPage> createState() => _EgyptSquadPageState();
}

class _EgyptSquadPageState extends State<EgyptSquadPage> {
  List<EgySquadGroup>? _groups;
  int _total = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await EgyptApi.squad(widget.clubName);
      if (!mounted) return;
      setState(() {
        _groups = res.groups;
        _total = res.total;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = _groups == null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.clubName)),
      body: _body(),
    );
  }

  Widget _body() {
    if (_failed) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('تعذر تحميل قائمة اللاعبين',
              style: TextStyle(color: Ms10Colors.textMuted)),
          const SizedBox(height: 12),
          TextButton(onPressed: _load, child: const Text('حاول تاني')),
        ]),
      );
    }
    final groups = _groups;
    if (groups == null) {
      return const Center(
          child: CircularProgressIndicator(color: Ms10Colors.cyan));
    }
    if (groups.isEmpty) {
      return const Center(
          child: Text('مفيش قائمة لاعبين للنادي ده دلوقتي',
              style: TextStyle(color: Ms10Colors.textMuted)));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text('$_total لاعب',
                style: const TextStyle(
                    color: Ms10Colors.textMuted, fontSize: 12)),
          ),
          for (final g in groups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Text(g.title,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.bold)),
            ),
            for (final p in g.players) _row(p),
          ],
        ],
      ),
    );
  }

  Widget _row(EgyPlayer p) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Ms10Colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Ms10Colors.border),
      ),
      child: Row(children: [
        _avatar(p),
        const SizedBox(width: 12),
        Expanded(
          child: Text(p.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13.5)),
        ),
        if (p.age > 0)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text('${p.age}',
                style: const TextStyle(
                    fontSize: 11.5, color: Ms10Colors.textFaint)),
          ),
        const SizedBox(width: 10),
        SizedBox(
          width: 26,
          child: Text(
            p.jersey,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: Ms10Colors.cyan),
          ),
        ),
      ]),
    );
  }

  Widget _avatar(EgyPlayer p) {
    final initials = p.name.isEmpty ? '?' : p.name.substring(0, 1);
    final fallback = Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Ms10Colors.surface,
        shape: BoxShape.circle,
      ),
      child: Text(initials,
          style: const TextStyle(
              color: Ms10Colors.textMuted, fontWeight: FontWeight.bold)),
    );
    if (p.photo.isEmpty) return fallback;
    return SizedBox(
      width: 38,
      height: 38,
      child: ClipOval(
        child: Image.network(
          p.photo,
          width: 38,
          height: 38,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
        ),
      ),
    );
  }
}
