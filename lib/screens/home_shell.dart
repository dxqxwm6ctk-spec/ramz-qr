import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/settings.dart';
import '../l10n.dart';
import '../native/app_lock.dart';
import '../theme.dart';
import '../widgets/history_lock.dart';
import 'create_screen.dart';
import 'history_screen.dart';
import 'nav.dart';
import 'scan_screen.dart';
import 'tools_screen.dart';

/// الشاشة الرئيسية: أربع تبويبات (مسح، إنشاء، الأدوات، السجل)
/// وتحتها شريط زجاجي عائم.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int get _tab => homeTab.value;

  @override
  void initState() {
    super.initState();
    homeTab.addListener(_onTab);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    homeTab.removeListener(_onTab);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // قفل السجل: لما التطبيق يروح للخلفية بيرجع يتقفل.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      AppLock.instance.lock();
    }
  }

  void _onTab() {
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {});
  }

  void _go(int i) {
    if (i == _tab) return;
    HapticFeedback.selectionClick();
    homeTab.value = i;
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      ScanScreen(active: _tab == Tabs.scan),
      CreateScreen(onBack: () => _go(Tabs.scan)),
      ToolsScreen(),
      HistoryLockGate(child: HistoryScreen(onCreate: () => _go(Tabs.create))),
    ];
    return PopScope(
      canPop: _tab == Tabs.scan,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(Tabs.scan);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              for (var i = 0; i < pages.length; i++)
                _TabPage(active: i == _tab, child: pages[i]),
            ],
          ),
        ),
        bottomNavigationBar: GlassTabBar(index: _tab, onPick: _go),
      ),
    );
  }
}

/// كل تبويب يضل محفوظ، وبيظهر بتلاشي وانزلاق ناعم.
class _TabPage extends StatelessWidget {
  final bool active;
  final Widget child;
  const _TabPage({required this.active, required this.child});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !active,
      child: RepaintBoundary(
        child: AnimatedOpacity(
          opacity: active ? 1 : 0,
          duration: Duration(milliseconds: active ? 260 : 160),
          curve: Curves.easeOutCubic,
          child: AnimatedSlide(
            offset: active ? Offset.zero : Offset(0, 0.015),
            duration: Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            child: AnimatedScale(
              scale: active ? 1 : 0.985,
              duration: Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              child: ExcludeSemantics(
                  excluding: !active,
                  child: TickerMode(enabled: active, child: child)),
            ),
          ),
        ),
      ),
    );
  }
}

/// شريط التبويبات الزجاجي العائم.
class GlassTabBar extends StatefulWidget {
  final int index;
  final ValueChanged<int> onPick;
  const GlassTabBar({super.key, required this.index, required this.onPick});

  static List<(IconData, IconData, String)> get tabs => [
        (
          Icons.qr_code_scanner_rounded,
          Icons.qr_code_scanner_rounded,
          tr('مسح', 'Scan')
        ),
        (Icons.add_box_outlined, Icons.add_box_rounded, tr('إنشاء', 'Create')),
        (
          Icons.auto_awesome_outlined,
          Icons.auto_awesome_rounded,
          tr('الأدوات', 'Tools')
        ),
        (Icons.history_rounded, Icons.history_rounded, tr('السجل', 'History')),
      ];

  @override
  State<GlassTabBar> createState() => _GlassTabBarState();
}

class _GlassTabBarState extends State<GlassTabBar> {
  /// أثناء السحب على الشريط: وين الإصبع (بين ٠ و عدد التبويبات).
  double? _drag;

  int _indexAt(double dx, double width, bool rtl) {
    final n = GlassTabBar.tabs.length;
    var i = (dx / width * n).floor().clamp(0, n - 1);
    if (rtl) i = n - 1 - i;
    return i;
  }

  @override
  Widget build(BuildContext context) {
    // يختفي الشريط لما تفتح لوحة المفاتيح.
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return SizedBox.shrink();
    }
    final tabs = GlassTabBar.tabs;
    final dark = AppSettings.instance.isDark;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 8, 18, bottom > 0 ? bottom - 4 : 14),
      child: Container(
        height: 70,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.45 : 0.14),
              blurRadius: 32,
              offset: Offset(0, 14),
              spreadRadius: -10,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: dark
                      ? [Color(0x8C262C35), Color(0x99141920)]
                      : [Color(0xB3FFFFFF), Color(0x99F1F4EC)],
                ),
                border: Border.all(
                  color: dark ? Color(0x2EFFFFFF) : Color(0x1A000000),
                  width: 1,
                ),
              ),
              child: LayoutBuilder(builder: (context, c) {
                final n = tabs.length;
                const pad = 6.0;
                final w = (c.maxWidth - pad * 2) / n;
                final pos = _drag ?? widget.index.toDouble();
                final x = rtl ? (n - 1 - pos) * w : pos * w;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (d) => setState(() => _drag = _indexAt(
                          d.localPosition.dx - pad, c.maxWidth - pad * 2, rtl)
                      .toDouble()),
                  onHorizontalDragUpdate: (d) {
                    final raw = ((d.localPosition.dx - pad) / w - 0.5)
                        .clamp(0.0, n - 1.0);
                    setState(() => _drag = rtl ? n - 1 - raw : raw);
                  },
                  onHorizontalDragEnd: (_) {
                    final i = (_drag ?? widget.index.toDouble()).round();
                    setState(() => _drag = null);
                    widget.onPick(i);
                  },
                  onHorizontalDragCancel: () => setState(() => _drag = null),
                  child: Stack(
                    children: [
                      // لمعة خفيفة فوق الزجاج.
                      Positioned(
                        top: 0,
                        left: 24,
                        right: 24,
                        height: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [
                              Colors.white.withValues(alpha: 0),
                              Colors.white.withValues(alpha: dark ? 0.22 : 0.9),
                              Colors.white.withValues(alpha: 0),
                            ]),
                          ),
                        ),
                      ),
                      // المؤشر اللي بينزلق تحت التبويب المختار.
                      AnimatedPositioned(
                        duration: _drag != null
                            ? Duration(milliseconds: 60)
                            : Duration(milliseconds: 420),
                        curve:
                            _drag != null ? Curves.linear : Curves.easeOutBack,
                        left: pad + x + 4,
                        top: pad + 2,
                        bottom: pad + 2,
                        width: w - 8,
                        child: Container(
                          decoration: BoxDecoration(
                            color: dark
                                ? AppColors.lime.withValues(alpha: 0.16)
                                : AppColors.lime.withValues(alpha: 0.42),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                                color: AppColors.lime
                                    .withValues(alpha: dark ? 0.35 : 0.6)),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(pad),
                        child: Row(
                          children: [
                            for (var i = 0; i < n; i++)
                              Expanded(
                                child: _TabButton(
                                  icon: tabs[i].$1,
                                  activeIcon: tabs[i].$2,
                                  label: tabs[i].$3,
                                  selected:
                                      i == (_drag?.round() ?? widget.index),
                                  onTap: () => widget.onPick(i),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _TabButton({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.accent : AppColors.mut;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.12 : 1,
                duration: Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                child: AnimatedSwitcher(
                  duration: Duration(milliseconds: 200),
                  child: Icon(selected ? activeIcon : icon,
                      key: ValueKey(selected), size: 23, color: color),
                ),
              ),
              SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: Duration(milliseconds: 200),
                style: TextStyle(
                  fontFamily: DefaultTextStyle.of(context).style.fontFamily,
                  fontSize: 11.5,
                  height: 1.2,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
                child: Text(label, maxLines: 1, overflow: TextOverflow.fade),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
