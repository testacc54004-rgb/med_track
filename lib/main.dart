import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'data/local/app_database.dart';
import 'data/sync/sync_service.dart';
import 'services/notification_service.dart';
import 'services/reminder_scheduler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await AppDatabase.instance;
  } catch (e) {
    debugPrint('Database init failed: $e');
    runApp(_DatabaseErrorApp(error: e.toString()));
    return;
  }

  try {
    await NotificationService.init().timeout(const Duration(seconds: 2));
  } catch (e) {
    debugPrint('Notification init skipped: $e');
  }

  if (AppConfig.hasSupabaseCredentials) {
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        anonKey: AppConfig.supabaseAnonKey,
      ).timeout(const Duration(seconds: 8));
      SupabaseBootstrap.initialized = true;
    } catch (e) {
      debugPrint('Supabase init failed (offline mode): $e');
    }
  }

  runApp(const ProviderScope(child: MedTrackApp()));

  if (!kIsWeb) {
    unawaited(ReminderScheduler.restoreScheduledReminders());
  }
  unawaited(SyncService.startAutoSync());
}

class _DatabaseErrorApp extends StatelessWidget {
  const _DatabaseErrorApp({required this.error});
  final String error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 64, color: Colors.red),
                const SizedBox(height: 16),
                const Text(
                  'Database could not start',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Run:\nflutter clean\nflutter pub get\ndart run sqflite_common_ffi_web:setup\nflutter build web --release --no-wasm-dry-run --pwa-strategy=none',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}