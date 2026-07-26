import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'schema.dart';

Database? _db;

void _initDatabaseFactory() {
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  } else if (defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  // For Android/iOS, leave databaseFactory as default
}

Future<bool> columnExists(Database db, String tableName, String columnName) async {
  final result = await db.rawQuery('PRAGMA table_info($tableName);');
  return result.any((col) => col['name'] == columnName);
}

Future<Database> initDatabase() async {
  _initDatabaseFactory();
  _db ??= await openDatabase(
    'stockflow.db',
    version: 1,
    onOpen: (db) async {
      if (!kIsWeb) {
        await db.execute('PRAGMA foreign_keys = ON;');
      }

      for (final migration in migrationOrder) {
        // Handle the ALTER TABLE for contact_name specially since SQLite doesn't support IF NOT EXISTS in ALTER TABLE
        if (migration.contains('ALTER TABLE invoices ADD COLUMN contact_name')) {
          if (!await columnExists(db, 'invoices', 'contact_name')) {
            await db.execute('ALTER TABLE invoices ADD COLUMN contact_name TEXT;');
          }
        } else {
          await db.execute(migration);
        }
      }
    },
  );

  return _db!;
}

void resetDatabaseInstance() {
  _db = null;
}

Future<void> resetAllData(Database db) async {
  await db.execute('DELETE FROM movements;');
  await db.execute('DELETE FROM invoice_items;');
  await db.execute('DELETE FROM invoices;');
  await db.execute('UPDATE products SET quantity = 0;');
}
