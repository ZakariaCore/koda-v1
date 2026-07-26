import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../widgets/top_bar.dart';
import '../widgets/drawer.dart';
import '../services/backup_settings_service.dart';
import '../services/google_drive_service.dart';
import '../services/google_auth_service.dart';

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
