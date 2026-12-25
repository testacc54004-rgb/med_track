import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../data/local/daos/customer_dao.dart';
import '../../../data/models/customer.dart';
import '../../../services/reminder_scheduler.dart';
import '../providers/reminder_provider.dart';

class CustomReminderSheet extends ConsumerStatefulWidget {
  const CustomReminderSheet({super.key, this.customer});
  final Customer? customer;

  @override
  ConsumerState<CustomReminderSheet> createState() => _State();
}

class _State extends ConsumerState<CustomReminderSheet> {
  Customer? _customer;
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  final _msgCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _customer = widget.customer;
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date),
    );
    if (t == null || !mounted) return;
    setState(() {
      _date = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    });
  }

  Future<void> _save() async {
    if (_customer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick a customer')),
      );
      return;
    }
    if (!_date.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick a future date/time')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ReminderScheduler.createCustomReminder(
        customer: _customer!,
        scheduledAt: _date,
        message: _msgCtrl.text,
      );
      if (!mounted) return;
      ref.invalidate(reminderListProvider);
      Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'New Custom Reminder',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          if (_customer == null)
            FutureBuilder<List<Customer>>(
              future: CustomerDao.getAll(),
              builder: (context, snap) {
                final list = snap.data ?? [];
                if (list.isEmpty) {
                  return const Text('No customers yet. Add a customer first.');
                }
                return DropdownButtonFormField<Customer>(
                  value: _customer,
                  decoration: const InputDecoration(labelText: 'Customer'),
                  items: list
                      .map(
                        (c) => DropdownMenuItem(
                          value: c,
                          child: Text('${c.name} • ${c.phone}'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _customer = v),
                );
              },
            )
          else
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person),
              title: Text(_customer!.name),
              subtitle: Text(_customer!.phone),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _pickDateTime,
            icon: const Icon(Icons.schedule),
            label: Text(
              'When: ${DateFormat('dd MMM yyyy, hh:mm a').format(_date)}',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _msgCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Message',
              hintText: 'e.g. Call about pending ₹1,200',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save Reminder'),
          ),
        ],
      ),
    );
  }
}