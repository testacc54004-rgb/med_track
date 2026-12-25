import 'package:flutter/foundation.dart';

import '../data/local/daos/reminder_dao.dart';
import '../data/local/daos/sync_queue_dao.dart';
import '../data/models/credit_sale.dart';
import '../data/models/customer.dart';
import '../data/models/reminder.dart';
import '../data/sync/simple_sync.dart';
import '../data/sync/sync_service.dart';
import 'notification_id_allocator.dart';
import 'notification_service.dart';

class ReminderScheduler {
  ReminderScheduler._();

  static Future<void> _scheduleLocal(Reminder reminder, String title) async {
    if (reminder.localNotificationId == null) return;
    if (!NotificationService.isSupported) return;
    await NotificationService.scheduleReminder(
      id: reminder.localNotificationId!,
      title: title,
      body: reminder.message,
      scheduledAt: reminder.scheduledAt,
    );
  }

  static Future<void> scheduleAutoFollowupsForSale({
    required CreditSale sale,
    required Customer customer,
    required int reminderHour,
    required int reminderMinute,
  }) async {
    final offsets = [7, 14, 21, 28];
    final now = DateTime.now();

    for (final days in offsets) {
      final scheduledAt = DateTime(
        sale.saleDate.year,
        sale.saleDate.month,
        sale.saleDate.day + days,
        reminderHour,
        reminderMinute,
      );
      if (!scheduledAt.isAfter(now)) continue;

      final notifId = NotificationService.isSupported
          ? await NotificationIdAllocator.allocate()
          : null;

      final message =
          'Follow up with ${customer.name} for pending payment${sale.invoiceNo != null ? ' (${sale.invoiceNo})' : ''}.';

      final r = await ReminderDao.create(
        customerId: customer.id,
        type: 'auto_followup',
        scheduledAt: scheduledAt,
        message: message,
        localNotificationId: notifId,
      );

      await _scheduleLocal(r, 'Payment Follow-up — ${customer.name}');
      await SimpleSync.pushReminder(r.toSupabaseMap(SimpleSync.ownerId ?? ''));
    }
  }

  static Future<Reminder> createCustomReminder({
    required Customer customer,
    required DateTime scheduledAt,
    required String message,
  }) async {
    final notifId = NotificationService.isSupported
        ? await NotificationIdAllocator.allocate()
        : null;

    final r = await ReminderDao.create(
      customerId: customer.id,
      type: 'custom',
      scheduledAt: scheduledAt,
      message: message.trim().isEmpty
          ? 'Reminder for ${customer.name}'
          : message.trim(),
      localNotificationId: notifId,
    );

    await _scheduleLocal(r, 'Reminder — ${customer.name}');
    await SimpleSync.pushReminder(r.toSupabaseMap(SimpleSync.ownerId ?? ''));
    return r;
  }

  static Future<void> cancelReminder(Reminder r) async {
    if (r.localNotificationId != null && NotificationService.isSupported) {
      await NotificationService.cancel(r.localNotificationId!);
    }
    await ReminderDao.cancel(r.id);
    final updated = Reminder(
      id: r.id,
      customerId: r.customerId,
      type: r.type,
      scheduledAt: r.scheduledAt,
      message: r.message,
      isSent: r.isSent,
      isCancelled: true,
      localNotificationId: r.localNotificationId,
      createdAt: r.createdAt,
      updatedAt: DateTime.now(),
    );
    await SimpleSync.pushReminder(
      updated.toSupabaseMap(SimpleSync.ownerId ?? ''),
    );
  }

  static Future<void> rescheduleReminder(
    Reminder r,
    DateTime newDate,
  ) async {
    if (r.localNotificationId != null && NotificationService.isSupported) {
      await NotificationService.cancel(r.localNotificationId!);
    }
    final notifId = NotificationService.isSupported
        ? await NotificationIdAllocator.allocate()
        : null;
    await ReminderDao.reschedule(r.id, newDate, notifId);

    final updated = Reminder(
      id: r.id,
      customerId: r.customerId,
      type: r.type,
      scheduledAt: newDate,
      message: r.message,
      isSent: false,
      isCancelled: false,
      localNotificationId: notifId,
      createdAt: r.createdAt,
      updatedAt: DateTime.now(),
    );
    await _scheduleLocal(updated, 'Reminder');
    await SimpleSync.pushReminder(
      updated.toSupabaseMap(SimpleSync.ownerId ?? ''),
    );
  }

  static Future<void> cancelUpcomingAutoFollowups(String customerId) async {
    final list = await ReminderDao.cancelUpcomingAutoFollowups(customerId);
    for (final r in list) {
      if (r.localNotificationId != null && NotificationService.isSupported) {
        await NotificationService.cancel(r.localNotificationId!);
      }
      final cancelled = Reminder(
        id: r.id,
        customerId: r.customerId,
        type: r.type,
        scheduledAt: r.scheduledAt,
        message: r.message,
        isSent: r.isSent,
        isCancelled: true,
        localNotificationId: r.localNotificationId,
        createdAt: r.createdAt,
        updatedAt: DateTime.now(),
      );
      await SimpleSync.pushReminder(
        cancelled.toSupabaseMap(SimpleSync.ownerId ?? ''),
      );
    }
  }

  /// Restores local notifications from SQLite + pulls pending reminders from
  /// Supabase when online, so reminders survive restarts and Supabase pauses.
  static Future<void> restoreScheduledReminders() async {
    try {
      if (SyncService.canSync) {
        try {
          final client = SupabaseBootstrap.initialized
              ? (await Future.value(SyncService.ownerId)).toString()
              : null;
          if (client != null && SyncService.ownerId != null) {
            // Pull pending reminders only (fast) via SyncService pullAll
            await SyncService.pullAll(forceFull: false);
          }
        } catch (_) {}
      }

      final pending = await ReminderDao.pending();
      for (final r in pending) {
        var notifId = r.localNotificationId;
        if (notifId == null && NotificationService.isSupported) {
          notifId = await NotificationIdAllocator.allocate();
          await ReminderDao.updateLocalNotificationId(r.id, notifId);
        }
        final refreshed = Reminder(
          id: r.id,
          customerId: r.customerId,
          type: r.type,
          scheduledAt: r.scheduledAt,
          message: r.message,
          isSent: r.isSent,
          isCancelled: r.isCancelled,
          localNotificationId: notifId,
          createdAt: r.createdAt,
          updatedAt: r.updatedAt,
        );
        await _scheduleLocal(refreshed, 'MedTrack Reminder');
      }
      await ReminderDao.cleanupOld();
      await SyncQueueDao.pendingCount();
    } catch (e) {
      debugPrint('Restore reminders failed: $e');
    }
  }
}