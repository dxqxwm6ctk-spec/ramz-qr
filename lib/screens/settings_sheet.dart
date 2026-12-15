import 'package:flutter/material.dart';

import '../data/history_store.dart';
import '../data/settings.dart';
import '../l10n.dart';
import '../native/launch_actions.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'qr_info_screen.dart';

const appVersion = '1.1';

/// نافذة الإعدادات (تفتح من زر الترس أو من شاشة الأدوات).
Future<void> showSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (context) => ListenableBuilder(
      listenable:
          Listenable.merge([HistoryStore.instance, AppSettings.instance]),
      builder: (context, _) => _SettingsBody(),
    ),
  );
}

class _SettingsBody extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final store = HistoryStore.instance;
    final s = AppSettings.instance;
    final maxH = MediaQuery.sizeOf(context).height * 0.88;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('الإعدادات', 'Settings'),
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tx)),
              SizedBox(height: 16),
              SectionLabel(tr('الشكل', 'Appearance')),
              SizedBox(height: 8),
              Segmented<ThemeMode>(
                value: s.themeMode,
                onChanged: s.setThemeMode,
                options: [
                  (ThemeMode.dark, tr('داكن', 'Dark'), Icons.dark_mode_rounded),
                  (ThemeMode.light, tr('فاتح', 'Light'),
                      Icons.light_mode_rounded),
                  (ThemeMode.system, tr('حسب الجهاز', 'System'),
                      Icons.brightness_auto_rounded),
                ],
              ),
              SizedBox(height: 16),
              SectionLabel(tr('اللغة', 'Language')),
              SizedBox(height: 8),
              Segmented<String>(
                value: s.language,
                onChanged: (l) async {
                  await s.setLanguage(l);
                  await LaunchActions.refreshTitles();
                },
                options: [
                  ('ar', 'العربية', Icons.translate_rounded),
                  ('en', 'English', Icons.language_rounded),
                ],
              ),
              SizedBox(height: 18),
              SectionLabel(tr('المسح', 'Scanning')),
              SizedBox(height: 4),
              _Switch(
                icon: Icons.vibration_rounded,
                title: tr('اهتزاز عند المسح', 'Vibrate on scan'),
                subtitle: tr('يهتز الجوال لما يلاقي رمز',
                    'Your phone vibrates when it finds a code'),
                value: s.vibrate,
                onChanged: s.setVibrate,
              ),
              _Switch(
                icon: Icons.volume_up_rounded,
                title: tr('صوت عند المسح', 'Sound on scan'),
                subtitle: tr('صوت قصير، وما بيوقف الأغاني',
                    "A short beep that won't stop your music"),
                value: s.sound,
                onChanged: s.setSound,
              ),
              _Switch(
                icon: Icons.barcode_reader,
                title: tr('قراءة الباركود', 'Read barcodes'),
                subtitle: tr('باركود المنتجات والأنواع الثانية، مش بس QR',
                    'Product barcodes and other types, not just QR'),
                value: s.allBarcodes,
                onChanged: s.setAllBarcodes,
              ),
              _Switch(
                icon: Icons.shield_outlined,
                title: tr('فحص الروابط', 'Check links'),
                subtitle: tr(
                    'ينبهك قبل ما تفتح رابط مشبوه، والفحص على جوالك',
                    'Warns you before opening a suspicious link, checked on your phone'),
                value: s.linkCheck,
                onChanged: s.setLinkCheck,
              ),
              Divider(color: AppColors.line, height: 24),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.lightbulb_outline_rounded,
                    color: AppColors.accent),
                title: Text(tr('كيف بيشتغل رمز QR؟', 'How QR codes work')),
                subtitle: Text(
                    tr('كيف بينعمل وكيف الكاميرا بتفهمه',
                        'How it is made and how the camera reads it'),
                    style: TextStyle(color: AppColors.mut)),
                onTap: () {
                  final nav = Navigator.of(context);
                  nav.pop();
                  nav.push(MaterialPageRoute<void>(
                      builder: (_) => const QrInfoScreen()));
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading:
                    Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                title: Text(tr('مسح السجل كله', 'Clear all history'),
                    style: TextStyle(color: AppColors.danger)),
                subtitle: Text(
                  store.items.isEmpty
                      ? tr('السجل فاضي', 'History is empty')
                      : tr('فيه ${arDigits(store.items.length)} عنصر',
                          '${store.items.length} items'),
                  style: TextStyle(color: AppColors.mut),
                ),
                onTap: store.items.isEmpty
                    ? null
                    : () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: Text(tr('مسح السجل؟', 'Clear history?')),
                            content: Text(tr(
                                'رح تنحذف كل الرموز المحفوظة، وما بنقدر نرجعها.',
                                "All saved codes will be deleted, and we can't bring them back.")),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(c, false),
                                child: Text(tr('إلغاء', 'Cancel'),
                                    style: TextStyle(color: AppColors.tx2)),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(c, true),
                                child: Text(tr('امسح', 'Clear'),
                                    style: TextStyle(color: AppColors.danger)),
                              ),
                            ],
                          ),
                        );
                        if (ok == true) {
                          await store.clear();
                          if (context.mounted) {
                            showToast(
                                context, tr('انمسح السجل', 'History cleared'));
                          }
                        }
                      },
              ),
              Divider(color: AppColors.line, height: 24),
              Row(
                children: [
                  RamzLogo(size: 28),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            tr('رَمز · الإصدار ١٫١',
                                'Ramz · version $appVersion'),
                            style: TextStyle(color: AppColors.mut)),
                        SizedBox(height: 2),
                        Text(
                            tr('المطوّر: Alhasan Farag',
                                'Developer: Alhasan Farag'),
                            style:
                                TextStyle(color: AppColors.mut, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Switch extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _Switch({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: onChanged,
      activeThumbColor: AppColors.onLime,
      activeTrackColor: AppColors.lime,
      secondary: Icon(icon, color: AppColors.tx2),
      title: Text(title),
      subtitle: Text(subtitle, style: TextStyle(color: AppColors.mut)),
    );
  }
}

/// أزرار اختيار متلاصقة مع مؤشر بينزلق.
class Segmented<T> extends StatelessWidget {
  final T value;
  final ValueChanged<T> onChanged;
  final List<(T, String, IconData)> options;
  const Segmented({
    super.key,
    required this.value,
    required this.onChanged,
    required this.options,
  });

  @override
  Widget build(BuildContext context) {
    final idx = options.indexWhere((o) => o.$1 == value).clamp(0, 99);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Container(
      height: 50,
      padding: EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.s2,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth / options.length;
        final start = idx * w;
        return Stack(children: [
          AnimatedPositioned(
            duration: Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            top: 0,
            bottom: 0,
            left: rtl ? c.maxWidth - start - w : start,
            width: w,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.lime,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          Row(children: [
            for (var i = 0; i < options.length; i++)
              Expanded(
                child: Tap(
                  onTap: () => onChanged(options[i].$1),
                  semanticLabel: options[i].$2,
                  selected: i == idx,
                  child: Center(
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(options[i].$3,
                          size: 17,
                          color: i == idx ? AppColors.onLime : AppColors.mut),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(options[i].$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: i == idx
                                    ? AppColors.onLime
                                    : AppColors.tx2)),
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ]);
      }),
    );
  }
}
