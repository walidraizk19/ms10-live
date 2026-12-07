import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'models.dart';
import 'widgets.dart';
import 'theme.dart';

/// Tab 3: Arabic football news from our server (Google News RSS aggregation).
class NewsTab extends StatefulWidget {
  const NewsTab({super.key});
  @override
  State<NewsTab> createState() => _NewsTabState();
}

class _NewsTabState extends State<NewsTab> with AutomaticKeepAliveClientMixin {
  static const _cats = <String, String>{
    'all': 'الكل',
    'transfers': 'انتقالات',
    'clubs': 'أندية',
    'managers': 'مدربين',
    'tournaments': 'بطولات',
    'egypt': 'مصر',
  };

  String _cat = 'all';
  List<NewsItem>? _items;
  bool _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _items = null;
      _failed = false;
    });
    try {
      final items = await ServerApi.news(_cat);
      if (mounted) setState(() => _items = items);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  String _ago(DateTime? p) {
    if (p == null) return '';
    final diff = DateTime.now().difference(p.toLocal());
    if (diff.inMinutes < 60) return 'من ${diff.inMinutes} دقيقة';
    if (diff.inHours < 24) return 'من ${diff.inHours} ساعة';
    return DateFormat('d/M').format(p.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            children: _cats.entries.map((e) {
              final sel = e.key == _cat;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(e.value),
                  selected: sel,
                  onSelected: (_) {
                    setState(() => _cat = e.key);
                    _load();
                  },
                  selectedColor: Ms10Colors.purple,
                  backgroundColor: Ms10Colors.card,
                  labelStyle: TextStyle(
                    color: sel ? Ms10Colors.chipLabel : Ms10Colors.textMuted,
                  ),
                  side: BorderSide.none,
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(child: _body()),
      ],
    );
  }

  Widget _body() {
    if (_failed) return ErrorView(message: 'load', onRetry: _load);
    final items = _items;
    if (items == null) return const LoadingView();
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: const [
          SizedBox(height: 160),
          EmptyView(text: 'مفيش أخبار دلوقتي'),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        itemCount: items.length,
        itemBuilder: (_, i) {
          final n = items[i];
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: ListTile(
              title: Text(n.title,
                  style: const TextStyle(fontSize: 14, height: 1.4)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  [n.source, _ago(n.published)]
                      .where((s) => s.isNotEmpty)
                      .join(' • '),
                  style: TextStyle(
                      color: Ms10Colors.textMuted, fontSize: 12),
                ),
              ),
              onTap: () {
                final uri = Uri.tryParse(n.link);
                if (uri != null) {
                  launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
            ),
          );
        },
      ),
    );
  }
}
