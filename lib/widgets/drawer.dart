import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';

class AppDrawer extends StatelessWidget {
  final String activeScreen;
  final VoidCallback onClose;
  final bool isOpen;

  static const List<Map<String, dynamic>> navItems = [
    {
      'id': 'scanner',
      'label': 'الماسح الضوئي',
      'icon': '📸',
      'route': '/tabs',
      'showFor': 'both'
    },
    {
      'id': 'inventory',
      'label': 'المخزون',
      'icon': '📦',
      'route': '/tabs/inventory',
      'showFor': 'both'
    },
    {
      'id': 'names',
      'label': 'أسماء المواد',
      'icon': '🏷️',
      'route': '/products/names',
      'showFor': 'both'
    },
    {
      'id': 'history',
      'label': 'السجل',
      'icon': '📋',
      'route': '/tabs/history',
      'showFor': 'both'
    },
    {
      'id': 'settings',
      'label': 'الإعدادات',
      'icon': '⚙️',
      'route': '/settings',
      'showFor': 'both'
    },
  ];

  const AppDrawer({
    super.key,
    required this.activeScreen,
    required this.onClose,
    required this.isOpen,
  });

  @override
  Widget build(BuildContext context) {
    if (!isOpen) return const SizedBox.shrink();

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
              onTap: onClose,
              child: Container(
                color: Colors.black.withValues(alpha: 0.4),
              ),
            ),
        ),
        Positioned(
          top: 0,
          right: 0,
          bottom: 0,
          child: Consumer<AppState>(
            builder: (context, appState, child) {
              return Container(
                width: MediaQuery.of(context).size.width * 0.8,
                constraints: const BoxConstraints(maxWidth: 400),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black,
                      offset: Offset(0, 2),
                      blurRadius: 8,
                      spreadRadius: 0,
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header
                    Padding(
                      padding: const EdgeInsets.only(left: 24, right: 24, bottom: 24),
                      child: Row(
                        textDirection: TextDirection.rtl,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              color: const Color(0xFF0070eb),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              appState.activeProfile?.name.isNotEmpty == true ? appState.activeProfile!.name[0] : 'U',
                              style: const TextStyle(
                                color: Color(0xFFfefcff),
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  appState.activeProfile?.name ?? 'اسم المستخدم',
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF0058bc),
                                  ),
                                ),
                                Text(
                                  appState.activeProfile?.type == 'cashier' ? 'كاشير' : 'مستودع',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF414755).withValues(alpha: 0.7),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(color: Color(0xFFc1c6d7), height: 1),
                    const SizedBox(height: 24),
                    // Nav Items
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Column(
                          children: navItems.map((item) {
                            final isActive = activeScreen == item['id'];
                            return GestureDetector(
                              onTap: () {
                                onClose();
                                context.go(item['route'] as String);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isActive ? const Color(0xFF0058bc) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: isActive
                                      ? [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.12),
                                            offset: const Offset(0, 4),
                                            blurRadius: 4,
                                            spreadRadius: 0,
                                          ),
                                        ]
                                      : [],
                                ),
                                child: Row(
                                  textDirection: TextDirection.rtl,
                                  children: [
                                    Text(
                                      item['icon'] as String,
                                      style: TextStyle(
                                        fontSize: 24,
                                        color: isActive ? Colors.white : null,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Text(
                                      item['label'] as String,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: isActive ? Colors.white : const Color(0xFF414755),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    // Logout
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: GestureDetector(
                        onTap: () {
                          onClose();
                          appState.handleLogout();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          child: Row(
                            textDirection: TextDirection.rtl,
                            children: const [
                              Text('🚪', style: TextStyle(fontSize: 24)),
                              SizedBox(width: 16),
                              Text(
                                'تسجيل الخروج',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFFba1a1a),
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
            },
          ),
        ),
      ],
    );
  }
}
