import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../data/local/daos/customer_dao.dart';
import '../../../data/local/daos/product_dao.dart';
import '../../../data/local/daos/sale_dao.dart';
import '../../../data/local/daos/stock_movement_dao.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/product.dart';
import '../../../data/sync/simple_sync.dart';
import '../../../services/barcode_scan_service.dart';
import '../../../services/reminder_scheduler.dart';
import '../../../shared/widgets/modern_widgets.dart';
import '../../customers/providers/customer_provider.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import '../../products/providers/product_provider.dart';
import '../../settings/providers/settings_provider.dart';

class _CartItem {
  final Product product;
  int qty;

  _CartItem({required this.product, this.qty = 1});

  int get totalPaise => product.pricePaise * qty;
}

class NewSaleScreen extends ConsumerStatefulWidget {
  const NewSaleScreen({super.key, this.initialCustomer});
  final Customer? initialCustomer;

  @override
  ConsumerState<NewSaleScreen> createState() => _State();
}

class _State extends ConsumerState<NewSaleScreen> {
  Customer? _customer;
  final List<_CartItem> _cart = [];
  final _searchCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  List<Product> _searchResults = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _customer = widget.initialCustomer;
    _loadProducts('');
    if (_customer == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _pickCustomer());
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProducts(String q) async {
    final res = q.trim().isEmpty
        ? await ProductDao.getAll()
        : await ProductDao.search(q);
    if (!mounted) return;
    setState(() => _searchResults = res);
  }

  Future<Customer?> _pickCustomer() async {
    final list = await CustomerDao.getAll();
    if (!mounted) return null;

    if (list.isEmpty) {
      final created = await context.push<Customer>('/customer-form');
      if (created != null && mounted) {
        setState(() => _customer = created);
      }
      return created;
    }

    final picked = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(8),
        children: [
          ListTile(
            leading: const Icon(Icons.person_add),
            title: const Text('Add new customer'),
            onTap: () => Navigator.pop(ctx, 'new'),
          ),
          ...list.map(
            (c) => ListTile(
              leading: NameAvatar(name: c.name, size: 38),
              title: Text(c.name),
              subtitle: Text(c.phone),
              onTap: () => Navigator.pop(ctx, c),
            ),
          ),
        ],
      ),
    );

    if (!mounted || picked == null) return null;
    if (picked == 'new') {
      final created = await context.push<Customer>('/customer-form');
      if (created != null && mounted) setState(() => _customer = created);
      return created;
    }
    if (picked is Customer) {
      setState(() => _customer = picked);
      return picked;
    }
    return null;
  }

  void _addProduct(Product p, {int qty = 1}) {
    final idx = _cart.indexWhere((e) => e.product.id == p.id);
    setState(() {
      if (idx >= 0) {
        _cart[idx].qty += qty;
      } else {
        _cart.add(_CartItem(product: p, qty: qty < 1 ? 1 : qty));
      }
    });
  }

  Future<void> _scanBarcode() async {
    final code = await BarcodeScanService.scan(context);
    if (code == null || code.isEmpty || !mounted) return;

    final p = await ProductDao.getByBarcode(code);
    if (!mounted) return;

    if (p != null) {
      _addProduct(p);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added ${p.name}')),
      );
    } else {
      final create = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Unknown barcode'),
          content: Text('No product with barcode $code. Add it now?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add Product'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (create == true) {
        await context.push('/product-form?barcode=$code');
        if (!mounted) return;
        final created = await ProductDao.getByBarcode(code);
        if (created != null) _addProduct(created);
        await _loadProducts(_searchCtrl.text);
      }
    }
  }

  Future<void> _save() async {
    if (_customer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a customer first')),
      );
      return;
    }
    if (_cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one product')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final lines = _cart
          .map((e) => SaleLineInput(product: e.product, qty: e.qty))
          .toList();

      final sale = await SaleDao.createSale(
        customerId: _customer!.id,
        lines: lines,
        saleDate: DateTime.now(),
        note: _noteCtrl.text,
      );

      await SimpleSync.pushSale(sale.toSupabaseMap(SimpleSync.ownerId ?? ''));
      final saleItems = await SaleDao.itemsForSale(sale.id);
      for (final item in saleItems) {
        await SimpleSync.pushSaleItem(
          item.toSupabaseMap(SimpleSync.ownerId ?? ''),
        );
      }
      final movements = await StockMovementDao.forRef(sale.id);
      for (final m in movements) {
        await SimpleSync.pushStockMovement(
          m.toSupabaseMap(SimpleSync.ownerId ?? ''),
        );
      }

      final settings = ref.read(settingsProvider);
      await ReminderScheduler.scheduleAutoFollowupsForSale(
        sale: sale,
        customer: _customer!,
        reminderHour: settings.reminderHour,
        reminderMinute: settings.reminderMinute,
      );

      if (!mounted) return;
      ref.invalidate(productListProvider);
      ref.invalidate(dashboardTotalPendingProvider);
      ref.invalidate(dashboardDuesProvider);
      ref.invalidate(dashboardStatsProvider);
      ref.invalidate(dashboardRecentSalesProvider);
      ref.invalidate(customerRowsProvider);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sale saved • ${sale.invoiceNo}')),
      );
      context.pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = _cart.fold<int>(0, (s, e) => s + e.totalPaise);

    return Scaffold(
      appBar: AppBar(
        title: const Text('New Credit Sale'),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Scan Barcode',
            onPressed: _scanBarcode,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _customer == null ? 'Select customer' : _customer!.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          _customer == null
                              ? 'Tap to choose or add customer'
                              : _customer!.phone,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                    ),
                    onPressed: _pickCustomer,
                    child: Text(_customer == null ? 'Choose' : 'Change'),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search medicine to add',
              ),
              onChanged: _loadProducts,
            ),
          ),
          Expanded(
            flex: 2,
            child: ListView.builder(
              itemCount: _searchResults.length,
              itemBuilder: (context, i) {
                final p = _searchResults[i];
                return ListTile(
                  dense: true,
                  title: Text(p.name),
                  subtitle: Text(
                    '${Money.format(p.pricePaise)} / ${p.unit}${p.trackStock ? ' • stock: ${p.stockQty}' : ''}',
                    style: TextStyle(color: p.isLowStock ? Colors.red : null),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: () => _addProduct(p),
                  ),
                  onTap: () => _addProduct(p),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Expanded(
            flex: 3,
            child: _cart.isEmpty
                ? const Center(
                    child: Text(
                      'Cart is empty. Scan barcode or tap a product above.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: _cart.length,
                    itemBuilder: (context, i) {
                      final item = _cart[i];
                      final p = item.product;
                      final overSell = p.trackStock && item.qty > p.stockQty;
                      return Card(
                        elevation: 0,
                        margin: const EdgeInsets.only(top: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: scheme.outlineVariant.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              NameAvatar(name: p.name, size: 38),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      '${Money.format(p.pricePaise)} × ${item.qty} = ${Money.format(item.totalPaise)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    if (overSell)
                                      const Text(
                                        'Only available stock — overselling',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.red,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () {
                                  setState(() {
                                    if (item.qty > 1) {
                                      item.qty--;
                                    } else {
                                      _cart.removeAt(i);
                                    }
                                  });
                                },
                              ),
                              Text(
                                '${item.qty}',
                                style: const TextStyle(fontWeight: FontWeight.w900),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () => setState(() => item.qty++),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(
                  top: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
              ),
              child: Column(
                children: [
                  TextField(
                    controller: _noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text(
                        'Total: ${Money.format(total)}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.check),
                        label: Text(_saving ? 'Saving...' : 'Save Sale'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}