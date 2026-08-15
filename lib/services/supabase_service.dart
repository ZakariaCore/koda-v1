import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/environment.dart';
import 'supabase_client.dart' show supabase, initializeSupabase;

enum EnvironmentType { development, production }

class SupabaseService {
  static const String _homeRoute = '/tabs';
  static const String _authRoute = '/auth';

  static void _log(String tag, String message, [Object? error]) {
    final timestamp = DateTime.now().toIso8601String().split('.').first;
    final prefix = '[SupabaseService/$tag] $timestamp';
    if (error != null) {
      debugPrint('$prefix — ❌ ERROR: $message | Details: $error');
    } else {
      debugPrint('$prefix — ℹ️ $message');
    }
  }

  static String detectEnvironmentName() {
    return Environment.flavor.name;
  }

  static String getCurrentWebOrigin() {
    return Environment.currentWebOrigin;
  }

  static String resolveRedirectUri() {
    final uri = Environment.redirectUri;
    _log('resolveRedirectUri', 'نتيجة Environment.redirectUri: "$uri" | flavor=${Environment.flavor.name}');
    return uri;
  }

  static EnvironmentType detectEnvironment() {
    if (!kIsWeb) {
      final result = kDebugMode ? EnvironmentType.development : EnvironmentType.production;
      _log('detectEnvironment', 'ليس ويب — kDebugMode=$kDebugMode | النتيجة: "${result.name}"');
      return result;
    }
    try {
      final uri = Uri.base;
      final host = uri.host.toLowerCase();
      final origin = uri.origin.toLowerCase();
      final bool isDev = host == 'localhost' ||
          host == '127.0.0.1' ||
          host.startsWith('192.168.') ||
          host.startsWith('10.') ||
          RegExp(r'^172\.(1[6-9]|2\d|3[0-1])\.').hasMatch(host) ||
          host.endsWith('.local') ||
          origin.contains('localhost');
      final EnvironmentType result = isDev ? EnvironmentType.development : EnvironmentType.production;
      _log('detectEnvironment', 'host="$host" | origin="$origin" | النتيجة: "${result.name}"');
      return result;
    } catch (e) {
      _log('detectEnvironment', 'فشل كشف البيئة من Uri.base — fallback إلى Environment.flavor', e);
      final fallback = Environment.isDevelopment ? EnvironmentType.development : EnvironmentType.production;
      _log('detectEnvironment', 'Fallback result: "${fallback.name}"');
      return fallback;
    }
  }

  static String getRedirectUri() {
    final env = detectEnvironment();
    if (env == EnvironmentType.development) {
      const devCallback = 'http://localhost:5000/auth/callback';
      _log('getRedirectUri', 'بيئة التطوير (${EnvironmentType.development.name}) → Redirect URI: "$devCallback"');
      return devCallback;
    }
    final origin = getCurrentWebOrigin();
    final prodCallback = origin.isEmpty ? Environment.redirectUri : '$origin/auth/callback';
    _log('getRedirectUri', 'بيئة الإنتاج (${EnvironmentType.production.name}) → Redirect URI: "$prodCallback" | origin="$origin"');
    return prodCallback;
  }

  static String getBackupMethod() {
    final hasServer = Environment.hasBackupServer;
    final serverUrl = Environment.backupServerUrl;
    _log(
      'getBackupMethod',
      'Environment.hasBackupServer=$hasServer | backupServerUrl=${serverUrl ?? "(null)"} | isProduction=${Environment.isProduction}',
    );
    if (hasServer) {
      const method = 'backup_server';
      _log('getBackupMethod', '✅ يوجد Backup Server مخصص → طريقة النسخ الاحتياطي: "$method"');
      return method;
    }
    const method = 'google_drive';
    _log('getBackupMethod', 'ℹ️ لا يوجد Backup Server مخصص (أو بيئة development) → طريقة النسخ الاحتياطي: "$method" (Google Drive)');
    return method;
  }

