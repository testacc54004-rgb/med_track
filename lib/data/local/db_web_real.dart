import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'schema.dart';

Future<Database> openPlatformDatabase() async {
  final options = OpenDatabaseOptions(
    version: DbSchema.version,
    onCreate: (db, version) async {
      for (final sql in DbSchema.createStatements) {
        await db.execute(sql);
      }
    },
    onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 6) {
        for (final sql in DbSchema.upgradeV6Statements) {
          try {
            await db.execute(sql);
          } catch (_) {}
        }
      }
    },
    onConfigure: (db) async {
      await db.execute('PRAGMA foreign_keys = ON');
    },
  );

  try {
    return await databaseFactoryFfiWeb.openDatabase('med_track.db', options: options);
  } catch (_) {
    return await databaseFactoryFfiWebNoWebWorker.openDatabase('med_track.db', options: options);
  }
}