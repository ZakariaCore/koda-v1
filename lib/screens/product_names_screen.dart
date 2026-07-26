import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../db/database.dart';
import '../db/queries/products.dart';
import '../types/product.dart';
import '../widgets/top_bar.dart';
import '../state/app_state.dart';

class ProductNamesScreen extends StatefulWidget {
  const ProductNamesScreen({super.key});

  @override
  State<ProductNamesScreen> createState() => _ProductNamesScreenState();
}

class _ProductNamesScreenState extends State<ProductNamesScreen> with RouteAware {
  List<Product> products = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      routeObserver.subscribe(this, route);
    }
    final appState = Provider.of<AppState>(context, listen: false);
    if (appState.activeProfile != null) {
      loadProducts();
    }
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() {
    super.didPopNext();
    final appState = Provider.of<AppState>(context, listen: false);
    if (appState.activeProfile != null) {
      loadProducts();
    }
  }

  Future<void> loadProducts() async {
    final appState = Provider.of<AppState>(context, listen: false);
    final db = await initDatabase();
    final allProducts = await getAllProducts(db, appState.activeProfile!.id, onlyRegistered: false);
    setState(() {
      products = allProducts;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFfaf9fe),
      body: Column(
        children: [
          TopBar(
            title: 'أسماء المواد',
            onBackPress: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/tabs');
              }
            },
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 16),
              itemCount: products.length,
              itemBuilder: (context, index) {
                final item = products[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        offset: const Offset(0, 2),
                        blurRadius: 8,
                        spreadRadius: 0,
                      ),
                    ],
                  ),
                  child: Row(
                    textDirection: TextDirection.rtl,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          textDirection: TextDirection.rtl,
                          children: [
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1a1b1f),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '#${item.barcode}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF717786),
                                letterSpacing: 0.05,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      GestureDetector(
                        onTap: () {
                          context.go('/product/quick-add?id=${item.id}');
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEBEEF2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'تعديل',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0058bc),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('حذف المادة'),
                              content: Text('هل تريد حذف "${item.name}" نهائياً؟'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('إلغاء'),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    Navigator.pop(context);
                                    final db = await initDatabase();
                                    await deleteProduct(db, item.id);
                                    await loadProducts();
                                  },
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFFba1a1a),
                                  ),
                                  child: const Text('حذف'),
                                ),
                              ],
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFba1a1a).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'حذف',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFba1a1a),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
