import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/local/daos/customer_dao.dart';
import '../../../data/local/daos/reminder_dao.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/reminder.dart';

class ReminderWithCustomer {
  final Reminder reminder;
  final Customer? customer;

  const ReminderWithCustomer({required this.reminder, this.customer});
}

final reminderListProvider =
    FutureProvider<List<ReminderWithCustomer>>((ref) async {
  final reminders = await ReminderDao.getAll();
  final customers = await CustomerDao.getAll();
  final map = {for (final c in customers) c.id: c};

  final now = DateTime.now();
  final upcoming = <ReminderWithCustomer>[];
  final past = <ReminderWithCustomer>[];

  for (final r in reminders) {
    final item = ReminderWithCustomer(
      reminder: r,
      customer: map[r.customerId],
    );
    if (r.isPending && r.scheduledAt.isAfter(now)) {
      upcoming.add(item);
    } else {
      past.add(item);
    }
  }
  upcoming.sort((a, b) => a.reminder.scheduledAt.compareTo(b.reminder.scheduledAt));
  past.sort((a, b) => b.reminder.scheduledAt.compareTo(a.reminder.scheduledAt));
  return [...upcoming, ...past];
});