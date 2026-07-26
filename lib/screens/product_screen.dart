import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../main.dart';
import '../db/database.dart';
import '../db/queries/products.dart';
import '../db/queries/movements.dart';
import '../hooks/use_cart.dart';
import '../types/product.dart';

import '../widgets/top_bar.dart';

class ProductScreen extends StatefulWidget {
  const ProductScreen({
    super.key,
    this.id,
    this.isCashier = false,
  });

  final int? id;
  final bool isCashier;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> with RouteAware {
  final TextEditingController _editNameController = TextEditingController();
  final TextEditingController _editBarcodeController = TextEditingController();
  final TextEditingController _editSaleController = TextEditingController();
  final TextEditingController _editCostController = TextEditingController();
  final TextEditingController _editMinQtyController = TextEditingController();
  final TextEditingController _addQtyController = TextEditingController();
  final TextEditingController _removeQtyController = TextEditingController();

  Product? product;
  bool isLoaded = false;
  bool isEditing = false;
  bool isScanning = false;
  bool isScanningBarcode = false;
  String? actionType;
  String addQty = '1';
  String removeQty = '1';

  @override
  void initState() {
    super.initState();
    _loadProduct();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context)! as PageRoute<dynamic>);
  }

  @override
  void didPopNext() {
    if (!isScanning && !isScanningBarcode) {
      _loadProduct();
    }
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _editNameController.dispose();
    _editBarcodeController.dispose();
    _editSaleController.dispose();
    _editCostController.dispose();
    _editMinQtyController.dispose();
    _addQtyController.dispose();
    _removeQtyController.dispose();
    super.dispose();
  }

  Future<void> _loadProduct() async {
    if (widget.id == null) return;
    final db = await initDatabase();
    final loaded = await getProductById(db, widget.id!);
    setState(() {
      product = loaded;
      isLoaded = true;
      actionType = null;
      isEditing = false;
      isScanning = false;
      isScanningBarcode = false;
      addQty = '1';
      removeQty = '1';
    });
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartHook>();

    if (!isLoaded || product == null) {
      return const Scaffold(
        backgroundColor: Color(0xFFfaf9fe),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (isEditing) {
      _editNameController.text = product!.name;
      _editBarcodeController.text = product!.barcode;
      _editSaleController.text = product!.salePrice.toString();
      _editCostController.text = product!.costPrice.toString();
      _editMinQtyController.text = product!.minQuantity.toString();
      return Scaffold(
        backgroundColor: const Color(0xFFfaf9fe),
        body: Column(
          children: [
            TopBar(
              title: 'تعديل المنتج',
              onBackPress: () => setState(() => isEditing = false),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 448),
                    child: Column(
                      children: [
                        TextField(
                          controller: _editNameController,
                          onChanged: (value) => setState(() {}),
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          decoration: InputDecoration(
                            labelText: 'اسم المنتج',
                            labelStyle: const TextStyle(color: Color(0xFF414755)),
                            filled: true,
                            fillColor: const Color(0xFFEBEEF2),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            floatingLabelAlignment: FloatingLabelAlignment.center,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF1a1b1f),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _editBarcodeController,
                          onChanged: (value) => setState(() {}),
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          decoration: InputDecoration(
                            labelText: 'الباركود',
                            labelStyle: const TextStyle(color: Color(0xFF414755)),
                            filled: true,
                            fillColor: const Color(0xFFEBEEF2),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            suffixIcon: GestureDetector(
                              onTap: () {
                                setState(() => isScanningBarcode = true);
                              },
                              child: const Icon(
                                Icons.camera_alt,
                                color: Color(0xFF414755),
                              ),
                            ),
                            floatingLabelAlignment: FloatingLabelAlignment.center,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF1a1b1f),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _editSaleController,
                          onChanged: (value) => setState(() {}),
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: 'سعر البيع',
                            labelStyle: const TextStyle(color: Color(0xFF414755)),
                            filled: true,
                            fillColor: const Color(0xFFEBEEF2),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            floatingLabelAlignment: FloatingLabelAlignment.center,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF1a1b1f),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _editCostController,
                          onChanged: (value) => setState(() {}),
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: 'سعر التكلفة',
                            labelStyle: const TextStyle(color: Color(0xFF414755)),
                            filled: true,
                            fillColor: const Color(0xFFEBEEF2),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            floatingLabelAlignment: FloatingLabelAlignment.center,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF1a1b1f),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _editMinQtyController,
                          onChanged: (value) => setState(() {}),
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: 'حد التنبيه',
                            labelStyle: const TextStyle(color: Color(0xFF414755)),
                            filled: true,
                            fillColor: const Color(0xFFEBEEF2),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            floatingLabelAlignment: FloatingLabelAlignment.center,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF1a1b1f),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 24),
                        GestureDetector(
                          onTap: () async {
                            if (_editNameController.text.trim().isEmpty) {
                              return;
                            }

                            final db = await initDatabase();
                            await updateProduct(
                              db,
                              product!.id,
                              barcode: _editBarcodeController.text.trim(),
                              name: _editNameController.text.trim(),
                              salePrice: double.tryParse(_editSaleController.text) ?? 0,
                              costPrice: double.tryParse(_editCostController.text) ?? 0,
                              minQuantity: int.tryParse(_editMinQtyController.text) ?? 0,
                            );
                            await _loadProduct();
                          },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0058bc),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'حفظ التغييرات',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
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

    if (isScanningBarcode) {
      return Scaffold(
        backgroundColor: const Color(0xFFfaf9fe),
        body: Column(
          children: [
            TopBar(
              title: 'مسح الباركود',
              onBackPress: () => setState(() => isScanningBarcode = false),
            ),
            Expanded(
              child: MobileScanner(
                onDetect: (capture) {
                  final barcode = capture.barcodes.first.rawValue;
                  if (barcode != null) {
                    setState(() => isScanningBarcode = false);
                    _editBarcodeController.text = barcode;
                  }
                },
              ),
            ),
          ],
        ),
      );
    }

    if (actionType == 'in') {
      _addQtyController.text = addQty;
      return Scaffold(
        backgroundColor: const Color(0xFFfaf9fe),
        body: Column(
          children: [
            TopBar(
              title: 'إضافة كمية',
              onBackPress: () => setState(() => actionType = null),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 448),
                    child: Column(
                      children: [
                        Container(
                          margin: const EdgeInsets.only(bottom: 24),
                          padding: const EdgeInsets.all(24),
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildDetailRow('المنتج', product!.name),
                              _buildDetailRow('الباركود', product!.barcode),
                              _buildDetailRow('الكمية الحالية', product!.quantity.toString()),
                            ],
                          ),
                        ),
                        TextField(
                          controller: _addQtyController,
                          onChanged: (value) => setState(() => addQty = value),
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: 'الكمية المضافة',
                            labelStyle: const TextStyle(color: Color(0xFF414755)),
                            filled: true,
                            fillColor: const Color(0xFFEBEEF2),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            floatingLabelAlignment: FloatingLabelAlignment.center,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF1a1b1f),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 24),
                        GestureDetector(
                          onTap: () async {
                            final qty = int.tryParse(addQty);
                            if (qty == null || qty <= 0) return;

                            final db = await initDatabase();
                            final quantityBefore = product!.quantity;
                            final quantityAfter = quantityBefore + qty;
                            await updateProductQuantity(db, product!.id, quantityAfter);
                            await addMovement(
                              db,
                              productId: product!.id,
                              type: 'in',
                              quantity: qty,
                              quantityBefore: quantityBefore,
                              quantityAfter: quantityAfter,
                              notes: 'إضافة كمية يدوية',
                            );
                            await _loadProduct();
                          },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0058bc),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'تأكيد',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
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

    if (actionType == 'out') {
      _removeQtyController.text = removeQty;
      return Scaffold(
        backgroundColor: const Color(0xFFfaf9fe),
        body: Column(
          children: [
            TopBar(
              title: 'إزالة كمية',
              onBackPress: () => setState(() => actionType = null),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 448),
                    child: Column(
                      children: [
                        Container(
                          margin: const EdgeInsets.only(bottom: 24),
                          padding: const EdgeInsets.all(24),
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildDetailRow('المنتج', product!.name),
                              _buildDetailRow('الباركود', product!.barcode),
                              _buildDetailRow('الكمية الحالية', product!.quantity.toString()),
                            ],
                          ),
                        ),
                        TextField(
                          controller: _removeQtyController,
                          onChanged: (value) => setState(() => removeQty = value),
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: 'الكمية المزالة',
                            labelStyle: const TextStyle(color: Color(0xFF414755)),
                            filled: true,
                            fillColor: const Color(0xFFEBEEF2),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            floatingLabelAlignment: FloatingLabelAlignment.center,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF1a1b1f),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 24),
                        GestureDetector(
                          onTap: () async {
                            final qty = int.tryParse(removeQty);
                            if (qty == null || qty <= 0) return;

                            final db = await initDatabase();
                            final quantityBefore = product!.quantity;
                            final quantityAfter = quantityBefore - qty;
                            await updateProductQuantity(db, product!.id, quantityAfter);
                            await addMovement(
                              db,
                              productId: product!.id,
                              type: 'out',
                              quantity: qty,
                              quantityBefore: quantityBefore,
                              quantityAfter: quantityAfter,
                              notes: 'إزالة كمية يدوية',
                            );
                            await _loadProduct();
                          },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0058bc),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'تأكيد',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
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

    return Scaffold(
      backgroundColor: const Color(0xFFfaf9fe),
      body: Column(
        children: [
          TopBar(
                title: product!.name,
                onBackPress: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/tabs');
                  }
                },
                actions: !widget.isCashier
                    ? [
                        IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () => setState(() => isEditing = true),
                        ),
                      ]
                    : null,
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
                        margin: const EdgeInsets.only(bottom: 24),
                        padding: const EdgeInsets.all(24),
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
                        child: Column(
                          children: [
                            Text(
                              'الكمية الحالية',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF717785),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              product!.quantity.toString(),
                              style: const TextStyle(
                                fontSize: 48,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0058bc),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildDetailRow('الباركود', product!.barcode),
        if (widget.isCashier)
          _buildDetailRow('سعر البيع', '${product!.salePrice} ر.س'),
                              ],
                            ),
                            const SizedBox(height: 24),
                            Container(
                              margin: const EdgeInsets.only(top: 24),
                              padding: const EdgeInsets.only(top: 24),
                              decoration: BoxDecoration(
                                border: Border(
                                  top: BorderSide(color: const Color(0xFFEBEEF2), width: 1),
                                ),
                              ),
                              child: Row(
                                textDirection: TextDirection.rtl,
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: TextEditingController(text: addQty),
                                      onChanged: (value) => setState(() => addQty = value),
                                      textAlign: TextAlign.right,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      decoration: InputDecoration(
                                        hintText: '1',
                                        hintStyle: const TextStyle(
                                          color: Color(0xFF414755),
                                          fontSize: 14,
                                        ),
                                        filled: true,
                                        fillColor: const Color(0xFFEBEEF2),
                                        contentPadding:
                                            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () async {
                                        final qty = int.tryParse(addQty) ?? 1;
                                        await cart.addItem(product!, qty: qty);
                                        if (product!.isRegistered != 1) {
                                          final db = await initDatabase();
                                          await registerProduct(db, product!.id);
                                        }
                                        if (context.mounted) {
                                          showDialog(
                                            context: context,
                                            builder: (context) => AlertDialog(
                                              title: const Text('نجاح'),
                                              content: Text('تمت إضافة ${product!.name}'),
                                              actions: [
                                                TextButton(
                                                  onPressed: () {
                                                    Navigator.pop(context);
                                                    context.pop();
                                                  },
                                                  child: const Text('موافق'),
                                                ),
                                              ],
                                            ),
                                          );
                                        }
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF0058bc),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        alignment: Alignment.center,
                                        child: const Text(
                                          'إضافة إلى الفاتورة',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!widget.isCashier)
                        GestureDetector(
                          onTap: () => setState(() => actionType = 'in'),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF006e28),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'دخول بضاعة',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      if (!widget.isCashier)
                        GestureDetector(
                          onTap: () => setState(() => actionType = 'out'),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF894d00),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'خروج بضاعة',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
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

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        textDirection: TextDirection.rtl,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF717785),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF1a1b1f),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
