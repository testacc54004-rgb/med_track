import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../models/product.dart';
import '../app_database.dart';
import 'stock_movement_dao.dart';

class ProductDao {
  static const _uuid = Uuid();

  static Future<List<Product>> getAll() async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'products',
      where: 'deleted_at IS NULL',
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(Product.fromMap).toList();
  }

  static Future<List<Product>> forCompany(String companyId) async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'products',
      where: 'deleted_at IS NULL AND company_id = ?',
      whereArgs: [companyId],
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(Product.fromMap).toList();
  }

  static Future<List<Product>> search(String query) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return getAll();
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'products',
      where:
          'deleted_at IS NULL AND (LOWER(name) LIKE ? OR LOWER(COALESCE(company_name, \'\')) LIKE ? OR LOWER(COALESCE(keywords, \'\')) LIKE ? OR barcode = ?)',
      whereArgs: ['%$q%', '%$q%', '%$q%', q],
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(Product.fromMap).toList();
  }

  static Future<Product?> getByBarcode(String barcode) async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'products',
      where: 'deleted_at IS NULL AND barcode = ?',
      whereArgs: [barcode],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Product.fromMap(rows.first);
  }

  static Future<Product?> getById(String id) async {
    final db = await AppDatabase.instance;
    final rows = await db.query('products', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Product.fromMap(rows.first);
  }

  static Future<Product> create({
    String? companyId,
    String? companyName,
    required String name,
    required String unit,
    String measure = 'box',
    String? measureQty,
    required int pricePaise,
    required int stockQty,
    int lowStockThreshold = 5,
    bool trackStock = true,
    String? barcode,
    String? imageBase64,
    String dateSystem = 'AD',
    String? mfgDate,
    String? expiryDate,
    String? remark,
    String? rack,
    String? col,
    String? visualHash,
    String? keywords,
    bool isGlobal = false,
    String? customId,
    bool logInitialStock = true,
  }) async {
    final now = DateTime.now();
    final p = Product(
      id: customId ?? _uuid.v4(),
      companyId: companyId,
      companyName: companyName,
      name: name.trim(),
      unit: unit.trim(),
      measure: measure,
      measureQty: (measureQty == null || measureQty.trim().isEmpty) ? null : measureQty.trim(),
      pricePaise: pricePaise,
      stockQty: stockQty,
      lowStockThreshold: lowStockThreshold,
      trackStock: trackStock,
      barcode: (barcode == null || barcode.trim().isEmpty) ? null : barcode.trim(),
      imageBase64: imageBase64,
      dateSystem: dateSystem,
      mfgDate: mfgDate,
      expiryDate: expiryDate,
      remark: remark,
      rack: rack,
      col: col,
      visualHash: visualHash,
      keywords: keywords,
      isGlobal: isGlobal,
      createdAt: now,
      updatedAt: now,
    );
    final db = await AppDatabase.instance;
    await db.insert(
      'products',
      p.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    if (logInitialStock && trackStock && stockQty != 0) {
      await StockMovementDao.log(
        productId: p.id,
        delta: stockQty,
        reason: 'import',
        note: 'Initial stock',
      );
    }
    return p;
  }

  static Future<void> upsert(Product p) async {
    final db = await AppDatabase.instance;
    await db.insert(
      'products',
      p.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<Product> update(
    Product existing, {
    String? companyId,
    String? companyName,
    required String name,
    required String unit,
    String measure = 'box',
    String? measureQty,
    required int pricePaise,
    required int stockQty,
    int lowStockThreshold = 5,
    bool trackStock = true,
    String? barcode,
    String? imageBase64,
    String dateSystem = 'AD',
    String? mfgDate,
    String? expiryDate,
    String? remark,
    String? rack,
    String? col,
    String? visualHash,
    String? keywords,
    bool logStockChange = true,
  }) async {
    final now = DateTime.now();
    final updated = Product(
      id: existing.id,
      companyId: companyId ?? existing.companyId,
      companyName: companyName ?? existing.companyName,
      name: name.trim(),
      unit: unit.trim(),
      measure: measure,
      measureQty: measureQty ?? existing.measureQty,
      pricePaise: pricePaise,
      stockQty: stockQty,
      lowStockThreshold: lowStockThreshold,
      trackStock: trackStock,
      barcode: (barcode == null || barcode.trim().isEmpty) ? null : barcode.trim(),
      imageBase64: imageBase64 ?? existing.imageBase64,
      dateSystem: dateSystem,
      mfgDate: mfgDate ?? existing.mfgDate,
      expiryDate: expiryDate ?? existing.expiryDate,
      remark: remark ?? existing.remark,
      rack: rack ?? existing.rack,
      col: col ?? existing.col,
      visualHash: visualHash ?? existing.visualHash,
      keywords: keywords ?? existing.keywords,
      isGlobal: existing.isGlobal,
      createdAt: existing.createdAt,
      updatedAt: now,
      deletedAt: existing.deletedAt,
    );
    final db = await AppDatabase.instance;
    await db.update(
      'products',
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [existing.id],
    );
    if (logStockChange && trackStock && stockQty != existing.stockQty) {
      await StockMovementDao.log(
        productId: existing.id,
        delta: stockQty - existing.stockQty,
        reason: 'manual_adjust',
        note: 'Stock updated',
      );
    }
    return updated;
  }

  static Future<void> softDelete(String id) async {
    final db = await AppDatabase.instance;
    await db.update(
      'products',
      {
        'deleted_at': DateTime.now().millisecondsSinceEpoch,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<List<Product>> bulkCreate(
    List<Map<String, dynamic>> items,
  ) async {
    final now = DateTime.now();
    final db = await AppDatabase.instance;
    final created = <Product>[];

    await db.transaction((txn) async {
      for (final item in items) {
        final p = Product(
          id: _uuid.v4(),
          companyId: item['company_id'] as String?,
          companyName: item['company_name'] as String?,
          name: (item['name'] as String).trim(),
          unit: (item['unit'] as String? ?? 'pack').trim(),
          measure: (item['measure'] as String? ?? 'box').trim(),
          measureQty: item['measure_qty'] as String?,
          pricePaise: item['price_paise'] as int,
          stockQty: item['stock_qty'] as int,
          lowStockThreshold: item['low_stock_threshold'] as int? ?? 5,
          trackStock: item['track_stock'] as bool? ?? true,
          barcode: item['barcode'] as String?,
          dateSystem: (item['date_system'] as String? ?? 'AD'),
          mfgDate: item['mfg_date'] as String?,
          expiryDate: item['expiry_date'] as String?,
          remark: item['remark'] as String?,
          rack: item['rack'] as String?,
          col: item['col'] as String?,
          isGlobal: item['is_global'] as bool? ?? false,
          createdAt: now,
          updatedAt: now,
        );
        await txn.insert(
          'products',
          p.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        if (p.trackStock && p.stockQty != 0) {
          await txn.insert('stock_movements', {
            'id': _uuid.v4(),
            'product_id': p.id,
            'delta': p.stockQty,
            'reason': 'import',
            'ref_id': null,
            'note': 'Imported initial stock',
            'created_at': now.millisecondsSinceEpoch,
          });
        }
        created.add(p);
      }
    });

    return created;
  }
}