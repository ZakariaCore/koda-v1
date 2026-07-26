import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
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

final RouteObserver<PageRoute> routeObserver = RouteObserver<PageRoute>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  runApp(const MyApp());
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
