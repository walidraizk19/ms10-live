/// The match events that make a sound. The id is the same string the server puts
/// in the push (`type`), the same suffix on the typed FCM topic (`<topic>__goal`)
/// and the same suffix on the preference key (`notif_goal_enabled`), so the app,
/// the native receiver and the server all speak one language.
class EventType {
  final String id;
  final String label;
  final String hint;
  const EventType(this.id, this.label, this.hint);
}

const List<EventType> eventTypes = [
  EventType('goal', 'هدف', 'لما فريقك يسجل'),
  EventType('yellow', 'كارت أصفر', 'إنذار للاعب'),
  EventType('red', 'كارت أحمر', 'طرد'),
  EventType('offside', 'تسلل', 'هدف بيتلغي'),
  EventType('penalty', 'ضربة جزاء', 'احتساب بنلتي'),
  EventType('var', 'VAR', 'مراجعة الفيديو'),
  EventType('fulltime', 'نهاية الماتش', 'صافرة النهاية'),
];

/// Preference key for one event type's switch. The native side reads the same
/// key through SharedPreferences (`flutter.notif_<id>_enabled` on Android).
String notifPrefKey(String id) => 'notif_${id}_enabled';
