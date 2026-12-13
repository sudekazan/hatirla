import 'package:hatirla/data/local_db.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Bellekte, her çağrıda boş bir veritabanı.
Future<Database> openTestDb() async {
  sqfliteFfiInit();
  await databaseFactoryFfi.deleteDatabase(inMemoryDatabasePath);
  return openLocalDb(path: inMemoryDatabasePath, factory: databaseFactoryFfi);
}
