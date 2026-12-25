import 'package:uuid/uuid.dart';
import '../app_database.dart';
import '../../models/stock_movement.dart';

class StockMovementDao {
  static const _uuid = Uuid();

  static Future<void> log({
    required String productId,
    required int delta,
    required String reason,
    String? refId,
    String? note,
  }) async {
    final db = await AppDatabase.instance;
    final m = StockMovement(
      id: _uuid.v4(),
      productId: productId,
      delta: delta,
      reason: reason,
      refId: refId,
      note: note,
      createdAt: DateTime.now(),
    );
    await db.insert('stock_movements', m.toMap());
  }

  static Future<List<StockMovement>> forProduct(String productId) async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'stock_movements',
      where: 'product_id = ?',
      whereArgs: [productId],
      orderBy: 'created_at DESC',
    );
    return rows.map(StockMovement.fromMap).toList();
  }

  static Future<List<StockMovement>> forRef(String refId) async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'stock_movements',
      where: 'ref_id = ?',
      whereArgs: [refId],
      orderBy: 'created_at ASC',
    );
    return rows.map(StockMovement.fromMap).toList();
  }
}