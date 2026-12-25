import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/money.dart';
import '../../../data/local/daos/ledger_dao.dart';
import '../../../data/local/daos/payment_dao.dart';
import '../../../data/local/daos/sale_dao.dart';
import '../../../data/local/daos/stock_movement_dao.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/customer_ledger_entry.dart';
import '../../../data/sync/simple_sync.dart';
import '../../../services/pdf_service.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import '../../invoices/screens/invoice_preview_screen.dart';
import '../../payments/widgets/record_payment_sheet.dart';
import '../../reminders/screens/custom_reminder_sheet.dart';
import '../../settings/providers/settings_provider.dart';
import '../providers/customer_provider.dart';

class CustomerDetailScreen extends ConsumerStatefulWidget {
  const CustomerDetailScreen({super.key, required this.customer});
  final Customer customer;

  @override
  ConsumerState<CustomerDetailScreen> createState() => _State();
}

class _State extends ConsumerState<CustomerDetailScreen> {
  CustomerBalanceSummary? _summary;
  List<CustomerLedgerEntry> _entries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final s = await LedgerDao.getCustomerSummary(widget.customer.id);
    final e = await LedgerDao.getLedgerEntries(widget.customer.id);
    if (!mounted) return;
    setState(() {
      _summary = s;
      _entries = e;
      _loading = false;
    });
  }

  Color _dueColor(int days) {
    if (days < 7) return const Color(0xFF2E7D32);
    if (days <= 30) return const Color(0xFFF9A825);
    return const Color(0xFFD32F2F);
  }

  Future<void> _openPaymentSheet() async {
    final s = _summary;
    if (s == null) return;
    final result = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => RecordPaymentSheet(
        customer: widget.customer,
        currentBalancePaise: s.balancePaise,
      ),
    );
    if (result != null) {
      await _load();
      ref.invalidate(dashboardTotalPendingProvider);
      ref.invalidate(dashboardDuesProvider);
      ref.invalidate(customerListProvider);
    }
  }

  Future<void> _openCustomReminder() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CustomReminderSheet(customer: widget.customer),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reminder scheduled')),
      );
    }
  }

  Future<void> _openWhatsApp() async {
    final phone = widget.customer.phone.replaceAll(RegExp(r'[^0-9]'), '');
    final intlPhone = phone.length == 10 ? '91$phone' : phone;
    final s = _summary;
    final bal = s != null ? Money.format(s.balancePaise) : '';
    final msg = Uri.encodeComponent(
      'Hello ${widget.customer.name}, this is a gentle reminder for your pending amount of $bal at our Ayurvedic shop.',
    );
    final uri = Uri.parse('https://wa.me/$intlPhone?text=$msg');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open WhatsApp')),
        );
      }
    }
  }

  Future<void> _openPdfForEntry(CustomerLedgerEntry e) async {
    final settings = ref.read(settingsProvider);
    if (e.type == 'sale') {
      final sale = await SaleDao.getById(e.id);
      if (sale == null || !mounted) return;
      final items = await SaleDao.itemsForSale(sale.id);
      if (!mounted) return;
      final bytes = await PdfService.generateInvoicePdf(
        settings: settings,
        customer: widget.customer,
        sale: sale,
        items: items,
      );
      if (!mounted) return;
      await context.push(
        '/invoice-preview',
        extra: InvoicePreviewArgs(
          title: 'Invoice ${sale.invoiceNo ?? ''}',
          filename: '${sale.invoiceNo ?? 'invoice'}.pdf',
          bytes: bytes,
        ),
      );
    } else {
      final payment = await PaymentDao.getById(e.id);
      if (payment == null || !mounted) return;
      final summary = await LedgerDao.getCustomerSummary(widget.customer.id);
      if (!mounted) return;
      final bytes = await PdfService.generateReceiptPdf(
        settings: settings,
        customer: widget.customer,
        payment: payment,
        balanceAfterPaise: summary.balancePaise,
      );
      if (!mounted) return;
      await context.push(
        '/invoice-preview',
        extra: InvoicePreviewArgs(
          title: 'Receipt ${payment.receiptNo ?? ''}',
          filename: '${payment.receiptNo ?? 'receipt'}.pdf',
          bytes: bytes,
        ),
      );
    }
  }

  Future<void> _voidSale(String saleId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Void / Delete Sale?'),
        content: const Text(
          'This restores stock and removes the sale from the ledger. Allowed only if no payments exist.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Void Sale'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final done = await SaleDao.voidSale(saleId);
    if (!mounted) return;
    if (!done) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cannot delete: customer already has payments recorded.'),
        ),
      );
      return;
    }

    final sale = await SaleDao.getById(saleId);
    if (sale != null) {
      await SimpleSync.pushSale(sale.toSupabaseMap(SimpleSync.ownerId ?? ''));
    }
    final movements = await StockMovementDao.forRef(saleId);
    for (final m in movements) {
      await SimpleSync.pushStockMovement(
        m.toSupabaseMap(SimpleSync.ownerId ?? ''),
      );
    }

    if (mounted) {
      await _load();
      ref.invalidate(customerListProvider);
      ref.invalidate(dashboardTotalPendingProvider);
      ref.invalidate(dashboardDuesProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.customer;
    final s = _summary;
    final bal = s?.balancePaise ?? 0;
    final balColor = bal > 0
        ? _dueColor(s?.daysOverdue ?? 0)
        : bal < 0
            ? const Color(0xFF1976D2)
            : Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(
        title: Text(c.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/customer-form', extra: c),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  elevation: 0,
                  color: Theme.of(context)
                      .colorScheme
                      .primaryContainer
                      .withValues(alpha: 0.45),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current Balance',
                          style: TextStyle(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          bal < 0
                              ? 'Advance: ${Money.format(bal.abs())}'
                              : Money.format(bal),
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: balColor,
                          ),
                        ),
                        if (s != null && s.hasDues) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Oldest unpaid: ${DateFormat('dd MMM yyyy').format(s.oldestUnpaidSaleDate!)} (${s.daysOverdue} days)',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: balColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: () async {
                                await context.push('/new-sale', extra: c);
                                await _load();
                                if (mounted) {
                                  ref.invalidate(dashboardTotalPendingProvider);
                                  ref.invalidate(dashboardDuesProvider);
                                }
                              },
                              icon: const Icon(Icons.add_shopping_cart),
                              label: const Text('New Sale'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _openPaymentSheet,
                              icon: const Icon(Icons.payments),
                              label: const Text('Record Payment'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _openCustomReminder,
                              icon: const Icon(Icons.alarm_add),
                              label: const Text('Add Reminder'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _openWhatsApp,
                              icon: const Icon(Icons.chat),
                              label: const Text('WhatsApp'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Ledger History',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Text(
                      '${_entries.length} entries',
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_entries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'No transactions yet.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                else
                  ..._entries.map((e) {
                    final isSale = e.type == 'sale';
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        isSale ? Icons.receipt_long : Icons.payments,
                        color: isSale
                            ? Theme.of(context).colorScheme.primary
                            : const Color(0xFF1976D2),
                      ),
                      title: Text(
                        '${e.description}${e.referenceNo != null ? ' • ${e.referenceNo}' : ''}',
                      ),
                      subtitle: Text(
                        '${DateFormat('dd MMM yyyy, hh:mm a').format(e.date)} • Bal: ${Money.format(e.runningBalancePaise)}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                isSale
                                    ? '+${Money.format(e.debitPaise)}'
                                    : '-${Money.format(e.creditPaise)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: isSale
                                      ? const Color(0xFFD32F2F)
                                      : const Color(0xFF2E7D32),
                                ),
                              ),
                              if (isSale)
                                InkWell(
                                  onTap: () => _voidSale(e.id),
                                  child: const Text(
                                    'Void',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.picture_as_pdf_outlined,
                              size: 20,
                            ),
                            tooltip: 'PDF',
                            onPressed: () => _openPdfForEntry(e),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}