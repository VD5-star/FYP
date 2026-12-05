import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

class Nudge {
  static final FlutterLocalNotificationsPlugin _n = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const int _daily = 1;
  static const int _checkIn = 2;

  static const NotificationDetails _look = NotificationDetails(
    android: AndroidNotificationDetails(
      'kago',
      'Kago',
      channelDescription: 'Gentle reminders from Kago',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      visibility: NotificationVisibility.private,
    ),
  );

  static Future<void> start() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      zones.initializeTimeZones();
      await _n.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  static Future<bool> ask() async {
    if (!_ready) return false;
    final AndroidFlutterLocalNotificationsPlugin? a = _n
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await a?.requestNotificationsPermission() ?? false;
  }

  static tz.TZDateTime _at(DateTime local) => tz.TZDateTime.from(local.toUtc(), tz.UTC);

  static Future<void> daily(int minutes) async {
    if (!_ready) return;
    await _n.cancel(id: _daily);
    if (minutes < 0) return;
    final DateTime now = DateTime.now();
    DateTime first = DateTime(now.year, now.month, now.day, minutes ~/ 60, minutes % 60);
    if (!first.isAfter(now)) first = first.add(const Duration(days: 1));
    await _n.zonedSchedule(
      id: _daily,
      scheduledDate: _at(first),
      notificationDetails: _look,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: 'Kago',
      body: 'I am here if you want to talk.',
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> checkIn() async {
    if (!_ready) return;
    final DateTime now = DateTime.now();
    final DateTime at = DateTime(now.year, now.month, now.day + 1, 10);
    await _n.zonedSchedule(
      id: _checkIn,
      scheduledDate: _at(at),
      notificationDetails: _look,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: 'Kago',
      body: 'Thinking of you today. How are you doing?',
    );
  }

  static Future<void> stopAll() async {
    if (!_ready) return;
    await _n.cancelAll();
  }
}
