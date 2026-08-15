import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';

enum AuthLevel { none, guestTrial, googleOAuth, localProfile }

enum GuardRedirectDecision {
  allow,
  goToAuth,
  goToHome,
  stayInPlace,
}

class GuardRedirectResult {
  final GuardRedirectDecision decision;
  final String? redirectTo;
  final String reasonCode;
  final String reasonDescription;
  final AuthLevel authLevel;

  const GuardRedirectResult({
    required this.decision,
    required this.reasonCode,
    required this.reasonDescription,
    required this.authLevel,
    this.redirectTo,
  });

  static GuardRedirectResult allow(AuthLevel level, String code, String description) {
    return GuardRedirectResult(
      decision: GuardRedirectDecision.allow,
      reasonCode: code,
      reasonDescription: description,
      authLevel: level,
    );
  }

  static GuardRedirectResult goTo(
    String path,
    AuthLevel level,
    String code,
    String description,
  ) {
    return GuardRedirectResult(
      decision: path == '/auth'
          ? GuardRedirectDecision.goToAuth
          : (path == '/tabs' ? GuardRedirectDecision.goToHome : GuardRedirectDecision.stayInPlace),
      redirectTo: path,
      reasonCode: code,
      reasonDescription: description,
      authLevel: level,
    );
  }

  static GuardRedirectResult stay(AuthLevel level, String code, String description) {
    return GuardRedirectResult(
      decision: GuardRedirectDecision.stayInPlace,
      reasonCode: code,
      reasonDescription: description,
      authLevel: level,
    );
  }

  @override
  String toString() {
    return 'GuardRedirectResult(decision=${decision.name}, redirectTo=$redirectTo, level=${authLevel.name}, code=$reasonCode, desc="$reasonDescription")';
  }
}

void _log(String tag, String message, [Object? error]) {
  final ts = DateTime.now().toIso8601String().split('.').first;
  final prefix = '[NavigationGuard/$tag] $ts';
  if (error != null) {
    debugPrint('$prefix — ❌ ERROR: $message | Details: $error');
  } else {
    debugPrint('$prefix — ℹ️ $message');
  }
}

AuthLevel _computeAuthLevel(AppState appState) {
  final hasLocalProfile = appState.activeProfile != null;
  final hasGoogleSession =
      appState.oauthSession != null || appState.supabaseSession != null || appState.googleUser != null;
  final trialExpired = appState.trialExpired;

  if (hasLocalProfile) return AuthLevel.localProfile;
  if (hasGoogleSession) return AuthLevel.googleOAuth;
  if (!trialExpired) return AuthLevel.guestTrial;
  return AuthLevel.none;
}

