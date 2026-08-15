import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/environment.dart';

late final SupabaseClient supabase;

Future<void> initializeSupabase() async {
  if (kDebugMode) {
    Environment.printDiagnostics();
  }
  _log('initializeSupabase',
      'تهيئة Supabase: url="${Environment.supabaseUrl}", anonKey.length=${Environment.supabaseAnonKey.length}');
  await Supabase.initialize(
    url: Environment.supabaseUrl,
    publishableKey: Environment.supabaseAnonKey,
  );
  supabase = Supabase.instance.client;
  _log('initializeSupabase', 'تهيئة Supabase اكتملت بنجاح — client isReady=${supabase == Supabase.instance.client}');
}

void _log(String tag, String message, [Object? error]) {
  final ts = DateTime.now().toIso8601String().split('.').first;
  final prefix = '[SupabaseClient/$tag] $ts';
  if (error != null) {
    debugPrint('$prefix — ❌ ERROR: $message | Details: $error');
  } else {
    debugPrint('$prefix — ℹ️ $message');
  }
}
