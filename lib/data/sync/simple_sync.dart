import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../local/daos/sync_queue_dao.dart';
import 'sync_service.dart';

class SimpleSync {
  SimpleSync._();

  static bool get canSync =>
      AppConfig.hasSupabaseCredentials &&
      SupabaseBootstrap.initialized &&
      Supabase.instance.client.auth.currentUser != null;

  static String? get ownerId =>
      SupabaseBootstrap.initialized
          ? Supabase.instance.client.auth.currentUser?.id
          : null;

  static Future<void> _queueAndTryPush(
    String tableName,
    Map<String, dynamic> payload,
  ) async {
    try {
      final rowId = (payload['id'] ?? '').toString();
      await SyncQueueDao.enqueue(
        tableName: tableName,
        rowId: rowId,
        payload: payload,
      );
      if (canSync) {
        await SyncService.pushPendingQueue();
      }
    } catch (e) {
      debugPrint('Sync queue $tableName failed: $e');
    }
  }

  static Future<void> pushCustomer(Map<String, dynamic> payload) async {
    await _queueAndTryPush('customers', payload);
  }

  static Future<void> pushProduct(Map<String, dynamic> payload) async {
    await _queueAndTryPush('products', payload);
  }

  static Future<void> pushSale(Map<String, dynamic> payload) async {
    await _queueAndTryPush('credit_sales', payload);
  }

  static Future<void> pushSaleItem(Map<String, dynamic> payload) async {
    await _queueAndTryPush('credit_sale_items', payload);
  }

  static Future<void> pushPayment(Map<String, dynamic> payload) async {
    await _queueAndTryPush('payments', payload);
  }

  static Future<void> pushStockMovement(Map<String, dynamic> payload) async {
    await _queueAndTryPush('stock_movements', payload);
  }

  static Future<void> pushReminder(Map<String, dynamic> payload) async {
    await _queueAndTryPush('reminders', payload);
  }
}