import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/money.dart';
import '../../../data/local/daos/ledger_dao.dart';
import '../../../data/local/daos/payment_dao.dart';
import '../../../data/models/customer.dart';
import '../../../data/sync/simple_sync.dart';
import '../../../services/reminder_scheduler.dart';

class RecordPaymentSheet extends StatefulWidget {
  const RecordPaymentSheet({
    super.key,
    required this.customer,
    required this.currentBalancePaise,
  });

  final Customer customer;
  final int currentBalancePaise;

  @override
  State<RecordPaymentSheet> createState() => _State();
}

class _State extends State<RecordPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountCtrl;
  final _noteCtrl = TextEditingController();
  String _method = 'cash';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final suggested = widget.currentBalancePaise > 0
        ? Money.formatPlain(widget.currentBalancePaise)
        : '';
    _amountCtrl = TextEditingController(text: suggested);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amountPaise = Money.fromRupeesString(_amountCtrl.text);
    if (amountPaise <= 0) return;

    setState(() => _saving = true);
    try {
      final p = await PaymentDao.createPayment(
        customerId: widget.customer.id,
        amountPaise: amountPaise,
        paymentDate: DateTime.now(),
        method: _method,
        note: _noteCtrl.text,
      );
      await SimpleSync.pushPayment(p.toSupabaseMap(SimpleSync.ownerId ?? ''));

      final summary = await LedgerDao.getCustomerSummary(widget.customer.id);
      if (!summary.hasDues) {
        await ReminderScheduler.cancelUpcomingAutoFollowups(
          widget.customer.id,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(p);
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
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Record Payment — ${widget.customer.name}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Outstanding: ${Money.format(widget.currentBalancePaise)}',
              style: const TextStyle(color: Colors.grey, fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _amountCtrl,
              decoration: const InputDecoration(labelText: 'Amount (₹)'),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (v) {
                final p = Money.fromRupeesString(v ?? '');
                if (p <= 0) return 'Enter a valid amount';
                return null;
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: ['cash', 'upi', 'card', 'other'].map((m) {
                final selected = _method == m;
                return ChoiceChip(
                  label: Text(m.toUpperCase()),
                  selected: selected,
                  onSelected: (_) => setState(() => _method = m),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _noteCtrl,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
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
                  : Text(
                      'Save Payment • ${DateFormat('dd MMM yyyy').format(DateTime.now())}',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}