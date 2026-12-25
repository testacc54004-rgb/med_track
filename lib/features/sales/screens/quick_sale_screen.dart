import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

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
import '../../../services/medicine_catalog_service.dart';
import '../../../services/voice_service.dart';
import '../../../shared/widgets/modern_widgets.dart';
import '../../customers/providers/customer_provider.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import '../../products/providers/product_provider.dart';

class _BillLine {
  final Product product;
  int qty;

  _BillLine({required this.product, this.qty = 1});

  int get totalPaise => product.pricePaise * qty;
}

class QuickSaleScreen extends ConsumerStatefulWidget {
  const QuickSaleScreen({super.key});

  @override
  ConsumerState<QuickSaleScreen> createState() => _State();
}

class _State extends ConsumerState<QuickSaleScreen> {
  final _searchCtrl = TextEditingController();
  List<Product> _allProducts = [];
  List<Product> _filtered = [];
  final List<_BillLine> _cart = [];
  Customer? _customer;
  bool _loading = true;
  bool _saving = false;
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    setState(() => _loading = true);
    final list = await ProductDao.getAll();
    if (!mounted) return;
    setState(() {
      _allProducts = list;
      _filtered = _applyFilter(list, _searchCtrl.text);
      _loading = false;
    });
  }

  List<Product> _applyFilter(List<Product> list, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return list;
    return list.where((p) {
      return p.name.toLowerCase().contains(q) ||
          (p.barcode != null && p.barcode!.contains(q)) ||
          (p.keywords != null && p.keywords!.toLowerCase().contains(q));
    }).toList();
  }

  void _onSearchChanged(String v) {
    setState(() {
      _filtered = _applyFilter(_allProducts, v);
    });
  }

  void _addToBill(Product p, {int qty = 1}) {
    final idx = _cart.indexWhere((e) => e.product.id == p.id);
    setState(() {
      if (idx >= 0) {
        _cart[idx].qty += qty;
      } else {
        _cart.add(_BillLine(product: p, qty: qty < 1 ? 1 : qty));
      }
    });
  }

  Future<void> _voiceSale() async {
    if (_allProducts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add medicines to stock first')),
      );
      return;
    }
    setState(() => _listening = true);
    try {
      final text = await VoiceService.listenOnce();
      if (!mounted) return;
      if (text == null || text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No speech detected')),
        );
        return;
      }

      final parsed = MedicineCatalogService.parseVoiceSale(text, _allProducts);
      if (parsed.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Heard "$text" — no matching stocked medicine found'),
          ),
        );
        return;
      }

      for (final item in parsed) {
        _addToBill(item.product, qty: item.qty);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Added ${parsed.length} item(s) from voice: ${parsed.map((e) => '${e.product.name} ×${e.qty}').join(', ')}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _listening = false);
    }
  }

  Future<void> _scanBarcode() async {
    final code = await BarcodeScanService.scan(context);
    if (!mounted || code == null || code.isEmpty) return;
    final p = await ProductDao.getByBarcode(code);
    if (!mounted) return;
    if (p != null) {
      _addToBill(p);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added ${p.name}')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No medicine with barcode $code')),
      );
    }
  }

  Future<void> _pickCustomer() async {
    final customers = await CustomerDao.getAll();
    if (!mounted) return;
    final picked = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(8),
        children: [
          ListTile(
            leading: const Icon(Icons.payments, color: AppColors.primary),
            title: const Text('Walk-in Cash Customer (Paid)'),
            onTap: () => Navigator.pop(ctx, 'cash'),
          ),
          const Divider(),
          ...customers.map(
            (c) => ListTile(
              leading: NameAvatar(name: c.name, size: 36),
              title: Text(c.name),
              subtitle: Text(c.phone),
              onTap: () => Navigator.pop(ctx, c),
            ),
          ),
        ],
      ),
    );

    if (!mounted || picked == null) return;
    if (picked == 'cash') {
      setState(() => _customer = null);
    } else if (picked is Customer) {
      setState(() => _customer = picked);
    }
  }

  Future<void> _confirmSale() async {
    if (_cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bill is empty — tap medicines above')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      Customer target;
      if (_customer == null) {
        final all = await CustomerDao.getAll();
        var walkIn = all.where((c) => c.phone == '0000000000').firstOrNull;
        walkIn ??= await CustomerDao.create(
          name: 'Walk-in Cash Customer',
          phone: '0000000000',
          notes: 'Auto-created for cash sales',
        );
        target = walkIn;
      } else {
        target = _customer!;
      }

      final lines = _cart
          .map((e) => SaleLineInput(product: e.product, qty: e.qty))
          .toList();

      final sale = await SaleDao.createSale(
        customerId: target.id,
        lines: lines,
        saleDate: DateTime.now(),
        note: _customer == null ? 'Cash Sale' : 'Udhaar Sale',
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

      final grandTotal = _cart.fold<int>(0, (s, e) => s + e.totalPaise);

      if (!mounted) return;
      ref.invalidate(productListProvider);
      ref.invalidate(dashboardTotalPendingProvider);
      ref.invalidate(dashboardDuesProvider);
      ref.invalidate(dashboardRecentSalesProvider);
      ref.invalidate(dashboardStatsProvider);
      ref.invalidate(customerListProvider);
      ref.invalidate(customerRowsProvider);

      setState(() {
        _cart.clear();
        _customer = null;
      });
      await _loadProducts();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sale saved • ${sale.invoiceNo} • Total ${Money.format(grandTotal)} • Stock updated!',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _productThumb(Product p) {
    if (p.imageBase64 != null && p.imageBase64!.isNotEmpty) {
      try {
        final bytes = base64Decode(p.imageBase64!);
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            bytes,
            width: 64,
            height: 64,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => NameAvatar(name: p.name, size: 64),
          ),
        );
      } catch (_) {}
    }
    return NameAvatar(
      name: p.name,
      size: 64,
      color: p.isLowStock ? AppColors.danger : AppColors.primary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final grandTotal = _cart.fold<int>(0, (s, e) => s + e.totalPaise);
    final totalQty = _cart.fold<int>(0, (s, e) => s + e.qty);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quick Sale'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            tooltip: 'Add new medicine',
            onPressed: () async {
              await context.push('/product-form');
              await _loadProducts();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Top Voice + Barcode + Search bar
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border(
                bottom: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _listening ? null : _voiceSale,
                        icon: _listening
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.mic),
                        label: Text(_listening ? 'Listening...' : 'Voice Sale'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _scanBarcode,
                        icon: const Icon(Icons.qr_code_scanner),
                        label: const Text('Barcode'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _searchCtrl,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search medicine or tap photo below',
                    isDense: true,
                  ),
                  onChanged: _onSearchChanged,
                ),
              ],
            ),
          ),

          // Product Photo Grid
          Expanded(
            flex: 5,
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _allProducts.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.medication_outlined, size: 56),
                              const SizedBox(height: 8),
                              const Text(
                                'No medicines in stock',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                onPressed: () async {
                                  await context.push('/product-form');
                                  await _loadProducts();
                                },
                                icon: const Icon(Icons.add_a_photo),
                                label: const Text('Add First Medicine'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _filtered.isEmpty
                        ? const Center(child: Text('No matching medicine'))
                        : GridView.builder(
                            padding: const EdgeInsets.all(10),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                              childAspectRatio: 0.95,
                            ),
                            itemCount: _filtered.length,
                            itemBuilder: (context, i) {
                              final p = _filtered[i];
                              final inCart = _cart.where((e) => e.product.id == p.id).fold<int>(0, (s, e) => s + e.qty);
                              return InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => _addToBill(p),
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: scheme.surface,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: inCart > 0
                                          ? AppColors.primary
                                          : scheme.outlineVariant.withValues(alpha: 0.5),
                                      width: inCart > 0 ? 2 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Center(child: _productThumb(p)),
                                      const SizedBox(height: 6),
                                      Expanded(
                                        child: Text(
                                          p.name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ),
                                      Row(
                                        children: [
                                          Text(
                                            Money.format(p.pricePaise),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w900,
                                              color: AppColors.primary,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                          const Spacer(),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: p.isLowStock
                                                  ? Colors.red.withValues(alpha: 0.12)
                                                  : AppColors.primary.withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              'Qty ${p.stockQty}',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                color: p.isLowStock
                                                    ? Colors.red
                                                    : AppColors.primary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (inCart > 0)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 4),
                                          child: Text(
                                            'In bill: $inCart',
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),

          // Temporary Bill + Grand Total + Confirm
          Container(
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border(
                top: BorderSide(color: scheme.outlineVariant, width: 1.5),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                    child: Row(
                      children: [
                        Text(
                          'Temporary Bill ($totalQty items)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: _pickCustomer,
                          child: Text(
                            _customer == null
                                ? 'Walk-in Cash'
                                : 'Udhaar: ${_customer!.name}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_cart.isNotEmpty)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 160),
                      child: ListView.builder(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: _cart.length,
                        itemBuilder: (context, i) {
                          final line = _cart[i];
                          final p = line.product;
                          final overSell = p.trackStock && line.qty > p.stockQty;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        '${Money.format(p.pricePaise)} × ${line.qty} = ${Money.format(line.totalPaise)}'
                                        '${overSell ? ' • oversell' : ''}',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: overSell
                                              ? Colors.red
                                              : scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: () {
                                    setState(() {
                                      if (line.qty > 1) {
                                        line.qty--;
                                      } else {
                                        _cart.removeAt(i);
                                      }
                                    });
                                  },
                                ),
                                Text(
                                  '${line.qty}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.add_circle_outline),
                                  onPressed: () => setState(() => line.qty++),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                    child: Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Grand Total',
                              style: TextStyle(fontSize: 11, color: Colors.grey),
                            ),
                            Text(
                              Money.format(grandTotal),
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        FilledButton.icon(
                          onPressed: _saving || _cart.isEmpty
                              ? null
                              : _confirmSale,
                          icon: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.check_circle),
                          label: Text(
                            _saving ? 'Saving...' : 'Confirm & Minus Stock',
                          ),
                        ),
                      ],
                    ),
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