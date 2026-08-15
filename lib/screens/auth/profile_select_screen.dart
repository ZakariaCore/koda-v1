import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../db/database.dart';
import '../../db/queries/profiles.dart';
import '../../services/supabase_client.dart';
import '../../services/supabase_service.dart';
import '../../state/app_state.dart';
import '../../types/profile.dart';
import '../../widgets/top_bar.dart';

class ProfileSelectScreen extends StatefulWidget {
  const ProfileSelectScreen({super.key});

  @override
  State<ProfileSelectScreen> createState() => _ProfileSelectScreenState();
}

class _ProfileSelectScreenState extends State<ProfileSelectScreen> {
  List<Profile> profiles = [];
  bool isLoaded = false;
  bool _isGoogleSigningIn = false;
  bool _handlingOAuthCallback = false;
  String? _lastErrorMessage;
  late final StreamSubscription<AuthState> _authSubscription;

  @override
  void initState() {
    super.initState();
    _log('initState', 'بدء تهيئة شاشة اختيار الحساب');
    _log('initState', 'المنصة: kIsWeb=$kIsWeb');
    _log('initState', 'الجلسة الحالية: ${supabase.auth.currentSession != null ? "موجودة" : "غير موجودة"}');

    _authSubscription = supabase.auth.onAuthStateChange.listen((data) {
      final event = data.event;
      final session = data.session;
      _log(
        'onAuthStateChange',
        'استقبال حدث: ${event.name} | الجلسة موجودة: ${session != null}',
      );

      if (!mounted) return;

      if (event == AuthChangeEvent.signedIn && session != null) {
        _log('onAuthStateChange', 'تم تسجيل الدخول بنجاح — userId=${session.user.id}, email=${session.user.email}');
        final appState = context.read<AppState>();
        appState.runBackgroundBackupIfDue();
        setState(() {});
        _navigateToHomeIfReady();
      } else if (event == AuthChangeEvent.signedOut) {
        _log('onAuthStateChange', 'تم تسجيل الخروج');
        setState(() {});
      } else {
        setState(() {});
      }
    });

    _loadProfiles();
    _maybeHandleOAuthCallback();
  }

  @override
  void dispose() {
    _log('dispose', 'إلغاء الاشتراكات وتنظيف الحالة');
    _authSubscription.cancel();
    super.dispose();
  }

  Future<void> _loadProfiles() async {
    _log('_loadProfiles', 'بدء تحميل الحسابات المحلية من قاعدة البيانات');
    try {
      final db = await initDatabase();
      final loaded = await getAllProfiles(db);
      _log('_loadProfiles', 'تم تحميل ${loaded.length} حساباً محلياً');
      if (mounted) {
        setState(() {
          profiles = loaded;
          isLoaded = true;
        });
      }
      _navigateToHomeIfReady();
    } catch (e, stack) {
      _log('_loadProfiles', 'خطأ أثناء تحميل الحسابات المحلية', e);
      debugPrintStack(stackTrace: stack, label: '_loadProfiles StackTrace');
      if (mounted) {
        setState(() {
          isLoaded = true;
        });
      }
    }
  }

