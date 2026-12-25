import 'package:sqflite/sqflite.dart';

import 'db_web_real.dart'
    if (dart.library.io) 'db_ffi_io.dart' as platform_db;

class AppDatabase {
  AppDatabase._();

  static Database? _db;
  static Future<Database>? _opening;

  static Future<Database> get instance {
    if (_db != null) return Future.value(_db);
    _opening ??= _open();
    return _opening!.then((db) {
      _db = db;
      return db;
    });
  }

  static Future<Database> _open() async {
    return platform_db.openPlatformDatabase();
  }

  static Future<void> close() async {
    await _db?.close();
    _db = null;
    _opening = null;
  }
}