import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'quran.dart';
import 'store.dart';

class Notifier {
  static final FlutterLocalNotificationsPlugin _p = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'wird',
      'الورد اليومي',
      channelDescription: 'تذكير بقراءة الورد اليومي',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static Future<void> init() async {
    if (_ready) return;
    await _p.initialize(
      const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
    );
    _ready = true;
  }

  static Future<bool> requestPermission() async {
    try {
      await init();
      final a = _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await a?.requestNotificationsPermission() ?? true;
    } catch (_) {
      return false;
    }
  }

  /// يجدول إشعارًا يوميًا؛ إذا أُنجز ورد اليوم يبدأ من الغد فلا يصل إشعار اليوم.
  static Future<void> schedule(Store s) async {
    try {
      await init();
      await _p.cancel(1);
      if (!s.wirdOn) return;
      final now = DateTime.now();
      var t = DateTime(now.year, now.month, now.day, s.wirdHour, s.wirdMinute);
      if (s.wirdDone || !t.isAfter(now)) {
        t = DateTime(now.year, now.month, now.day + 1, s.wirdHour, s.wirdMinute);
      }
      final when = tz.TZDateTime.from(t.toUtc(), tz.UTC);
      await _p.zonedSchedule(
        1,
        'حان وقت وردك اليومي',
        'لم تقرأ وردك اليوم بعد (${ar(s.wirdPages)} صفحة). تقبّل الله منك.',
        when,
        _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {}
  }

  static Future<void> test() async {
    try {
      await init();
      await _p.show(2, 'المسبحة', 'هذا إشعار تجريبي للورد اليومي', _details);
    } catch (_) {}
  }
}
