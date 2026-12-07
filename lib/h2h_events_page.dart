import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import 'api.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets.dart';

/// One past meeting's events: who scored and what happened, and nothing else.
///
/// The top of the screen says which match was opened - the two crests, the
/// score and the date - because the row that opened it is one of five between
/// the same two clubs, and a timeline without that reads as the wrong match.
class H2HEventsPage extends StatefulWidget {
  final String homeAr;
  final String awayAr;
  final String homeLogo;
  final String awayLogo;
  final String score;
  final String leagueAr;
  final DateTime? date;
  final String eventId;
  final String slug;
  const H2HEventsPage({
    super.key,
    required this.homeAr,
    required this.awayAr,
    this.homeLogo = '',
    this.awayLogo = '',
    this.score = '',
    this.leagueAr = '',
    this.date,
    required this.eventId,
    required this.slug,
  });

  @override
  State<H2HEventsPage> createState() => _H2HEventsPageState();
}

class _H2HEventsPageState extends State<H2HEventsPage> {
  bool _loading = true;
  bool _failed = false;
  List<H2HEvent> _events = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final list = await H2HApi.events(widget.eventId, widget.slug);
      if (!mounted) return;
      setState(() {
        _events = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Ms10Colors.bg,
      appBar: AppBar(title: const Text('أحداث المباراة')),
      body: Column(
        children: [
          _head(),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _head() {
    final date = widget.date == null
        ? ''
        : DateFormat('d/M/yyyy').format(widget.date!.toLocal());
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: Ms10Colors.cardDeco(radius: 14),
      child: Column(children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(children: [
            Expanded(
              child: Column(children: [
                TeamLogo(url: widget.homeLogo, name: widget.homeAr, size: 34),
                const SizedBox(height: 6),
                Text(widget.homeAr,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w700)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(widget.score,
                  // Two digits and a dash reorder inside an Arabic paragraph.
                  textDirection: ui.TextDirection.ltr,
                  style: TextStyle(
                      color: Ms10Colors.cyan,
                      fontSize: 20,
                      fontWeight: FontWeight.w800)),
            ),
            Expanded(
              child: Column(children: [
                TeamLogo(url: widget.awayLogo, name: widget.awayAr, size: 34),
                const SizedBox(height: 6),
                Text(widget.awayAr,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
        ),
        if (date.isNotEmpty || widget.leagueAr.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
              [date, widget.leagueAr].where((x) => x.isNotEmpty).join(' · '),
              textAlign: TextAlign.center,
              style: TextStyle(color: Ms10Colors.textMuted, fontSize: 11.5)),
        ],
      ]),
    );
  }

  Widget _body() {
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: Ms10Colors.cyan));
    }
    if (_failed) {
      return _note('تعذر تحميل أحداث المباراة');
    }
    if (_events.isEmpty) {
      // An empty timeline reads as a broken screen, so it says what it is.
      return _note('مفيش أحداث متاحة للمباراة دي');
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      itemCount: _events.length,
      itemBuilder: (_, i) => _eventRow(_events[i]),
    );
  }

  Widget _note(String t) => Center(
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: Text(t,
              textAlign: TextAlign.center,
              style: TextStyle(color: Ms10Colors.textMuted)),
        ),
      );

  Widget _eventRow(H2HEvent e) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: Ms10Colors.cardDeco(radius: 12),
      child: Row(children: [
        SizedBox(
          width: 42,
          child: Text(e.minute,
              textDirection: ui.TextDirection.ltr,
              style: TextStyle(
                  color: Ms10Colors.textMuted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700)),
        ),
        Icon(_icon(e.kind),
            size: 16,
            color: e.goal ? Ms10Colors.cyan : Ms10Colors.textMuted),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.kind,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: e.goal
                        ? Ms10Colors.textPrimary
                        : Ms10Colors.textPrimary)),
            if (e.player.isNotEmpty || e.team.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                    [e.player, e.team].where((x) => x.isNotEmpty).join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: Ms10Colors.textMuted, fontSize: 11.5)),
              ),
          ]),
        ),
      ]),
    );
  }

  IconData _icon(String kind) {
    if (kind.contains('هدف')) return Icons.sports_soccer;
    if (kind.contains('طرد')) return Icons.style;
    if (kind.contains('إنذار')) return Icons.style;
    if (kind.contains('تبديل')) return Icons.swap_horiz;
    if (kind.contains('الفيديو')) return Icons.videocam_outlined;
    return Icons.circle_outlined;
  }
}