GuardRedirectResult _evaluateDecision(
  BuildContext context,
  GoRouterState state,
  AppState appState,
) {
  final currentPath = state.matchedLocation;
  final inAuthGroup = currentPath == '/auth' || currentPath.startsWith('/auth/');
  final authLevel = _computeAuthLevel(appState);
  final trialExpired = appState.trialExpired;
  final isAuthLoading = appState.isAuthLoading;
  final dbReady = appState.dbReady;

  _log(
    '_evaluateDecision',
    'تقييم الحالة للمسار "$currentPath" | inAuth=$inAuthGroup | dbReady=$dbReady | isAuthLoading=$isAuthLoading | trialExpired=$trialExpired | activeProfile=${appState.activeProfile?.id ?? "null"} | oauthSession=${appState.oauthSession != null} | supabaseSession=${appState.supabaseSession != null} | googleUser=${appState.googleUser != null} | authLevel=${authLevel.name}',
  );

  if (!dbReady && !inAuthGroup) {
    _log('_evaluateDecision', 'قاعدة البيانات غير جاهزة بعد — لا يتم اتخاذ أي قرار توجيه قبل اكتمال التهيئة الأولية');
    return GuardRedirectResult.stay(authLevel, 'db_not_ready', 'قاعدة البيانات غير مهيأة بعد — يفضل عدم تغيير المسار');
  }

  if (isAuthLoading) {
    _log(
      '_evaluateDecision',
      '⚠️ جاري التحقق من المصادقة الآن (isAuthLoading=true) — البقاء في المسار الحالي "$currentPath" بدون أي إعادة توجيه لتجنب الالتباس/التكرار أثناء تدفق OAuth',
    );
    return GuardRedirectResult.stay(
      authLevel,
      'auth_loading',
      'جارية عملية مصادقة أو معالجة OAuth callback — ابق في الشاشة الحالية',
    );
  }

  if (trialExpired && authLevel == AuthLevel.none && !inAuthGroup) {
    final msg =
        'انتهت الفترة التجريبية (7 أيام) ولا يوجد جلسة Google ولا حساب محلي. يُجبر المستخدم على شاشة المصادقة /auth.';
    _log('_evaluateDecision', '🚫 $msg');
    return GuardRedirectResult.goTo('/auth', authLevel, 'trial_expired_no_auth', msg);
  }

  if (trialExpired && authLevel == AuthLevel.guestTrial) {
    final msg =
        'مستخدم ضيف لكن trialExpired=true — Guest Trial غير مسموح به بعد انتهاء الفترة التجريبية. التوجيه إلى /auth.';
    _log('_evaluateDecision', '🚫 $msg');
    if (!inAuthGroup) {
      return GuardRedirectResult.goTo('/auth', authLevel, 'guest_trial_expired', msg);
    }
  }

  if (authLevel == AuthLevel.googleOAuth && inAuthGroup && !trialExpired) {
    final msg = 'مستخدم Google مسجل دخول لكنه في شاشة المصادقة /auth → التوجيه إلى الشاشة الرئيسية /tabs.';
    _log('_evaluateDecision', '🔀 $msg');
    return GuardRedirectResult.goTo('/tabs', authLevel, 'google_authed_in_auth_screen', msg);
  }

  if (authLevel == AuthLevel.localProfile && inAuthGroup && !trialExpired) {
    final msg = 'حساب محلي نشط والمستخدم في شاشة المصادقة → التوجيه إلى الشاشة الرئيسية /tabs.';
    _log('_evaluateDecision', '🔀 $msg');
    return GuardRedirectResult.goTo('/tabs', authLevel, 'local_profile_in_auth_screen', msg);
  }

  if (authLevel == AuthLevel.localProfile && inAuthGroup && trialExpired) {
    final msg = 'حساب محلي + انتهت الفترة التجريبية + في شاشة المصادقة → متاح دخوله بالكامل (تجاوز Google). التوجيه إلى /tabs.';
    _log('_evaluateDecision', '🔀 $msg');
    return GuardRedirectResult.goTo('/tabs', authLevel, 'local_profile_in_auth_trial_expired', msg);
  }

  if (authLevel == AuthLevel.localProfile && !inAuthGroup) {
    final msg = 'حساب محلي مصادق → السماح بالوصول للمسار الحالي "$currentPath" دون توجيه.';
    _log('_evaluateDecision', '✅ $msg');
    return GuardRedirectResult.allow(authLevel, 'local_profile_allowed', msg);
  }

  if (authLevel == AuthLevel.googleOAuth && !inAuthGroup && !trialExpired) {
    final msg = 'Google OAuth مصادق + الفترة التجريبية لم تنتهِ → السماح بالوصول للمسار الحالي "$currentPath".';
    _log('_evaluateDecision', '✅ $msg');
    return GuardRedirectResult.allow(authLevel, 'google_oauth_allowed', msg);
  }

  if (authLevel == AuthLevel.googleOAuth && !inAuthGroup && trialExpired) {
    final msg = 'Google OAuth مصادق ورغم انتهاء الفترة التجريبية → السماح (Google يُلغي قفل الفترة التجريبية).';
    _log('_evaluateDecision', '✅ $msg');
    return GuardRedirectResult.allow(authLevel, 'google_oauth_overrides_trial', msg);
  }

  if (authLevel == AuthLevel.guestTrial && !inAuthGroup && !trialExpired) {
    final msg = 'لا يوجد حساب محلي ولا جلسة Google لكن الفترة التجريبية سارية → السماح بالدخول كـ ضيف.';
    _log('_evaluateDecision', '✅ $msg');
    return GuardRedirectResult.allow(authLevel, 'guest_trial_active_allowed', msg);
  }

  if (authLevel == AuthLevel.guestTrial && inAuthGroup && !trialExpired) {
    final msg = 'ضيف في شاشة المصادقة والفترة سارية → يمكنه البقاء في /auth لإنشاء حساب أو تسجيل الدخول.';
    _log('_evaluateDecision', '🟡 البقاء في الشاشة الحالية — $msg');
    return GuardRedirectResult.stay(authLevel, 'guest_in_auth_allowed', msg);
  }

  if (authLevel == AuthLevel.none && !inAuthGroup) {
    final msg = 'لا مصادقة ولا جلسة ولا فترة تجريبية سارية → التوجيه إلى شاشة المصادقة.';
    _log('_evaluateDecision', '🚫 $msg');
    return GuardRedirectResult.goTo('/auth', authLevel, 'no_auth_force_auth', msg);
  }

  if (inAuthGroup) {
    final msg = 'أي مستخدم داخل مجموعة /auth مسموح له بالبقاء هناك (لتسجيل دخول أو اختيار حساب).';
    _log('_evaluateDecision', '🟡 البقاء في /auth — $msg');
    return GuardRedirectResult.stay(authLevel, 'stay_in_auth_area', msg);
  }

  final fallback = 'لا تطابق أي شرط صريح → قرار افتراضي: السماح بالبقاء في المسار الحالي "$currentPath".';
  _log('_evaluateDecision', '🟡 Fallback: $fallback');
  return GuardRedirectResult.allow(authLevel, 'default_fallback_allow', fallback);
}

