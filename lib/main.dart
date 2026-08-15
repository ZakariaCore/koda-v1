import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'config/environment.dart';
import 'hooks/use_cart.dart';
import 'state/app_state.dart';
import 'screens/navigation_guard.dart';
import 'screens/scanner_screen.dart';
import 'screens/history_screen.dart';
import 'screens/inventory_screen.dart';
import 'screens/product_add_screen.dart';
import 'screens/product_screen.dart';
import 'screens/product_names_screen.dart';
import 'screens/invoice_detail_screen.dart';
import 'screens/invoice_new_screen.dart';
import 'screens/invoice_return_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/auth/profile_select_screen.dart';
import 'widgets/backup_banner.dart';
import 'services/trial_service.dart';
import 'services/supabase_client.dart';

final RouteObserver<PageRoute> routeObserver = RouteObserver<PageRoute>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const String _tag = 'main()';
  const int _totalSteps = 6;

  try {
    debugPrint('[$_tag] ========================================================');
    debugPrint('[$_tag] 🔧 START APP INITIALIZATION — $_totalSteps مراحل');
    debugPrint('[$_tag] ========================================================');

    debugPrint('[$_tag] 🔧 [1/$_totalSteps] كشف معلومات البيئة (Platform/Mode) ...');
    debugPrint('[$_tag]    ├─ kIsWeb      : $kIsWeb');
    debugPrint('[$_tag]    ├─ kDebugMode : $kDebugMode');
    debugPrint('[$_tag]    └─ kReleaseMode : ${!kDebugMode && !kProfileMode}');
    debugPrint('[$_tag] ✅ [1/$_totalSteps] كشف معلومات البيئة — انتهى');

    debugPrint('[$_tag] 🔧 [2/$_totalSteps] تهيئة تنسيقات التواريخ العربية (ar) ...');
    await initializeDateFormatting('ar');
    debugPrint('[$_tag] ✅ [2/$_totalSteps] تنسيقات التواريخ العربية — جاهزة');

    if (kDebugMode) {
      debugPrint('[$_tag] 🔧 [3/$_totalSteps] طباعة Environment Diagnostics ...');
      Environment.printDiagnostics();
      debugPrint('[$_tag] ✅ [3/$_totalSteps] Environment Diagnostics — تم الطباعة');
    } else {
      debugPrint('[$_tag] ℹ️  [3/$_totalSteps] تخطي Environment Diagnostics (ليس debug mode)');
    }

    debugPrint('[$_tag] 🔧 [4/$_totalSteps] التحقق من صحة Supabase Credentials (URL + AnonKey) ...');
    final String supabaseUrl = Environment.supabaseUrl;
    final String supabaseAnonKey = Environment.supabaseAnonKey;

    final bool urlOk = supabaseUrl.isNotEmpty && !supabaseUrl.contains('YOUR_SUPABASE_URL') && supabaseUrl.startsWith('http');
    final bool keyOk = supabaseAnonKey.isNotEmpty && !supabaseAnonKey.contains('YOUR_ANON_KEY');

    debugPrint('[$_tag]    ├─ Supabase URL موجودة وصالحة  : ${urlOk ? "✅" : "❌"} (طول=${supabaseUrl.length})');
    debugPrint('[$_tag]    └─ Supabase Anon Key موجودة وصالحة: ${keyOk ? "✅" : "❌"} (طول=${supabaseAnonKey.length})');

    if (!urlOk || !keyOk) {
      final msg = StringBuffer('Supabase credentials غير صالحة: ');
      if (!urlOk) msg.write('URL فارغ أو placeholder. ');
      if (!keyOk) msg.write('Anon Key فارغ أو placeholder.');
      final err = StateError(msg.toString());
      debugPrint('[$_tag] ❌ [4/$_totalSteps] FAILED — $msg');
      throw err;
    }
    debugPrint('[$_tag] ✅ [4/$_totalSteps] Supabase Credentials — صحيحة 100%');

    debugPrint('[$_tag] 🔧 [5/$_totalSteps] تهيئة Supabase (initializeSupabase + Supabase.initialize) ...');
    final sw = Stopwatch()..start();
    await initializeSupabase();
    sw.stop();
    debugPrint('[$_tag] ✅ [5/$_totalSteps] تهيئة Supabase — انتهت بنجاح (استغرق ${sw.elapsedMilliseconds} ms)');

    debugPrint('[$_tag] 🔧 [6/$_totalSteps] إطلاق UI (runApp → MyApp) ...');
    runApp(const MyApp());
    debugPrint('[$_tag] ✅ [6/$_totalSteps] runApp(MyApp) — تم الإطلاق');
    debugPrint('[$_tag] ========================================================');
    debugPrint('[$_tag] 🚀 APP INITIALIZATION COMPLETED SUCCESSFULLY 🚀');
    debugPrint('[$_tag] ========================================================');
  } on StateError catch (e, st) {
    debugPrint('[$_tag] ❌❌❌ INIT HALTED على خطأ StateError — راجع المرحلة أعلاه ❌❌❌');
    debugPrint('[$_tag] ❌ الخطأ: ${e.message}');
    debugPrintStack(stackTrace: st, label: '$_tag StateError StackTrace');
    rethrow;
  } catch (e, st) {
    debugPrint('[$_tag] ❌❌❌ INIT HALTED على خطأ غير متوقع — راجع المرحلة أعلاه ❌❌❌');
    final errStr = e.toString().toLowerCase();
    final bool isAuthRelated = errStr.contains('auth') ||
        errStr.contains('supabase') ||
        errStr.contains('credentials') ||
        errStr.contains('token') ||
        errStr.contains('session');
    if (isAuthRelated) {
      debugPrint('[$_tag] ❌ نوع الخطأ: متعلق بالمصادقة (Auth/Supabase): $e');
      try {
        final dynamic d = e;
        // ignore: avoid_dynamic_calls
        final Object? statusCode = d.statusCode;
        // ignore: avoid_dynamic_calls
        final Object? message = d.message;
        if (statusCode != null) debugPrint('[$_tag]    StatusCode=$statusCode');
        if (message != null) debugPrint('[$_tag]    Message=$message');
      } catch (_) {}
      debugPrintStack(stackTrace: st, label: '$_tag Auth-Related StackTrace');
    } else {
      debugPrint('[$_tag] ❌ نوع الخطأ: عام (General Exception): $e');
      debugPrintStack(stackTrace: st, label: '$_tag GeneralException StackTrace');
    }
    rethrow;
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AppState _appState;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _appState = AppState();
    _updateTrialStatus();
    _router = GoRouter(
      initialLocation: '/auth',
      refreshListenable: _appState,
      redirect: (context, state) => navigationGuardRedirect(context, state),
      observers: [routeObserver],
      routes: [
        GoRoute(
          path: '/auth',
          builder: (context, state) => const ProfileSelectScreen(),
        ),
        GoRoute(
          path: '/tabs',
          builder: (context, state) => const ScannerScreen(),
        ),
        GoRoute(
          path: '/tabs/history',
          builder: (context, state) => const HistoryScreen(),
        ),
        GoRoute(
          path: '/tabs/inventory',
          builder: (context, state) => const InventoryScreen(),
        ),
        GoRoute(
          path: '/product/add',
          builder: (context, state) => ProductAddScreen(
            barcode: state.uri.queryParameters['barcode'],
          ),
        ),
        GoRoute(
          path: '/product/quick-add',
          builder: (context, state) => ProductAddScreen(
            barcode: state.uri.queryParameters['barcode'],
            id: int.tryParse(state.uri.queryParameters['id'] ?? ''),
          ),
        ),
        GoRoute(
          path: '/products/names',
          builder: (context, state) => const ProductNamesScreen(),
        ),
        GoRoute(
          path: '/product/:id',
          builder: (context, state) => ProductScreen(
            id: int.tryParse(state.pathParameters['id']!),
            isCashier: false,
          ),
        ),
        GoRoute(
          path: '/invoice/new',
          builder: (context, state) => const InvoiceNewScreen(),
        ),
        GoRoute(
          path: '/invoice/return/:id',
          builder: (context, state) => InvoiceReturnScreen(
            id: state.pathParameters['id']!,
          ),
        ),
        GoRoute(
          path: '/invoice/:id',
          builder: (context, state) => InvoiceDetailScreen(
            id: state.pathParameters['id']!,
          ),
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsScreen(),
        ),
      ],
    );
  }

  Future<void> _updateTrialStatus() async {
    final status = await getTrialStatus();
    _appState.updateTrialExpired(status.isExpired);
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _appState),
        ChangeNotifierProxyProvider<AppState, CartHook>(
          create: (context) => CartHook(
            profileId: _appState.activeProfile?.id,
          ),
          update: (context, appState, cartHook) {
            if (cartHook == null) {
              return CartHook(profileId: appState.activeProfile?.id);
            }
            cartHook.updateProfileId(appState.activeProfile?.id);
            return cartHook;
          },
        ),
      ],
      child: Consumer2<AppState, CartHook>(
        builder: (context, appState, cart, child) {
          if (!appState.dbReady) {
            return const MaterialApp(
              debugShowCheckedModeBanner: false,
              home: Scaffold(
                body: SizedBox.shrink(),
              ),
            );
          }

          return MaterialApp.router(
            routerConfig: _router,
            debugShowCheckedModeBanner: false,
            builder: (context, child) => Stack(
              children: [
                child!,
                BackupBanner(visible: appState.isBackingUp),
                if (appState.isLoggingOut)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.7),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const CircularProgressIndicator(color: Colors.white),
                            const SizedBox(height: 16),
                            const Text(
                              'جاري حفظ بياناتك...',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
