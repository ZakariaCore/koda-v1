import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../db/database.dart';
import '../../db/queries/profiles.dart';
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

  @override
  void initState() {
    super.initState();
    _loadProfiles();
  }

  Future<void> _loadProfiles() async {
    final db = await initDatabase();
    final loaded = await getAllProfiles(db);
    setState(() {
      profiles = loaded;
      isLoaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFfaf9fe),
      body: Column(
        children: [
          const TopBar(
            title: 'اختر حسابك',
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
                              const SizedBox(height: 16),
                              // TODO: إزالة هذا الزر قبل الإصدار النهائي
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: GestureDetector(
                                  onTap: () async {
                                    final appState = Provider.of<AppState>(context, listen: false);
                                    final navigator = GoRouter.of(context);
                                    final db = await initDatabase();
                                    int profileId;
                                    if (profiles.isEmpty) {
                                      profileId = await addProfile(
                                        db,
                                        name: 'حساب تجريبي',
                                        type: 'cashier',
                                        pin: '1234',
                                      );
                                    } else {
                                      profileId = profiles.first.id;
                                    }
                                    await setActiveProfile(db, profileId);
                                    if (mounted) {
                                      await appState.refreshProfile();
                                      navigator.go('/tabs');
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF6366f1),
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
                                        'تسجيل تجريبي',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ] else
                              ...profiles.map((profile) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: GestureDetector(
                                    onTap: () {
                                      // Navigate to pin screen with profileId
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
                              const SizedBox(height: 16),
                              // TODO: إزالة هذا الزر قبل الإصدار النهائي
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: GestureDetector(
                                  onTap: () async {
                                    final appState = Provider.of<AppState>(context, listen: false);
                                    final navigator = GoRouter.of(context);
                                    final db = await initDatabase();
                                    int profileId;
                                    if (profiles.isEmpty) {
                                      profileId = await addProfile(
                                        db,
                                        name: 'حساب تجريبي',
                                        type: 'cashier',
                                        pin: '1234',
                                      );
                                    } else {
                                      profileId = profiles.first.id;
                                    }
                                    await setActiveProfile(db, profileId);
                                    if (mounted) {
                                      await appState.refreshProfile();
                                      navigator.go('/tabs');
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF6366f1),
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
                                        'تسجيل تجريبي',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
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
