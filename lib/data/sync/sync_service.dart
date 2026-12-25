import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../local/app_database.dart';
import '../local/daos/sync_queue_dao.dart';

class SupabaseBootstrap {
  SupabaseBootstrap._();
  static bool initialized = false;
}

final offlineProvider = StateProvider<bool>((ref) => false);
final lastSyncProvider = StateProvider<DateTime?>((ref) => null);

class SyncService {
  SyncService._();

  static bool get canSync =>
      AppConfig.hasSupabaseCredentials &&
      SupabaseBootstrap.initialized &&
      Supabase.instance.client.auth.currentUser != null;

  static String? get ownerId =>
      SupabaseBootstrap.initialized
          ? Supabase.instance.client.auth.currentUser?.id
          : null;

  static Future<int> pushPendingQueue() async {
    if (!canSync) return 0;
    final client = Supabase.instance.client;
    final oid = ownerId!;
    final entries = await SyncQueueDao.pending();
    int pushed = 0;

    for (final e in entries) {
      try {
        final payload = Map<String, dynamic>.from(e.payload);
        payload['owner_id'] = oid;
        await client.from(e.tableName).upsert(payload);
        await SyncQueueDao.deleteById(e.id);
        pushed++;
      } catch (err) {
        debugPrint('Sync push ${e.tableName} failed: $err');
        break;
      }
    }
    return pushed;
  }

