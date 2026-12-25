import 'package:uuid/uuid.dart';
import '../app_database.dart';
import '../../models/customer.dart';

class CustomerDao {
  static const _uuid = Uuid();

  static Future<List<Customer>> getAll() async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'customers',
      where: 'deleted_at IS NULL',
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(Customer.fromMap).toList();
  }

  static Future<List<Customer>> search(String query) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return getAll();
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'customers',
      where: 'deleted_at IS NULL AND (LOWER(name) LIKE ? OR phone LIKE ?)',
      whereArgs: ['%$q%', '%$q%'],
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(Customer.fromMap).toList();
  }

  static Future<Customer?> getById(String id) async {
    final db = await AppDatabase.instance;
    final rows = await db.query('customers', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Customer.fromMap(rows.first);
  }

  static Future<Customer> create({
    required String name,
    required String phone,
    String? address,
    String? notes,
  }) async {
    final now = DateTime.now();
    final c = Customer(
      id: _uuid.v4(),
      name: name.trim(),
      phone: phone.trim(),
      address: address?.trim().isEmpty == true ? null : address?.trim(),
      notes: notes?.trim().isEmpty == true ? null : notes?.trim(),
      createdAt: now,
      updatedAt: now,
    );
    final db = await AppDatabase.instance;
    await db.insert('customers', c.toMap());
    return c;
  }

  static Future<Customer> update(
    Customer existing, {
    required String name,
    required String phone,
    String? address,
    String? notes,
  }) async {
    final updated = Customer(
      id: existing.id,
      name: name.trim(),
      phone: phone.trim(),
      address: address?.trim().isEmpty == true ? null : address?.trim(),
      notes: notes?.trim().isEmpty == true ? null : notes?.trim(),
      createdAt: existing.createdAt,
      updatedAt: DateTime.now(),
      deletedAt: existing.deletedAt,
    );
    final db = await AppDatabase.instance;
    await db.update('customers', updated.toMap(), where: 'id = ?', whereArgs: [existing.id]);
    return updated;
  }

  static Future<void> softDelete(String id) async {
    final db = await AppDatabase.instance;
    await db.update(
      'customers',
      {'deleted_at': DateTime.now().millisecondsSinceEpoch, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}