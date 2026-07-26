import 'package:sqflite/sqflite.dart';
import '../../types/movement.dart';

// Note: These functions return Movement objects with an extra 'product_name' field
// (from JOIN with products). Make sure Movement model supports this, or adjust to Map<String, dynamic> if needed.

Future<List<Movement>> getAllMovements(Database db, int profileId) async {
  final result = await db.rawQuery('''
    SELECT movements.*, products.name as product_name
    FROM movements
    JOIN products ON movements.product_id = products.id
    WHERE products.profile_id = ?
    ORDER BY movements.created_at DESC;
  ''', [profileId]);
  return result.map((map) => Movement.fromMap(map)).toList();
}

Future<List<Movement>> getMovementsByProduct(Database db, int productId) async {
  final result = await db.rawQuery('''
    SELECT movements.*, products.name as product_name
    FROM movements
    JOIN products ON movements.product_id = products.id
    WHERE movements.product_id = ?
    ORDER BY movements.created_at DESC;
  ''', [productId]);
  return result.map((map) => Movement.fromMap(map)).toList();
}

Future<List<Movement>> getMovementsByInvoice(Database db, int invoiceId) async {
  final result = await db.rawQuery('''
    SELECT movements.*, products.name as product_name
    FROM movements
    JOIN products ON movements.product_id = products.id
    WHERE movements.invoice_id = ?
    ORDER BY movements.created_at DESC;
  ''', [invoiceId]);
  return result.map((map) => Movement.fromMap(map)).toList();
}

Future<int> addMovement(
  Database db, {
  required int productId,
  int? invoiceId,
  required String type, // 'in' or 'out'
  required int quantity,
  required int quantityBefore,
  required int quantityAfter,
  String? notes,
}) async {
  final result = await db.rawInsert(
    'INSERT INTO movements (product_id, invoice_id, type, quantity, quantity_before, quantity_after, notes) VALUES (?, ?, ?, ?, ?, ?, ?);',
    [
      productId,
      invoiceId,
      type,
      quantity,
      quantityBefore,
      quantityAfter,
      notes,
    ],
  );
  return result;
}

Future<Map<String, dynamic>?> getMovementsSummary(Database db, int productId) async {
  final result = await db.rawQuery('''
    SELECT
      COALESCE(SUM(CASE WHEN type = 'in' THEN quantity ELSE 0 END), 0) as total_in,
      COALESCE(SUM(CASE WHEN type = 'out' THEN quantity ELSE 0 END), 0) as total_out
    FROM movements
    WHERE product_id = ?;
  ''', [productId]);
  return result.isNotEmpty ? result.first : null;
}

Future<List<Map<String, dynamic>>> getReturnMovementsForInvoice(Database db, int originalInvoiceId) async {
  final result = await db.rawQuery('''
    SELECT * 
    FROM movements
    WHERE notes = ?
  ''', ['استرجاع من فاتورة #$originalInvoiceId']);
  return result;
}
