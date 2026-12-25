import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../models/credit_sale.dart';
import '../../models/credit_sale_item.dart';
import '../../models/product.dart';
import '../app_database.dart';

class SaleLineInput {
  final Product product;
  final int qty;

  const SaleLineInput({required this.product, required this.qty});

  int get lineTotalPaise => product.pricePaise * qty;
}

class SaleDao {
  static const _uuid = Uuid();

  static Future<String> _nextInvoiceNo(DatabaseExecutor db) async {
    final year = DateTime.now().year;
    final prefix = '${AppConstants.invoicePrefix}-$year-';
    final rows = await db.query(
      'credit_sales',
      columns: ['invoice_no'],
      where: 'invoice_no LIKE ?',
      whereArgs: ['$prefix%'],
      orderBy: 'invoice_no DESC',
      limit: 1,
    );
    int next = 1;
    if (rows.isNotEmpty) {
      final existing = rows.first['invoice_no'] as String?;
      if (existing != null) {
        final parts = existing.split('-');
        final n = int.tryParse(parts.last);
        if (n != null) next = n + 1;
      }
    }
    return '$prefix${next.toString().padLeft(4, '0')}';
  }

  static Future<String> nextReceiptNo(DatabaseExecutor db) async {
    final year = DateTime.now().year;
    final prefix = '${AppConstants.receiptPrefix}-$year-';
    final rows = await db.query(
      'payments',
      columns: ['receipt_no'],
      where: 'receipt_no LIKE ?',
      whereArgs: ['$prefix%'],
      orderBy: 'receipt_no DESC',
      limit: 1,
    );
    int next = 1;
    if (rows.isNotEmpty) {
      final existing = rows.first['receipt_no'] as String?;
      if (existing != null) {
        final parts = existing.split('-');
        final n = int.tryParse(parts.last);
        if (n != null) next = n + 1;
      }
    }
    return '$prefix${next.toString().padLeft(4, '0')}';
  }

  static Future<CreditSale> createSale({
    required String customerId,
    required List<SaleLineInput> lines,
    required DateTime saleDate,
    String? note,
  }) async {
    final db = await AppDatabase.instance;
    final now = DateTime.now();
    final saleId = _uuid.v4();
    final invoiceNo = await _nextInvoiceNo(db);
    final totalPaise = lines.fold<int>(0, (sum, l) => sum + l.lineTotalPaise);

    final sale = CreditSale(
      id: saleId,
      customerId: customerId,
      totalPaise: totalPaise,
      saleDate: saleDate,
      note: (note == null || note.trim().isEmpty) ? null : note.trim(),
      invoiceNo: invoiceNo,
      isVoid: false,
      createdAt: now,
      updatedAt: now,
    );

    await db.transaction((txn) async {
      await txn.insert('credit_sales', sale.toMap());

      for (final line in lines) {
        final item = CreditSaleItem(
          id: _uuid.v4(),
          creditSaleId: saleId,
          productId: line.product.id,
          productName: line.product.name,
          qty: line.qty,
          unitPricePaise: line.product.pricePaise,
          lineTotalPaise: line.lineTotalPaise,
          createdAt: now,
        );
        await txn.insert('credit_sale_items', item.toMap());

        if (line.product.trackStock) {
          await txn.insert('stock_movements', {
            'id': _uuid.v4(),
            'product_id': line.product.id,
            'delta': -line.qty,
            'reason': 'sale',
            'ref_id': saleId,
            'note': 'Sale $invoiceNo',
            'created_at': now.millisecondsSinceEpoch,
          });

          await txn.rawUpdate(
            'UPDATE products SET stock_qty = stock_qty - ?, updated_at = ? WHERE id = ?',
            [line.qty, now.millisecondsSinceEpoch, line.product.id],
          );
        }
      }
    });

    return sale;
  }

  static Future<List<CreditSale>> forCustomer(String customerId) async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'credit_sales',
      where: 'customer_id = ? AND deleted_at IS NULL AND is_void = 0',
      whereArgs: [customerId],
      orderBy: 'sale_date DESC',
    );
    return rows.map(CreditSale.fromMap).toList();
  }

  static Future<CreditSale?> getById(String id) async {
    final db = await AppDatabase.instance;
    final rows = await db.query('credit_sales', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return CreditSale.fromMap(rows.first);
  }

  static Future<List<CreditSaleItem>> itemsForSale(String saleId) async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'credit_sale_items',
      where: 'credit_sale_id = ?',
      whereArgs: [saleId],
    );
    return rows.map(CreditSaleItem.fromMap).toList();
  }

  static Future<bool> voidSale(String saleId) async {
    final db = await AppDatabase.instance;
    final sale = await getById(saleId);
    if (sale == null || sale.isVoid) return false;

    final payCount = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM payments WHERE customer_id = ? AND deleted_at IS NULL',
            [sale.customerId],
          ),
        ) ??
        0;
    if (payCount > 0) return false;

    final items = await itemsForSale(saleId);
    final now = DateTime.now();

    await db.transaction((txn) async {
      await txn.update(
        'credit_sales',
        {
          'is_void': 1,
          'deleted_at': now.millisecondsSinceEpoch,
          'updated_at': now.millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [saleId],
      );

      for (final item in items) {
        if (item.productId == null) continue;
        final pRows = await txn.query(
          'products',
          where: 'id = ?',
          whereArgs: [item.productId],
        );
        if (pRows.isEmpty) continue;
        final track = (pRows.first['track_stock'] as int) == 1;
        if (!track) continue;

        await txn.insert('stock_movements', {
          'id': _uuid.v4(),
          'product_id': item.productId,
          'delta': item.qty,
          'reason': 'sale_void',
          'ref_id': saleId,
          'note': 'Void ${sale.invoiceNo ?? saleId}',
          'created_at': now.millisecondsSinceEpoch,
        });

        await txn.rawUpdate(
          'UPDATE products SET stock_qty = stock_qty + ?, updated_at = ? WHERE id = ?',
          [item.qty, now.millisecondsSinceEpoch, item.productId],
        );
      }
    });

    return true;
  }
}