String? navigationGuardRedirect(
  BuildContext context,
  GoRouterState state,
) {
  final tag = 'navigationGuardRedirect';
  try {
    _log(tag, '========== بدء حماية المسار ==========');
    _log(tag, 'المسار المطلوب: matchedLocation="${state.matchedLocation}", fullPath="${state.uri.toString()}"');

    final appState = Provider.of<AppState>(context, listen: false);
    _log(
      tag,
      'AppState Snapshot: dbReady=${appState.dbReady}, isAuthLoading=${appState.isAuthLoading}, trialExpired=${appState.trialExpired}, activeProfileId=${appState.activeProfile?.id ?? "null"}, googleUserEmail=${appState.googleUser?.email ?? "null"}, oauthSession=${appState.oauthSession != null}, supabaseSession=${appState.supabaseSession != null}, lastAuthError=${(appState.authError ?? "null").toString().substring(0, (appState.authError ?? "").length > 80 ? 80 : (appState.authError ?? "").length)}',
    );

    final result = _evaluateDecision(context, state, appState);
    _log(tag, 'القرار النهائي: $result');

    switch (result.decision) {
      case GuardRedirectDecision.allow:
        _log(tag, '✅ السماح بالوصول للمسار "${state.matchedLocation}" بدون إعادة توجيه (reasonCode=${result.reasonCode}).');
        _log(tag, '========== نهاية حماية المسار (السماح) ==========');
        return null;
      case GuardRedirectDecision.stayInPlace:
        _log(tag, '🟡 البقاء في المسار الحالي "${state.matchedLocation}" بدون تغيير (reasonCode=${result.reasonCode}).');
        _log(tag, '========== نهاية حماية المسار (البقاء) ==========');
        return null;
      case GuardRedirectDecision.goToAuth:
      case GuardRedirectDecision.goToHome:
        final target = result.redirectTo!;
        if (state.matchedLocation == target) {
          _log(
            tag,
            '⚡ المستخدم بالفعل في "$target" → تجنب إعادة التوجيه لنفس المسار لمنع إعادة بناء لانهائية.',
          );
          _log(tag, '========== نهاية حماية المسار (تجنب التكرار) ==========');
          return null;
        }
        _log(
          tag,
          '🔀 إعادة التوجيه: "${state.matchedLocation}" → "$target" | السبب: ${result.reasonCode} — ${result.reasonDescription}',
        );
        _log(tag, '========== نهاية حماية المسار (إعادة توجيه إلى $target) ==========');
        return target;
    }
  } catch (e, stack) {
    _log(tag, 'استثناء غير متوقع أثناء تشغيل حارس المسار — قرار افتراضي السماح (عدم تشويش التنقل)', e);
    debugPrintStack(stackTrace: stack, label: 'NavigationGuard StackTrace');
    return null;
  }
}