  Future<void> _maybeHandleOAuthCallback() async {
    if (!kIsWeb) {
      _log('_maybeHandleOAuthCallback', 'ليس منصة الويب — تخطي معالجة OAuth callback');
      return;
    }
    try {
      final currentUri = Uri.base;
      final hasQuery = currentUri.queryParameters.isNotEmpty;
      final hasFragment = currentUri.hasFragment && currentUri.fragment.isNotEmpty;
      if (!hasQuery && !hasFragment) {
        _log('_maybeHandleOAuthCallback', 'لا يوجد query/fragment في الـ URL — لا يوجد OAuth callback للمعالجة');
        return;
      }
      _log('_maybeHandleOAuthCallback', 'تم اكتشاف رابط يحتوي على query/fragment — بدء معالجة OAuth callback');
      if (!mounted) return;
      setState(() {
        _handlingOAuthCallback = true;
      });
      final handled = await SupabaseService.handleOAuthCallback(context: mounted ? context : null);
      _log('_maybeHandleOAuthCallback', 'نتيجة معالجة الـ callback: handled=$handled');
      if (!mounted) return;
      setState(() {
        _handlingOAuthCallback = false;
      });
    } catch (e, stack) {
      _log('_maybeHandleOAuthCallback', 'خطأ أثناء محاولة معالجة OAuth callback', e);
      debugPrintStack(stackTrace: stack, label: '_maybeHandleOAuthCallback StackTrace');
      if (!mounted) return;
      setState(() {
        _handlingOAuthCallback = false;
      });
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isGoogleSigningIn) {
      _log('_handleGoogleSignIn', 'عملية تسجيل الدخول جارية بالفعل — تجاهل النقرة المكررة');
      return;
    }

    _log('_handleGoogleSignIn', '========== بدء تدفق تسجيل الدخول عبر Google ==========');

    try {
      if (!mounted) return;
      setState(() {
        _isGoogleSigningIn = true;
        _lastErrorMessage = null;
      });

      final redirectUri = SupabaseService.getRedirectUri();
      late final String envName;
      try {
        final env = SupabaseService.detectEnvironment();
        envName = env.name;
        _log('_handleGoogleSignIn', 'البيئة المكتشفة: $envName');
      } catch (e) {
        envName = 'unknown';
        _log('_handleGoogleSignIn', 'فشل الكشف عن البيئة: $e');
      }
      _log('_handleGoogleSignIn', 'Redirect URI المستخدم: "$redirectUri"');
      _log('_handleGoogleSignIn', 'حالة الجلسة قبل الاستدعاء: ${supabase.auth.currentSession != null ? "موجودة" : "غير موجودة"}');

      final redirectTo = kIsWeb ? redirectUri : 'io.supabase.stockflow://login-callback';
      _log('_handleGoogleSignIn', 'تمرير redirectTo: "$redirectTo"');

      final completer = Completer<AuthResponse?>();
      StreamSubscription<AuthState>? mobileSub;
      bool mobileDone = false;

      if (!kIsWeb) {
        mobileSub = supabase.auth.onAuthStateChange.listen((data) {
          if (mobileDone) return;
          final event = data.event;
          final session = data.session;
          _log('_handleGoogleSignIn', 'استقبال AuthStateChange داخل الدالة: event=${event.name}');
          if (event == AuthChangeEvent.signedIn && session != null) {
            mobileDone = true;
            if (!completer.isCompleted) {
              completer.complete(AuthResponse(session: session, user: session.user));
            }
            mobileSub?.cancel();
          } else if (event == AuthChangeEvent.signedOut) {
            mobileDone = true;
            if (!completer.isCompleted) {
              completer.completeError(AuthException('تم إلغاء تسجيل الدخول'));
            }
            mobileSub?.cancel();
          }
        });
      }

      final oauthStarted = await supabase.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirectTo,
        scopes: 'openid email profile https://www.googleapis.com/auth/drive.file',
      );

      _log('_handleGoogleSignIn', 'استدعاء signInWithOAuth تم — started=$oauthStarted');

      if (kIsWeb) {
        _log('_handleGoogleSignIn', 'منصة الويب: سيتم إعادة توجيه المتصفح إلى جوجل خارج التطبيق... سيتم التعامل مع العودة عبر handleOAuthCallback عند إعادة تحميل التطبيق');
        if (!mounted) return;
        setState(() {
          _isGoogleSigningIn = false;
        });
        return;
      }

      final response = await completer.future.timeout(
        const Duration(minutes: 3),
        onTimeout: () {
          mobileSub?.cancel();
          throw TimeoutException('انتهت مهلة انتظار إكمال تسجيل الدخول');
        },
      );

      mobileSub?.cancel();
      _log('_handleGoogleSignIn', 'انتهى تدفق تسجيل الدخول على الموبايل — response isNotNull=${response != null}');

      if (response?.session != null && mounted) {
        _log('_handleGoogleSignIn', 'نجاح تسجيل الدخول — بدء الانتقال إلى الشاشة الرئيسية');
        _showSuccessSnackBar();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _navigateToHomeIfReady();
        });
      } else if (mounted) {
        _log('_handleGoogleSignIn', 'اكتمل التدفق ولكن لا توجد جلسة صالحة — عرض رسالة خطأ عامة');
        _showErrorDialog('تعذر استكمال تسجيل الدخول. حاول مرة أخرى.');
      }
    } on TimeoutException catch (e, stack) {
      _log('_handleGoogleSignIn', 'TIMEOUT: انتهت مهلة تدفق تسجيل الدخول', e);
      debugPrintStack(stackTrace: stack, label: 'TimeoutException StackTrace');
      if (mounted) {
        _lastErrorMessage = 'انتهت مهلة تسجيل الدخول. أعد المحاولة.';
        _showErrorDialog(_lastErrorMessage!);
      }
    } on AuthException catch (e, stack) {
      _log('_handleGoogleSignIn', 'AuthException: خطأ في المصادقة من Supabase', e);
      debugPrintStack(stackTrace: stack, label: 'AuthException StackTrace');
      if (mounted) {
        _lastErrorMessage = e.message;
        _showErrorDialog('خطأ في المصادقة:\n${e.message}');
      }
    } catch (e, stack) {
      _log('_handleGoogleSignIn', 'خطأ غير متوقع أثناء تدفق تسجيل الدخول', e);
      debugPrintStack(stackTrace: stack, label: 'GeneralException StackTrace');
      if (mounted) {
        _lastErrorMessage = e.toString().split('\n').first;
        _showErrorDialog('حدث خطأ غير متوقع:\n${e.toString().split('\n').first}');
      }
    } finally {
      if (mounted) {
        _log('_handleGoogleSignIn', '========== نهاية تدفق تسجيل الدخول (finally) — تنظيف حالة التحميل ==========');
        setState(() {
          _isGoogleSigningIn = false;
        });
      }
    }
  }

  void _navigateToHomeIfReady() {
    if (!mounted) return;
    final appState = context.read<AppState>();
    final hasSession = supabase.auth.currentSession != null;
    final hasActiveProfile = appState.activeProfile != null;
    final trialExpired = appState.trialExpired;

    _log(
      '_navigateToHomeIfReady',
      'فحص الشروط للانتقال: hasSession=$hasSession, hasActiveProfile=$hasActiveProfile, trialExpired=$trialExpired',
    );

    if (hasSession && !trialExpired && hasActiveProfile) {
      _log('_navigateToHomeIfReady', 'جميع الشروط مستوفاة — إعادة توجيه إلى /tabs');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.go('/tabs');
      });
    } else if (hasSession && !trialExpired && !hasActiveProfile) {
      _log('_navigateToHomeIfReady', 'مستخدم جوجل مسجّل ولكن لا يوجد حساب محلي نشط — يبقى في شاشة اختيار الحساب لعرض الحسابات المحلية');
    }
  }

  void _showSuccessSnackBar() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          textDirection: TextDirection.rtl,
          children: [
            Icon(Icons.check_circle, color: Colors.white, size: 20),
            SizedBox(width: 10),
            Text('تم تسجيل الدخول بنجاح'),
          ],
        ),
        backgroundColor: const Color(0xFF1f9d55),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _showErrorDialog(String message) {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            textDirection: TextDirection.rtl,
            children: [
              const Icon(Icons.error_outline, color: Color(0xFFe03131), size: 26),
              const SizedBox(width: 10),
              const Text(
                'فشل تسجيل الدخول',
                style: TextStyle(color: Color(0xFF1a1b1f), fontWeight: FontWeight.w700),
              ),
            ],
          ),
          content: Text(
            message,
            style: const TextStyle(fontSize: 15, color: Color(0xFF414755), height: 1.5),
            textAlign: TextAlign.right,
          ),
          actionsAlignment: MainAxisAlignment.start,
          actions: [
            TextButton(
              onPressed: () {
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text(
                'حسناً',
                style: TextStyle(
                  color: Color(0xFF1971c2),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _log(String tag, String message, [Object? error]) {
    final ts = DateTime.now().toIso8601String().split('.').first;
    final prefix = '[ProfileSelectScreen/$tag] $ts';
    if (error != null) {
      debugPrint('$prefix — ❌ ERROR: $message | Details: $error');
    } else {
      debugPrint('$prefix — ℹ️ $message');
    }
  }

  bool get _isAnyBusy => _isGoogleSigningIn || _handlingOAuthCallback;

  @override
  Widget build(BuildContext context) {
    final hasSession = supabase.auth.currentSession != null;
    final session = supabase.auth.currentSession;

    if (_handlingOAuthCallback && !hasSession) {
      return Scaffold(
        backgroundColor: const Color(0xFFfaf9fe),
        body: Column(
          children: [
            const TopBar(title: 'اختر حسابك'),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 48,
                        height: 48,
                        child: CircularProgressIndicator(
                          color: Color(0xFF1971c2),
                          strokeWidth: 3.5,
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'جاري إكمال تسجيل الدخول...',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF1a1b1f)),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'يرجى الانتظار لحظة',
                        style: TextStyle(fontSize: 14, color: Color(0xFF717785)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (!hasSession) {
      return Scaffold(
        backgroundColor: const Color(0xFFfaf9fe),
        body: Column(
          children: [
            const TopBar(title: 'اختر حسابك'),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 448),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: _isAnyBusy ? null : _handleGoogleSignIn,
                              borderRadius: BorderRadius.circular(12),
                              child: Opacity(
                                opacity: _isAnyBusy ? 0.65 : 1.0,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: _isAnyBusy ? 0.04 : 0.08),
                                        offset: const Offset(0, 2),
                                        blurRadius: 8,
                                      ),
                                    ],
                                    border: _isGoogleSigningIn
                                        ? Border.all(color: const Color(0xFF1971c2), width: 1.5)
                                        : null,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: _isGoogleSigningIn
                                        ? [
                                            const SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                color: Color(0xFF1971c2),
                                                strokeWidth: 2.5,
                                              ),
                                            ),
                                            const SizedBox(width: 14),
                                            const Text(
                                              'جاري التوجيه إلى Google...',
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF1971c2),
                                              ),
                                            ),
                                          ]
                                        : [
                                            const Icon(Icons.g_mobiledata, size: 28, color: Color(0xFF1a1b1f)),
                                            const SizedBox(width: 12),
                                            const Text(
                                              'تسجيل الدخول عبر Google',
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF1a1b1f),
                                              ),
                                            ),
                                          ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Center(
                        child: Text(
                          _isGoogleSigningIn
                              ? 'يتم الآن فتح صفحة Google للتسجيل...'
                              : 'استخدم حساب Google الخاص بك لمزامنة النسخ الاحتياطية وإلغاء قفل المزايا',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13, color: Color(0xFF717785), height: 1.5),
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
    }

    return Scaffold(
      backgroundColor: const Color(0xFFfaf9fe),
      body: Column(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const TopBar(title: 'اختر حسابك'),
              if (session?.user.email != null)
                Container(
                  width: double.infinity,
                  color: const Color(0xFFe7f5ff),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  alignment: Alignment.center,
                  child: Row(
                    textDirection: TextDirection.rtl,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle, size: 18, color: Color(0xFF1971c2)),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'تم تسجيل الدخول: ${session!.user.email}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF1864ab),
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          Expanded(
            child: isLoaded
                ? SingleChildScrollView(
                    padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 24),
                    child: Center(
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 448),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (profiles.isEmpty) ...[
                              Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.08),
                                      offset: const Offset(0, 2),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                                child: const Center(
                                  child: Text(
                                    'لا توجد حسابات متاحة',
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: Color(0xFF717785),
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ] else
                              ...profiles.map((profile) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: GestureDetector(
                                    onTap: _isAnyBusy
                                        ? null
                                        : () {
                                            context.push('/auth/pin', extra: profile.id);
                                          },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.08),
                                            offset: const Offset(0, 2),
                                            blurRadius: 8,
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        textDirection: TextDirection.rtl,
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            textDirection: TextDirection.rtl,
                                            children: [
                                              Text(
                                                profile.name,
                                                style: const TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF1a1b1f),
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                profile.type == 'cashier' ? 'كاشير' : 'مخزن',
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  color: Color(0xFF717785),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const Icon(
                                            Icons.arrow_back_ios,
                                            color: Color(0xFF414755),
                                            size: 18,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                          ],
                        ),
                      ),
                    ),
                  )
                : const Center(
                    child: CircularProgressIndicator(),
                  ),
          ),
        ],
      ),
    );
  }
}
