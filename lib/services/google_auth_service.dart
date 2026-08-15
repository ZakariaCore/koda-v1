import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/environment.dart';
import 'supabase_client.dart' show supabase, initializeSupabase;
import 'supabase_service.dart';

enum AuthPlatform { web, android, ios, windows, linux, macos, fuchsia, unknown }

class GoogleAuthResult {
  final bool success;
  final User? user;
  final Session? session;
  final String? errorMessage;
  final Object? rawError;
  final AuthPlatform platform;

  const GoogleAuthResult({
    required this.success,
    this.user,
    this.session,
    this.errorMessage,
    this.rawError,
    required this.platform,
  });

  factory GoogleAuthResult.success({
    required User user,
    required Session session,
    required AuthPlatform platform,
  }) {
    return GoogleAuthResult(
      success: true,
      user: user,
      session: session,
      platform: platform,
    );
  }

  factory GoogleAuthResult.failure({
    required String message,
    Object? rawError,
    required AuthPlatform platform,
  }) {
    return GoogleAuthResult(
      success: false,
      errorMessage: message,
      rawError: rawError,
      platform: platform,
    );
  }

  @override
  String toString() {
    if (success) {
      return 'GoogleAuthResult(success=true, userId=${user?.id}, email=${user?.email}, platform=${platform.name})';
    }
    return 'GoogleAuthResult(success=false, error=$errorMessage, platform=${platform.name})';
  }
}

class GoogleAuthService {
  static const List<String> _requiredScopes = [
    'openid',
    'email',
    'profile',
    'https://www.googleapis.com/auth/drive.file',
  ];
  static const Duration _signInTimeout = Duration(minutes: 3);

  static final GoogleAuthService _instance = GoogleAuthService._internal();
  factory GoogleAuthService() => _instance;
  GoogleAuthService._internal();

