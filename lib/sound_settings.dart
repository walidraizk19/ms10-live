import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'event_types.dart';
import 'theme.dart';

/// Per-type switches and a test button for each sound.
///
/// The switch is what the native receiver checks before it plays anything, so
/// turning a type off here means that type goes quiet even with the app closed.
class SoundSettingsPage extends StatefulWidget {
  const SoundSettingsPage({super.key});
  @override
  State<SoundSettingsPage> createState() => _SoundSettingsPageState();
}

class _SoundSettingsPageState extends State<SoundSettingsPage> {
  static const _sounds = MethodChannel('ms10/sounds');
  final Map<String, bool> _on = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final m = <String, bool>{};
    for (final t in eventTypes) {
      m[t.id] = p.getBool(notifPrefKey(t.id)) ?? true;
    }
    if (!mounted) return;
    setState(() {
      _on
        ..clear()
        ..addAll(m);
      _loading = false;
    });
  }

  Future<void> _set(String id, bool v) async {
    setState(() => _on[id] = v);
    final p = await SharedPreferences.getInstance();
    await p.setBool(notifPrefKey(id), v);
  }

  Future<void> _test(String id) async {
    try {
      await _sounds.invokeMethod('play', {'type': id});
    } on MissingPluginException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الصوت بيشتغل في تطبيق الأندرويد بس')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مش قادر أشغل الصوت')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('أصوات الإشعارات')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Ms10Colors.cyan))
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Text(
                    'كل نوع إشعار ليه صوته. اقفل اللي مش عايزه.',
                    style: TextStyle(color: Ms10Colors.textMuted, fontSize: 13),
                  ),
                ),
                for (final t in eventTypes)
                  SwitchListTile(
                    value: _on[t.id] ?? true,
                    onChanged: (v) => _set(t.id, v),
                    activeColor: Ms10Colors.cyan,
                    title: Text(t.label,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(t.hint,
                        style: const TextStyle(color: Ms10Colors.textMuted)),
                    secondary: IconButton(
                      tooltip: 'تجربة الصوت',
                      icon: const Icon(Icons.play_circle_outline,
                          color: Ms10Colors.cyan),
                      onPressed: () => _test(t.id),
                    ),
                  ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: Text(
                    'الصوت بيتشغل من التطبيق نفسه وقت وصول الإشعار، حتى لو التطبيق مقفول.',
                    style: TextStyle(color: Ms10Colors.textMuted, fontSize: 12),
                  ),
                ),
              ],
            ),
    );
  }
}
