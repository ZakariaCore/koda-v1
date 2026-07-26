import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:web/web.dart' as web_dom show HTMLDivElement, HTMLScriptElement, window;
import '../db/database.dart';
import '../db/queries/products.dart';
import '../types/product.dart';
import '../widgets/top_bar.dart';
import '../widgets/drawer.dart';
import '../hooks/use_cart.dart';
import '../state/app_state.dart';

@JS()
external void initializeScannerInDiv(JSString divId);

@JS()
external void stopScanner();

@JS()
external void setBarcodeCallback(JSFunction callback);

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  String _barcode = '';
  bool _isCameraOpen = false;
  bool _isDrawerOpen = false;
  List<Product> _searchResults = [];
  bool _showResults = false;
  bool _toastVisible = false;
  String _toastMessage = '';
  Timer? _toastTimer;
  MobileScannerController? _scannerController;

  // Web-only camera state
  String? _webViewType;
  bool _webQrScannerStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CartHook>().refreshCart();
    });
  }

  Future<void> _initWebCamera() async {
    try {
      // Create div for html5-qrcode
      final divId = 'qr-reader-${DateTime.now().millisecondsSinceEpoch}';
      final div = web_dom.HTMLDivElement()
        ..id = divId
        ..style.width = '100%'
        ..style.height = '100%';

      // Add script inside div to initialize scanner once div is in DOM
      final script = web_dom.HTMLScriptElement()
        ..text = '''
          (function() {
            const targetDivId = '$divId';
            console.log('Looking for div:', targetDivId);
            const checkAndInit = function() {
              const found = document.getElementById(targetDivId);
              console.log('Div found?', !!found, targetDivId);
              if (found) {
                console.log('Calling initializeScannerInDiv now');
                window.initializeScannerInDiv('$divId');
              } else {
                setTimeout(checkAndInit, 100);
              }
            };
          
            checkAndInit();
          })();
        ''';
      div.append(script);

      // Register the platform view
      final viewType = divId;
      if (kIsWeb) {
        ui.platformViewRegistry.registerViewFactory(
          viewType,
          (_) => div,
        );
      }

      setState(() {
        _webViewType = viewType;
      });

      // Set the callback right away
      if (kIsWeb) {
        final jsCallback = (JSAny decodedTextJs) {
          final decodedText = decodedTextJs.dartify() as String;
          if (!_webQrScannerStarted) return;
          _webQrScannerStarted = false;
          _stopWebCamera();
          if (mounted) {
            setState(() {
              _isCameraOpen = false;
            });
          }
          _handleBarcode(decodedText);
        }.toJS;
        setBarcodeCallback(jsCallback);
      }

      _webQrScannerStarted = true;
    } catch (e) {
      _showToast('خطأ في فتح الكاميرا: $e');
      setState(() {
        _isCameraOpen = false;
      });
    }
  }

  void _stopWebCamera() {
    if (kIsWeb) {
      stopScanner();
    }
    _webQrScannerStarted = false;
    if (!mounted) return;
    setState(() {
      _webViewType = null;
    });
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _scannerController?.dispose();
    if (kIsWeb) {
      stopScanner();
    }
    super.dispose();
  }

  void _showToast(String message) {
    setState(() {
      _toastMessage = message;
      _toastVisible = true;
    });
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(seconds: 2), () {
      setState(() {
        _toastVisible = false;
      });
    });
  }

  Future<void> _handleBarcode(String code) async {
    final appState = context.read<AppState>();
    if (code.trim().isEmpty || appState.activeProfile == null) return;
    if (code.trim().startsWith('INV-')) {
      final invoiceId = code.trim().replaceFirst('INV-', '');
      if (mounted) context.go('/invoice/$invoiceId');
      return;
    }

    final db = await initDatabase();
    final product = await getProductByBarcode(db, appState.activeProfile!.id, code.trim());
    if (product != null) {
      if (!mounted) return;
      final cartHook = context.read<CartHook>();
      final productName = await cartHook.addItem(product);
      if (product.isRegistered == 0) {
        await registerProduct(db, product.id);
      }
      _showToast('تمت إضافة $productName');
    } else {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('المنتج غير موجود'),
            content: const Text('هل تريد إضافة منتج جديد؟'),
            actions: [
              TextButton(
                onPressed: () => context.pop(),
                child: const Text('إلغاء'),
              ),
              TextButton(
                onPressed: () => context.go('/product/quick-add?barcode=${code.trim()}'),
                child: const Text('إضافة'),
              ),
            ],
          ),
        );
      }
    }
  }

  Future<void> _handleSearch() async {
    final appState = context.read<AppState>();
    if (_barcode.trim().isEmpty || appState.activeProfile == null) return;
    if (_barcode.trim().startsWith('INV-')) {
      final invoiceId = _barcode.trim().replaceFirst('INV-', '');
      if (mounted) context.go('/invoice/$invoiceId');
      setState(() {
        _searchResults = [];
        _showResults = false;
      });
      return;
    }

    final db = await initDatabase();
    final product = await getProductByBarcode(db, appState.activeProfile!.id, _barcode.trim());
    if (product != null) {
      if (mounted) context.go('/product/${product.id}');
      setState(() {
        _searchResults = [];
        _showResults = false;
      });
      return;
    }

    final results = await searchProducts(db, appState.activeProfile!.id, _barcode.trim());
    if (results.length == 1) {
      if (mounted) context.go('/product/${results[0].id}');
      setState(() {
        _searchResults = [];
        _showResults = false;
      });
    } else if (results.length > 1) {
      setState(() {
        _searchResults = results;
        _showResults = true;
      });
    } else {
      setState(() {
        _searchResults = [];
        _showResults = false;
      });
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('المنتج غير موجود'),
            content: const Text('هل تريد إضافة منتج جديد؟'),
            actions: [
              TextButton(
                onPressed: () => context.pop(),
                child: const Text('إلغاء'),
              ),
              TextButton(
                onPressed: () => context.go('/product/quick-add?barcode=${_barcode.trim()}'),
                child: const Text('إضافة'),
              ),
            ],
          ),
        );
      }
    }
  }

  void _handleSelectProduct(Product product) {
    context.go('/product/${product.id}');
    setState(() {
      _searchResults = [];
      _showResults = false;
    });
  }

  Future<void> _navigateToInvoiceNew() async {
    if (_isCameraOpen) {
      if (kIsWeb) {
        _stopWebCamera();
      } else {
        await _scannerController?.stop();
      }
      setState(() {
        _isCameraOpen = false;
        _scannerController = null;
      });
    }
    if (mounted) {
      context.go('/invoice/new');
    }
  }

  Future<void> _handleCameraScan() async {
    if (kIsWeb) {
      // Web path
      setState(() {
        _isCameraOpen = true;
      });
      await _initWebCamera();
    } else {
      // Native path - keep mobile_scanner
      _scannerController = MobileScannerController(
        facing: CameraFacing.back,
      );
      setState(() {
        _isCameraOpen = true;
      });
    }
  }

  Future<void> _onChangeText(String text) async {
    setState(() {
      _barcode = text;
    });
    final appState = context.read<AppState>();
    if (text.trim().isNotEmpty && appState.activeProfile != null) {
      if (text.trim().startsWith('INV-')) {
        setState(() {
          _searchResults = [];
          _showResults = false;
        });
        return;
      }
      final db = await initDatabase();
      final product = await getProductByBarcode(db, appState.activeProfile!.id, text.trim());
      if (product != null) {
        setState(() {
          _searchResults = [];
          _showResults = false;
        });
      } else {
        final results = await searchProducts(db, appState.activeProfile!.id, text.trim());
        if (results.length > 1) {
          setState(() {
            _searchResults = results;
            _showResults = true;
          });
        } else {
          setState(() {
            _searchResults = [];
            _showResults = false;
          });
        }
      }
    } else {
      setState(() {
        _searchResults = [];
        _showResults = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartHook = context.watch<CartHook>();

    return Scaffold(
      backgroundColor: const Color(0xFFfaf9fe),
      body: Stack(
        children: [
          Column(
            children: [
              TopBar(
                title: 'ستوك فلو',
                onMenuPress: () => setState(() {
                  _isDrawerOpen = true;
                }),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 64,
                    bottom: 32,
                  ),
                  child: Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 448),
                      child: Column(
                        children: [
                          // Cart Badge
                          if (cartHook.itemCount > 0)
                            Align(
                              alignment: Alignment.topRight,
                              child: GestureDetector(
                                onTap: _navigateToInvoiceNew,
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0058bc),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Center(
                                    child: Text(
                                      cartHook.itemCount.toString(),
                                      style: const TextStyle(
                                        color: Color(0xFFffffff),
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          // Header
                          Container(
                            width: double.infinity,
                            alignment: Alignment.center,
                            margin: const EdgeInsets.only(top: 16),
                            child: Column(
                              children: [
                                const Text(
                                  'الماسح الضوئي',
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1a1b1f),
                                    height: 32 / 24,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'قم بمسح الباركود الخاص بالمنتج لإضافته أو تحديثه',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w400,
                                    color: Color(0xFF414755),
                                    height: 20 / 14,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Scanner
                          if (_isCameraOpen)
                            Container(
                              width: double.infinity,
                              height: 280,
                              decoration: BoxDecoration(
                                color: const Color(0xFFffffff),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFF0058bc),
                                  width: 2,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (kIsWeb)
                                      // Web side: use HtmlElementView
                                      (_webViewType != null)
                                          ? HtmlElementView(viewType: _webViewType!)
                                          : const Center(child: CircularProgressIndicator()),
                                    if (!kIsWeb)
                                      MobileScanner(
                                        key: UniqueKey(),
                                        controller: _scannerController,
                                        onDetect: (capture) async {
                                          final codes = capture.barcodes;
                                          if (codes.isNotEmpty && codes.first.rawValue != null) {
                                            await _scannerController?.stop();
                                            setState(() {
                                              _isCameraOpen = false;
                                              _scannerController = null;
                                            });
                                            _handleBarcode(codes.first.rawValue!);
                                          }
                                        },
                                        errorBuilder: (context, error) {
                                          return Center(
                                            child: Text(
                                              'Camera Error: ${error.errorCode}\n${error.errorDetails?.message ?? ""}',
                                              style: const TextStyle(color: Colors.red, fontSize: 12),
                                              textAlign: TextAlign.center,
                                            ),
                                          );
                                        },
                                      ),
                                    Positioned(
                                      top: 16,
                                      left: 16,
                                      child: GestureDetector(
                                        onTap: () async {
                                          if (kIsWeb) {
                                            _stopWebCamera();
                                            setState(() {
                                              _isCameraOpen = false;
                                            });
                                          } else {
                                            await _scannerController?.stop();
                                            setState(() {
                                              _isCameraOpen = false;
                                              _scannerController = null;
                                            });
                                          }
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withValues(alpha: 0.5),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: const Text(
                                            'إغلاق',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (kIsWeb && _webViewType != null)
                                      Positioned(
                                        bottom: 16,
                                        left: 16,
                                        right: 16,
                                        child: Center(
                                          child: ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: const Color(0xFF0058bc),
                                              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                            ),
                                            onPressed: () {
                                              // Web fallback: since no barcode scanner, let's just show manual entry
                                              _showToast('الرجاء إدخال الباركود يدوياً');
                                              setState(() {
                                                _isCameraOpen = false;
                                              });
                                              _stopWebCamera();
                                            },
                                            child: const Text(
                                              'الرجوع للإدخال اليدوي',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            )
                          else
                            GestureDetector(
                              onTap: _handleCameraScan,
                              child: Container(
                                width: double.infinity,
                                height: 280,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFffffff),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFF0058bc),
                                    width: 2,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text('📷', style: TextStyle(fontSize: 64)),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'بدء المسح',
                                      style: TextStyle(
                                        color: Color(0xFF0058bc),
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 16),
                          // Manual Entry
                          Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: const Color(0xFFffffff),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0x14000000),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text(
                                  'أدخل الباركود يدوياً',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFF414755),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  textDirection: TextDirection.rtl,
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        style: const TextStyle(
                                          fontSize: 14,
                                          color: Color(0xFF1a1b1f),
                                        ),
                                        decoration: InputDecoration(
                                          hintText: 'ابحث باسم المنتج أو الباركود...',
                                          hintStyle: const TextStyle(
                                            color: Color(0xFF1a1b1f),
                                          ),
                                          filled: true,
                                          fillColor: const Color(0xFFEBEEF2),
                                          contentPadding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 12,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(12),
                                            borderSide: BorderSide.none,
                                          ),
                                        ),
                                        textAlign: TextAlign.right,
                                        onChanged: _onChangeText,
                                        onSubmitted: (_) => _handleSearch(),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    GestureDetector(
                                      onTap: _handleSearch,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF0058bc),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Row(
                                          textDirection: TextDirection.rtl,
                                          children: [
                                            const Text('🔍', style: TextStyle(fontSize: 24)),
                                            const SizedBox(width: 8),
                                            const Text(
                                              'بحث',
                                              style: TextStyle(
                                                color: Color(0xFFFFFFFF),
                                                fontSize: 17,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_showResults && _searchResults.isNotEmpty)
                                  Container(
                                    margin: const EdgeInsets.only(top: 12),
                                    constraints: const BoxConstraints(maxHeight: 200),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFf8f9fc),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: ListView.builder(
                                      itemCount: _searchResults.length,
                                      itemBuilder: (context, index) {
                                        final product = _searchResults[index];
                                        return GestureDetector(
                                          onTap: () => _handleSelectProduct(product),
                                          child: Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              border: Border(
                                                bottom: BorderSide(color: const Color(0xFFe0e2e8)),
                                              ),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.end,
                                              children: [
                                                Text(
                                                  product.name,
                                                  style: const TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w600,
                                                    color: Color(0xFF1a1b1f),
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  product.barcode,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: Color(0xFF414755),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Stats
                          Row(
                            textDirection: TextDirection.rtl,
                            children: [
                              Expanded(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFeeedf3),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF6ffb85),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: const Center(child: Text('📈')),
                                      ),
                                      const SizedBox(height: 8),
                                      const Text(
                                        '0',
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF1a1b1f),
                                        ),
                                      ),
                                      const Text(
                                        'عملية اليوم',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF414755),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFeeedf3),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFffdcbf),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: const Center(child: Text('⏳')),
                                      ),
                                      const SizedBox(height: 8),
                                      const Text(
                                        '0',
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF1a1b1f),
                                        ),
                                      ),
                                      const Text(
                                        'بانتظار المراجعة',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF414755),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Finish button
                          if (cartHook.itemCount > 0)
                            GestureDetector(
                              onTap: _navigateToInvoiceNew,
                              child: Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(top: 16, bottom: 32),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF006e28),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Center(
                                  child: Text(
                                    'إنهاء وعرض الفاتورة',
                                    style: TextStyle(
                                      color: Color(0xFFFFFFFF),
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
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
          // Toast
          if (_toastVisible)
            Positioned(
              bottom: 100,
              left: 16,
              right: 16,
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 448),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1a1b1f),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  child: Text(
                    _toastMessage,
                    style: const TextStyle(
                      color: Color(0xFFffffff),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          // Drawer
          AppDrawer(
            activeScreen: 'scanner',
            isOpen: _isDrawerOpen,
            onClose: () => setState(() {
              _isDrawerOpen = false;
            }),
          ),
        ],
      ),
    );
  }
}
