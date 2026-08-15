import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../widgets/top_bar.dart';
import '../widgets/drawer.dart';
import '../services/backup_settings_service.dart';
import '../services/google_drive_service.dart';
import '../services/google_auth_service.dart';
import '../services/supabase_client.dart' show supabase, initializeSupabase;

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const List<Map<String, String>> frequencyOptions = [
    {'value': 'daily', 'label': 'يومي'},
    {'value': 'weekly', 'label': 'أسبوعي'},
    {'value': 'biweekly', 'label': 'كل أسبوعين'},
    {'value': 'monthly', 'label': 'شهري'},
  ];

  BackupFrequency selectedFrequency = 'weekly';
  String? lastBackupDate;
  bool isBackingUp = false;
  bool isDrawerOpen = false;

  @override
  void initState() {
    super.initState();
    loadSettings();
  }

  Future<void> loadSettings() async {
    final freq = await getBackupFrequency();
    final date = await getLastBackupDate();
    setState(() {
      selectedFrequency = freq;
      lastBackupDate = date;
    });
  }

  void _log(String tag, String message, [Object? error]) {
    final ts = DateTime.now().toIso8601String().split('.').first;
    final prefix = '[SettingsScreen/$tag] $ts';
    if (error != null) {
      debugPrint('$prefix — ❌ ERROR: $message | Details: $error');
    } else {
      debugPrint('$prefix — ℹ️ $message');
    }
  }

  Future<String?> getValidProviderToken() async {
    const methodTag = 'getValidProviderToken';
    try {
      _log(methodTag, '========== بدء الحصول على Google Provider Token صالح ==========');

      if (supabase == null) {
        _log(methodTag, 'Supabase client غير مهيأ — استدعاء initializeSupabase()');
        await initializeSupabase();
      }

      final user = supabase.auth.currentUser;
      final session = supabase.auth.currentSession;

      if (user == null || session == null) {
        const msg = 'المستخدم غير مسجل دخولاً. سجّل الدخول عبر Google أولاً.';
        _log(methodTag, msg, ArgumentError('No authenticated user'));
        if (mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text(msg),
                backgroundColor: Colors.orange.shade800,
                duration: const Duration(seconds: 5),
              ),
            );
          });
        }
        return null;
      }

      _log(methodTag, 'المستخدم المصادق عليه: id=${user.id}, email=${user.email ?? "-"}');
      final identities = user.identities;
      final bool isGoogleUser = identities != null &&
          identities.any((id) => id.provider.toLowerCase() == 'google');
      _log(methodTag, 'المصادقة عبر Google؟ $isGoogleUser | عدد identities: ${identities?.length ?? 0}');

      if (!isGoogleUser) {
        const msg = 'يجب تسجيل الدخول عبر Google لاستخدام Google Drive API. لا يوجد رمز Google على الحساب الحالي.';
        _log(methodTag, msg, StateError('Not a Google-authenticated user'));
        if (mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text(msg),
                backgroundColor: Colors.orange.shade800,
                duration: const Duration(seconds: 6),
              ),
            );
          });
        }
        return null;
      }

      String? token = session.providerToken;
      final expiresAt = session.expiresAt;
      final DateTime now = DateTime.now();
      final bool hasExpiresAt = expiresAt != null && expiresAt > 0;
      final DateTime? expiryDateTime = hasExpiresAt
          ? DateTime.fromMillisecondsSinceEpoch(expiresAt * 1000)
          : null;
      final bool isExpiredOrNear = hasExpiresAt
          ? now.isAfter(expiryDateTime!.subtract(const Duration(minutes: 5)))
          : false;

      _log(
        methodTag,
        'providerToken موجود: ${token != null} | طوله: ${token?.length ?? 0} | expiresAt: ${expiresAt ?? "null"} | انتهاء الفعلي: ${expiryDateTime?.toIso8601String() ?? "غير محدد"} | انتهى أو على وشك؟ $isExpiredOrNear',
      );

      if (token == null || token.isEmpty || isExpiredOrNear) {
        _log(methodTag, 'الـ token غير موجود أو انتهت صلاحيته — محاولة التحديث عبر refreshSession()...');
        final refreshToken = session.refreshToken;
        if (refreshToken == null || refreshToken.isEmpty) {
          const msg = 'لا يوجد refresh token متاح لتجديد جلسة Google Drive. أعد تسجيل الدخول.';
          _log(methodTag, msg, StateError('No refresh token available'));
          if (mounted) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text(msg),
                  backgroundColor: Colors.red.shade700,
                  duration: const Duration(seconds: 6),
                ),
              );
            });
          }
          return null;
        }

        try {
          _log(methodTag, 'استدعاء supabase.auth.refreshSession() لتجديد التوكنات...');
          final AuthResponse refreshed = await supabase.auth.refreshSession();
          final Session? newSession = refreshed.session;
          if (newSession != null) {
            final String? newProviderToken = newSession.providerToken;
            final int? newExpiresAt = newSession.expiresAt;
            _log(
              methodTag,
              '✅ تجديد الجلسة ناجح — providerToken جديد موجود: ${newProviderToken != null} | طوله: ${newProviderToken?.length ?? 0} | expiresAt الجديد: $newExpiresAt',
            );
            token = newProviderToken;
          } else {
            _log(methodTag, 'refreshSession أعادت session فارغة — محاولة fallback إلى currentSession');
            final fallback = supabase.auth.currentSession;
            token = fallback?.providerToken;
            _log(
              methodTag,
              'Fallback currentSession → providerToken موجود: ${token != null}',
            );
          }
        } catch (refreshErr, stack) {
          _log(methodTag, '❌ فشل تجديد الجلسة عبر refreshSession()', refreshErr);
          debugPrintStack(stackTrace: stack, label: 'refreshSession StackTrace');
          const msg = 'فشل تجديد رمز الوصول إلى Google Drive. أعد تسجيل الدخول عبر Google وحاول مرة أخرى.';
          if (mounted) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text(msg),
                  backgroundColor: Colors.red.shade700,
                  duration: const Duration(seconds: 6),
                ),
              );
            });
          }
          return null;
        }
      }

      if (token == null || token.isEmpty) {
        const msg = 'لم يتم العثور على رمز صالح لـ Google Drive بعد جميع المحاولات. أعد تسجيل الدخول عبر Google.';
        _log(methodTag, msg, StateError('Final provider token is empty'));
        if (mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text(msg),
                backgroundColor: Colors.red.shade700,
                duration: const Duration(seconds: 6),
              ),
            );
          });
        }
        return null;
      }

      _log(methodTag, '✅ إرجاع Google Provider Token صالح (طوله: ${token.length})');
      return token;
    } on AuthException catch (authErr, stack) {
      _log('getValidProviderToken', 'AuthException أثناء جلب/تجديد الـ token', authErr);
      debugPrintStack(stackTrace: stack, label: 'AuthException StackTrace');
      final msg = 'خطأ في المصادقة: ${authErr.message}. أعد تسجيل الدخول عبر Google.';
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(msg),
              backgroundColor: Colors.red.shade700,
              duration: const Duration(seconds: 6),
            ),
          );
        });
      }
      return null;
    } catch (generalErr, stack) {
      _log('getValidProviderToken', 'خطأ عام غير متوقع', generalErr);
      debugPrintStack(stackTrace: stack, label: 'GeneralException StackTrace');
      const msg = 'حدث خطأ غير معروف أثناء جلب رمز Google Drive. أعد المحاولة أو أعد تسجيل الدخول.';
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(msg),
              backgroundColor: Colors.red.shade700,
              duration: const Duration(seconds: 5),
            ),
          );
        });
      }
      return null;
    }
  }

  Future<void> handleFrequencySelect(BackupFrequency freq) async {
    setState(() {
      selectedFrequency = freq;
    });
    await setBackupFrequency(freq);
  }

  Future<void> handleBackupNow() async {
    final token = await getValidProviderToken();
    if (token == null) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('خطأ'),
          content: const Text('لم يتم العثور على رمز الوصول إلى Google Drive'),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('موافق'))],
        ),
      );
      return;
    }

    setState(() {
      isBackingUp = true;
    });
    try {
      final result = await uploadToDrive(token);
      if (result['success'] == true) {
        final now = DateTime.now().toIso8601String();
        await setLastBackupDate(now);
        setState(() {
          lastBackupDate = now;
        });
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('نجاح'),
            content: Text(result['message'] as String),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('موافق'))],
          ),
        );
      } else {
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('خطأ'),
            content: Text(result['message'] as String),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('موافق'))],
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('خطأ'),
          content: const Text('حدث خطأ أثناء إنشاء النسخة الاحتياطية'),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('موافق'))],
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isBackingUp = false;
        });
      }
    }
  }

  String formatDate(String isoString) {
    final date = DateTime.parse(isoString);
    final formatter = DateFormat.yMMMMEEEEd('ar_EG').add_Hm();
    return formatter.format(date);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFfaf9fe),
      body: Stack(
        children: [
          Column(
            children: [
              TopBar(
                title: 'الإعدادات',
                onBackPress: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/tabs');
                  }
                },
                onMenuPress: () {
                  setState(() {
                    isDrawerOpen = true;
                  });
                },
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 24),
                  child: Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 448),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'النسخ الاحتياطي',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF1a1b1f),
                            ),
                            textAlign: TextAlign.right,
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'تكرار النسخ الاحتياطي',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF414755),
                            ),
                            textAlign: TextAlign.right,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: frequencyOptions.map(
                              (option) {
                                final isSelected = option['value'] == selectedFrequency;
                                return GestureDetector(
                                  onTap: () => handleFrequencySelect(option['value']!),
                                  child: Container(
                                    width: (MediaQuery.of(context).size.width - 48) / 2,
                                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                                    decoration: BoxDecoration(
                                      color: isSelected ? const Color(0xFF0058bc) : const Color(0xFFEBEEF2),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      option['label']!,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: isSelected ? Colors.white : const Color(0xFF1a1b1f),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ).toList(),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'آخر نسخة احتياطية ناجحة',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF414755),
                            ),
                            textAlign: TextAlign.right,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEBEEF2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              lastBackupDate != null ? formatDate(lastBackupDate!) : 'لم تتم أي نسخة احتياطية بعد',
                              style: TextStyle(
                                fontSize: 14,
                                color: const Color(0xFF1a1b1f),
                              ),
                              textAlign: TextAlign.right,
                            ),
                          ),
                          const SizedBox(height: 24),
                          GestureDetector(
                            onTap: isBackingUp ? null : handleBackupNow,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0058bc),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.center,
                              child: isBackingUp
                                  ? const CircularProgressIndicator(color: Colors.white)
                                  : Text(
                                      'نسخ احتياطي الآن',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          AppDrawer(
            activeScreen: 'settings',
            isOpen: isDrawerOpen,
            onClose: () {
              setState(() {
                isDrawerOpen = false;
              });
            },
          ),
        ],
      ),
    );
  }
}
