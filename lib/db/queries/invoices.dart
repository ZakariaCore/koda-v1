import 'package:sqflite/sqflite.dart';
import 'products.dart';

// Sentinel value to distinguish "not passed" from null for optional parameters
const Object _notPassed = Object();

// TODO: align with Invoice/InvoiceItem model extension (needs contact_name, product_name, barcode)
Future<List<Map<String, dynamic>>> getAllInvoices(Database db, int profileId) async {
  final result = await db.rawQuery('''
    SELECT invoices.*, 
      CASE 
        WHEN invoices.contact_name IS NOT NULL THEN invoices.contact_name 
        ELSE contacts.name 
      END as contact_name
    FROM invoices
    LEFT JOIN contacts ON invoices.contact_id = contacts.id
    WHERE invoices.profile_id = ?
    ORDER BY invoices.created_at DESC;
  ''', [profileId]);
  return result;
}

// TODO: align with Invoice/InvoiceItem model extension
Future<Map<String, dynamic>?> getInvoiceById(Database db, int id) async {
  final invoiceResult = await db.rawQuery('''
    SELECT invoices.*, 
      CASE 
        WHEN invoices.contact_name IS NOT NULL THEN invoices.contact_name 
        ELSE contacts.name 
      END as contact_name
    FROM invoices
    LEFT JOIN contacts ON invoices.contact_id = contacts.id
    WHERE invoices.id = ?;
  ''', [id]);

  if (invoiceResult.isEmpty) return null;

  final invoice = invoiceResult.first;

  final items = await db.rawQuery('''
    SELECT invoice_items.*, products.name as product_name, products.barcode
    FROM invoice_items
    JOIN products ON invoice_items.product_id = products.id
    WHERE invoice_items.invoice_id = ?;
  ''', [id]);

  return {
    ...invoice,
    'items': items,
  };
}

// TODO: align with Invoice model extension
Future<List<Map<String, dynamic>>> getInvoicesByContact(Database db, int profileId, int contactId) async {
  final result = await db.rawQuery('''
    SELECT invoices.*, 
      CASE 
        WHEN invoices.contact_name IS NOT NULL THEN invoices.contact_name 
        ELSE contacts.name 
      END as contact_name
    FROM invoices
    LEFT JOIN contacts ON invoices.contact_id = contacts.id
    WHERE invoices.contact_id = ? AND invoices.profile_id = ?
    ORDER BY invoices.created_at DESC;
  ''', [contactId, profileId]);
  return result;
}

// TODO: align with Invoice model extension
Future<List<Map<String, dynamic>>> getInvoicesByType(Database db, int profileId, String type) async {
  final result = await db.rawQuery('''
    SELECT invoices.*, 
      CASE 
        WHEN invoices.contact_name IS NOT NULL THEN invoices.contact_name 
        ELSE contacts.name 
      END as contact_name
    FROM invoices
    LEFT JOIN contacts ON invoices.contact_id = contacts.id
    WHERE invoices.type = ? AND invoices.profile_id = ?
    ORDER BY invoices.created_at DESC;
  ''', [type, profileId]);
  return result;
}

Future<int> createInvoice(
  Database db, {
  required int profileId,
  required String type,
  Object? contactId = _notPassed,
  Object? contactName = _notPassed,
  Object? notes = _notPassed,
}) async {
  final result = await db.rawInsert(
    'INSERT INTO invoices (profile_id, type, contact_id, contact_name, total, notes, status) VALUES (?, ?, ?, ?, 0, ?, ?);',
    [
      profileId,
      type,
      contactId is int ? contactId : null,
      contactName is String ? contactName : null,
      notes is String ? notes : null,
      'draft',
    ],
  );
  return result;
}

Future<void> addInvoiceItem(
  Database db,
  int invoiceId, {
  required int productId,
  required int quantity,
  required double unitPrice,
}) async {
  final total = quantity * unitPrice;
  await db.rawInsert(
    'INSERT INTO invoice_items (invoice_id, product_id, quantity, unit_price, total) VALUES (?, ?, ?, ?, ?);',
    [invoiceId, productId, quantity, unitPrice, total],
  );
}

