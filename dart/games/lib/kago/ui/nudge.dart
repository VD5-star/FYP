import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

import '../core/cheer.dart';
import '../core/data.dart';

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
    if (!_ready) return true;
    final AndroidFlutterLocalNotificationsPlugin? a = _n
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await a?.requestNotificationsPermission() ?? false;
  }

  static bool _exact = false;

  static AndroidFlutterLocalNotificationsPlugin? get _android => _n
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<bool> onTime() async {
    if (!_ready) return true;
    try {
      _exact = await _android?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      _exact = false;
    }
    return _exact;
  }

  static Future<bool> askOnTime() async {
    if (!_ready) return true;
    try {
      await _android?.requestExactAlarmsPermission();
    } catch (_) {}
    return onTime();
  }

  static AndroidScheduleMode get _mode => _exact
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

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

  static Future<void> schedule(Profile p) async {
    if (!_ready) return;
    try {
      for (final PendingNotificationRequest r
          in await _n.pendingNotificationRequests()) {
        if (r.id >= firstPlanId && r.id <= lastPlanId) {
          await _n.cancel(id: r.id);
        }
      }
      await onTime();
      for (final Planned x in plan(p, DateTime.now())) {
        await _n.zonedSchedule(
          id: x.id,
          scheduledDate: _at(x.at),
          notificationDetails: _look,
          androidScheduleMode: _mode,
          title: 'Kago',
          body: x.body,
        );
      }
    } catch (_) {}
  }

  static Future<void> stopAll() async {
    if (!_ready) return;
    await _n.cancelAll();
  }
}
