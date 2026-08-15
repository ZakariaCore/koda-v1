import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../db/database.dart';
import '../db/queries/profiles.dart';
import '../types/profile.dart';
import '../services/supabase_client.dart';
import '../services/google_drive_service.dart';
import '../services/backup_settings_service.dart';
import '../services/google_auth_service.dart';
import '../services/supabase_service.dart';

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  Profile? _activeProfile;
  Session? _supabaseSession;
  Session? _oauthSession;
  User? _googleUser;
  bool _isLoggingOut = false;
  bool _isBackingUp = false;
  bool _dbReady = false;
  bool _trialExpired = false;
  bool _isAuthLoading = false;
  String? _authError;

  Profile? get activeProfile => _activeProfile;
  Session? get supabaseSession => _supabaseSession;
  Session? get oauthSession => _oauthSession;
  User? get googleUser => _googleUser;
  bool get isLoggingOut => _isLoggingOut;
  bool get isBackingUp => _isBackingUp;
  bool get dbReady => _dbReady;
  bool get trialExpired => _trialExpired;
  bool get isAuthLoading => _isAuthLoading;
  String? get authError => _authError;
  bool get hasGoogleAuth => _oauthSession != null || _supabaseSession != null;
  bool get hasActiveGoogleUser => _googleUser != null;

  static void _log(String tag, String message, [Object? error]) {
    final ts = DateTime.now().toIso8601String().split('.').first;
    final prefix = '[AppState/$tag] $ts';
    if (error != null) {
      debugPrint('$prefix — ❌ ERROR: $message | Details: $error');
    } else {
      debugPrint('$prefix — ℹ️ $message');
    }
  }

  void updateTrialExpired(bool value) {
    _log('updateTrialExpired', 'تحديث حالة انتهاء الفترة التجريبية: trialExpired=$value | السابق: $_trialExpired');
    if (_trialExpired == value) return;
    _trialExpired = value;
    notifyListeners();
  }

  AppState() {
    _log('AppState', '========== تهيئة AppState (Singleton لإدارة الحالة المركزية) ==========');
    WidgetsBinding.instance.addObserver(this);
    loadInitialData();
  }

  @override
  void dispose() {
    _log('dispose', 'تدمير AppState وإزالة مراقب دورة حياة الـ Widgets');
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _log('didChangeAppLifecycleState', 'تغيير حالة دورة حياة التطبيق: state=${state.name}');
    if (state == AppLifecycleState.resumed) {
      _log('didChangeAppLifecycleState', 'التطبيق عاد إلى المقدمة (resumed)');
      if (_dbReady) {
        _log('didChangeAppLifecycleState', 'قاعدة البيانات جاهزة — فحص النسخ الاحتياطي...');
        if (_oauthSession?.providerToken != null || _supabaseSession?.providerToken != null) {
          _log('didChangeAppLifecycleState', 'يوجد providerToken صالح → تشغيل النسخ الاحتياطي');
          runBackgroundBackupIfDue();
        } else {
          _log('didChangeAppLifecycleState', 'لا يوجد providerToken → تخطي النسخ الاحتياطي');
        }
      }
    }
  }

  Future<void> refreshProfile() async {
    _log('refreshProfile', 'تحديث الحساب النشط من قاعدة البيانات المحلية');
    try {
      final db = await initDatabase();
      final previous = _activeProfile?.id;
      _activeProfile = await getActiveProfile(db);
      final current = _activeProfile?.id;
      _log('refreshProfile', 'السابق: profileId=$previous | الحالي: profileId=$current');
      notifyListeners();
    } catch (e, stack) {
      _log('refreshProfile', 'فشل تحديث الحساب النشط', e);
      debugPrintStack(stackTrace: stack, label: 'refreshProfile StackTrace');
    }
  }

  Future<void> loadInitialData() async {
    _log('loadInitialData', '========== بدء تهيئة البيانات الأولية (initializeApp) ==========');

    try {
      _log('loadInitialData', 'الخطوة 1/4: تهيئة قاعدة البيانات المحلية (SQLite) وتحميل الحساب النشط');
      final db = await initDatabase();
      _activeProfile = await getActiveProfile(db);
      _log('loadInitialData', 'قاعدة البيانات جاهزة. الحساب النشط: ${_activeProfile != null ? "${_activeProfile!.name} (id=${_activeProfile!.id})" : "لا يوجد"}');

      _log('loadInitialData', 'الخطوة 2/4: التحقق من وجود جلسة Supabase سابقة (تسجيل دخول مُحفوظ)');
      await initializeSupabase();
      final session = supabase.auth.currentSession;
      final user = supabase.auth.currentUser;
      _supabaseSession = session;
      _oauthSession = session;
      _googleUser = user;
      _log(
        'loadInitialData',
        'نتيجة فحص الجلسة: sessionExists=${session != null}, userId=${session?.user.id}, email=${session?.user.email ?? "غير متاح"}, providerToken=${session?.providerToken != null ? "موجود" : "غير موجود"}',
      );

      if (session != null) {
        _log('loadInitialData', '⚠️ اكتشاف جلسة سابقة صالحة — المستخدم مسجّل دخولاً بالفعل مع Google');
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            'google_session',
            '{"userId":"${session.user.id}","email":"${session.user.email ?? ""}","cachedAt":"${DateTime.now().toIso8601String()}"}',
          );
          _log('loadInitialData', 'تم تحديث بيانات الجلسة في SharedPreferences بنجاح');
        } catch (e) {
          _log('loadInitialData', 'فشل تحديث SharedPreferences للجلسة (غير مؤثر)', e);
        }
      } else {
        _log('loadInitialData', 'لا توجد جلسة سابقة — سيحتاج المستخدم لتسجيل الدخول (إما محلياً أو عبر Google)');
      }

      if ((_oauthSession?.providerToken != null || _supabaseSession?.providerToken != null)) {
        _log('loadInitialData', 'الخطوة 3/4: يوجد Google provider token → تشغيل النسخ الاحتياطي التلقائي إذا كان المستحقاً');
        await runBackgroundBackupIfDue();
      } else {
        _log('loadInitialData', 'الخطوة 3/4: تخطي النسخ الاحتياطي التلقائي (لا يوجد provider token)');
      }
    } catch (e, stack) {
      _log('loadInitialData', 'فشل أحد الخطوات أثناء تهيئة البيانات الأولية', e);
      debugPrintStack(stackTrace: stack, label: 'loadInitialData StackTrace');
      _authError = e.toString().split('\n').first;
    } finally {
      _log('loadInitialData', 'الخطوة 4/4: إعداد تهيئة قاعدة البيانات كـ جاهزة (_dbReady=true)');
      _dbReady = true;
      notifyListeners();
      _log('loadInitialData', '========== انتهاء تهيئة البيانات الأولية ==========');
    }
  }

  Future<void> runBackgroundBackupIfDue() async {
    final providerToken = _oauthSession?.providerToken ?? _supabaseSession?.providerToken;
    _log(
      'runBackgroundBackupIfDue',
      'بدء فحص النسخ الاحتياطي التلقائي. providerToken موجود=${providerToken != null}, isBackingUp الآن=$_isBackingUp',
    );

    if (providerToken == null || _isBackingUp) {
      _log('runBackgroundBackupIfDue', 'تخطي النسخ الاحتياطي: ${providerToken == null ? "لا يوجد provider token" : "عملية نسخ احتياطي جارية بالفعل"}');
      return;
    }

    _log('runBackgroundBackupIfDue', 'فحص ما إذا كان موعد النسخ الاحتياطي قد آن...');
    final due = await isBackupDue();
    _log('runBackgroundBackupIfDue', 'النسخ الاحتياطي مستحق: $due');

    if (due) {
      _log('runBackgroundBackupIfDue', 'النسخ الاحتياطي مستحق — بدء التنفيذ');
      _isBackingUp = true;
      notifyListeners();

      try {
        _log('runBackgroundBackupIfDue', 'رفع النسخة الاحتياطية إلى Google Drive...');
        final result = await uploadToDrive(providerToken);
        final success = result['success'] as bool? ?? false;
        _log(
          'runBackgroundBackupIfDue',
          'نتيجة الرفع: success=$success${success ? '' : ' | cause=${result["error"] ?? "غير محدد"}'}',
        );
        if (success) {
          final nowIso = DateTime.now().toIso8601String();
          await setLastBackupDate(nowIso);
          _log('runBackgroundBackupIfDue', 'تم تحديث تاريخ آخر نسخة احتياطية إلى: $nowIso');
        }
      } catch (e, stack) {
        _log('runBackgroundBackupIfDue', 'فشل النسخ الاحتياطي التلقائي', e);
        debugPrintStack(stackTrace: stack, label: 'AutoBackup StackTrace');
      } finally {
        _isBackingUp = false;
        notifyListeners();
        _log('runBackgroundBackupIfDue', 'انتهى تدفق النسخ الاحتياطي التلقائي');
      }
    }
  }

  Future<bool> signInWithGoogle() async {
    _log('signInWithGoogle', '========== بدء تسجيل الدخول عبر Google (عبر GoogleAuthService) ==========');

    if (_isAuthLoading) {
      _log('signInWithGoogle', 'عملية مصادقة جارية بالفعل → رفض الطلب الجديد');
      return false;
    }

    try {
      _isAuthLoading = true;
      _authError = null;
      notifyListeners();

      final authService = GoogleAuthService();
      _log('signInWithGoogle', 'استدعاء GoogleAuthService().signInWithGoogle()...');
      final result = await authService.signInWithGoogle();
      _log('signInWithGoogle', 'نتيجة signInWithGoogle: $result');

      if (result.success) {
        _log('signInWithGoogle', '✅ تسجيل دخول ناجح على مستوى الخدمة');
        _oauthSession = result.session;
        _supabaseSession = result.session;
        _googleUser = result.user;

        if (result.session != null) {
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(
              'google_session',
              '{"userId":"${result.session!.user.id}","email":"${result.session!.user.email ?? ""}","cachedAt":"${DateTime.now().toIso8601String()}"}',
            );
            _log('signInWithGoogle', 'تم حفظ الجلسة في SharedPreferences بنجاح');
          } catch (e) {
            _log('signInWithGoogle', 'فشل حفظ الجلسة في SharedPreferences (غير مؤثر على التسجيل)', e);
          }
        }

        notifyListeners();

        if (result.session?.providerToken != null) {
          _log('signInWithGoogle', 'يوجد Google provider token → تشغيل النسخ الاحتياطي التلقائي بعد تسجيل الدخول');
          await runBackgroundBackupIfDue();
        } else {
          _log('signInWithGoogle', 'تنبيه: لا يوجد provider token في الجلسة — قد يفشل Google Drive لاحقاً');
        }

        _log('signInWithGoogle', '========== تسجيل الدخول عبر Google اكتمل بنجاح ==========');
        return true;
      }

      _log('signInWithGoogle', '❌ GoogleAuthService أعاد نتيجة فشل: ${result.errorMessage}');
      _authError = result.errorMessage ?? 'فشل تسجيل الدخول عبر Google';
      notifyListeners();
      return false;
    } catch (e, stack) {
      _log('signInWithGoogle', 'استثناء غير متوقع أثناء تسجيل الدخول عبر Google', e);
      debugPrintStack(stackTrace: stack, label: 'signInWithGoogle StackTrace');
      _authError = e.toString().split('\n').first;
      notifyListeners();
      return false;
    } finally {
      _isAuthLoading = false;
      notifyListeners();
      _log('signInWithGoogle', '========== نهاية تدفق تسجيل الدخول عبر Google (finally) ==========');
    }
  }

  Future<bool> handleOAuthCallback() async {
    _log('handleOAuthCallback', '========== بدء معالجة OAuth Callback (استرجاع الجلسة بعد إعادة التوجيه) ==========');

    try {
      _isAuthLoading = true;
      _authError = null;
      notifyListeners();

      _log('handleOAuthCallback', 'الخطوة 1: استدعاء SupabaseService.handleOAuthCallback()...');
      final handled = await SupabaseService.handleOAuthCallback();
      _log('handleOAuthCallback', 'نتيجة SupabaseService.handleOAuthCallback(): handled=$handled');

      _log('handleOAuthCallback', 'الخطوة 2: قراءة الجلسة الحالية من supabase.auth.currentSession');
      final session = supabase.auth.currentSession;
      final user = supabase.auth.currentUser;
      _log(
        'handleOAuthCallback',
        'نتيجة القراءة: sessionExists=${session != null}, userId=${session?.user.id}, email=${session?.user.email ?? "غير متاح"}',
      );

      if (session != null && user != null) {
        _oauthSession = session;
        _supabaseSession = session;
        _googleUser = user;

        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            'google_session',
            '{"userId":"${user.id}","email":"${user.email ?? ""}","cachedAt":"${DateTime.now().toIso8601String()}"}',
          );
          _log('handleOAuthCallback', 'تم حفظ الجلسة المستعادة في SharedPreferences');
        } catch (e) {
          _log('handleOAuthCallback', 'فشل حفظ الجلسة في SharedPreferences (غير مؤثر)', e);
        }

        notifyListeners();

        if (session.providerToken != null) {
          _log('handleOAuthCallback', 'يوجد provider token → تشغيل النسخ الاحتياطي التلقائي');
          await runBackgroundBackupIfDue();
        }

        _log('handleOAuthCallback', '========== معالجة OAuth Callback اكتملت بنجاح ==========');
        return true;
      }

      _log('handleOAuthCallback', 'لم يتم استعادة أي جلسة صالحة بعد معالجة الـ callback');
      if (!handled) {
        _authError = 'تعذر استكمال تسجيل الدخول. جرب مرة أخرى.';
      }
      notifyListeners();
      return false;
    } catch (e, stack) {
      _log('handleOAuthCallback', 'استثناء أثناء معالجة OAuth callback', e);
      debugPrintStack(stackTrace: stack, label: 'handleOAuthCallback StackTrace');
      _authError = 'خطأ في إكمال تسجيل الدخول: ${e.toString().split('\n').first}';
      notifyListeners();
      return false;
    } finally {
      _isAuthLoading = false;
      notifyListeners();
      _log('handleOAuthCallback', '========== نهاية معالجة OAuth Callback (finally) ==========');
    }
  }

  void clearAuthError() {
    if (_authError == null) {
      _log('clearAuthError', 'لا يوجد خطأ مصادقة حالياً (authError=null) — لم يتم تغيير أي شيء');
      return;
    }
    _log('clearAuthError', 'مسح رسالة خطأ المصادقة السابقة: "$_authError"');
    _authError = null;
    notifyListeners();
  }

  Future<void> handleLogout() async {
    _log('handleLogout', '========== بدء تدفق تسجيل الخروج الشامل ==========');

    _isLoggingOut = true;
    _isAuthLoading = true;
    notifyListeners();

    try {
      final providerToken = _oauthSession?.providerToken ?? _supabaseSession?.providerToken;
      if (providerToken != null) {
        _log('handleLogout', 'الخطوة 1/5: يوجد provider token → رفع نسخة احتياطية نهائية إلى Google Drive قبل الخروج');
        try {
          final result = await uploadToDrive(providerToken);
          _log(
            'handleLogout',
            'نتيجة النسخة الاحتياطية النهائية: success=${result["success"] as bool? ?? false}',
          );
        } catch (e) {
          _log('handleLogout', 'فشل النسخة الاحتياطية النهائية — سيتم متابعة الخروج على أي حال', e);
        }
      } else {
        _log('handleLogout', 'الخطوة 1/5: لا يوجد provider token → تخطي النسخة الاحتياطية النهائية');
      }

      _log('handleLogout', 'الخطوة 2/5: تسجيل الخروج من GoogleAuthService (Supabase + google_sign_in SDK على الموبايل)');
      try {
        final authService = GoogleAuthService();
        final signOutOk = await authService.signOut();
        _log('handleLogout', 'نتيجة GoogleAuthService.signOut(): $signOutOk');
      } catch (e) {
        _log('handleLogout', 'تحذير: فشل GoogleAuthService.signOut()', e);
      }

      _log('handleLogout', 'الخطوة 3/5: تسجيل الخروج من supabase.auth مباشرة كـ double-check');
      try {
        await supabase.auth.signOut();
        _log('handleLogout', 'supabase.auth.signOut() اكتمل بنجاح');
      } catch (e) {
        _log('handleLogout', 'تحذير: فشل supabase.auth.signOut() مباشرة', e);
      }

      _log('handleLogout', 'الخطوة 4/5: تنظيف بيانات الجلسة المحلية من SharedPreferences');
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('google_session');
        _log('handleLogout', 'تمت إزالة "google_session" من SharedPreferences');
      } catch (e) {
        _log('handleLogout', 'تحذير: فشل تنظيف SharedPreferences', e);
      }

      _log('handleLogout', 'الخطوة 5/5: تعطيل جميع الحسابات المحلية في قاعدة البيانات (is_active=0)');
      try {
        final db = await initDatabase();
        await db.rawUpdate('UPDATE profiles SET is_active = 0;');
        _log('handleLogout', 'تم تعطيل جميع الحسابات المحلية بنجاح');
        await refreshProfile();
        _log('handleLogout', 'تم تحديث الحالة المحلية للحساب النشط (الآن هو null)');
      } catch (e, stack) {
        _log('handleLogout', 'تحذير: فشل تعطيل الحسابات المحلية', e);
        debugPrintStack(stackTrace: stack, label: 'handleLogout/DB StackTrace');
      }
    } catch (e, stack) {
      _log('handleLogout', 'استثناء عام أثناء تسجيل الخروج', e);
      debugPrintStack(stackTrace: stack, label: 'handleLogout StackTrace');
    } finally {
      _log('handleLogout', 'التنظيف النهائي: إعادة تعيين جميع خصائص المصادقة إلى قيمها الأولية');
      _oauthSession = null;
      _supabaseSession = null;
      _googleUser = null;
      _authError = null;
      _isLoggingOut = false;
      _isAuthLoading = false;
      notifyListeners();
      _log('handleLogout', '========== تسجيل الخروج الشامل اكتمل ==========');
    }
  }
}
