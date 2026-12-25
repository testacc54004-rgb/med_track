import 'dart:convert';
import 'package:uuid/uuid.dart';

import '../app_database.dart';

class SyncQueueEntry {
  final String id;
  final String tableName;
  final String rowId;
  final Map<String, dynamic> payload;
  final DateTime createdAt;

  const SyncQueueEntry({
    required this.id,
    required this.tableName,
    required this.rowId,
    required this.payload,
    required this.createdAt,
  });

  factory SyncQueueEntry.fromMap(Map<String, dynamic> m) => SyncQueueEntry(
        id: m['id'] as String,
        tableName: m['table_name'] as String,
        rowId: m['row_id'] as String,
        payload: jsonDecode(m['payload'] as String) as Map<String, dynamic>,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );
}

class SyncQueueDao {
  static const _uuid = Uuid();

  static Future<void> enqueue({
    required String tableName,
    required String rowId,
    required Map<String, dynamic> payload,
  }) async {
    final db = await AppDatabase.instance;
    await db.insert('sync_queue', {
      'id': _uuid.v4(),
      'table_name': tableName,
      'row_id': rowId,
      'payload': jsonEncode(payload),
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  static Future<List<SyncQueueEntry>> pending({int limit = 200}) async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'sync_queue',
      orderBy: 'created_at ASC',
      limit: limit,
    );
    return rows.map(SyncQueueEntry.fromMap).toList();
  }

  static Future<void> deleteById(String id) async {
    final db = await AppDatabase.instance;
    await db.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
  }

  static Future<int> pendingCount() async {
    final db = await AppDatabase.instance;
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM sync_queue');
    return (rows.first['c'] as int?) ?? 0;
  }
}