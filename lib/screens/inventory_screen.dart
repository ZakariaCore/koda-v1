import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../db/database.dart';
import '../db/queries/products.dart';
import '../types/product.dart';
import '../widgets/top_bar.dart';
import '../widgets/drawer.dart';
import '../state/app_state.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  List<Product> _products = [];
  List<Product> _filteredProducts = [];
  final TextEditingController _searchController = TextEditingController();
  bool _isDrawerOpen = false;

  @override
  void initState() {
    super.initState();
    final appState = context.read<AppState>();
    if (appState.activeProfile != null) {
      _loadProducts();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = context.watch<AppState>();
    if (appState.activeProfile != null) {
      _loadProducts();
    }
  }

  Future<void> _loadProducts() async {
    final appState = context.read<AppState>();
    if (appState.activeProfile == null) return;
    final db = await initDatabase();
    final productsList = await getAllProducts(db, appState.activeProfile!.id);
    setState(() {
      _products = productsList;
      _filteredProducts = productsList;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _handleSearch(String query) {
    if (query.trim().isEmpty) {
      setState(() {
        _filteredProducts = _products;
      });
    } else {
      final lowerQuery = query.toLowerCase();
      final filtered = _products.where((product) {
        return product.name.toLowerCase().contains(lowerQuery) || product.barcode.contains(query);
      }).toList();
      setState(() {
        _filteredProducts = filtered;
      });
    }
  }

  String _getStockStatus(Product product) {
    if (product.quantity == 0) {
      return 'out_of_stock';
    } else if (product.quantity <= product.minQuantity) {
      return 'low_stock';
    } else {
      return 'available';
    }
  }

  TextStyle _getQuantityStyle(String status) {
    switch (status) {
      case 'out_of_stock':
        return const TextStyle(
          fontSize:24,
          fontWeight: FontWeight.w700,
          color: Color(0xFF717786),
        );
      case 'low_stock':
        return const TextStyle(
          fontSize:24,
          fontWeight: FontWeight.w700,
          color: Color(0xFFba1a1a),
        );
      default:
        return const TextStyle(
          fontSize:24,
          fontWeight: FontWeight.w700,
          color: Color(0xFF0058bc),
        );
    }
  }

  BoxDecoration _getBadgeStyle(String status) {
    switch (status) {
      case 'out_of_stock':
        return BoxDecoration(
          color: const Color(0xFFe3e2e7),
          borderRadius: BorderRadius.circular(999),
        );
      case 'low_stock':
        return BoxDecoration(
          color: const Color(0xFFffdad6),
          borderRadius: BorderRadius.circular(999),
        );
      default:
        return BoxDecoration(
          color: const Color(0xFF6ffb85),
          borderRadius: BorderRadius.circular(999),
        );
    }
  }

  TextStyle _getBadgeTextStyle(String status) {
    switch (status) {
      case 'out_of_stock':
        return const TextStyle(
          fontSize:10,
          fontWeight: FontWeight.w600,
          color: Color(0xFF414755),
        );
      case 'low_stock':
        return const TextStyle(
          fontSize:10,
          fontWeight: FontWeight.w600,
          color: Color(0xFF93000a),
        );
      default:
        return const TextStyle(
          fontSize:10,
          fontWeight: FontWeight.w600,
          color: Color(0xFF002107),
        );
    }
  }

  String _getStockText(String status) {
    switch (status) {
      case 'out_of_stock':
        return 'نفد المخزون';
      case 'low_stock':
        return 'مخزون منخفض';
      default:
        return 'متوفر';
    }
  }

  @override
  Widget build(BuildContext context) {
    final lowStockCount = _filteredProducts.where((item) =>
      item.quantity <= item.minQuantity && item.minQuantity > 0
    ).length;

    return Scaffold(
      backgroundColor: const Color(0xFFfaf9fe),
      body: Stack(
        children: [
          Column(
            children: [
              TopBar(
                title: "المخزون",
                onMenuPress: () => setState(() => _isDrawerOpen = true),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(left: 16, right:16, top:64, bottom:32),
                  child: Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth:448),
                      child: Column(
                        children: [
                          // Search Container
                          Container(
                            margin: const EdgeInsets.only(bottom:16),
                            child: Stack(
                              alignment: Alignment.centerRight,
                              children: [
                                TextField(
                                  controller: _searchController,
                                  style: const TextStyle(
                                    fontSize:14,
                                    color: Color(0xFF1a1b1f),
                                  ),
                                  textAlign: TextAlign.right,
                                  decoration: InputDecoration(
                                    hintText: "بحث عن منتج أو باركود...",
                                    contentPadding: const EdgeInsets.only(
                                      left: 16,
                                      right: 48,
                                      top:12,
                                      bottom:12,
                                    ),
                                    filled: true,
                                    fillColor: const Color(0xFFEBEEF2),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                  onChanged: _handleSearch,
                                ),
                                const Positioned(
                                  right:16,
                                  child: Text('🔍', style: TextStyle(fontSize:20, color: Color(0xFF717786))),
                                ),
                              ],
                            ),
                          ),
                          // Low Stock Warning Banner
                          if (lowStockCount > 0)
                            Container(
                              margin: const EdgeInsets.only(bottom:16),
                              decoration: BoxDecoration(
                                color: const Color(0xFFffdad6),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFffb4ab),
                                  width:1,
                                ),
                              ),
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                textDirection: TextDirection.rtl,
                                children: [
                                  const Text('⚠️', style: TextStyle(fontSize:20)),
                                  const SizedBox(width:8),
                                  Text(
                                    '$lowStockCount منتج تحت الحد الأدنى',
                                    style: const TextStyle(
                                      fontSize:14,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF93000a),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          // Header
                          Container(
                            margin: const EdgeInsets.only(bottom:12),
                            padding: const EdgeInsets.symmetric(horizontal:4),
                            child: Row(
                              textDirection: TextDirection.rtl,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  "إجمالي العناصر (${_filteredProducts.length})",
                                  style: const TextStyle(
                                    fontSize:17,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1a1b1f),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {},
                                  child: Row(
                                    textDirection: TextDirection.rtl,
                                    children: [
                                      const Text('🔽', style: TextStyle(fontSize:18, color: Color(0xFF0058bc))),
                                      const SizedBox(width:4),
                                      const Text(
                                        'تصفية',
                                        style: TextStyle(
                                          fontSize:12,
                                          fontWeight: FontWeight.w500,
                                          color: Color(0xFF0058bc),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Product List
                          if (_filteredProducts.isNotEmpty)
                            Column(
                              children: [
                                for (final product in _filteredProducts)
                                  GestureDetector(
                                    onTap: () => context.go('/product/${product.id}'),
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom:12),
                                      decoration: BoxDecoration(
                                        color: const Color(0xffffffff),
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(0x14000000),
                                            blurRadius: 8,
                                            offset: const Offset(0,2),
                                          ),
                                        ],
                                        border: Border(
                                          right: _getStockStatus(product) == 'low_stock'
                                            ? const BorderSide(
                                                width:4,
                                                color: Color(0xFFba1a1a),
                                              )
                                            : BorderSide.none,
                                        ),
                                      ),
                                      padding: const EdgeInsets.all(16),
                                      child: Row(
                                        textDirection: TextDirection.rtl,
                                        children: [
                                          Container(
                                            width:48,
                                            height:48,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFe3e2e7),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                          ),
                                          const SizedBox(width:16),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              textDirection: TextDirection.rtl,
                                              children: [
                                                Text(
                                                  product.name,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize:17,
                                                    fontWeight: FontWeight.w600,
                                                    color: Color(0xFF1a1b1f),
                                                  ),
                                                ),
                                                const SizedBox(height:4),
                                                Text(
                                                  '#${product.barcode}',
                                                  style: const TextStyle(
                                                    fontSize:11,
                                                    fontWeight: FontWeight.w600,
                                                    color: Color(0xFF717786),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width:16),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                product.quantity.toString().padLeft(2,'0'),
                                                style: _getQuantityStyle(_getStockStatus(product)),
                                              ),
                                              const SizedBox(height:4),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal:8, vertical:2),
                                                decoration: _getBadgeStyle(_getStockStatus(product)),
                                                child: Text(
                                                  _getStockText(_getStockStatus(product)),
                                                  style: _getBadgeTextStyle(_getStockStatus(product)),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            )
                          else
                            Container(
                              padding: const EdgeInsets.all(32),
                              child: const Text(
                                'لا توجد منتجات',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize:16,
                                  color: Color(0xFF717786),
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
          AppDrawer(
            activeScreen: 'inventory',
            isOpen: _isDrawerOpen,
            onClose: () => setState(() => _isDrawerOpen = false),
          ),
        ],
      ),
    );
  }
}
