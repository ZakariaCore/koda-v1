import 'package:flutter/material.dart';

class TopBar extends StatelessWidget {
  final String title;
  final VoidCallback? onMenuPress;
  final VoidCallback? onBackPress;
  final List<Widget>? actions;

  const TopBar({
    super.key,
    required this.title,
    this.onMenuPress,
    this.onBackPress,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        color: Colors.white,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 64,
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    offset: const Offset(0, 2),
                    blurRadius: 8,
                    spreadRadius: 0,
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                textDirection: TextDirection.rtl,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (onBackPress != null)
                    GestureDetector(
                      onTap: onBackPress,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          '←',
                          style: TextStyle(
                            fontSize: 24,
                            color: Color(0xFF414755),
                          ),
                        ),
                      ),
                    )
                  else if (onMenuPress != null)
                    GestureDetector(
                      onTap: onMenuPress,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          '☰',
                          style: TextStyle(
                            fontSize: 24,
                            color: Color(0xFF414755),
                          ),
                        ),
                      ),
                    )
                  else
                    const SizedBox(width: 40),
                  Expanded(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0058bc),
                      ),
                    ),
                  ),
                  if (actions != null)
                    Row(
                      children: actions!,
                    )
                  else
                    const SizedBox(width: 40),
                ],
              ),
            ),
            Container(
              height: 1,
              color: const Color(0xFFc1c6d7),
            ),
          ],
        ),
      ),
    );
  }
}
