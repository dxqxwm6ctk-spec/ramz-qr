import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';
import 'create_screen.dart';
import 'history_screen.dart';
import 'scan_screen.dart';

/// الشاشة الرئيسية: ثلاث تبويبات (مسح، إنشاء، السجل).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  void _go(int i) {
    if (i == _tab) return;
    FocusScope.of(context).unfocus();
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(0);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _tab,
            children: [
              ScanScreen(active: _tab == 0),
              CreateScreen(onBack: () => _go(0)),
              HistoryScreen(onCreate: () => _go(1)),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: _TabBar(index: _tab, onPick: _go),
        ),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onPick;
  const _TabBar({required this.index, required this.onPick});

  static const _tabs = [
    (Icons.qr_code_scanner_rounded, 'مسح'),
    (Icons.add_rounded, 'إنشاء'),
    (Icons.history_rounded, 'السجل'),
  ];

  @override
  Widget build(BuildContext context) {
    // يختفي شريط التبويب عند فتح لوحة المفاتيح.
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 18),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.s1,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
              color: Color(0xCC000000),
              blurRadius: 30,
              offset: Offset(0, -12),
              spreadRadius: -18),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < _tabs.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Tap(
                onTap: () => onPick(i),
                semanticLabel: _tabs[i].$2,
                selected: i == index,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 56,
                  decoration: BoxDecoration(
                    color: i == index ? AppColors.limeSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _tabs[i].$1,
                        size: 22,
                        color: i == index ? AppColors.lime : AppColors.mut,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _tabs[i].$2,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.2,
                          fontWeight:
                              i == index ? FontWeight.w600 : FontWeight.w500,
                          color: i == index ? AppColors.lime : AppColors.mut,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
