import 'package:flutter/foundation.dart';
import '../db/database.dart';
import '../db/queries/invoices.dart';
import '../db/queries/movements.dart';
import '../db/queries/products.dart';
import '../types/product.dart';
import '../types/invoice_item.dart';

class CartHook extends ChangeNotifier {
  int? _draftId;
  List<InvoiceItemWithProduct> _items = [];
  int _itemCount = 0;
  num _totalAmount = 0;
  int? _profileId;

  int? get draftId => _draftId;
  List<InvoiceItemWithProduct> get items => _items;
  int get itemCount => _itemCount;
  num get totalAmount => _totalAmount;
  int? get profileId => _profileId;

  CartHook({int? profileId}) {
    _profileId = profileId;
    refreshCart();
  }

  void updateProfileId(int? profileId) {
    if (_profileId != profileId) {
      _profileId = profileId;
      refreshCart();
    }
  }

  Future<void> refreshCart() async {
    final db = await initDatabase();

    if (_profileId == null) {
      _draftId = null;
      _items = [];
      _itemCount = 0;
      _totalAmount = 0;
      notifyListeners();
      return;
    }

    final draft = await getDraftWithItems(db, _profileId!);

    if (draft != null) {
      _draftId = draft['id'] as int?;
      _items = (draft['items'] as List<dynamic>)
          .map((item) => InvoiceItemWithProduct.fromMap(item as Map<String, dynamic>))
          .toList();
      _itemCount = _items.fold(0, (sum, item) => sum + item.quantity);
      _totalAmount = _items.fold(0.0, (sum, item) => sum + item.total);
    } else {
      _draftId = null;
      _items = [];
      _itemCount = 0;
      _totalAmount = 0;
    }

    notifyListeners();
  }

  Future<String> addItem(Product product, {int qty = 1}) async {
    final db = await initDatabase();

    if (_profileId == null) {
      throw Exception('لا يوجد حساب نشط');
    }

    final draft = await getOrCreateDraft(db, _profileId!);
    _draftId = draft['id'] as int?;

    final draftWithItems = await getDraftWithItems(db, _profileId!);
    Map<String, dynamic>? existingItem;
    if (draftWithItems?['items'] != null) {
      for (final item in draftWithItems!['items'] as List<dynamic>) {
        final itemMap = item as Map<String, dynamic>;
        if (itemMap['product_id'] == product.id) {
          existingItem = itemMap;
          break;
        }
      }
    }

    if (existingItem != null) {
      final newQuantity = (existingItem['quantity'] as int) + qty;
      await updateInvoiceItem(db, existingItem['id'] as int, newQuantity);
    } else {
      await addInvoiceItem(
        db,
        _draftId!,
        productId: product.id,
        quantity: qty,
        unitPrice: product.salePrice.toDouble(),
      );
    }

    await refreshCart();
    return product.name;
  }

  Future<void> removeItem(int itemId) async {
    final db = await initDatabase();
    await removeInvoiceItem(db, itemId);
    await refreshCart();
  }

  Future<void> updateQty(int itemId, int newQty) async {
    final db = await initDatabase();
    if (newQty <= 0) {
      await removeInvoiceItem(db, itemId);
    } else {
      await updateInvoiceItem(db, itemId, newQty);
    }
    await refreshCart();
  }

  Future<int> confirmCart(
    String invoiceType, {
    int? contactId,
    String? notes,
    String? contactName,
  }) async {
    final db = await initDatabase();

    if (_profileId == null) {
      throw Exception('لا يوجد حساب نشط');
    }

    int? draftIdToUse = _draftId;

    if (draftIdToUse == null) {
      final draft = await getOrCreateDraft(db, _profileId!);
      draftIdToUse = draft['id'] as int;
    }

    await db.rawUpdate(
      'UPDATE invoices SET type = ?, contact_id = ?, notes = ?, contact_name = ? WHERE id = ?;',
      [invoiceType, contactId, notes, contactName, draftIdToUse],
    );

    final draftWithItems = await getDraftWithItems(db, _profileId!);
    if (draftWithItems == null || (draftWithItems['items'] as List).isEmpty) {
      throw Exception('Cart is empty');
    }

    final movementType = (invoiceType == 'cash_purchase' ||
            invoiceType == 'credit_purchase' ||
            invoiceType == 'warehouse_in')
        ? 'in'
        : 'out';

    // Validate quantity for outgoing movements
    for (final item in draftWithItems['items'] as List<dynamic>) {
      final itemMap = item as Map<String, dynamic>;
      final product = await getProductById(db, itemMap['product_id'] as int);
      if (product != null) {
        final isOutType = invoiceType == 'cash_sale' ||
            invoiceType == 'credit_sale' ||
            invoiceType == 'warehouse_out';
        if (isOutType && (itemMap['quantity'] as int) > product.quantity) {
          throw Exception(
              'الكمية المتوفرة من "${itemMap['product_name']}" هي ${product.quantity} — المطلوب: ${itemMap['quantity']}');
        }
      }
    }

    await completeInvoice(db, draftIdToUse);

    for (final item in draftWithItems['items'] as List<dynamic>) {
      final itemMap = item as Map<String, dynamic>;
      final product = await getProductById(db, itemMap['product_id'] as int);
      if (product != null) {
        final quantityBefore = product.quantity;
        final quantityAfter = movementType == 'in'
            ? quantityBefore + (itemMap['quantity'] as int)
            : quantityBefore - (itemMap['quantity'] as int);

        await updateProductQuantity(db, product.id, quantityAfter);
        if (product.isRegistered == 0) {
          await registerProduct(db, product.id);
        }
        await addMovement(
          db,
          productId: product.id,
          invoiceId: draftIdToUse,
          type: movementType,
          quantity: itemMap['quantity'] as int,
          quantityBefore: quantityBefore,
          quantityAfter: quantityAfter,
          notes: notes,
        );
      }
    }

    _draftId = null;
    _items = [];
    _itemCount = 0;
    _totalAmount = 0;
    notifyListeners();

    return draftIdToUse;
  }

  Future<void> clearCart() async {
    final db = await initDatabase();

    if (_profileId == null) {
      throw Exception('لا يوجد حساب نشط');
    }

    final draft = await getOrCreateDraft(db, _profileId!);
    await clearDraft(db, draft['id'] as int);
    await refreshCart();
  }
}
