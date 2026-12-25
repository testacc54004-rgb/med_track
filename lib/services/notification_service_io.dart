import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static bool get isSupported => Platform.isAndroid || Platform.isIOS;

  static Future<void> init() async {
    if (!isSupported || _initialized) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final dynamic tzInfo = await FlutterTimezone.getLocalTimezone();
        final String tzName =
            tzInfo is String ? tzInfo : (tzInfo.identifier as String);
        tz.setLocalLocation(tz.getLocation(tzName));
      } catch (_) {
        // Fallback: keep UTC/default local timezone
      }

      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwin = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const settings = InitializationSettings(
        android: android,
        iOS: darwin,
        macOS: darwin,
      );

      await _plugin.initialize(settings);

      if (Platform.isAndroid) {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        try {
          await androidPlugin?.requestNotificationsPermission();
        } catch (_) {}
        try {
          await androidPlugin?.requestExactAlarmsPermission();
        } catch (_) {}
      }

      _initialized = true;
    } catch (_) {
      // Gracefully ignore if plugin init fails
    }
  }

  static Future<void> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) async {
    if (!isSupported) return;
    if (!_initialized) await init();
    if (!_initialized) return;
    if (!scheduledAt.isAfter(DateTime.now())) return;

    try {
      final tzTime = tz.TZDateTime.from(scheduledAt, tz.local);
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'medtrack_reminders',
          'MedTrack Reminders',
          channelDescription: 'Payment follow-ups and custom reminders',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
      );

      try {
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          tzTime,
          details,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        );
      } catch (_) {
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          tzTime,
          details,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (_) {}
  }

  static Future<void> cancel(int id) async {
    if (!isSupported || !_initialized) return;
    try {
      await _plugin.cancel(id);
    } catch (_) {}
  }

  static Future<void> cancelAll() async {
    if (!isSupported || !_initialized) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }
}