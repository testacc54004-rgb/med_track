import 'package:shared_preferences/shared_preferences.dart';

class NotificationIdAllocator {
  NotificationIdAllocator._();

  static const _key = 'next_notif_id';

  static Future<int> allocate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = prefs.getInt(_key) ?? 1000;
      final next = current + 1;
      await prefs.setInt(_key, next);
      return next;
    } catch (_) {
      return DateTime.now().millisecondsSinceEpoch % 100000000;
    }
  }
}