import 'package:flutter/material.dart';
import 'theme.dart';

/// A red dot that pulses while there is something in play. It goes still and
/// grey when nothing is live, so the dot never claims action that isn't there.
class PulsingLiveDot extends StatefulWidget {
  final bool active;
  final double size;

  /// True when the dot sits on an accent fill (the selected tab), where a red
  /// dot on a red accent would vanish.
  final bool onAccent;
  const PulsingLiveDot(
      {super.key, this.active = true, this.size = 8, this.onAccent = false});

  @override
  State<PulsingLiveDot> createState() => _PulsingLiveDotState();
}

class _PulsingLiveDotState extends State<PulsingLiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant PulsingLiveDot old) {
    super.didUpdateWidget(old);
    if (widget.active && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.active && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = !widget.active
        ? Ms10Colors.textFaint
        : (widget.onAccent ? Ms10Colors.liveDotOnAccent : Ms10Colors.liveRed);
    final box = widget.size * 2.6;
    return SizedBox(
      width: box,
      height: box,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          return Stack(
            alignment: Alignment.center,
            children: [
              if (widget.active)
                Container(
                  width: widget.size * (1 + 1.7 * t),
                  height: widget.size * (1 + 1.7 * t),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.40 * (1 - t)),
                  ),
                ),
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  boxShadow: widget.active
                      ? [
                          BoxShadow(
                              color: color.withValues(alpha: 0.65),
                              blurRadius: 7)
                        ]
                      : null,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionEntry {
  final String label;
  final int count;
  final bool dot;
  const _SectionEntry(this.label, this.count, this.dot);
}

/// The three home sections: live now, today's fixtures, finished matches.
/// The live entry carries the pulsing dot.
class HomeSectionBar extends StatelessWidget {
  final int index;
  final int liveCount;
  final int todayCount;
  final int doneCount;
  final ValueChanged<int> onChanged;

  const HomeSectionBar({
    super.key,
    required this.index,
    required this.liveCount,
    required this.todayCount,
    required this.doneCount,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final entries = <_SectionEntry>[
      _SectionEntry('مباشر', liveCount, true),
      _SectionEntry('مباريات اليوم', todayCount, false),
      _SectionEntry('انتهت', doneCount, false),
    ];
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Ms10Colors.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Ms10Colors.borderStrong),
      ),
      child: Row(
        children: [
          for (var i = 0; i < entries.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  decoration: BoxDecoration(
                    gradient: index == i ? Ms10Colors.gradient : null,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: index == i
                        ? Ms10Colors.glow(Ms10Colors.purple, alpha: 0.35)
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (entries[i].dot) ...[
                        PulsingLiveDot(
                            active: liveCount > 0,
                            size: 7,
                            onAccent: index == i),
                        const SizedBox(width: 1),
                      ],
                      Flexible(
                        child: Text(
                          entries[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: index == i
                                ? Ms10Colors.onGold
                                : Ms10Colors.textMuted,
                          ),
                        ),
                      ),
                      if (entries[i].count > 0) ...[
                        const SizedBox(width: 4),
                        Text(
                          '${entries[i].count}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: index == i
                                ? Ms10Colors.onGold.withValues(alpha: 0.75)
                                : Ms10Colors.textFaint,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
