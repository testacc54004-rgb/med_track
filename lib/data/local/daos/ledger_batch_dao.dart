import '../../models/customer_ledger_entry.dart';
import '../app_database.dart';

class LedgerBatchDao {
  LedgerBatchDao._();

  static Future<Map<String, CustomerBalanceSummary>> allSummaries() async {
    final db = await AppDatabase.instance;

    final saleRows = await db.rawQuery('''
      SELECT customer_id, SUM(total_paise) AS total, MIN(sale_date) AS oldest
      FROM credit_sales
      WHERE deleted_at IS NULL AND is_void = 0
      GROUP BY customer_id
    ''');

    final payRows = await db.rawQuery('''
      SELECT customer_id, SUM(amount_paise) AS total
      FROM payments
      WHERE deleted_at IS NULL
      GROUP BY customer_id
    ''');

    final paid = <String, int>{};
    for (final r in payRows) {
      final id = r['customer_id'] as String?;
      if (id == null) continue;
      paid[id] = (r['total'] as num?)?.toInt() ?? 0;
    }

    final result = <String, CustomerBalanceSummary>{};
    final now = DateTime.now();

    for (final r in saleRows) {
      final id = r['customer_id'] as String?;
      if (id == null) continue;

      final totalSales = (r['total'] as num?)?.toInt() ?? 0;
      final oldestMs = r['oldest'] as int?;
      final paidAmt = paid[id] ?? 0;
      final bal = totalSales - paidAmt;

      DateTime? oldestDate;
      int days = 0;
      if (oldestMs != null) {
        oldestDate = DateTime.fromMillisecondsSinceEpoch(oldestMs);
        if (bal > 0) {
          days = now.difference(oldestDate).inDays;
          if (days < 0) days = 0;
        }
      }

      result[id] = CustomerBalanceSummary(
        customerId: id,
        totalSalesPaise: totalSales,
        totalPaidPaise: paidAmt,
        balancePaise: bal,
        oldestUnpaidSaleDate: bal > 0 ? oldestDate : null,
        daysOverdue: days,
      );
    }

    for (final entry in paid.entries) {
      if (!result.containsKey(entry.key)) {
        result[entry.key] = CustomerBalanceSummary(
          customerId: entry.key,
          totalSalesPaise: 0,
          totalPaidPaise: entry.value,
          balancePaise: -entry.value,
          oldestUnpaidSaleDate: null,
          daysOverdue: 0,
        );
      }
    }

    return result;
  }
}