Future<void> removeInvoiceItem(Database db, int itemId) async {
  await db.rawDelete('DELETE FROM invoice_items WHERE id = ?;', [itemId]);
}

Future<void> completeInvoice(Database db, int id) async {
  final totalResult = await db.rawQuery(
    'SELECT SUM(total) as total FROM invoice_items WHERE invoice_id = ?;',
    [id],
  );
  final total = (totalResult.first['total'] as num?)?.toDouble() ?? 0.0;

  await db.rawUpdate(
    'UPDATE invoices SET total = ?, status = ? WHERE id = ?;',
    [total, 'completed', id],
  );
}

Future<void> deleteInvoice(Database db, int id) async {
  await db.rawDelete('DELETE FROM invoices WHERE id = ?;', [id]);
}

Future<Map<String, dynamic>> getOrCreateDraft(Database db, int profileId) async {
  final draftResult = await db.rawQuery('''
    SELECT * FROM invoices WHERE status='draft' AND profile_id = ? ORDER BY created_at DESC LIMIT 1;
  ''', [profileId]);

  if (draftResult.isNotEmpty) {
    return draftResult.first;
  }

  final insertId = await db.rawInsert(
    'INSERT INTO invoices (profile_id, type, contact_id, contact_name, total, notes, status) VALUES (?, ?, ?, ?, 0, ?, ?);',
    [profileId, 'cash_sale', null, null, null, 'draft'],
  );

  final newDraftResult = await db.rawQuery('SELECT * FROM invoices WHERE id = ?;', [insertId]);
  return newDraftResult.first;
}

// TODO: align with Invoice/InvoiceItem model extension
Future<Map<String, dynamic>?> getDraftWithItems(Database db, int profileId) async {
  final draftResult = await db.rawQuery('''
    SELECT * FROM invoices WHERE status='draft' AND profile_id = ? ORDER BY created_at DESC LIMIT 1;
  ''', [profileId]);

  if (draftResult.isEmpty) return null;

  final draft = draftResult.first;

  final items = await db.rawQuery('''
    SELECT invoice_items.*, products.name as product_name, products.barcode 
    FROM invoice_items 
    JOIN products ON invoice_items.product_id = products.id 
    WHERE invoice_items.invoice_id = ?;
  ''', [draft['id']]);

  return {
    ...draft,
    'items': items,
  };
}

Future<void> updateInvoiceItem(Database db, int itemId, int quantity) async {
  await db.rawUpdate('''
    UPDATE invoice_items 
    SET quantity = ?, 
        total = ? * unit_price 
    WHERE id = ?;
  ''', [quantity, quantity, itemId]);
}

Future<void> clearDraft(Database db, int invoiceId) async {
  await db.rawDelete('DELETE FROM invoice_items WHERE invoice_id = ?;', [invoiceId]);
}

Future<void> deleteInvoiceWithRestore(Database db, int id) async {
  // Get invoice type first
  final invoiceResult = await db.rawQuery('''
    SELECT type FROM invoices WHERE id = ?;
  ''', [id]);

  if (invoiceResult.isEmpty) return;

  final invoice = invoiceResult.first;
  final invoiceType = invoice['type'] as String;

  // Get items
  final itemsResult = await db.rawQuery('''
    SELECT * FROM invoice_items WHERE invoice_id = ?;
  ''', [id]);

  // Restore stock for each item based on invoice type
  for (final item in itemsResult) {
    final productId = item['product_id'] as int;
    final product = await getProductById(db, productId);
    if (product != null) {
      final isAddStock = invoiceType == 'cash_purchase' || 
                         invoiceType == 'credit_purchase' || 
                         invoiceType == 'warehouse_in';
      final itemQuantity = item['quantity'] as int;
      final newQuantity = isAddStock 
        ? product.quantity - itemQuantity 
        : product.quantity + itemQuantity;
      await updateProductQuantity(db, product.id, newQuantity);
    }
  }

  // Delete items first, then delete invoice
  await db.rawDelete('DELETE FROM invoice_items WHERE invoice_id = ?;', [id]);
  await db.rawDelete('DELETE FROM invoices WHERE id = ?;', [id]);
}
