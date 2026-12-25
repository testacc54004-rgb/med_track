import 'package:csv/csv.dart';

import '../core/utils/money.dart';
import '../data/local/daos/customer_dao.dart';
import '../data/local/daos/ledger_dao.dart';
import '../data/local/daos/product_dao.dart';

class CsvService {
  CsvService._();

  static Future<String> buildCustomerLedgerCsv() async {
    final customers = await CustomerDao.getAll();
    final rows = <List<String>>[
      ['Customer', 'Phone', 'Address', 'Total Sales (INR)', 'Total Paid (INR)', 'Balance (INR)'],
    ];
    for (final c in customers) {
      final s = await LedgerDao.getCustomerSummary(c.id);
      rows.add([
        c.name,
        c.phone,
        c.address ?? '',
        Money.formatPlain(s.totalSalesPaise),
        Money.formatPlain(s.totalPaidPaise),
        Money.formatPlain(s.balancePaise),
      ]);
    }
    return const ListToCsvConverter().convert(rows);
  }

  static Future<String> buildProductsCsv() async {
    final products = await ProductDao.getAll();
    final rows = <List<String>>[
      ['Name', 'Unit', 'Price (INR)', 'Stock Qty', 'Low Stock Threshold', 'Track Stock', 'Barcode'],
    ];
    for (final p in products) {
      rows.add([
        p.name,
        p.unit,
        Money.formatPlain(p.pricePaise),
        '${p.stockQty}',
        '${p.lowStockThreshold}',
        p.trackStock ? 'yes' : 'no',
        p.barcode ?? '',
      ]);
    }
    return const ListToCsvConverter().convert(rows);
  }
}