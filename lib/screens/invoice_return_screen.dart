import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../db/database.dart';
import '../db/queries/invoices.dart';
import '../db/queries/products.dart';
import '../db/queries/movements.dart';
import '../state/app_state.dart';
import '../widgets/top_bar.dart';

class InvoiceReturnScreen extends StatefulWidget {
  const InvoiceReturnScreen({super.key, required this.id});
  final String id;

  @override
  State<InvoiceReturnScreen> createState() => _InvoiceReturnScreenState();
}

class _InvoiceReturnScreenState extends State<InvoiceReturnScreen> {
  Map<String, dynamic>? originalInvoice;
  Map<int, int> returnQuantities = {};
  Map<int, int> previousReturns = {};
  final Map<int, TextEditingController> _quantityControllers = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final appState = Provider.of<AppState>(context, listen: false);
    if (appState.activeProfile == null || widget.id.isEmpty) return;
    final db = await initDatabase();
    final invoiceId = int.tryParse(widget.id);
    if (invoiceId == null) return;
    final invoice = await getInvoiceById(db, invoiceId);
    if (invoice == null) {
      return;
    }
    final returns = await getReturnMovementsForInvoice(db, invoiceId);
    final previousReturnsMap = <int, int>{};
    for (final mov in returns) {
      final productId = mov['product_id'] as int;
      previousReturnsMap[productId] = (previousReturnsMap[productId] ?? 0) + (mov['quantity'] as int);
    }
    final initialQuantities = <int, int>{};
    final items = invoice['items'] as List<dynamic>;
    for (final item in items) {
      initialQuantities[item['id'] as int] = 0;
      _quantityControllers[item['id'] as int] = TextEditingController(text: '0');
    }
    setState(() {
      originalInvoice = invoice;
      previousReturns = previousReturnsMap;
      returnQuantities = initialQuantities;
    });
  }

  Future<void> handleConfirmReturn() async {
    if (originalInvoice == null) return;
    final appState = Provider.of<AppState>(context, listen: false);
    if (appState.activeProfile == null) return;
    final db = await initDatabase();

    final itemsToReturn = returnQuantities.entries.where((entry) => entry.value > 0).toList();
    if (itemsToReturn.isEmpty) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('خطأ'),
          content: const Text('الرجاء إدخال كمية للاسترجاع على الأقل'),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('موافق'))],
        ),
      );
      return;
    }

    final isSale = originalInvoice!['type'] == 'cash_sale' || originalInvoice!['type'] == 'credit_sale';
    final items = originalInvoice!['items'] as List<dynamic>;

    // First validation pass
    for (final entry in itemsToReturn) {
      final itemId = entry.key;
      final qty = entry.value;
      final item = items.firstWhere((i) => i['id'] == itemId, orElse: () => null);
      if (item == null) continue;

      final productId = item['product_id'] as int;
      final alreadyReturned = previousReturns[productId] ?? 0;
      final remainingQty = (item['quantity'] as int) - alreadyReturned;

      if (qty > remainingQty) {
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('خطأ'),
            content: Text('الكمية المتاحة للاسترجاع من "${item['product_name']}" هي $remainingQty فقط'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('موافق'))],
          ),
        );
        return;
      }
    }

    // Execution pass
    for (final entry in itemsToReturn) {
      final itemId = entry.key;
      final qty = entry.value;
      final item = items.firstWhere((i) => i['id'] == itemId, orElse: () => null);
      if (item == null) continue;
      final productId = item['product_id'] as int;
      final product = await getProductById(db, productId);
      if (product == null) continue;

      final movementType = isSale ? 'in' : 'out';
      final quantityBefore = product.quantity;
      final newQuantity = isSale ? product.quantity + qty : product.quantity - qty;

      await updateProductQuantity(db, productId, newQuantity);
      await addMovement(
        db,
        productId: productId,
        type: movementType,
        quantity: qty,
        quantityBefore: quantityBefore,
        quantityAfter: newQuantity,
        notes: 'استرجاع من فاتورة #${originalInvoice!['id']}',
      );
    }

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تم'),
        content: const Text('تم الاسترجاع بنجاح'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              context.go('/tabs/history');
            },
            child: const Text('موافق'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    for (final controller in _quantityControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (originalInvoice == null) {
      return Scaffold(
        backgroundColor: const Color(0xFFfaf9fe),
        body: Column(
          children: [
            TopBar(
              title: 'استرجاع بضاعة',
              onBackPress: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/tabs');
              }
            },
            ),
            Expanded(
              child: Center(
                child: Text(
                  'الفاتورة غير موجودة',
                  style: TextStyle(
                    fontSize: 16,
                    color: const Color(0xFFba1a1a),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final items = originalInvoice!['items'] as List<dynamic>;

    return Scaffold(
      backgroundColor: const Color(0xFFfaf9fe),
      body: Column(
        children: [
          TopBar(
            title: 'استرجاع بضاعة',
            onBackPress: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/tabs');
              }
            },
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 24),
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 448),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              offset: const Offset(0, 2),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: Row(
                          textDirection: TextDirection.rtl,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'فاتورة أصلية',
                              style: TextStyle(
                                fontSize: 14,
                                color: const Color(0xFF414755),
                              ),
                            ),
                            Text(
                              '#${originalInvoice!['id']} - ${originalInvoice!['contact_name'] ?? 'بدون جهة'}',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1a1b1f),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'المنتجات',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1a1b1f),
                              ),
                              textAlign: TextAlign.right,
                            ),
                            const SizedBox(height: 12),
                            ...items.map(
                              (item) {
                                final itemId = item['id'] as int;
                                final productId = item['product_id'] as int;
                                final productName = item['product_name'] as String;
                                final originalQty = item['quantity'] as int;
                                final alreadyReturned = previousReturns[productId] ?? 0;
                                final remainingQty = originalQty - alreadyReturned;

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.08),
                                        offset: const Offset(0, 2),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    textDirection: TextDirection.rtl,
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              productName,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: const Color(0xFF1a1b1f),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'الكمية الأصلية: $originalQty | المسترجعة سابقاً: $alreadyReturned',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: const Color(0xFF727784),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (remainingQty > 0)
                                        Row(
                                          textDirection: TextDirection.rtl,
                                          children: [
                                            Text(
                                              'المرتجع:',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: const Color(0xFF414755),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            SizedBox(
                                              width: 60,
                                              child: TextField(
                                                controller: _quantityControllers[itemId],
                                                keyboardType: TextInputType.number,
                                                textAlign: TextAlign.center,
                                                decoration: InputDecoration(
                                                  filled: true,
                                                  fillColor: const Color(0xFFEBEEF2),
                                                  border: OutlineInputBorder(
                                                    borderRadius: BorderRadius.circular(8),
                                                    borderSide: BorderSide.none,
                                                  ),
                                                  contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                                ),
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  color: const Color(0xFF1a1b1f),
                                                ),
                                                onChanged: (text) {
                                                  final qty = text.isEmpty ? 0 : int.tryParse(text) ?? 0;
                                                  final clampedQty = qty.clamp(0, remainingQty);
                                                  setState(() {
                                                    returnQuantities[itemId] = clampedQty;
                                                  });
                                                  _quantityControllers[itemId]?.text = clampedQty.toString();
                                                },
                                              ),
                                            ),
                                          ],
                                        )
                                      else
                                        Text(
                                          'تم استرجاعه بالكامل',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: const Color(0xFF9aa3af),
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: handleConfirmReturn,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 24),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0058bc),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'تأكيد الاسترجاع ✅',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
