import 'package:sqflite_common/sqlite_api.dart';

Future<Database?> openWebDatabase() async => null;

Future<Database> openPlatformDatabase() async {
  throw UnsupportedError('No platform database implementation found');
}