  static DateTime _parseTs(dynamic value, {DateTime? fallback}) {
    if (value == null) return fallback ?? DateTime.now();
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) {
      return DateTime.tryParse(value) ?? fallback ?? DateTime.now();
    }
    return fallback ?? DateTime.now();
  }

  static int _boolToInt(dynamic v) {
    if (v is bool) return v ? 1 : 0;
    if (v is int) return v;
    return 0;
  }

  static Future<int> pullAll({bool forceFull = false}) async {
    if (!canSync) return 0;
    final client = Supabase.instance.client;
    final oid = ownerId!;
    final db = await AppDatabase.instance;

    final prefs = await SharedPreferences.getInstance();
    final lastSyncStr = prefs.getString('last_sync_at');
    final lastSync = forceFull
        ? null
        : (lastSyncStr != null ? DateTime.tryParse(lastSyncStr) : null);

    int pulled = 0;

    Future<void> pullTable({
      required String table,
      required String tsColumn,
      required Future<void> Function(List<Map<String, dynamic>>) apply,
    }) async {
      try {
        var query = client.from(table).select().eq('owner_id', oid);
        if (lastSync != null) {
          query = query.gte(tsColumn, lastSync.toIso8601String());
        }
        final rows = await query;
        final list = (rows as List).cast<Map<String, dynamic>>();
        if (list.isNotEmpty) {
          await apply(list);
          pulled += list.length;
        }
      } catch (err) {
        debugPrint('Pull $table failed: $err');
      }
    }

    await pullTable(
      table: 'customers',
      tsColumn: 'updated_at',
      apply: (rows) async {
        for (final r in rows) {
          await db.insert(
            'customers',
            {
              'id': r['id'] as String,
              'name': (r['name'] ?? '') as String,
              'phone': (r['phone'] ?? '') as String,
              'address': r['address'] as String?,
              'notes': r['notes'] as String?,
              'created_at': _parseTs(r['created_at']).millisecondsSinceEpoch,
              'updated_at': _parseTs(r['updated_at']).millisecondsSinceEpoch,
              'deleted_at': r['deleted_at'] == null
                  ? null
                  : _parseTs(r['deleted_at']).millisecondsSinceEpoch,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      },
    );

    await pullTable(
      table: 'products',
      tsColumn: 'updated_at',
      apply: (rows) async {
        for (final r in rows) {
          await db.insert(
            'products',
            {
              'id': r['id'] as String,
              'name': (r['name'] ?? '') as String,
              'unit': (r['unit'] ?? 'pack') as String,
              'price_paise': (r['price_paise'] as num?)?.toInt() ?? 0,
              'stock_qty': (r['stock_qty'] as num?)?.toInt() ?? 0,
              'low_stock_threshold':
                  (r['low_stock_threshold'] as num?)?.toInt() ?? 5,
              'track_stock': _boolToInt(r['track_stock'] ?? true),
              'barcode': r['barcode'] as String?,
              'created_at': _parseTs(r['created_at']).millisecondsSinceEpoch,
              'updated_at': _parseTs(r['updated_at']).millisecondsSinceEpoch,
              'deleted_at': r['deleted_at'] == null
                  ? null
                  : _parseTs(r['deleted_at']).millisecondsSinceEpoch,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      },
    );

    await pullTable(
      table: 'credit_sales',
      tsColumn: 'updated_at',
      apply: (rows) async {
        for (final r in rows) {
          await db.insert(
            'credit_sales',
            {
              'id': r['id'] as String,
              'customer_id': r['customer_id'] as String,
              'total_paise': (r['total_paise'] as num?)?.toInt() ?? 0,
              'sale_date': _parseTs(r['sale_date']).millisecondsSinceEpoch,
              'note': r['note'] as String?,
              'invoice_no': r['invoice_no'] as String?,
              'is_void': _boolToInt(r['is_void'] ?? false),
              'created_at': _parseTs(r['created_at']).millisecondsSinceEpoch,
              'updated_at': _parseTs(r['updated_at']).millisecondsSinceEpoch,
              'deleted_at': r['deleted_at'] == null
                  ? null
                  : _parseTs(r['deleted_at']).millisecondsSinceEpoch,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      },
    );

    await pullTable(
      table: 'credit_sale_items',
      tsColumn: 'updated_at',
      apply: (rows) async {
        for (final r in rows) {
          await db.insert(
            'credit_sale_items',
            {
              'id': r['id'] as String,
              'credit_sale_id': r['credit_sale_id'] as String,
              'product_id': r['product_id'] as String?,
              'product_name': (r['product_name'] ?? '') as String,
              'qty': (r['qty'] as num?)?.toInt() ?? 0,
              'unit_price_paise':
                  (r['unit_price_paise'] as num?)?.toInt() ?? 0,
              'line_total_paise':
                  (r['line_total_paise'] as num?)?.toInt() ?? 0,
              'created_at': _parseTs(r['created_at']).millisecondsSinceEpoch,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      },
    );

    await pullTable(
      table: 'payments',
      tsColumn: 'updated_at',
      apply: (rows) async {
        for (final r in rows) {
          await db.insert(
            'payments',
            {
              'id': r['id'] as String,
              'customer_id': r['customer_id'] as String,
              'amount_paise': (r['amount_paise'] as num?)?.toInt() ?? 0,
              'payment_date':
                  _parseTs(r['payment_date']).millisecondsSinceEpoch,
              'method': (r['method'] ?? 'cash') as String,
              'note': r['note'] as String?,
              'receipt_no': r['receipt_no'] as String?,
              'created_at': _parseTs(r['created_at']).millisecondsSinceEpoch,
              'updated_at': _parseTs(r['updated_at']).millisecondsSinceEpoch,
              'deleted_at': r['deleted_at'] == null
                  ? null
                  : _parseTs(r['deleted_at']).millisecondsSinceEpoch,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      },
    );

    await pullTable(
      table: 'reminders',
      tsColumn: 'updated_at',
      apply: (rows) async {
        for (final r in rows) {
          await db.insert(
            'reminders',
            {
              'id': r['id'] as String,
              'customer_id': r['customer_id'] as String,
              'type': (r['type'] ?? 'custom') as String,
              'scheduled_at':
                  _parseTs(r['scheduled_at']).millisecondsSinceEpoch,
              'message': (r['message'] ?? '') as String,
              'is_sent': _boolToInt(r['is_sent'] ?? false),
              'is_cancelled': _boolToInt(r['is_cancelled'] ?? false),
              'local_notification_id': r['local_notification_id'] as int?,
              'created_at': _parseTs(r['created_at']).millisecondsSinceEpoch,
              'updated_at': _parseTs(r['updated_at']).millisecondsSinceEpoch,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      },
    );

    await pullTable(
      table: 'stock_movements',
      tsColumn: 'created_at',
      apply: (rows) async {
        for (final r in rows) {
          await db.insert(
            'stock_movements',
            {
              'id': r['id'] as String,
              'product_id': r['product_id'] as String,
              'delta': (r['delta'] as num?)?.toInt() ?? 0,
              'reason': (r['reason'] ?? 'manual_adjust') as String,
              'ref_id': r['ref_id'] as String?,
              'note': r['note'] as String?,
              'created_at': _parseTs(r['created_at']).millisecondsSinceEpoch,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      },
    );

    final nowIso = DateTime.now().toIso8601String();
    await prefs.setString('last_sync_at', nowIso);
    return pulled;
  }

  static Future<({int pushed, int pulled})> fullSync({
    bool forceFull = false,
  }) async {
    if (!canSync) return (pushed: 0, pulled: 0);
    final pushed = await pushPendingQueue();
    final pulled = await pullAll(forceFull: forceFull);
    return (pushed: pushed, pulled: pulled);
  }

  static Future<void> startAutoSync() async {
    if (!canSync) return;
    try {
      final conn = Connectivity();
      final initial = await conn.checkConnectivity();
      _updateConnectivity(initial);
      conn.onConnectivityChanged.listen((results) {
        _updateConnectivity(results);
        if (!results.contains(ConnectivityResult.none)) {
          fullSync();
        }
      });
      // Initial sync once online
      if (!initial.contains(ConnectivityResult.none)) {
        fullSync();
      }
    } catch (err) {
      debugPrint('Auto sync start failed: $err');
    }
  }

  static void _updateConnectivity(List<ConnectivityResult> results) {
    final offline = results.isEmpty || results.contains(ConnectivityResult.none);
    // We avoid holding a ref here; banner provider is updated via setter in App.
    SyncConnectivityNotifier.setOffline(offline);
  }
}

class SyncConnectivityNotifier {
  SyncConnectivityNotifier._();
  static void Function(bool)? _callback;
  static void bind(void Function(bool) cb) {
    _callback = cb;
  }

  static void setOffline(bool offline) {
    _callback?.call(offline);
  }
}