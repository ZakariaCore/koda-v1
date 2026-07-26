import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../hooks/use_cart.dart';
import '../state/app_state.dart';
import '../widgets/top_bar.dart';

class InvoiceNewScreen extends StatefulWidget {
  const InvoiceNewScreen({super.key});

  @override
  State<InvoiceNewScreen> createState() => _InvoiceNewScreenState();
}

class _InvoiceNewScreenState extends State<InvoiceNewScreen> {
  late final TextEditingController contactNameController;
  late final TextEditingController notesController;
  Map<int, String> quantityTextMap = {};
  late String selectedType;

  @override
  void initState() {
    super.initState();
    contactNameController = TextEditingController();
    notesController = TextEditingController();
    final appState = Provider.of<AppState>(context, listen: false);
    final isCashier = appState.activeProfile?.type == 'cashier';
    selectedType = isCashier ? 'cash_sale' : 'warehouse_in';
  }

  @override
  void dispose() {
    contactNameController.dispose();
    notesController.dispose();
    super.dispose();
  }

  void handleQuantityChange(int itemId, String text) {
    setState(() {
      quantityTextMap[itemId] = text;
    });
  }

  void handleQuantityEndEditing(CartHook cart, int itemId, int previousQty) {
    final text = quantityTextMap[itemId];
    final newQty = int.tryParse(text ?? '');

    if (newQty == null || newQty <= 0) {
      // Restore previous value
      setState(() {
        quantityTextMap[itemId] = previousQty.toString();
      });
    } else {
      // Update to new valid quantity
      cart.updateQty(itemId, newQty);
      setState(() {
        quantityTextMap[itemId] = newQty.toString();
      });
    }
  }

  Future<void> handleConfirmInvoice(CartHook cart, String selectedType) async {
    if (cart.items.isEmpty) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('خطأ'),
          content: const Text('الرجاء إضافة منتجات للفاتورة'),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('موافق'))],
        ),
      );
      return;
    }

    try {
      final invoiceId = await cart.confirmCart(
        selectedType,
        contactId: null,
        notes: notesController.text.trim().isEmpty ? null : notesController.text.trim(),
        contactName: contactNameController.text.trim().isEmpty ? null : contactNameController.text.trim(),
      );
      if (mounted) {
        context.go('/invoice/$invoiceId');
      }
    } catch (error) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('تحذير'),
          content: Text(error is Error ? error.toString() : 'حدث خطأ أثناء إنشاء الفاتورة'),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('موافق'))],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final cart = context.watch<CartHook>();
    final isCashier = appState.activeProfile?.type == 'cashier';

    final invoiceTypes = isCashier
        ? [
            {'type': 'cash_sale', 'label': 'بيع نقدي'},
            {'type': 'credit_sale', 'label': 'بيع آجل'},
            {'type': 'cash_purchase', 'label': 'شراء نقدي'},
            {'type': 'credit_purchase', 'label': 'شراء آجل'},
          ]
        : [
            {'type': 'warehouse_in', 'label': 'دخول بضاعة'},
            {'type': 'warehouse_out', 'label': 'خروج بضاعة'},
          ];

    return Scaffold(
      backgroundColor: const Color(0xFFfaf9fe),
      body: Column(
        children: [
          TopBar(
            title: 'مراجعة الفاتورة',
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
                        margin: const EdgeInsets.only(bottom: 20),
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
                            if (cart.items.isNotEmpty)
                              ...cart.items.map(
                                (item) => Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(12),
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
                                              item.productName,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: const Color(0xFF1a1b1f),
                                              ),
                                            ),
                                            if (isCashier)
                                              Padding(
                                                padding: const EdgeInsets.only(top: 4),
                                                child: Text(
                                                  '${item.unitPrice.toStringAsFixed(2)} ر.س / وحدة',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: const Color(0xFF717785),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Row(
                                        textDirection: TextDirection.rtl,
                                        children: [
                                          SizedBox(
                                            width: 50,
                                            height: 40,
                                            child: TextField(
                                              controller: TextEditingController(
                                                text: quantityTextMap[item.id] ?? item.quantity.toString(),
                                              ),
                                              onChanged: (text) => handleQuantityChange(item.id!, text),
                                              onEditingComplete: () => handleQuantityEndEditing(cart, item.id!, item.quantity),
                                              onTapOutside: (_) => handleQuantityEndEditing(cart, item.id!, item.quantity),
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
                                                color: const Color(0xFF1a1b1f),
                                              ),
                                            ),
                                          ),
                                          if (isCashier)
                                            Padding(
                                              padding: const EdgeInsets.only(left: 12, right: 12),
                                              child: SizedBox(
                                                width: 70,
                                                child: Text(
                                                  (item.quantity * item.unitPrice).toStringAsFixed(2),
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                    color: const Color(0xFF0058bc),
                                                  ),
                                                  textAlign: TextAlign.left,
                                                ),
                                              ),
                                            ),
                                          IconButton(
                                            padding: const EdgeInsets.all(4),
                                            constraints: const BoxConstraints(),
                                            icon: const Text('❌', style: TextStyle(fontSize: 18)),
                                            onPressed: () => cart.removeItem(item.id!),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              Padding(
                                padding: const EdgeInsets.all(20),
                                child: Text(
                                  'لا توجد منتجات في الفاتورة',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: const Color(0xFF717785),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (isCashier)
                        Container(
                          margin: const EdgeInsets.only(bottom: 20),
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
                                'الإجمالي',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF414755),
                                ),
                              ),
                              Text(
                                '${cart.totalAmount.toStringAsFixed(2)} ر.س',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0058bc),
                                ),
                              ),
                            ],
                          ),
                        ),
                      Container(
                        margin: const EdgeInsets.only(bottom: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'نوع الفاتورة',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1a1b1f),
                              ),
                              textAlign: TextAlign.right,
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              textDirection: TextDirection.rtl,
                              children: invoiceTypes.map(
                                (option) {
                                  final isSelected = option['type'] == selectedType;
                                  return GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        selectedType = option['type'] as String;
                                      });
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: isSelected ? const Color(0xFF0058bc) : const Color(0xFFe3e2e7),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        option['label'] as String,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: isSelected ? Colors.white : const Color(0xFF414755),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ).toList(),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.only(bottom: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'الجهة',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1a1b1f),
                              ),
                              textAlign: TextAlign.right,
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: contactNameController,
                              textAlign: TextAlign.right,
                              decoration: InputDecoration(
                                hintText: 'الجهة (اختياري)',
                                hintStyle: TextStyle(
                                  fontSize: 14,
                                  color: const Color(0xFF414755),
                                ),
                                filled: true,
                                fillColor: const Color(0xFFEBEEF2),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              ),
                              style: TextStyle(
                                fontSize: 14,
                                color: const Color(0xFF1a1b1f),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.only(bottom: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'ملاحظات',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1a1b1f),
                              ),
                              textAlign: TextAlign.right,
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: notesController,
                              textAlign: TextAlign.right,
                              maxLines: null,
                              minLines: 5,
                              decoration: InputDecoration(
                                hintText: 'أضف ملاحظات للفاتورة...',
                                hintStyle: TextStyle(
                                  fontSize: 14,
                                  color: const Color(0xFF414755),
                                ),
                                filled: true,
                                fillColor: const Color(0xFFEBEEF2),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              ),
                              style: TextStyle(
                                fontSize: 14,
                                color: const Color(0xFF1a1b1f),
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => handleConfirmInvoice(cart, selectedType),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 24),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0058bc),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'تأكيد الفاتورة',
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
