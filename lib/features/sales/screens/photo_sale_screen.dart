import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../data/local/daos/customer_dao.dart';
import '../../../data/local/daos/product_dao.dart';
import '../../../data/local/daos/sale_dao.dart';
import '../../../data/local/daos/stock_movement_dao.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/product.dart';
import '../../../data/sync/simple_sync.dart';
import '../../../services/photo_match_service.dart';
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

class PhotoSaleScreen extends ConsumerStatefulWidget {
  const PhotoSaleScreen({super.key});

  @override
  ConsumerState<PhotoSaleScreen> createState() => _State();
}

class _State extends ConsumerState<PhotoSaleScreen> {
  List<MatchedProduct> _detected = [];
  final List<_BillLine> _cart = [];
  List<Product> _allProducts = [];
  Customer? _customer;
  bool _analyzing = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final list = await ProductDao.getAll();
    if (mounted) setState(() => _allProducts = list);
  }

  Future<void> _capture({required bool camera}) async {
    final picker = ImagePicker();
    final shot = await picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 80,
    );
    if (shot == null || !mounted) return;

    final bytes = await shot.readAsBytes();
    setState(() => _analyzing = true);
    try {
      final matches = await PhotoMatchService.matchPhoto(imageBytes: bytes);
      if (!mounted) return;
      setState(() {
        _detected = matches;
      });
      if (matches.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No exact match — add correct medicine manually below'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  void _addToBill(Product p) {
    final idx = _cart.indexWhere((e) => e.product.id == p.id);
    setState(() {
      if (idx >= 0) {
        _cart[idx].qty++;
      } else {
        _cart.add(_BillLine(product: p));
      }
    });
  }

  void _removeDetected(int i) {
    setState(() => _detected.removeAt(i));
  }

  Future<void> _pickManualCorrect() async {
    final products = await ProductDao.getAll();
    if (!mounted) return;
    final picked = await showModalBottomSheet<Product>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        padding: const EdgeInsets.all(8),
        children: [
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Select correct medicine',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          ...products.map(
            (p) => ListTile(
              title: Text(p.name),
              subtitle: Text('${Money.format(p.pricePaise)} • stock ${p.stockQty}'),
              onTap: () => Navigator.pop(ctx, p),
            ),
          ),
        ],
      ),
    );
    if (picked != null && mounted) {
      _addToBill(picked);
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
            title: const Text('Walk-in Cash Customer'),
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
    if (_cart.isEmpty) return;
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
        note: 'Photo Sale',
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

      if (!mounted) return;
      ref.invalidate(productListProvider);
      ref.invalidate(dashboardTotalPendingProvider);
      ref.invalidate(dashboardDuesProvider);
      ref.invalidate(dashboardRecentSalesProvider);
      ref.invalidate(customerListProvider);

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
    final grandTotal = _cart.fold<int>(0, (s, e) => s + e.totalPaise);

    // Note: Backing out or switching screens discards _cart because it's only in memory.
    return Scaffold(
      appBar: AppBar(
        title: const Text('Photo Sale'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            tooltip: 'Add correct medicine manually',
            onPressed: _pickManualCorrect,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: AppColors.roseGradient,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.danger,
                    ),
                    onPressed: _analyzing ? null : () => _capture(camera: true),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Capture Photo'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white70),
                    ),
                    onPressed: _analyzing ? null : () => _capture(camera: false),
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Gallery'),
                  ),
                ),
              ],
            ),
          ),
          if (_analyzing) const LinearProgressIndicator(),

          // Detected list with Remove + Add to Bill
          if (_detected.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Detected in photo (remove if wrong):',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            SizedBox(
              height: 96,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                itemCount: _detected.length,
                itemBuilder: (context, i) {
                  final m = _detected[i];
                  return Card(
                    margin: const EdgeInsets.only(right: 8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: Row(
                        children: [
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.product.name,
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              Text(
                                '${Money.format(m.product.pricePaise)} • ${(m.confidence * 100).round()}%',
                                style: TextStyle(fontSize: 11, color: scheme.primary),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(0, 24),
                                ),
                                onPressed: () => _addToBill(m.product),
                                child: const Text('+ Add to Bill'),
                              ),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.red),
                            tooltip: 'Remove wrong match',
                            onPressed: () => _removeDetected(i),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],

          // Customer selector
          ListTile(
            dense: true,
            leading: const Icon(Icons.person),
            title: Text(
              _customer == null ? 'Walk-in Cash Customer' : 'Udhaar: ${_customer!.name}',
            ),
            trailing: TextButton(
              onPressed: _pickCustomer,
              child: const Text('Change'),
            ),
          ),
          const Divider(height: 1),

          // Live Bill
          Expanded(
            child: _cart.isEmpty
                ? Center(
                    child: Text(
                      'No items in bill.\nCapture photo or tap + to add medicine.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: _cart.length,
                    itemBuilder: (context, i) {
                      final line = _cart[i];
                      final p = line.product;
                      return Card(
                        elevation: 0,
                        margin: const EdgeInsets.only(top: 8),
                        child: ListTile(
                          title: Text(
                            p.name,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            '${Money.format(p.pricePaise)} × ${line.qty} = ${Money.format(line.totalPaise)}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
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
                                style: const TextStyle(fontWeight: FontWeight.w900),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () => setState(() => line.qty++),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Grand Total + Confirm
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Grand Total', style: TextStyle(fontSize: 11, color: Colors.grey)),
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
                    onPressed: _saving || _cart.isEmpty ? null : _confirmSale,
                    icon: const Icon(Icons.check_circle),
                    label: Text(_saving ? 'Saving...' : 'Confirm & Minus Stock'),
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