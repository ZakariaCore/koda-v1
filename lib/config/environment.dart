import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';

enum BuildFlavor { development, production, unknown }

class AppEnvironmentConfig {
  final BuildFlavor flavor;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String? backupServerUrl;
  final String webRedirectDevHost;
  final int webRedirectDevPort;
  final String mobileRedirectScheme;

  const AppEnvironmentConfig({
    required this.flavor,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    this.backupServerUrl,
    this.webRedirectDevHost = 'localhost',
    this.webRedirectDevPort = 5000,
    this.mobileRedirectScheme = 'io.supabase.stockflow://login-callback',
  });

  bool get isDevelopment => flavor == BuildFlavor.development;
  bool get isProduction => flavor == BuildFlavor.production;
  bool get isUnknown => flavor == BuildFlavor.unknown;
  bool get hasBackupServer => backupServerUrl != null && backupServerUrl!.trim().isNotEmpty;

  Map<String, dynamic> toDiagnostics() {
    return <String, dynamic>{
      'flavor': flavor.name,
      'isDevelopment': isDevelopment,
      'isProduction': isProduction,
      'supabaseUrl': supabaseUrl,
      'supabaseAnonKeyPresent': supabaseAnonKey.trim().isNotEmpty,
      'supabaseAnonKeyLength': supabaseAnonKey.length,
      'backupServerUrl': backupServerUrl ?? '(غير مُعدّ)',
      'hasBackupServer': hasBackupServer,
      'webRedirectDevHost': webRedirectDevHost,
      'webRedirectDevPort': webRedirectDevPort,
      'mobileRedirectScheme': mobileRedirectScheme,
    };
  }
}

class Environment {
  Environment._();

