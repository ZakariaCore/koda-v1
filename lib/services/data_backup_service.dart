import 'dart:convert';
import '../db/database.dart';

Future<String> exportBackupData() async {
  final db = await initDatabase();

  final profiles = await db.rawQuery('SELECT * FROM profiles;');
  final products = await db.rawQuery('SELECT * FROM products;');
  final contacts = await db.rawQuery('SELECT * FROM contacts;');
  final invoices = await db.rawQuery('SELECT * FROM invoices;');
  final invoiceItems = await db.rawQuery('SELECT * FROM invoice_items;');
  final movements = await db.rawQuery('SELECT * FROM movements;');

  final invoicesWithItems = invoices.map((invoice) {
    final items = invoiceItems.where((item) => item['invoice_id'] == invoice['id']).toList();
    return {
      ...invoice,
      'items': items,
    };
  }).toList();

  final backupData = {
    'meta': {
      'exported_at': DateTime.now().toIso8601String(),
      'app_version': '1.0',
      'counts': {
        'profiles': profiles.length,
        'products': products.length,
        'contacts': contacts.length,
        'invoices': invoices.length,
        'movements': movements.length,
      },
    },
    'profiles': profiles,
    'products': products,
    'contacts': contacts,
    'invoices': invoicesWithItems,
    'movements': movements,
  };

  return jsonEncode(backupData);
}

Future<Map<String, dynamic>> importBackupData(String jsonString) async {
  final db = await initDatabase();

  try {
    await db.transaction((txn) async {
      final backupData = jsonDecode(jsonString) as Map<String, dynamic>;

      await txn.execute('DELETE FROM invoice_items;');
      await txn.execute('DELETE FROM movements;');
      await txn.execute('DELETE FROM invoices;');
      await txn.execute('DELETE FROM contacts;');
      await txn.execute('DELETE FROM products;');
      await txn.execute('DELETE FROM profiles;');

      for (final profile in backupData['profiles'] as List<dynamic>) {
        final profileMap = profile as Map<String, dynamic>;
        final keys = profileMap.keys.toList();
        final values = profileMap.values.toList();
        final placeholders = List.generate(keys.length, (_) => '?').join(', ');
        final columns = keys.join(', ');
        await txn.rawInsert('INSERT INTO profiles ($columns) VALUES ($placeholders);', values);
      }

      for (final product in backupData['products'] as List<dynamic>) {
        final productMap = product as Map<String, dynamic>;
        final keys = productMap.keys.toList();
        final values = productMap.values.toList();
        final placeholders = List.generate(keys.length, (_) => '?').join(', ');
        final columns = keys.join(', ');
        await txn.rawInsert('INSERT INTO products ($columns) VALUES ($placeholders);', values);
      }

      for (final contact in backupData['contacts'] as List<dynamic>) {
        final contactMap = contact as Map<String, dynamic>;
        final keys = contactMap.keys.toList();
        final values = contactMap.values.toList();
        final placeholders = List.generate(keys.length, (_) => '?').join(', ');
        final columns = keys.join(', ');
        await txn.rawInsert('INSERT INTO contacts ($columns) VALUES ($placeholders);', values);
      }

      for (final invoice in backupData['invoices'] as List<dynamic>) {
        final invoiceMap = invoice as Map<String, dynamic>;
        final items = invoiceMap['items'] as List<dynamic>;
        final invoiceData = Map<String, dynamic>.from(invoiceMap)..remove('items');
        final keys = invoiceData.keys.toList();
        final values = invoiceData.values.toList();
        final placeholders = List.generate(keys.length, (_) => '?').join(', ');
        final columns = keys.join(', ');
        await txn.rawInsert('INSERT INTO invoices ($columns) VALUES ($placeholders);', values);

        for (final item in items) {
          final itemMap = item as Map<String, dynamic>;
          final itemKeys = itemMap.keys.toList();
          final itemValues = itemMap.values.toList();
          final itemPlaceholders = List.generate(itemKeys.length, (_) => '?').join(', ');
          final itemColumns = itemKeys.join(', ');
          await txn.rawInsert('INSERT INTO invoice_items ($itemColumns) VALUES ($itemPlaceholders);', itemValues);
        }
      }

      for (final movement in backupData['movements'] as List<dynamic>) {
        final movementMap = movement as Map<String, dynamic>;
        final keys = movementMap.keys.toList();
        final values = movementMap.values.toList();
        final placeholders = List.generate(keys.length, (_) => '?').join(', ');
        final columns = keys.join(', ');
        await txn.rawInsert('INSERT INTO movements ($columns) VALUES ($placeholders);', values);
      }
    });

    final backupData = jsonDecode(jsonString) as Map<String, dynamic>;
    final totalCount = (backupData['profiles'] as List).length +
        (backupData['products'] as List).length +
        (backupData['contacts'] as List).length +
        (backupData['invoices'] as List).length +
        (backupData['movements'] as List).length;

    return {
      'success': true,
      'message': "تم استيراد $totalCount سجل بنجاح",
    };
  } catch (error) {
    final errorMessage = error is Error ? error.toString() : 'خطأ غير معروف';
    return {
      'success': false,
      'message': 'فشل الاستيراد: $errorMessage',
    };
  }
}
