import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

import 'schema.dart';

Future<Database> openPlatformDatabase() async {
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    ffi.sqfliteFfiInit();
    databaseFactory = ffi.databaseFactoryFfi;
  }

  final basePath = await databaseFactory.getDatabasesPath();
  final path = p.join(basePath, 'med_track.db');

  return databaseFactory.openDatabase(
    path,
    options: OpenDatabaseOptions(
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
    ),
  );
}