  static const String _envSupabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );
  static const String _envSupabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );
  static const String _envBackupServerUrl = String.fromEnvironment(
    'BACKUP_SERVER_URL',
    defaultValue: '',
  );
  static const String _envWebDevHost = String.fromEnvironment(
    'WEB_DEV_HOST',
    defaultValue: 'localhost',
  );
  static const String _envWebDevPortRaw = String.fromEnvironment(
    'WEB_DEV_PORT',
    defaultValue: '5000',
  );
  static const String _envMobileScheme = String.fromEnvironment(
    'MOBILE_REDIRECT_SCHEME',
    defaultValue: 'io.supabase.stockflow://login-callback',
  );
  static const String _envForceFlavor = String.fromEnvironment(
    'APP_FLAVOR',
    defaultValue: '',
  );

  static const String _defaultSupabaseUrl = 'https://pijfwpscemnkyaridfla.supabase.co';
  static const String _defaultSupabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InBpamZ3cHNjZW1ua3lhcmlkZmxhIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODI5MDAwODUsImV4cCI6MjA5ODQ3NjA4NX0.e9LtTCre23S4mwpbLPrOGt7JAwBfC86ikM542KOAGHM';

  static final AppEnvironmentConfig development = AppEnvironmentConfig(
    flavor: BuildFlavor.development,
    supabaseUrl: _envSupabaseUrl.isEmpty ? _defaultSupabaseUrl : _envSupabaseUrl,
    supabaseAnonKey: _envSupabaseAnonKey.isEmpty ? _defaultSupabaseAnonKey : _envSupabaseAnonKey,
    backupServerUrl: _envBackupServerUrl.isEmpty ? null : _envBackupServerUrl,
    webRedirectDevHost: _envWebDevHost.isEmpty ? 'localhost' : _envWebDevHost,
    webRedirectDevPort: int.tryParse(_envWebDevPortRaw) ?? 5000,
    mobileRedirectScheme: _envMobileScheme.isEmpty ? 'io.supabase.stockflow://login-callback' : _envMobileScheme,
  );

  static final AppEnvironmentConfig production = AppEnvironmentConfig(
    flavor: BuildFlavor.production,
    supabaseUrl: _envSupabaseUrl.isEmpty ? _defaultSupabaseUrl : _envSupabaseUrl,
    supabaseAnonKey: _envSupabaseAnonKey.isEmpty ? _defaultSupabaseAnonKey : _envSupabaseAnonKey,
    backupServerUrl: _envBackupServerUrl.isEmpty ? null : _envBackupServerUrl,
    webRedirectDevHost: _envWebDevHost.isEmpty ? 'localhost' : _envWebDevHost,
    webRedirectDevPort: int.tryParse(_envWebDevPortRaw) ?? 5000,
    mobileRedirectScheme: _envMobileScheme.isEmpty ? 'io.supabase.stockflow://login-callback' : _envMobileScheme,
  );

  static AppEnvironmentConfig? _cached;

  static AppEnvironmentConfig get config => _cached ??= _detectConfig();

  static BuildFlavor get flavor => config.flavor;
  static bool get isDevelopment => config.isDevelopment;
  static bool get isProduction => config.isProduction;
  static bool get hasBackupServer => !isDevelopment && config.hasBackupServer;

  static String get supabaseUrl => config.supabaseUrl;
  static String get supabaseAnonKey => config.supabaseAnonKey;
  static String? get backupServerUrl => config.backupServerUrl;
  static String get mobileRedirectScheme => config.mobileRedirectScheme;
  static String get webRedirectDevHost => config.webRedirectDevHost;
  static int get webRedirectDevPort => config.webRedirectDevPort;

  static BuildFlavor _detectFlavorFromForceEnv() {
    switch (_envForceFlavor.toLowerCase()) {
      case 'dev':
      case 'development':
        return BuildFlavor.development;
      case 'prod':
      case 'production':
      case 'release':
        return BuildFlavor.production;
    }
    return BuildFlavor.unknown;
  }

  static BuildFlavor _detectFlavorFromRuntime() {
    if (kIsWeb) {
      try {
        final uri = Uri.base;
        final host = uri.host.toLowerCase();
        if (host == 'localhost' ||
            host == '127.0.0.1' ||
            host.startsWith('192.168.') ||
            host.startsWith('10.') ||
            RegExp(r'^172\.(1[6-9]|2\d|3[0-1])\.').hasMatch(host) ||
            uri.origin.toLowerCase().contains('localhost')) {
          return BuildFlavor.development;
        }
        if (host.contains('staging') ||
            host.contains('test') ||
            host.contains('dev.') ||
            host.endsWith('.local')) {
          return BuildFlavor.development;
        }
        if (host.contains('.') && uri.scheme == 'https') {
          return BuildFlavor.production;
        }
      } catch (_) {}
      return BuildFlavor.production;
    }
    if (kDebugMode) return BuildFlavor.development;
    if (kProfileMode) return BuildFlavor.development;
    if (kReleaseMode) return BuildFlavor.production;
    try {
      if (Platform.environment.containsKey('APP_ENV')) {
        final env = Platform.environment['APP_ENV']?.toLowerCase() ?? '';
        if (env == 'dev' || env == 'development') return BuildFlavor.development;
        if (env == 'prod' || env == 'production') return BuildFlavor.production;
      }
    } catch (_) {}
    return kReleaseMode ? BuildFlavor.production : BuildFlavor.development;
  }

  static AppEnvironmentConfig _detectConfig() {
    final forced = _detectFlavorFromForceEnv();
    final base = (forced != BuildFlavor.unknown) ? forced : _detectFlavorFromRuntime();
    switch (base) {
      case BuildFlavor.development:
        return development;
      case BuildFlavor.production:
        return production;
      case BuildFlavor.unknown:
        return kReleaseMode ? production : development;
    }
  }

  static String get currentWebOrigin {
    if (!kIsWeb) return '';
    try {
      final uri = Uri.base;
      final buffer = StringBuffer()..write(uri.scheme)..write('://')..write(uri.host);
      if (uri.hasPort) {
        buffer..write(':')..write(uri.port);
      }
      return buffer.toString();
    } catch (_) {
      return '';
    }
  }

  static String get redirectUri {
    if (kIsWeb) {
      if (isDevelopment) {
        return 'http://$webRedirectDevHost:$webRedirectDevPort';
      }
      final origin = currentWebOrigin;
      if (origin.isNotEmpty) return origin;
      return 'http://$webRedirectDevHost:$webRedirectDevPort';
    }
    return mobileRedirectScheme;
  }

  static void printDiagnostics() {
    final diag = config.toDiagnostics();
    final sb = StringBuffer();
    sb.writeln();
    sb.writeln('═══════════════════════════════════════════════════════════════');
    sb.writeln('  StockFlow Environment Diagnostics  ');
    sb.writeln('═══════════════════════════════════════════════════════════════');
    for (final entry in diag.entries) {
      final key = entry.key.padRight(28);
      sb.writeln('  $key : ${entry.value}');
    }
    sb.writeln('  redirectUri (resolved)     : $redirectUri');
    sb.writeln('  currentWebOrigin           : ${kIsWeb ? currentWebOrigin : "(غير ويب)"}');
    sb.writeln('═══════════════════════════════════════════════════════════════');
    debugPrint(sb.toString());
  }
}
