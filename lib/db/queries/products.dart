import 'package:sqflite/sqflite.dart';
import '../../types/product.dart';

// Sentinel value to distinguish "not passed" from null for description
const Object _notPassed = Object();

Future<List<Product>> getAllProducts(
  Database db,
  int profileId, {
  bool onlyRegistered = true,
}) async {
  final whereClause = onlyRegistered
      ? 'WHERE profile_id = ? AND is_registered = 1'
      : 'WHERE profile_id = ?';
  final result = await db.rawQuery(
    'SELECT * FROM products $whereClause ORDER BY name ASC;',
    [profileId],
  );
  return result.map((map) => Product.fromMap(map)).toList();
}


Future<Product?> getProductByBarcode(
  Database db,
  int profileId,
  String barcode,
) async {
  final result = await db.rawQuery(
    'SELECT * FROM products WHERE barcode = ? AND profile_id = ?;',
    [barcode, profileId],
  );
  return result.isNotEmpty ? Product.fromMap(result.first) : null;
}

Future<Product?> getProductById(
  Database db,
  int id,
) async {
  final result = await db.rawQuery(
    'SELECT * FROM products WHERE id = ?;',
    [id],
  );
  return result.isNotEmpty ? Product.fromMap(result.first) : null;
}

Future<List<Product>> getLowStockProducts(
  Database db,
  int profileId,
) async {
  final result = await db.rawQuery(
    'SELECT * FROM products WHERE quantity <= min_quantity AND profile_id = ? AND is_registered = 1 ORDER BY name ASC;',
    [profileId],
  );
  return result.map((map) => Product.fromMap(map)).toList();
}

Future<int> addProduct(
  Database db, {
  required int profileId,
  required String barcode,
  required String name,
  String? description,
  required double salePrice,
  required double costPrice,
  required int quantity,
  required int minQuantity,
  int? isRegistered,
}) async {
  final result = await db.rawInsert(
    'INSERT INTO products (profile_id, barcode, name, description, sale_price, cost_price, quantity, min_quantity, is_registered) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);',
    [
      profileId,
      barcode,
      name,
      description,
      salePrice,
      costPrice,
      quantity,
      minQuantity,
      isRegistered ?? 0,
    ],
  );
  return result;
}

Future<void> updateProduct(
  Database db,
  int id, {
  String? barcode,
  String? name,
  Object? description = _notPassed,
  double? salePrice,
  double? costPrice,
  int? quantity,
  int? minQuantity,
}) async {
  final List<String> fields = [];
  final List<dynamic> values = [];

  if (barcode != null) {
    fields.add('barcode = ?');
    values.add(barcode);
  }
  if (name != null) {
    fields.add('name = ?');
    values.add(name);
  }
  if (description != _notPassed) {
    fields.add('description = ?');
    values.add(description is String ? description : null);
  }
  if (salePrice != null) {
    fields.add('sale_price = ?');
    values.add(salePrice);
  }
  if (costPrice != null) {
    fields.add('cost_price = ?');
    values.add(costPrice);
  }
  if (quantity != null) {
    fields.add('quantity = ?');
    values.add(quantity);
  }
  if (minQuantity != null) {
    fields.add('min_quantity = ?');
    values.add(minQuantity);
  }

  fields.add('updated_at = datetime(\'now\')');
  values.add(id);

  final query = 'UPDATE products SET ${fields.join(', ')} WHERE id = ?;';
  await db.rawUpdate(query, values);
}

Future<void> updateProductQuantity(
  Database db,
  int id,
  int newQty,
) async {
  await db.rawUpdate(
    'UPDATE products SET quantity = ?, updated_at = datetime(\'now\') WHERE id = ?;',
    [newQty, id],
  );
}

Future<void> deleteProduct(
  Database db,
  int id,
) async {
  await db.rawDelete(
    'DELETE FROM products WHERE id = ?;',
    [id],
  );
}

Future<List<Product>> searchProducts(
  Database db,
  int profileId,
  String query,
) async {
  final searchTerm = '%$query%';
  final result = await db.rawQuery(
    'SELECT * FROM products WHERE (name LIKE ? OR barcode LIKE ?) AND profile_id = ? AND is_registered = 1 ORDER BY name ASC;',
    [searchTerm, searchTerm, profileId],
  );
  return result.map((map) => Product.fromMap(map)).toList();
}

Future<void> registerProduct(
  Database db,
  int id,
) async {
  await db.rawUpdate(
    'UPDATE products SET is_registered = 1, updated_at = datetime(\'now\') WHERE id = ?;',
    [id],
  );
}
