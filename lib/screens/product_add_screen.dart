import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../db/database.dart';
import '../db/queries/products.dart';
import '../db/queries/movements.dart';
import '../state/app_state.dart';
import '../widgets/top_bar.dart';

class ProductAddScreen extends StatefulWidget {
  const ProductAddScreen({super.key, this.barcode});
  final String? barcode;

  @override
  State<ProductAddScreen> createState() => _ProductAddScreenState();
}

class _ProductAddScreenState extends State<ProductAddScreen> {
  late final TextEditingController _barcodeController;
  late final TextEditingController _nameController;
  late final TextEditingController _salePriceController;
  late final TextEditingController _costPriceController;

  @override
  void initState() {
    super.initState();
    _barcodeController = TextEditingController(text: widget.barcode ?? '');
    _nameController = TextEditingController();
    _salePriceController = TextEditingController();
    _costPriceController = TextEditingController();
  }

  @override
  void dispose() {
    _barcodeController.dispose();
    _nameController.dispose();
    _salePriceController.dispose();
    _costPriceController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    final appState = context.read<AppState>();
    if (appState.activeProfile == null) {
      return;
    }

    final barcode = _barcodeController.text;
    final name = _nameController.text;
    final salePrice = _salePriceController.text;
    final costPrice = _costPriceController.text;

    final isCashier = appState.activeProfile!.type == 'cashier';

    if (barcode.isEmpty || name.isEmpty) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('خطأ'),
            content: const Text('يرجى ملء جميع الحقول المطلوبة'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('موافق'))],
          ),
        );
      }
      return;
    }

    if (isCashier && (salePrice.isEmpty || costPrice.isEmpty)) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('خطأ'),
            content: const Text('يرجى ملء أسعار البيع والتكلفة'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('موافق'))],
          ),
        );
      }
      return;
    }

    final db = await initDatabase();
    final productId = await addProduct(
      db,
      profileId: appState.activeProfile!.id,
      barcode: barcode,
      name: name,
      salePrice: isCashier ? double.tryParse(salePrice) ?? 0 : 0,
      costPrice: isCashier ? double.tryParse(costPrice) ?? 0 : 0,
      quantity: 0,
      minQuantity: 0,
      isRegistered: 1,
      description: null,
    );

    await addMovement(
      db,
      productId: productId,
      type: 'in',
      quantity: 0,
      quantityBefore: 0,
      quantityAfter: 0,
      notes: 'إضافة منتج جديد',
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم إضافة المنتج بنجاح'),
          duration: Duration(seconds: 2),
        ),
      );
      context.go('/tabs');
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final isCashier = appState.activeProfile?.type == 'cashier';

    return Scaffold(
      backgroundColor: const Color(0xFFfaf9fe),
      body: Column(
        children: [
          TopBar(
                title: 'إضافة منتج',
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
                    children: [
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              'الباركود',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF414755),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _barcodeController,
                              textAlign: TextAlign.right,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                hintText: 'أدخل الباركود',
                                hintStyle: const TextStyle(
                                  color: Color(0xFF414755),
                                  fontSize: 14,
                                ),
                                filled: true,
                                fillColor: const Color(0xFFEBEEF2),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              style: const TextStyle(
                                color: Color(0xFF1a1b1f),
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              'الاسم',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF414755),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _nameController,
                              textAlign: TextAlign.right,
                              decoration: InputDecoration(
                                hintText: 'أدخل اسم المنتج',
                                hintStyle: const TextStyle(
                                  color: Color(0xFF414755),
                                  fontSize: 14,
                                ),
                                filled: true,
                                fillColor: const Color(0xFFEBEEF2),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              style: const TextStyle(
                                color: Color(0xFF1a1b1f),
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (isCashier) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'سعر البيع',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF414755),
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _salePriceController,
                                textAlign: TextAlign.right,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: InputDecoration(
                                  hintText: 'أدخل سعر البيع',
                                  hintStyle: const TextStyle(
                                    color: Color(0xFF414755),
                                    fontSize: 14,
                                  ),
                                  filled: true,
                                  fillColor: const Color(0xFFEBEEF2),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                                style: const TextStyle(
                                  color: Color(0xFF1a1b1f),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'سعر التكلفة',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF414755),
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _costPriceController,
                                textAlign: TextAlign.right,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: InputDecoration(
                                  hintText: 'أدخل سعر التكلفة',
                                  hintStyle: const TextStyle(
                                    color: Color(0xFF414755),
                                    fontSize: 14,
                                  ),
                                  filled: true,
                                  fillColor: const Color(0xFFEBEEF2),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                                style: const TextStyle(
                                  color: Color(0xFF1a1b1f),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      GestureDetector(
                        onTap: _handleSave,
                        child: Container(
                          margin: const EdgeInsets.only(top: 8, bottom: 24),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0058bc),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'حفظ المنتج',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                            textAlign: TextAlign.center,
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
