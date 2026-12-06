import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'event_types.dart';
import 'firebase_opts.dart';
import 'prefs.dart';

/// Background FCM handler: must be a top-level function.
@pragma('vm:entry-point')
Future<void> _fcmBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp(options: Ms10FirebaseOptions.currentPlatform);
  } catch (_) {}
}

/// Push notifications for match events (goals, cards) via FCM topics.
/// Android-first; web push is not enabled yet.
class NotificationsService {
  static final _local = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const _channel = AndroidNotificationChannel(
    'match_events',
    'أحداث المباريات',
    description: 'جوان وكروت ونتايج الماتشات',
    importance: Importance.high,
  );

  static Future<void> init() async {
    if (kIsWeb) return; // web push not wired yet
    try {
      await Firebase.initializeApp(
          options: Ms10FirebaseOptions.currentPlatform);
      FirebaseMessaging.onBackgroundMessage(_fcmBackgroundHandler);

      const androidInit =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      await _local.initialize(
          const InitializationSettings(android: androidInit));
      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_channel);

      await FirebaseMessaging.instance.requestPermission();

      FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        if (n == null) return;
        _local.show(
          m.hashCode & 0x7fffffff,
          n.title,
          n.body,
          NotificationDetails(
            android: AndroidNotificationDetails(
              _channel.id,
              _channel.name,
              channelDescription: _channel.description,
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
        );
      });

      _ready = true;
      await syncSubscriptions();
    } catch (e) {
      debugPrint('notifications init failed: $e');
    }
  }

  /// Subscribe to topics for the user's favorite leagues and team.
  static Future<void> syncSubscriptions() async {
    if (kIsWeb || !_ready) return;
    try {
      final fcm = FirebaseMessaging.instance;
      final topics = <String>[];
      final slugs = await Prefs.favoriteLeagues();
      for (final s in slugs) {
        topics.add('league_${s.replaceAll('.', '_')}');
      }
      final team = await Prefs.favoriteTeam();
      if (team != null && team.id.isNotEmpty) {
        topics.add('team_${team.id}');
      }
      // Two subscriptions per topic: the plain one carries the old-style
      // notification the previous builds show, and the typed one carries the
      // data-only push this build turns into a clip plus a notification card.
      for (final t in topics) {
        await fcm.subscribeToTopic(t);
        for (final e in eventTypes) {
          await fcm.subscribeToTopic('${t}__${e.id}');
        }
      }
    } catch (e) {
      debugPrint('topic sync failed: $e');
    }
  }
}
