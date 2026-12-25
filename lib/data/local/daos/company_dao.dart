import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../models/company.dart';
import '../app_database.dart';

class CompanyDao {
  static const _uuid = Uuid();

  static Future<List<Company>> getAll() async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'companies',
      where: 'deleted_at IS NULL',
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(Company.fromMap).toList();
  }

  static Future<List<Company>> getGlobalOnly() async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'companies',
      where: 'deleted_at IS NULL AND is_global = 1',
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(Company.fromMap).toList();
  }

  static Future<Company?> getById(String id) async {
    final db = await AppDatabase.instance;
    final rows = await db.query('companies', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Company.fromMap(rows.first);
  }

  static Future<Company> create({
    required String name,
    String category = 'General',
    String? imageBase64,
    bool isGlobal = false,
    String? ownerId,
    String? customId,
  }) async {
    final now = DateTime.now();
    final c = Company(
      id: customId ?? _uuid.v4(),
      ownerId: ownerId,
      name: name.trim(),
      category: category.trim().isEmpty ? 'General' : category.trim(),
      imageBase64: imageBase64,
      isGlobal: isGlobal,
      createdAt: now,
      updatedAt: now,
    );
    final db = await AppDatabase.instance;
    await db.insert(
      'companies',
      c.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return c;
  }

  static Future<Company> update(
    Company existing, {
    required String name,
    required String category,
    String? imageBase64,
  }) async {
    final now = DateTime.now();
    final updated = Company(
      id: existing.id,
      ownerId: existing.ownerId,
      name: name.trim(),
      category: category.trim().isEmpty ? existing.category : category.trim(),
      imageBase64: imageBase64 ?? existing.imageBase64,
      isGlobal: existing.isGlobal,
      createdAt: existing.createdAt,
      updatedAt: now,
      deletedAt: existing.deletedAt,
    );
    final db = await AppDatabase.instance;
    await db.update(
      'companies',
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [existing.id],
    );
    return updated;
  }

  static Future<void> upsert(Company c) async {
    final db = await AppDatabase.instance;
    await db.insert(
      'companies',
      c.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<void> softDelete(String id) async {
    final db = await AppDatabase.instance;
    await db.update(
      'companies',
      {
        'deleted_at': DateTime.now().millisecondsSinceEpoch,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> hardDelete(String id) async {
    final db = await AppDatabase.instance;
    await db.delete('companies', where: 'id = ?', whereArgs: [id]);
  }
}