  static Future<AuthResponse?> signInWithGoogle({BuildContext? context}) async {
    try {
      _log('GoogleSignIn', '========== بدء تدفق تسجيل الدخول عبر Google (SupabaseService) ==========');
      _log('GoogleSignIn', 'المنصة الحالية: kIsWeb=$kIsWeb | flavor=${Environment.flavor.name}');

      final redirectUri = getRedirectUri();
      final mobileScheme = Environment.mobileRedirectScheme;
      _log('GoogleSignIn', 'Web Redirect URI: "$redirectUri"');
      _log('GoogleSignIn', 'Mobile Redirect Scheme: "$mobileScheme"');

      _log('GoogleSignIn', 'Supabase URL من Environment: "${Environment.supabaseUrl}"');
      _log('GoogleSignIn', 'Supabase Anon Key طوله: ${Environment.supabaseAnonKey.length}');

      final sessionBefore = supabase.auth.currentSession;
      _log(
        'GoogleSignIn',
        'الجلسة الحالية قبل التسجيل: ${sessionBefore == null ? "لا توجد" : "موجودة (userId=${sessionBefore.user.id})"}',
      );

      final redirectTo = kIsWeb ? redirectUri : mobileScheme;
      final supabaseUrlVal = Environment.supabaseUrl;
      final schemeLen = supabaseUrlVal.indexOf('://');
      final cleanRedirect = schemeLen > 0 && redirectTo.startsWith(supabaseUrlVal.substring(0, schemeLen))
          ? redirectTo
          : redirectTo;
      _log('GoogleSignIn', 'تمرير redirectTo إلى signInWithOAuth: "$cleanRedirect"');

      final success = await supabase.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirectTo,
        scopes: 'openid email profile https://www.googleapis.com/auth/drive.file',
      );

      _log('GoogleSignIn', 'نتيجة استدعاء signInWithOAuth: started=$success');

      if (kIsWeb) {
        _log(
          'GoogleSignIn',
          'تم إطلاق تدفق التوجيه على الويب — ستتم إعادة توجيه المتصفح خارج التطبيق، وسيتم التعامل مع العودة عبر handleOAuthCallback عند تحميل التطبيق مرة أخرى',
        );
        return null;
      }

      final completer = Completer<AuthResponse?>();
      StreamSubscription<AuthState>? sub;

      sub = supabase.auth.onAuthStateChange.listen((data) {
        final event = data.event;
        final session = data.session;
        _log(
          'GoogleSignIn',
          'استقبال AuthStateChange: event=${event.name}, sessionExists=${session != null}',
        );

        if (event == AuthChangeEvent.signedIn && session != null) {
          if (!completer.isCompleted) {
            completer.complete(AuthResponse(session: session, user: session.user));
          }
          sub?.cancel();
        } else if (event == AuthChangeEvent.signedOut) {
          if (!completer.isCompleted) {
            completer.completeError(AuthException('تم إلغاء تسجيل الدخول أو انتهت الجلسة'));
          }
          sub?.cancel();
        }
      }, onError: (Object err) {
        _log('GoogleSignIn', 'خطأ في الاشتراك onAuthStateChange', err);
        if (!completer.isCompleted) {
          completer.completeError(AuthException(err.toString()));
        }
        sub?.cancel();
      });

      return completer.future.timeout(
        const Duration(minutes: 3),
        onTimeout: () {
          sub?.cancel();
          throw TimeoutException('انتهت مهلة انتظار إكمال تسجيل الدخول عبر Google');
        },
      ).then((response) {
        if (response?.session != null && context != null && context.mounted) {
          _log('GoogleSignIn', '✅ نجاح تسجيل الدخول — إعادة توجيه المستخدم إلى الشاشة الرئيسية: "$_homeRoute"');
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              GoRouter.of(context).go(_homeRoute);
            }
          });
        }
        return response;
      }).catchError((Object err) {
        _log('GoogleSignIn', '❌ فشل تدفق تسجيل الدخول', err);
        if (context != null && context.mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('فشل تسجيل الدخول عبر Google: ${err.toString().split('\n').first}')),
              );
            }
          });
        }
        return null;
      });
    } on TimeoutException catch (e, stack) {
      _log('GoogleSignIn', '⏱️ انتهت المهلة أثناء تدفق تسجيل الدخول', e);
      debugPrintStack(stackTrace: stack, label: 'TimeoutException StackTrace');
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لم يتم إكمال تسجيل الدخول في الوقت المحدد')),
        );
      }
      return null;
    } on AuthException catch (e, stack) {
      _log('GoogleSignIn', 'AuthException أثناء تسجيل الدخول', e);
      debugPrintStack(stackTrace: stack, label: 'AuthException StackTrace');
      if (context != null && context.mounted) {
        String msg = e.message;
        if (msg.toLowerCase().contains('invalid credentials')) {
          msg = 'بيانات المصادقة غير صالحة. تأكد من إعدادات Google في Supabase.';
        } else if (msg.toLowerCase().contains('provider')) {
          msg = 'خطأ في موفر الخدمة: تأكد من تمكين Google في لوحة Supabase + إعدادات OAuth في Google Cloud Console.';
        } else if (msg.toLowerCase().contains('redirect') || msg.toLowerCase().contains('callback')) {
          final expectedUri = getRedirectUri();
          msg = 'خطأ في Redirect URI: أضف "$expectedUri" إلى قائمة Redirect URLs في Supabase Dashboard و Google Cloud Console.';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ في المصادقة: $msg')),
        );
      }
      return null;
    } catch (e, stack) {
      _log('GoogleSignIn', 'خطأ غير متوقع أثناء تسجيل الدخول', e);
      debugPrintStack(stackTrace: stack, label: 'GeneralException StackTrace');
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ غير معروف: ${e.toString().split('\n').first}')),
        );
      }
      return null;
    }
  }

  static Future<Session?> getSessionFromCode({
    required String authCode,
  }) async {
    const methodTag = 'getSessionFromCode';
    try {
      _log(methodTag, '========== بدء تبديل Authorization Code → Session (Supabase 2.8.3 API) ==========');
      _log(methodTag, 'authCode طوله: ${authCode.length} | غير فارغ: ${authCode.trim().isNotEmpty}');
      _log(methodTag, 'ملاحظة: معامل codeVerifier تم إزالته في Supabase SDK الحديث — يتم إدارة PKCE داخلياً');

      if (authCode.trim().isEmpty) {
        _log(methodTag, 'authCode فارغ — إرجاع null', ArgumentError.notNull('authCode'));
        return null;
      }

      _log(methodTag, 'استدعاء supabase.auth.exchangeCodeForSession(authCode) — بدون معاملات إضافية');
      final dynamic rawResponse = await supabase.auth.exchangeCodeForSession(authCode);
      _log(methodTag, 'نوع الاستجابة من SDK: ${rawResponse.runtimeType.toString()}');

      Session? extractedSession;
      try {
        if (rawResponse is Session) {
          extractedSession = rawResponse;
          _log(methodTag, 'تم استخراج الجلسة مباشرة — الاستجابة كانت من نوع Session');
        } else if (rawResponse is AuthResponse) {
          extractedSession = rawResponse.session;
          _log(methodTag, 'تم استخراج الجلسة من AuthResponse.session — موجودة: ${extractedSession != null}');
        } else {
          try {
            final dynamic sessionField = rawResponse?.session;
            if (sessionField != null && sessionField is Session) {
              extractedSession = sessionField;
              _log(methodTag, 'تم استخراج الجلسة عبر reflection من .session');
            }
          } catch (_) {}
          try {
            final dynamic toJsonResult = rawResponse?.toJson();
            if (toJsonResult != null && toJsonResult is Map<String, dynamic>) {
              _log(methodTag, 'toJson() keys: ${toJsonResult.keys.take(10).join(", ")}');
            }
          } catch (_) {}
        }
      } catch (extractErr) {
        _log(methodTag, 'فشل استخلاص Session من الاستجابة — محاولة fallback إلى currentSession', extractErr);
      }

      if (extractedSession == null) {
        _log(methodTag, 'لم يتم استخراج الجلسة من الاستجابة — التحقق من supabase.auth.currentSession كـ fallback');
        extractedSession = supabase.auth.currentSession;
        if (extractedSession != null) {
          _log(methodTag, '✅ Fallback ناجح: currentSession موجودة (${extractedSession.user.id}) — تم تعيينها تلقائياً من قبل SDK');
        }
      }

      if (extractedSession != null) {
        _log(methodTag, '✅ الجلسة النهائية موجودة:');
        _log(methodTag, '  userId         : ${extractedSession.user.id}');
        _log(methodTag, '  email          : ${extractedSession.user.email ?? "(غير متاح)"}');
        _log(methodTag, '  accessTokenLen : ${extractedSession.accessToken.length}');
        _log(methodTag, '  refreshToken?  : ${extractedSession.refreshToken != null && extractedSession.refreshToken!.isNotEmpty ? "نعم" : "لا"}');
        _log(methodTag, '  expiresIn      : ${extractedSession.expiresIn?.toString() ?? "(غير محدد)"} ثانية');
        _log(methodTag, '  providerToken? : ${extractedSession.providerToken != null ? "نعم (Google Drive متاح)" : "لا"}');
        return extractedSession;
      }

      _log(methodTag, '❌ فشل الحصول على جلسة صالحة — جميع الوسائل فشلت', Exception('Empty session after exchangeCodeForSession'));
      return null;
    } on AuthException catch (authErr, stack) {
      _log(methodTag, 'AuthException أثناء تبديل الـ code', authErr);
      debugPrintStack(stackTrace: stack, label: '$methodTag AuthException StackTrace');
      return null;
    } catch (generalErr, stack) {
      _log(methodTag, 'خطأ عام أثناء getSessionFromCode', generalErr);
      debugPrintStack(stackTrace: stack, label: '$methodTag General StackTrace');
      return null;
    }
  }

  static Future<AuthSessionUrlResponse> processOAuthAuthCode(String authCode) async {
    try {
      _log('processOAuthAuthCode', '========== بدء معالجة OAuth auth code ==========');
      _log('processOAuthAuthCode', 'authCode طوله: ${authCode.length} | فارغ بعد trim: ${authCode.trim().isEmpty}');

      if (authCode.trim().isEmpty) {
        throw ArgumentError.value(authCode, 'authCode', 'OAuth auth code فارغ');
      }

      final response = await supabase.auth.exchangeCodeForSession(authCode.trim());
      _log('processOAuthAuthCode', '✅ تم تبديل الـ auth code بنجاح — نوع الاستجابة: ${response.runtimeType}');

      final accessToken = response.session?.accessToken;
      if (accessToken == null) {
        throw Exception('فشل الحصول على access token من OAuth (response.session?.accessToken == null)');
      }
      _log('processOAuthAuthCode', 'تم استخراج accessToken بنجاح: طول=${accessToken.length}');
      _log('processOAuthAuthCode', 'الجلسة تحتوي على user: ${response.session?.user.id ?? "(null)"} | email: ${response.session?.user.email ?? "(null)"}');
      _log('processOAuthAuthCode', 'providerToken موجود: ${response.session?.providerToken != null ? "نعم (Google Drive متاح)" : "لا"}');

      _log('processOAuthAuthCode', 'تعيين الجلسة في الـ Auth client عبر setSession(String) positional ...');
      await supabase.auth.setSession(accessToken);
      _log('processOAuthAuthCode', '✅ تم تعيين الجلسة بنجاح في SupabaseAuth client');

      return response;
    } on AuthException catch (e, st) {
      _log('processOAuthAuthCode', 'AuthException أثناء معالجة OAuth: ${e.message}', e);
      debugPrintStack(stackTrace: st, label: 'processOAuthAuthCode AuthException StackTrace');
      rethrow;
    } catch (e, st) {
      _log('processOAuthAuthCode', 'خطأ OAuth عام: $e', e);
      debugPrintStack(stackTrace: st, label: 'processOAuthAuthCode General StackTrace');
      rethrow;
    }
  }

  static Future<Session?> setSessionFromTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    const methodTag = 'setSessionFromTokens';
    try {
      _log(methodTag, '========== بدء setSession من access_token + refresh_token (Supabase accessToken positional API) ==========');
      _log(methodTag, 'accessToken طوله: ${accessToken.length} | غير فارغ: ${accessToken.trim().isNotEmpty}');
      _log(methodTag, 'refreshToken طوله: ${refreshToken.length} | غير فارغ: ${refreshToken.trim().isNotEmpty}');
      _log(methodTag, 'ملاحظة: setSession الحديث يقبل accessToken كـ positional String argument واحد — سيتم استخدام استراتيجيات متعددة للتوافق');

      if (accessToken.trim().isEmpty) {
        _log(methodTag, 'accessToken فارغ — إرجاع null', ArgumentError.notNull('accessToken'));
        return null;
      }

      final cleanRefresh = refreshToken.trim();
      final cleanAccess = accessToken.trim();
      final Map<String, dynamic> minimalSessionJson = <String, dynamic>{
        'access_token': cleanAccess,
        if (cleanRefresh.isNotEmpty) 'refresh_token': cleanRefresh,
        'expires_in': 3600,
        'token_type': 'bearer',
      };
      final String sessionJsonStr = jsonEncode(minimalSessionJson);
      _log(methodTag, 'تم بناء JSON بسيط للـ Session: keys=${minimalSessionJson.keys.join(", ")}');

      dynamic rawResponse;
      bool usedPositionalAccessToken = false;
      bool usedRecoverSession = false;
      bool usedFallbackPositional = false;

      // ────────── [1/3] الاستراتيجية الأولى: setSession(accessToken) positional String ──────────
      try {
        _log(methodTag, '[1/3] محاولة setSession(accessToken) — تمرير accessToken كـ positional String');
        final minimalJson = minimalSessionJson as Map<String, dynamic>;
        final accessToken = minimalJson['access_token'] as String?;
        if (accessToken == null) {
          throw Exception('لا يوجد access token في البيانات');
        }
        _log(methodTag, '[1/3] تم استخراج accessToken من JSON بنجاح: طول=${accessToken.length}');
        rawResponse = await supabase.auth.setSession(accessToken);
        usedPositionalAccessToken = true;
        _log(methodTag, '[1/3] ✅ استدعاء setSession(String) نجح');
      } catch (s1Err) {
        _log(methodTag, '[1/3] ⚠️ فشل setSession(String): ${s1Err.toString().split('\n').first} — الانتقال إلى الاستراتيجية الثانية');
      }

      // ────────── [2/3] الاستراتيجية الثانية: recoverSession(JSON string) ──────────
      if (!usedPositionalAccessToken) {
        try {
          _log(methodTag, '[2/3] محاولة recoverSession(jsonString) — الطريقة الموصى بها للـ API الحديث');
          rawResponse = await supabase.auth.recoverSession(sessionJsonStr);
          usedRecoverSession = true;
          _log(methodTag, '[2/3] ✅ استدعاء recoverSession() نجح');
        } catch (s2Err) {
          _log(methodTag, '[2/3] ⚠️ فشل recoverSession(): ${s2Err.toString().split('\n').first} — الانتقال إلى الاستراتيجية الثالثة (Fallback positional)');
        }
      }

      // ────────── [3/3] الاستراتيجية الثالثة: Fallback positional setSession ──────────
      if (!usedPositionalAccessToken && !usedRecoverSession) {
        try {
          _log(methodTag, '[3/3] محاولة Fallback: setSession positional String (accessToken فقط)');
          if (cleanRefresh.isEmpty) {
            _log(methodTag, '[3/3] refreshToken فارغ — استدعاء setSession مع accessToken فقط');
            rawResponse = await supabase.auth.setSession(cleanAccess);
          } else {
            rawResponse = await supabase.auth.setSession(cleanAccess);
          }
          usedFallbackPositional = true;
          _log(methodTag, '[3/3] ✅ استدعاء setSession (positional) نجح');
        } catch (s3Err, s3Stack) {
          _log(methodTag, '[3/3] ❌ فشلت جميع الاستراتيجيات الثلاث — لا يمكن استدعاء setSession بأي شكل', s3Err);
          debugPrintStack(stackTrace: s3Stack, label: 'All-setSession-strategies StackTrace');
          rethrow;
        }
      }

      _log(
        methodTag,
        'نوع الاستجابة من SDK: ${rawResponse?.runtimeType.toString() ?? "(null)"} | استخدم الاستراتيجية: ${usedPositionalAccessToken ? "positional-accessToken" : usedRecoverSession ? "recoverSession" : usedFallbackPositional ? "positional-fallback" : "unknown"}',
      );

      Session? extractedSession;
      try {
        if (rawResponse is Session) {
          extractedSession = rawResponse;
        } else if (rawResponse is AuthResponse) {
          extractedSession = rawResponse.session;
        } else {
          try {
            final dynamic s = rawResponse?.session;
            if (s != null && s is Session) extractedSession = s;
          } catch (_) {}
        }
      } catch (extractErr) {
        _log(methodTag, 'فشل استخلاص Session من الاستجابة — fallback إلى currentSession', extractErr);
      }

      if (extractedSession == null) {
        extractedSession = supabase.auth.currentSession;
        if (extractedSession != null) {
          _log(methodTag, '✅ Fallback: تم تعيين الجلسة تلقائياً من قبل SDK → currentSession موجودة (${extractedSession.user.id})');
        }
      }

      if (extractedSession == null) {
        _log(methodTag, '❌ فشل setSessionFromTokens: لا توجد جلسة صالحة بعد جميع الاستراتيجيات', Exception('Empty session after all setSession strategies'));
        return null;
      }

      final String? finalProviderToken = extractedSession.providerToken;
      _log(
        methodTag,
        '✅ setSessionFromTokens ناجح → userId=${extractedSession.user.id}, email=${extractedSession.user.email ?? "-"}, providerTokenموجود=${finalProviderToken != null}',
      );
      return extractedSession;
    } on AuthException catch (authErr, stack) {
      _log(methodTag, 'AuthException أثناء setSession', authErr);
      debugPrintStack(stackTrace: stack, label: '$methodTag AuthException StackTrace');
      return null;
    } catch (generalErr, stack) {
      _log(methodTag, 'خطأ عام أثناء setSessionFromTokens', generalErr);
      debugPrintStack(stackTrace: stack, label: '$methodTag GeneralException StackTrace');
      return null;
    }
  }

  static Future<bool> handleOAuthCallback({BuildContext? context}) async {
    const methodTag = 'OAuthCallback';
    try {
      _log(methodTag, '╔══════════════════════════════════════════════════════════════════╗');
      _log(methodTag, '║   بدء معالجة OAuth callback (الويب فقط) — Supabase 2.8.3 API    ║');
      _log(methodTag, '╚══════════════════════════════════════════════════════════════════╝');

      if (!kIsWeb) {
        _log(methodTag, 'التطبيق ليس على الويب — تخطي معالجة الـ callback');
        return false;
      }

      final currentUri = Uri.base;
      _log(methodTag, 'الـ URL الحالي للمتصفح: "${currentUri.toString()}"');
      _log(methodTag, 'Environment flavor         : ${Environment.flavor.name}');
      _log(methodTag, 'Expected redirectUri       : "${getRedirectUri()}" (via getRedirectUri — detectEnvironment)');
      _log(methodTag, 'Environment.currentWebOrigin : "${Environment.currentWebOrigin}"');

      final queryParams = currentUri.queryParameters;
      final fragment = currentUri.hasFragment ? currentUri.fragment : '';
      _log(methodTag, 'عدد query parameters       : ${queryParams.length}');
      _log(methodTag, 'Fragment موجود؟            : ${fragment.isNotEmpty} (الطول: ${fragment.length})');

      if (queryParams.isEmpty && fragment.isEmpty) {
        _log(methodTag, 'لا يوجد query parameters ولا fragment — لا يوجد OAuth callback للمعالجة → خروج مبكر');
        return false;
      }

      _log(methodTag, '────────── [1/6] تفريغ Query Parameters للحسابات (الحساسية مخفية) ──────────');
      if (queryParams.isNotEmpty) {
        for (final entry in queryParams.entries) {
          final key = entry.key.toLowerCase();
          final isSensitive = key.contains('token') ||
              key.contains('code') ||
              key.contains('verifier') ||
              key.contains('secret');
          if (isSensitive) {
            _log(methodTag, '  › ${entry.key.padRight(22)}: (قيمة حساسية — مخفية — طول: ${entry.value.length})');
          } else {
            _log(methodTag, '  › ${entry.key.padRight(22)}: "${entry.value}"');
          }
        }
      }

      _log(methodTag, '────────── [2/6] فحص وجود خطأ من موفر OAuth ──────────');
      final errorCode = queryParams['error'];
      final errorDescription = queryParams['error_description'] ?? queryParams['error_description_uri'];
      if (errorCode != null) {
        final fullMsg = 'OAuth Error من Google/Supabase: [$errorCode] — ${errorDescription ?? 'لا يوجد وصف إضافي'}';
        _log(methodTag, fullMsg, Exception(errorCode));
        if (context != null && context.mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('فشل تسجيل الدخول عبر Google: ${errorDescription ?? errorCode}'),
                  backgroundColor: Colors.red.shade700,
                  duration: const Duration(seconds: 6),
                ),
              );
              GoRouter.of(context).go(_authRoute);
            }
          });
        }
        return false;
      }
      _log(methodTag, '✅ لا يوجد error param — جيد');

      _log(methodTag, '────────── [3/6] فحص جلسة SDK الحالية (Auto-detect) ──────────');
      await Future<void>.delayed(const Duration(milliseconds: 400));
      final existingSession = supabase.auth.currentSession;
      if (existingSession != null) {
        _log(methodTag, '✅ اكتشاف تلقائي لناجح — SDK قام بتحليل الـ URL وتعيين الجلسة بمفرده!');
        _log(methodTag, '  userId : ${existingSession.user.id}');
        _log(methodTag, '  email  : ${existingSession.user.email ?? "(غير متاح)"}');
        _log(methodTag, '  providerToken موجود: ${existingSession.providerToken != null}');
        if (context != null && context.mounted) {
          _log(methodTag, '→ إعادة توجيه المستخدم إلى الشاشة الرئيسية: "$_homeRoute"');
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              GoRouter.of(context).go(_homeRoute);
            }
          });
        }
        return true;
      }
      _log(methodTag, 'SDK لم يقم بتعيين جلسة تلقائياً — ننتقل إلى الطرق اليدوية');

      _log(methodTag, '────────── [4/6] الطريقة أ: تبديل الـ authorization code → جلسة ──────────');
      final code = queryParams['code'];
      if (code != null && code.trim().isNotEmpty) {
        _log(methodTag, 'تم العثور على ?code= في URL → استدعاء getSessionFromCode()');
        final session = await getSessionFromCode(authCode: code);
        if (session != null) {
          _log(methodTag, '✅ الطريقة (أ) ناجحة — تم الحصول على جلسة صالحة');
          if (context != null && context.mounted) {
            _log(methodTag, '→ إعادة توجيه إلى الشاشة الرئيسية "$_homeRoute"');
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) {
                GoRouter.of(context).go(_homeRoute);
              }
            });
          }
          return true;
        }
        _log(methodTag, '⚠️ الطريقة (أ) فشلت — المتابعة إلى الطريقة ب');
      } else {
        _log(methodTag, 'لا يوجد ?code= في الـ URL — تخطي الطريقة (أ)');
      }

      _log(methodTag, '────────── [5/6] الطريقة ب: استخدام access_token + refresh_token مباشرة ──────────');
      final accessToken = queryParams['access_token'];
      final refreshToken = queryParams['refresh_token'];
      if (accessToken != null && accessToken.trim().isNotEmpty) {
        _log(methodTag, 'تم العثور على ?access_token= في URL → استدعاء setSessionFromTokens()');
        final effectiveRefresh = refreshToken ?? '';
        final session = await setSessionFromTokens(
          accessToken: accessToken,
          refreshToken: effectiveRefresh,
        );
        if (session != null) {
          _log(methodTag, '✅ الطريقة (ب) ناجحة — setSessionFromTokens أعادت جلسة صالحة');
          if (context != null && context.mounted) {
            _log(methodTag, '→ إعادة توجيه إلى الشاشة الرئيسية "$_homeRoute"');
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) {
                GoRouter.of(context).go(_homeRoute);
              }
            });
          }
          return true;
        }
        _log(methodTag, '⚠️ الطريقة (ب) فشلت أيضاً — الجلسة ما زالت فارغة');
      } else {
        _log(methodTag, 'لا يوجد ?access_token= في الـ URL — تخطي الطريقة (ب)');
      }

      _log(methodTag, '────────── [6/6] ملخص نتيجة المعالجة ──────────');
      _log(methodTag, '❌ انتهت جميع الطرق بدون جلسة صالحة:');
      _log(methodTag, '  - Auto-detect (currentSession) : فشل');
      _log(methodTag, '  - Code exchange (getSessionFromCode) : ${code == null ? "غير مطبّق" : "فشل"}');
      _log(methodTag, '  - Token setSession (setSessionFromTokens) : ${accessToken == null ? "غير مطبّق" : "فشل"}');

      final noMatchErr = 'لا توجد معاملات OAuth صالحة في الـ URL. تأكد من أن Redirect URL متطابق في Google Cloud Console و Supabase. Redirect URI المتوقع: "${getRedirectUri()}"';
      if (context != null && context.mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(noMatchErr),
                backgroundColor: Colors.orange.shade800,
                duration: const Duration(seconds: 8),
              ),
            );
          }
        });
      }
      return false;
    } catch (e, stack) {
      _log(methodTag, '💥 خطأ عام غير متوقع أثناء معالجة OAuth callback', e);
      debugPrintStack(stackTrace: stack, label: 'handleOAuthCallback StackTrace');
      if (context != null && context.mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('خطأ أثناء تسجيل الدخول: ${e.toString().split('\n').first}')),
            );
          }
        });
      }
      return false;
    }
  }

  static Future<void> signOut({BuildContext? context}) async {
    try {
      _log('SignOut', '========== بدء الخروج من الحساب ==========');
      await supabase.auth.signOut();
      _log('SignOut', '✅ تم الخروج بنجاح');
      if (context != null && context.mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            GoRouter.of(context).go(_authRoute);
          }
        });
      }
    } catch (e) {
      _log('SignOut', 'خطأ أثناء الخروج', e);
    }
  }

  static Map<String, dynamic> getDiagnostics() {
    final envDiag = Environment.config.toDiagnostics();
    return <String, dynamic>{
      ...envDiag,
      'kIsWeb': kIsWeb,
      'environment': Environment.flavor.name,
      'isDevelopment': Environment.isDevelopment,
      'isProduction': Environment.isProduction,
      'webOrigin': kIsWeb ? Environment.currentWebOrigin : null,
      'resolvedRedirectUri': getRedirectUri(),
      'supabaseUrl': Environment.supabaseUrl,
      'hasBackupServerDefault': Environment.hasBackupServer,
      'defaultBackupServerUrl': Environment.backupServerUrl ?? '(غير معرّف في Environment)',
      'hasClient': true,
      'hasCurrentSession': supabase.auth.currentSession != null,
      'currentSessionUserId': supabase.auth.currentSession?.user.id,
      'currentSessionEmail': supabase.auth.currentSession?.user.email,
      'providerTokenExists': supabase.auth.currentSession?.providerToken != null,
    };
  }
}