  static final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: _requiredScopes);

  String? _cachedAccessToken;
  String? _cachedProviderToken;
  DateTime? _cachedAt;
  DateTime? _expiresAt;
  User? _lastKnownUser;
  Session? _lastKnownSession;

  StreamSubscription<AuthState>? _authSubscription;
  bool _isSigningIn = false;

  static void _log(String tag, String message, [Object? error]) {
    final ts = DateTime.now().toIso8601String().split('.').first;
    final prefix = '[GoogleAuthService/$tag] $ts';
    if (error != null) {
      debugPrint('$prefix — ❌ ERROR: $message | Details: $error');
    } else {
      debugPrint('$prefix — ℹ️ $message');
    }
  }

  static AuthPlatform detectPlatform() {
    try {
      if (kIsWeb) return AuthPlatform.web;
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          return AuthPlatform.android;
        case TargetPlatform.iOS:
          return AuthPlatform.ios;
        case TargetPlatform.windows:
          return AuthPlatform.windows;
        case TargetPlatform.linux:
          return AuthPlatform.linux;
        case TargetPlatform.macOS:
          return AuthPlatform.macos;
        case TargetPlatform.fuchsia:
          return AuthPlatform.fuchsia;
      }
    } catch (_) {}
    return AuthPlatform.unknown;
  }

  static String getRedirectUri() {
    try {
      _log('getRedirectUri', 'استدعاء SupabaseService.getRedirectUri() للكشف الديناميكي عن البيئة');
      final uri = SupabaseService.getRedirectUri();
      _log('getRedirectUri', 'نتيجة SupabaseService.getRedirectUri(): "$uri"');
      return uri;
    } catch (e, stack) {
      _log('getRedirectUri', 'خطأ أثناء جلب Redirect URI من SupabaseService — fallback إلى Environment', e);
      debugPrintStack(stackTrace: stack, label: 'getRedirectUri StackTrace');
      if (kIsWeb) return Environment.redirectUri;
      return Environment.mobileRedirectScheme;
    }
  }

  String get redirectUri => getRedirectUri();

  Future<void> _ensureInitialized() async {
    try {
      _authSubscription ??= supabase.auth.onAuthStateChange.listen((data) {
        final event = data.event;
        final session = data.session;
        _log(
          '_authSubscription',
          'AuthStateChange: event=${event.name} | session=${session != null ? "موجودة (userId=${session.user.id})" : "غير موجودة"}',
        );
        if (session != null) {
          _cacheTokensFromSession(session);
          _lastKnownSession = session;
          _lastKnownUser = session.user;
        }
      });
    } catch (e) {
      _log('_ensureInitialized', 'فشل التأكد من تهيئة Supabase', e);
      rethrow;
    }
  }

  void _cacheTokensFromSession(Session session) {
    _cachedAccessToken = session.accessToken;
    _cachedProviderToken = session.providerToken;
    _cachedAt = DateTime.now();
    final expiresIn = session.expiresIn;
    if (expiresIn != null && expiresIn > 0) {
      _expiresAt = DateTime.now().add(Duration(seconds: expiresIn));
    } else {
      _expiresAt = DateTime.now().add(const Duration(hours: 1));
    }
    _log(
      '_cacheTokensFromSession',
      'تم تخزين التوكنات في الذاكرة. expiresAt=${_expiresAt?.toIso8601String() ?? "غير محدد"}, providerTokenموجود=${_cachedProviderToken != null}',
    );
  }

  bool get isAccessTokenValid {
    if (_cachedAccessToken == null || _expiresAt == null) return false;
    final valid = DateTime.now().isBefore(_expiresAt!.subtract(const Duration(minutes: 5)));
    _log('isAccessTokenValid', 'صحة التوكن: $valid (انتهاء الصلاحية: ${_expiresAt?.toIso8601String() ?? "-"})');
    return valid;
  }

  String? getCachedAccessToken({bool forceRefresh = false}) {
    if (forceRefresh) return null;
    return isAccessTokenValid ? _cachedAccessToken : null;
  }

  String? getCachedProviderToken() {
    return _cachedProviderToken;
  }

  void clearCache() {
    _log('clearCache', 'مسح الذاكرة المؤقتة للتوكنات وآخر مستخدم معروف');
    _cachedAccessToken = null;
    _cachedProviderToken = null;
    _cachedAt = null;
    _expiresAt = null;
    _lastKnownUser = null;
    _lastKnownSession = null;
  }

  User? getCurrentUser() {
    try {
      final current = supabase.auth.currentUser;
      if (current != null) {
        _lastKnownUser = current;
        _log('getCurrentUser', 'المستخدم الحالي من Supabase: id=${current.id}, email=${current.email}');
        return current;
      }
      if (_lastKnownUser != null) {
        _log('getCurrentUser', 'استرجاع آخر مستخدم معروف من الذاكرة: id=${_lastKnownUser!.id}');
        return _lastKnownUser;
      }
      _log('getCurrentUser', 'لا يوجد مستخدم مسجل دخولاً حالياً');
      return null;
    } catch (e) {
      _log('getCurrentUser', 'خطأ أثناء جلب المستخدم الحالي', e);
      return _lastKnownUser;
    }
  }

  Session? getCurrentSession() {
    try {
      final current = supabase.auth.currentSession;
      if (current != null) {
        _lastKnownSession = current;
        _cacheTokensFromSession(current);
        return current;
      }
      if (_lastKnownSession != null) return _lastKnownSession;
      return null;
    } catch (e) {
      _log('getCurrentSession', 'خطأ أثناء جلب الجلسة الحالية', e);
      return _lastKnownSession;
    }
  }

  bool get isSignedIn {
    final user = getCurrentUser();
    final hasUser = user != null;
    _log('isSignedIn', 'حالة تسجيل الدخول: $hasUser');
    return hasUser;
  }

  Future<GoogleAuthResult> signInWithGoogle() async {
    final platform = detectPlatform();
    if (_isSigningIn) {
      _log('signInWithGoogle', 'عملية تسجيل دخول جارية بالفعل — تجاهل الطلب المكرر');
      return GoogleAuthResult.failure(
        message: 'عملية تسجيل الدخول جارية بالفعل. انتظر حتى تكتمل.',
        platform: platform,
      );
    }

    _log('signInWithGoogle', '========== بدء تدفق تسجيل الدخول عبر Google ==========');
    _log('signInWithGoogle', 'المنصة: ${platform.name} | البيئة: ${Environment.flavor.name} | kIsWeb=$kIsWeb');

    try {
      _isSigningIn = true;
      await _ensureInitialized();

      final redirectUri = getRedirectUri();
      _log('signInWithGoogle', 'Redirect URI المستخدم: "$redirectUri"');

      final sessionBefore = getCurrentSession();
      _log(
        'signInWithGoogle',
        'الجلسة قبل التسجيل: ${sessionBefore == null ? "لا توجد" : "موجودة (userId=${sessionBefore.user.id})"}',
      );

      if (platform == AuthPlatform.web) {
        return await _signInWithGoogleWeb(redirectUri, platform);
      }

      return await _signInWithGoogleNative(redirectUri, platform);
    } on TimeoutException catch (e, stack) {
      _log('signInWithGoogle', 'انتهت مهلة تسجيل الدخول (Timeout)', e);
      debugPrintStack(stackTrace: stack, label: 'Timeout StackTrace');
      return GoogleAuthResult.failure(
        message: 'انتهت مهلة إكمال تسجيل الدخول (3 دقائق). أعد المحاولة.',
        rawError: e,
        platform: platform,
      );
    } on AuthException catch (e, stack) {
      _log('signInWithGoogle', 'AuthException من Supabase', e);
      debugPrintStack(stackTrace: stack, label: 'AuthException StackTrace');
      String msg = e.message;
      if (msg.toLowerCase().contains('invalid credentials')) {
        msg = 'بيانات المصادقة غير صالحة. تأكد من إعدادات Google في Supabase.';
      } else if (msg.toLowerCase().contains('provider')) {
        msg = 'خطأ في موفر الخدمة: تأكد من تمكين Google في لوحة Supabase + إعدادات OAuth في Google Cloud Console.';
      } else if (msg.toLowerCase().contains('redirect') || msg.toLowerCase().contains('callback')) {
        msg = 'خطأ في Redirect URI: أضف "$redirectUri" إلى قائمة Redirect URLs في Supabase Dashboard.';
      }
      return GoogleAuthResult.failure(message: msg, rawError: e, platform: platform);
    } catch (e, stack) {
      _log('signInWithGoogle', 'خطأ عام غير متوقع أثناء تدفق تسجيل الدخول', e);
      debugPrintStack(stackTrace: stack, label: 'GeneralException StackTrace');
      return GoogleAuthResult.failure(
        message: 'حدث خطأ غير معروف: ${e.toString().split('\n').first}',
        rawError: e,
        platform: platform,
      );
    } finally {
      _isSigningIn = false;
      _log('signInWithGoogle', '========== نهاية تدفق تسجيل الدخول (finally) ==========');
    }
  }

  Future<GoogleAuthResult> _signInWithGoogleWeb(String redirectUri, AuthPlatform platform) async {
    _log('_signInWithGoogleWeb', 'بدء تدفق تسجيل الدخول للويب عبر Supabase OAuth');

    final redirectTo = redirectUri.isNotEmpty ? redirectUri : null;
    _log('_signInWithGoogleWeb', 'تمرير redirectTo: "${redirectTo ?? "null"}"');
    _log('_signInWithGoogleWeb', 'المطلوب scopes: ${_requiredScopes.join(", ")}');

    final bool started;
    try {
      started = await supabase.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirectTo,
        scopes: _requiredScopes.join(' '),
      );
    } catch (e) {
      _log('_signInWithGoogleWeb', 'استدعاء signInWithOAuth ألقى استثناءً', e);
      rethrow;
    }

    _log('_signInWithGoogleWeb', 'نتيجة استدعاء signInWithOAuth: started=$started');

    if (!started) {
      return GoogleAuthResult.failure(
        message: 'تعذر بدء تدفق المصادقة مع Google. تأكد من الاتصال بالإنترنت وإعدادات Supabase.',
        platform: platform,
      );
    }

    _log(
      '_signInWithGoogleWeb',
      'تم إطلاق التوجيه للويب بنجاح — سيتم مغادرة التطبيق حالياً وستتم معالجة العودة عبر OAuth callback عند تحميل التطبيق مرة أخرى',
    );

    await Future<void>.delayed(const Duration(milliseconds: 200));
    final session = getCurrentSession();
    if (session != null) {
      _log('_signInWithGoogleWeb', 'اكتشاف جلسة بعد التوجيه مباشرة — إرجاع النتيجة فوراً');
      return GoogleAuthResult.success(user: session.user, session: session, platform: platform);
    }

    return GoogleAuthResult.failure(
      message: 'تم إطلاق توجيه Google بنجاح. بعد العودة من Google سيتم استكمال العملية تلقائياً.',
      platform: platform,
    );
  }

  Future<GoogleAuthResult> _signInWithGoogleNative(String redirectUri, AuthPlatform platform) async {
    _log('_signInWithGoogleNative', 'بدء تدفق تسجيل الدخول على الموبايل: استراتيجية مزدوجة (Supabase OAuth + google_sign_in كـ fallback)');

    final completer = Completer<GoogleAuthResult>();
    late final StreamSubscription<AuthState> sub;
    bool done = false;

    sub = supabase.auth.onAuthStateChange.listen((data) {
      if (done) return;
      final event = data.event;
      final session = data.session;
      _log('_signInWithGoogleNative', 'AuthStateChange داخل الدالة: event=${event.name}');
      if (event == AuthChangeEvent.signedIn && session != null) {
        done = true;
        sub.cancel();
        if (!completer.isCompleted) {
          completer.complete(
            GoogleAuthResult.success(user: session.user, session: session, platform: platform),
          );
        }
      } else if (event == AuthChangeEvent.signedOut) {
        done = true;
        sub.cancel();
        if (!completer.isCompleted) {
          completer.complete(
            GoogleAuthResult.failure(
              message: 'تم إلغاء تسجيل الدخول أو انتهت الجلسة.',
              platform: platform,
            ),
          );
        }
      }
    }, onError: (Object err) {
      if (done) return;
      _log('_signInWithGoogleNative', 'خطأ في stream onAuthStateChange', err);
      done = true;
      sub.cancel();
      if (!completer.isCompleted) {
        completer.complete(
          GoogleAuthResult.failure(
            message: 'خطأ في تدفق المصادقة: ${err.toString().split('\n').first}',
            rawError: err,
            platform: platform,
          ),
        );
      }
    });

    try {
      final redirectTo = redirectUri.isNotEmpty ? redirectUri : null;
      _log('_signInWithGoogleNative', 'المحاولة الأولى: Supabase OAuth (redirectTo="${redirectTo ?? "null"}")');
      final started = await supabase.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirectTo,
        scopes: _requiredScopes.join(' '),
      );

      _log('_signInWithGoogleNative', 'نتيجة Supabase OAuth: started=$started');

      if (!started) {
        _log('_signInWithGoogleNative', 'Supabase OAuth فشل — البدء بالمحاولة الثانية: google_sign_in SDK');
        sub.cancel();
        return _signInWithGoogleSignInNative(platform);
      }
    } catch (e, stack) {
      _log('_signInWithGoogleNative', 'Supabase OAuth ألقى استثناء — الانتقال إلى fallback: google_sign_in', e);
      debugPrintStack(stackTrace: stack, label: 'SupabaseNativeOAuth StackTrace');
      sub.cancel();
      return _signInWithGoogleSignInNative(platform);
    }

    try {
      final result = await completer.future.timeout(_signInTimeout, onTimeout: () {
        sub.cancel();
        throw TimeoutException('انتهت مهلة الانتظار لاستكمال تسجيل الدخول على الموبايل');
      });
      return result;
    } on TimeoutException {
      sub.cancel();
      rethrow;
    } catch (e) {
      sub.cancel();
      rethrow;
    }
  }

  Future<GoogleAuthResult> _signInWithGoogleSignInNative(AuthPlatform platform) async {
    _log('_signInWithGoogleSignInNative', 'بدء Fallback باستخدام google_sign_in SDK بشكل مباشر');
    try {
      final GoogleSignInAccount? account = await _googleSignIn.signIn();
      if (account == null) {
        _log('_signInWithGoogleSignInNative', 'المستخدم ألغى تسجيل الدخول عبر واجهة Google');
        return GoogleAuthResult.failure(
          message: 'تم إلغاء تسجيل الدخول.',
          platform: platform,
        );
      }

      _log('_signInWithGoogleSignInNative', 'تم تسجيل الدخول عبر google_sign_in: email=${account.email}, id=${account.id}');

      final GoogleSignInAuthentication auth = await account.authentication;
      final idToken = auth.idToken;
      final accessToken = auth.accessToken;

      _log(
        '_signInWithGoogleSignInNative',
        'idToken موجود=${idToken != null}, accessToken موجود=${accessToken != null}',
      );

      if (idToken == null) {
        _log('_signInWithGoogleSignInNative', 'فشل: idToken فارغ', Exception('idToken is null'));
        return GoogleAuthResult.failure(
          message: 'تعذر استخراج مُعرّف الهوية من Google. تأكد من إعداد OAuth Client ID في Google Cloud Console.',
          platform: platform,
        );
      }

      final AuthResponse response = await supabase.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );

      final session = response.session;
      final user = response.user;
      if (session == null || user == null) {
        return GoogleAuthResult.failure(
          message: 'اكتمل تسجيل الدخول مع Google لكن لم يتم إنشاء جلسة صالحة في Supabase.',
          platform: platform,
        );
      }

      _cacheTokensFromSession(session);
      _lastKnownUser = user;
      _lastKnownSession = session;

      _log('_signInWithGoogleSignInNative', 'نجاح تسجيل الدخول عبر google_sign_in: userId=${user.id}, email=${user.email}');
      return GoogleAuthResult.success(user: user, session: session, platform: platform);
    } catch (e, stack) {
      _log('_signInWithGoogleSignInNative', 'فشل Fallback google_sign_in', e);
      debugPrintStack(stackTrace: stack, label: 'GoogleSignInFallback StackTrace');
      return GoogleAuthResult.failure(
        message: 'فشل تسجيل الدخول عبر Google: ${e.toString().split('\n').first}',
        rawError: e,
        platform: platform,
      );
    }
  }

  Future<bool> signOut() async {
    _log('signOut', '========== بدء تدفق تسجيل الخروج ==========');
    try {
      await _ensureInitialized();
      final platform = detectPlatform();

      try {
        await supabase.auth.signOut();
        _log('signOut', 'تم تسجيل الخروج من Supabase بنجاح');
      } catch (e) {
        _log('signOut', 'تحذير: فشل تسجيل الخروج من Supabase، لكن سيتم تنظيف الحالة المحلية', e);
      }

      if (platform == AuthPlatform.android || platform == AuthPlatform.ios) {
        try {
          final signedOut = await _googleSignIn.signOut();
          _log('signOut', 'google_signIn.signOut: $signedOut');
          await _googleSignIn.disconnect();
          _log('signOut', 'تم فصل حساب Google عبر google_sign_in');
        } catch (e) {
          _log('signOut', 'تحذير: فشل فصل حساب Google عبر google_sign_in', e);
        }
      }

      clearCache();
      _isSigningIn = false;

      _log('signOut', '========== تسجيل الخروج اكتمل بنجاح ==========');
      return true;
    } catch (e, stack) {
      _log('signOut', 'خطأ عام أثناء تسجيل الخروج', e);
      debugPrintStack(stackTrace: stack, label: 'signOut StackTrace');
      return false;
    }
  }

  Map<String, dynamic> getDiagnostics() {
    final platform = detectPlatform();
    final envDiag = Environment.config.toDiagnostics();
    return <String, dynamic>{
      'serviceInitialized': _authSubscription != null,
      'isSigningInNow': _isSigningIn,
      'platform': platform.name,
      'environment.flavor': Environment.flavor.name,
      'environment.isDevelopment': Environment.isDevelopment,
      'environment.isProduction': Environment.isProduction,
      'kIsWeb': kIsWeb,
      'redirectUri': getRedirectUri(),
      'webOrigin': kIsWeb ? Environment.currentWebOrigin : null,
      'hasSupabaseClient': true,
      'hasCurrentUser': isSignedIn,
      'currentUserId': getCurrentUser()?.id,
      'currentUserEmail': getCurrentUser()?.email,
      'cache.cachedAt': _cachedAt?.toIso8601String(),
      'cache.expiresAt': _expiresAt?.toIso8601String(),
      'cache.accessTokenPresent': _cachedAccessToken != null,
      'cache.providerTokenPresent': _cachedProviderToken != null,
      'cache.isAccessTokenValid': isAccessTokenValid,
      'requiredScopes': _requiredScopes,
      'mobileRedirectScheme': Environment.mobileRedirectScheme,
      'devWebPort': Environment.webRedirectDevPort,
      'envDiagnostics': envDiag,
    };
  }

  String describeDiagnostics() {
    final diag = getDiagnostics();
    final sb = StringBuffer();
    sb.writeln('========== GoogleAuthService Diagnostics ==========');
    for (final entry in diag.entries) {
      if (entry.key == 'envDiagnostics') continue;
      sb.writeln('  ${entry.key.padRight(28)} => ${entry.value ?? "null"}');
    }
    sb.writeln('--- Environment Config (from Environment class) ---');
    final envDiag = Environment.config.toDiagnostics();
    for (final entry in envDiag.entries) {
      sb.writeln('  env.${entry.key.padRight(24)} => ${entry.value ?? "null"}');
    }
    sb.writeln('===================================================');
    return sb.toString();
  }
}
