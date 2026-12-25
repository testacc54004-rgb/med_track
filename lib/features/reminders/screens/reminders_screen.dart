import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/money.dart';
import '../../../data/local/daos/ledger_dao.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/reminder.dart';
import '../../../services/reminder_scheduler.dart';
import '../../../shared/widgets/empty_state.dart';
import '../providers/reminder_provider.dart';
import 'custom_reminder_sheet.dart';

class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  Future<void> _openCustom(BuildContext context, WidgetRef ref,
      {Customer? customer}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CustomReminderSheet(customer: customer),
    );
    if (saved == true) ref.invalidate(reminderListProvider);
  }

  Future<void> _whatsApp(Customer customer, int balancePaise) async {
    final phone = customer.phone.replaceAll(RegExp(r'[^0-9]'), '');
    final intlPhone = phone.length == 10 ? '91$phone' : phone;
    final msg = Uri.encodeComponent(
      'Hello ${customer.name}, gentle reminder for your pending amount of ${Money.format(balancePaise)}.',
    );
    final uri = Uri.parse('https://wa.me/$intlPhone?text=$msg');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _reschedule(
    BuildContext context,
    WidgetRef ref,
    Reminder r,
  ) async {
    final initial = r.scheduledAt.isAfter(DateTime.now())
        ? r.scheduledAt
        : DateTime.now().add(const Duration(days: 1));
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (d == null || !context.mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (t == null || !context.mounted) return;
    final newDate = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    await ReminderScheduler.rescheduleReminder(r, newDate);
    ref.invalidate(reminderListProvider);
  }

  Future<void> _cancel(WidgetRef ref, Reminder r) async {
    await ReminderScheduler.cancelReminder(r);
    ref.invalidate(reminderListProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listAsync = ref.watch(reminderListProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Reminders')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCustom(context, ref),
        icon: const Icon(Icons.add_alarm),
        label: const Text('New Reminder'),
      ),
      body: listAsync.when(
        data: (items) {
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.notifications_none,
              title: 'No reminders yet',
              message:
                  'Auto follow-ups are created 7, 14, 21 & 28 days after a credit sale. You can also add custom reminders.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final item = items[i];
              final r = item.reminder;
              final c = item.customer;
              final isPending = r.isPending && r.scheduledAt.isAfter(DateTime.now());
              final color = r.isCancelled
                  ? Colors.grey
                  : r.isSent
                      ? Colors.green
                      : isPending
                          ? Theme.of(context).colorScheme.primary
                          : Colors.orange;

              return Card(
                elevation: 0,
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: Icon(
                    r.type == 'auto_followup'
                        ? Icons.autorenew
                        : Icons.alarm,
                    color: color,
                  ),
                  title: Text(
                    c?.name ?? 'Unknown customer',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.message),
                      const SizedBox(height: 4),
                      Text(
                        '${DateFormat('dd MMM yyyy, hh:mm a').format(r.scheduledAt)} • ${r.type == 'auto_followup' ? 'Auto follow-up' : 'Custom'}${r.isCancelled ? ' • Cancelled' : r.isSent ? ' • Sent' : ''}',
                        style: TextStyle(fontSize: 11.5, color: color),
                      ),
                    ],
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (action) async {
                      if (action == 'reschedule' && isPending) {
                        await _reschedule(context, ref, r);
                      } else if (action == 'cancel' && isPending) {
                        await _cancel(ref, r);
                      } else if (action == 'whatsapp' && c != null) {
                        final summary =
                            await LedgerDao.getCustomerSummary(c.id);
                        await _whatsApp(c, summary.balancePaise);
                      }
                    },
                    itemBuilder: (_) => [
                      if (isPending)
                        const PopupMenuItem(
                          value: 'reschedule',
                          child: Text('Reschedule'),
                        ),
                      if (isPending)
                        const PopupMenuItem(
                          value: 'cancel',
                          child: Text('Cancel'),
                        ),
                      if (c != null)
                        const PopupMenuItem(
                          value: 'whatsapp',
                          child: Text('Send on WhatsApp'),
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }
}