import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/local/app_database.dart';
import '../../../data/local/daos/customer_dao.dart';
import '../../../data/local/daos/ledger_batch_dao.dart';
import '../../../data/local/daos/ledger_dao.dart';
import '../../../data/local/daos/product_dao.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/customer_ledger_entry.dart';

class DueCustomerRow {
  final Customer customer;
  final CustomerBalanceSummary summary;

  const DueCustomerRow({
    required this.customer,
    required this.summary,
  });
}

class RecentSaleRow {
  final String id;
  final String customerName;
  final int totalPaise;
  final DateTime saleDate;
  final String? invoiceNo;

  const RecentSaleRow({
    required this.id,
    required this.customerName,
    required this.totalPaise,
    required this.saleDate,
    this.invoiceNo,
  });
}

final dashboardTotalPendingProvider = FutureProvider<int>((ref) async {
  return LedgerDao.totalPendingPaise();
});

final dashboardStatsProvider =
    FutureProvider<({int customers, int products, int lowStock})>(
  (ref) async {
    final customers = await CustomerDao.getAll();
    final products = await ProductDao.getAll();
    final low = products.where((p) => p.isLowStock).length;
    return (
      customers: customers.length,
      products: products.length,
      lowStock: low,
    );
  },
);

final dashboardDuesProvider =
    FutureProvider<List<DueCustomerRow>>((ref) async {
  final summaries = await LedgerBatchDao.allSummaries();
  final customers = await CustomerDao.getAll();
  final rows = <DueCustomerRow>[];

  for (final c in customers) {
    final s = summaries[c.id];
    if (s != null && s.hasDues) {
      rows.add(DueCustomerRow(customer: c, summary: s));
    }
  }

  rows.sort((a, b) => b.summary.balancePaise.compareTo(a.summary.balancePaise));
  return rows;
});

final dashboardRecentSalesProvider =
    FutureProvider<List<RecentSaleRow>>((ref) async {
  final db = await AppDatabase.instance;
  final rows = await db.rawQuery('''
    SELECT s.id, s.total_paise, s.sale_date, s.invoice_no, c.name AS customer_name
    FROM credit_sales s
    JOIN customers c ON c.id = s.customer_id
    WHERE s.deleted_at IS NULL AND s.is_void = 0
    ORDER BY s.sale_date DESC
    LIMIT 6
  ''');

  return rows.map((r) {
    return RecentSaleRow(
      id: r['id'] as String,
      customerName: (r['customer_name'] ?? '') as String,
      totalPaise: (r['total_paise'] as num?)?.toInt() ?? 0,
      saleDate: DateTime.fromMillisecondsSinceEpoch(
        (r['sale_date'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
      ),
      invoiceNo: r['invoice_no'] as String?,
    );
  }).toList();
});