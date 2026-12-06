import 'package:flutter/material.dart';

import 'prefs.dart';
import 'theme.dart';

/// Theme picker. Every row shows the palette's own accent as a swatch, and the
/// page itself is built from the active palette, so choosing a theme repaints
/// this screen too - the fastest way to see a theme is wrong is to look at it.
class ThemeSettingsPage extends StatelessWidget {
  const ThemeSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: ms10ThemeId,
      builder: (context, active, _) => Scaffold(
        backgroundColor: Ms10Colors.bg,
        appBar: AppBar(title: const Text('المظهر')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
          children: [
            Text(
              'اختر مظهر التطبيق. الذهبي هو الافتراضي.',
              style: TextStyle(color: Ms10Colors.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 14),
            for (final p in ms10Palettes.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _row(context, p, p.id == active),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, Ms10Palette p, bool selected) {
    return GestureDetector(
      onTap: () async {
        ms10ThemeId.value = p.id;
        await Prefs.setThemeId(p.id);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: Ms10Colors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: selected ? Ms10Colors.gold : Ms10Colors.border,
              width: selected ? 1.6 : 1),
        ),
        child: Row(children: [
          // Two-tone swatch: the palette's surface as the tile, its accent as
          // the dot, so a light theme reads as light instead of as a dark dot.
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(10),
              // A white tile on a white card has no edge without one, and the
              // two-tone swatch then reads as a bare dot again.
              border: Border.all(color: p.textFaint.withValues(alpha: 0.55)),
            ),
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: p.accent,
                border: Border.all(color: p.borderStrong.withValues(alpha: 0.5)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.nameAr,
                  style: TextStyle(
                      color: Ms10Colors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 15)),
              if (p.id == 'gold') ...[
                const SizedBox(height: 2),
                Text(
                  'الافتراضي',
                  style: TextStyle(color: Ms10Colors.textFaint, fontSize: 11),
                ),
              ],
            ]),
          ),
          if (selected)
            Icon(Icons.check_circle, color: Ms10Colors.gold, size: 22)
          else
            Icon(Icons.circle_outlined, color: Ms10Colors.textFaint, size: 22),
        ]),
      ),
    );
  }
}
