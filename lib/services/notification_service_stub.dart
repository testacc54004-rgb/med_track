class NotificationService {
  NotificationService._();

  static bool get isSupported => false;

  static Future<void> init() async {}

  static Future<void> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) async {}

  static Future<void> cancel(int id) async {}

  static Future<void> cancelAll() async {}
}