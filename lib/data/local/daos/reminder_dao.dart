import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../models/reminder.dart';
import '../app_database.dart';

class ReminderDao {
  static const _uuid = Uuid();

  static Future<Reminder> create({
    required String customerId,
    required String type,
    required DateTime scheduledAt,
    required String message,
    int? localNotificationId,
  }) async {
    final now = DateTime.now();
    final r = Reminder(
      id: _uuid.v4(),
      customerId: customerId,
      type: type,
      scheduledAt: scheduledAt,
      message: message.trim(),
      isSent: false,
      isCancelled: false,
      localNotificationId: localNotificationId,
      createdAt: now,
      updatedAt: now,
    );
    final db = await AppDatabase.instance;
    await db.insert('reminders', r.toMap());
    return r;
  }

  static Future<void> upsert(Reminder r) async {
    final db = await AppDatabase.instance;
    await db.insert(
      'reminders',
      r.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<List<Reminder>> getAll() async {
    final db = await AppDatabase.instance;
    final rows = await db.query('reminders', orderBy: 'scheduled_at ASC');
    return rows.map(Reminder.fromMap).toList();
  }

  static Future<List<Reminder>> pending() async {
    final db = await AppDatabase.instance;
    final now = DateTime.now().millisecondsSinceEpoch;
    final rows = await db.query(
      'reminders',
      where: 'is_sent = 0 AND is_cancelled = 0 AND scheduled_at > ?',
      whereArgs: [now],
      orderBy: 'scheduled_at ASC',
    );
    return rows.map(Reminder.fromMap).toList();
  }

  static Future<List<Reminder>> forCustomer(String customerId) async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'reminders',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'scheduled_at DESC',
    );
    return rows.map(Reminder.fromMap).toList();
  }

  static Future<void> updateLocalNotificationId(
    String id,
    int notifId,
  ) async {
    final db = await AppDatabase.instance;
    await db.update(
      'reminders',
      {
        'local_notification_id': notifId,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> markSent(String id) async {
    final db = await AppDatabase.instance;
    await db.update(
      'reminders',
      {
        'is_sent': 1,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> cancel(String id) async {
    final db = await AppDatabase.instance;
    await db.update(
      'reminders',
      {
        'is_cancelled': 1,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> reschedule(
    String id,
    DateTime newDate,
    int? localNotificationId,
  ) async {
    final db = await AppDatabase.instance;
    await db.update(
      'reminders',
      {
        'scheduled_at': newDate.millisecondsSinceEpoch,
        'local_notification_id': localNotificationId,
        'is_cancelled': 0,
        'is_sent': 0,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<List<Reminder>> cancelUpcomingAutoFollowups(
    String customerId,
  ) async {
    final db = await AppDatabase.instance;
    final now = DateTime.now().millisecondsSinceEpoch;
    final rows = await db.query(
      'reminders',
      where:
          'customer_id = ? AND type = ? AND is_sent = 0 AND is_cancelled = 0 AND scheduled_at > ?',
      whereArgs: [customerId, 'auto_followup', now],
    );
    final list = rows.map(Reminder.fromMap).toList();
    for (final r in list) {
      await cancel(r.id);
    }
    return list;
  }

  /// Deletes old sent/cancelled reminders (> 90 days) to save cloud storage.
  static Future<int> cleanupOld() async {
    final db = await AppDatabase.instance;
    final cutoff = DateTime.now()
        .subtract(const Duration(days: 90))
        .millisecondsSinceEpoch;
    return db.delete(
      'reminders',
      where: '(is_sent = 1 OR is_cancelled = 1) AND scheduled_at < ?',
      whereArgs: [cutoff],
    );
  }
}