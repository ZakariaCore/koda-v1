import 'package:supabase_flutter/supabase_flutter.dart';

// إعداد عميل Supabase باستخدام supabase_flutter
// ملاحظة: detectSessionInUrl: false ليس له مكافئ مباشر في supabase_flutter، حيث تتعامل المكتبة مع هذا تلقائياً حسب المنصة
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

// قم بتهيئة Supabase مرة واحدة (يمكن أن يتم في main.dart بدلاً من هنا)
// لاحقاً يمكن استدعاء Supabase.initialize في main()
late final SupabaseClient supabase;

// دالة مساعدة لتهيئة Supabase (استدعها في main.dart)
Future<void> initializeSupabase() async {
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
  );
  supabase = Supabase.instance.client;
}
