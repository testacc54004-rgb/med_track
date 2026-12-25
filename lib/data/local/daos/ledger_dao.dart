import 'package:sqflite/sqflite.dart';

import '../../models/customer_ledger_entry.dart';
import '../app_database.dart';

class LedgerDao {
  static Future<CustomerBalanceSummary> getCustomerSummary(
    String customerId,
  ) async {
    final db = await AppDatabase.instance;

    final saleRows = await db.query(
      'credit_sales',
      columns: ['total_paise', 'sale_date'],
      where: 'customer_id = ? AND deleted_at IS NULL AND is_void = 0',
      whereArgs: [customerId],
      orderBy: 'sale_date ASC',
    );

    final payRows = await db.query(
      'payments',
      columns: ['amount_paise'],
      where: 'customer_id = ? AND deleted_at IS NULL',
      whereArgs: [customerId],
    );

    final sales = saleRows
        .map(
          (r) => (
            total: r['total_paise'] as int,
            date: DateTime.fromMillisecondsSinceEpoch(r['sale_date'] as int),
          ),
        )
        .toList();

    final totalSales = sales.fold<int>(0, (s, e) => s + e.total);
    final totalPaid = payRows.fold<int>(
      0,
      (s, r) => s + (r['amount_paise'] as int),
    );
    final balance = totalSales - totalPaid;

    DateTime? oldestUnpaid;
    int daysOverdue = 0;

    if (balance > 0 && sales.isNotEmpty) {
      int remainingPaid = totalPaid;
      for (final s in sales) {
        if (remainingPaid >= s.total) {
          remainingPaid -= s.total;
        } else {
          oldestUnpaid = s.date;
          daysOverdue = DateTime.now().difference(s.date).inDays;
          if (daysOverdue < 0) daysOverdue = 0;
          break;
        }
      }
    }

    return CustomerBalanceSummary(
      customerId: customerId,
      totalSalesPaise: totalSales,
      totalPaidPaise: totalPaid,
      balancePaise: balance,
      oldestUnpaidSaleDate: oldestUnpaid,
      daysOverdue: daysOverdue,
    );
  }

  static Future<List<CustomerLedgerEntry>> getLedgerEntries(
    String customerId,
  ) async {
    final db = await AppDatabase.instance;

    final saleRows = await db.query(
      'credit_sales',
      where: 'customer_id = ? AND deleted_at IS NULL AND is_void = 0',
      whereArgs: [customerId],
      orderBy: 'sale_date ASC',
    );

    final payRows = await db.query(
      'payments',
      where: 'customer_id = ? AND deleted_at IS NULL',
      whereArgs: [customerId],
      orderBy: 'payment_date ASC',
    );

    final combined = <Map<String, dynamic>>[];

    for (final s in saleRows) {
      combined.add({
        'id': s['id'] as String,
        'type': 'sale',
        'date': DateTime.fromMillisecondsSinceEpoch(s['sale_date'] as int),
        'debit': s['total_paise'] as int,
        'credit': 0,
        'desc': 'Credit Sale',
        'ref': s['invoice_no'] as String?,
      });
    }

    for (final p in payRows) {
      combined.add({
        'id': p['id'] as String,
        'type': 'payment',
        'date': DateTime.fromMillisecondsSinceEpoch(p['payment_date'] as int),
        'debit': 0,
        'credit': p['amount_paise'] as int,
        'desc': 'Payment (${(p['method'] as String).toUpperCase()})',
        'ref': p['receipt_no'] as String?,
      });
    }

    combined.sort(
      (a, b) => (a['date'] as DateTime).compareTo(b['date'] as DateTime),
    );

    int running = 0;
    final result = <CustomerLedgerEntry>[];

    for (final e in combined) {
      final debit = e['debit'] as int;
      final credit = e['credit'] as int;
      running += debit - credit;
      result.add(
        CustomerLedgerEntry(
          id: e['id'] as String,
          type: e['type'] as String,
          date: e['date'] as DateTime,
          debitPaise: debit,
          creditPaise: credit,
          runningBalancePaise: running,
          description: e['desc'] as String,
          referenceNo: e['ref'] as String?,
        ),
      );
    }

    return result;
  }

  static Future<int> totalPendingPaise() async {
    final db = await AppDatabase.instance;
    final saleTotal = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COALESCE(SUM(total_paise), 0) FROM credit_sales WHERE deleted_at IS NULL AND is_void = 0',
          ),
        ) ??
        0;
    final payTotal = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COALESCE(SUM(amount_paise), 0) FROM payments WHERE deleted_at IS NULL',
          ),
        ) ??
        0;
    final diff = saleTotal - payTotal;
    return diff > 0 ? diff : 0;
  }
}