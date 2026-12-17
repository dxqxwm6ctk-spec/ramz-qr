import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';

import '../data/link_check.dart';
import '../data/pro.dart';
import '../data/qr_item.dart';
import '../data/settings.dart';
import '../l10n.dart';
import '../native/launch_actions.dart';
import '../native/watch_sync.dart';
import '../theme.dart';
import '../widgets/code_widget_sheet.dart';
import '../widgets/common.dart';
import '../widgets/folder_sheet.dart';
import '../widgets/link_guard.dart';
import 'attendance_screen.dart';
import 'brand_kit_screen.dart';
import 'bulk_create_screen.dart';
import 'create_screen.dart';
import 'history_screen.dart';
import 'art_qr_screen.dart';
import 'inventory_screen.dart';
import 'loyalty_screen.dart';
import 'nfc_write_screen.dart';
import 'price_labels_screen.dart';
import 'ocr_screen.dart';
import 'watch_codes_screen.dart';
import 'nav.dart';
import 'paywall_screen.dart';
import 'design_editor_screen.dart';
import 'poster_studio_screen.dart';
import 'qr_info_screen.dart';
import 'scan_screen.dart';
import 'settings_sheet.dart';
import 'treasure_hunt_screen.dart';

/// تبويب الأدوات: كل خصائص رَمز مرتبة بأقسام.
class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  void _push(BuildContext context, Widget page) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final s = AppSettings.instance;
    final bottom = MediaQuery.paddingOf(context).bottom + 104;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 24, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('الأدوات', 'Tools'),
                            style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                color: AppColors.tx,
                                height: 1.25)),
                        SizedBox(height: 4),
                        Text(
                            tr('كل اللي بيقدر يعمله رَمز، بمكان واحد',
                                'Everything Ramz can do, in one place'),
                            style:
                                TextStyle(fontSize: 14, color: AppColors.mut)),
                      ],
                    ),
                  ),
                  IconBtn(
                    icon: Icons.settings_outlined,
                    label: tr('الإعدادات', 'Settings'),
                    onTap: () => showSettingsSheet(context),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
            sliver: SliverToBoxAdapter(
              child: _StudioHero(
                  onTap: () => _push(context, PosterStudioScreen())),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
            sliver: SliverToBoxAdapter(
              child: _ScratchCard(
                  onTap: () => _push(context, DesignEditorScreen())),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
            sliver: SliverToBoxAdapter(child: ProCard()),
          ),
          _section(tr('المسح', 'Scanning'), [
            _Tool(
              icon: Icons.photo_library_outlined,
              color: Color(0xFF5B8DEF),
              title: tr('مسح من صورة', 'Scan from photo'),
              subtitle: tr('اقرأ رمز من صورة أو لقطة شاشة',
                  'Read a code from a photo or screenshot'),
              onTap: () => scanFromGallery(context),
            ),
            _Tool(
              icon: Icons.burst_mode_outlined,
              color: Color(0xFF29B6A6),
              title: tr('مسح متعدد', 'Batch scan'),
              subtitle: tr('امسح كثير ورا بعض بدون ما توقف',
                  'Scan many codes without stopping'),
              trailing: _Pill(on: s.batchScan),
              onTap: () {
                s.setBatchScan(true);
                homeTab.value = Tabs.scan;
              },
            ),
            _Tool(
              icon: Icons.barcode_reader,
              color: Color(0xFFF2A93B),
              title: tr('باركود المنتجات', 'Product barcodes'),
              subtitle: tr('EAN و UPC وأنواع ثانية', 'EAN, UPC and more'),
              trailing: _Pill(on: s.allBarcodes),
              onTap: () => s.setAllBarcodes(!s.allBarcodes),
            ),
            _Tool(
              icon: Icons.graphic_eq_rounded,
              color: Color(0xFFB06AE0),
              title: tr('صوت واهتزاز', 'Beep & vibrate'),
              subtitle: tr('لما يلاقي رمز', 'When a code is found'),
              trailing: _Pill(on: s.sound || s.vibrate),
              onTap: () => showSettingsSheet(context),
            ),
          ]),
          _section(tr('الأمان', 'Safety'), [
            _Tool(
              icon: Icons.shield_outlined,
              color: Color(0xFF3FAE6A),
              title: tr('فاحص الروابط', 'Link checker'),
              subtitle: tr('شوف الموقع الحقيقي قبل ما تفتح',
                  'See the real site before opening'),
              onTap: () => showLinkChecker(context),
            ),
            _Tool(
              icon: Icons.notifications_active_outlined,
              color: Color(0xFFE5654B),
              title: tr('تنبيه الروابط المشبوهة', 'Suspicious link alerts'),
              subtitle: tr('بيسألك قبل ما يفتح رابط خطر',
                  'Asks before opening a risky link'),
              trailing: _Pill(on: s.linkCheck),
              onTap: () => s.setLinkCheck(!s.linkCheck),
            ),
          ]),
          _section(tr('الإنشاء', 'Create'), [
            _Tool(
              icon: Icons.auto_awesome_mosaic_outlined,
              color: AppColors.accent,
              title: tr('قوالب جاهزة', 'Ready templates'),
              subtitle: tr('تصاميم رموز احترافية بضغطة',
                  'Pro code designs in one tap'),
              onTap: () =>
                  _push(context, CreateScreen(openTemplates: true)),
            ),
            for (final t in [
              QrType.whatsapp,
              QrType.sms,
              QrType.event,
              QrType.links,
              QrType.social,
              QrType.wifi,
              QrType.contact,
              QrType.secret,
            ])
              _Tool(
                icon: t.icon,
                color: _typeColor(t),
                title: t.label,
                subtitle: _typeHint(t),
                onTap: () => _push(context, CreateScreen(startType: t)),
              ),
          ]),
          _section(tr('أدوات ذكية', 'Smart tools'), [
            _Tool(
              icon: Icons.palette_outlined,
              color: Color(0xFFE0607E),
              title: tr('الرمز الفني', 'Artistic QR'),
              subtitle: tr('رمزك جوا صورتك أو لوجوك، وبينمسح',
                  'Your code inside a photo or logo, still scannable'),
              trailing: _ProTag(),
              onTap: () => _push(context, const ArtQrScreen()),
            ),
            _Tool(
              icon: Icons.nfc_rounded,
              color: Color(0xFF3FB5C8),
              title: tr('ستيكر NFC', 'NFC sticker'),
              subtitle: tr('قرّب الجوال وبيفتح، بدون مسح',
                  'Tap a phone to open it, no scanning'),
              trailing: _ProTag(),
              onTap: () => _push(context, const NfcWriteScreen()),
            ),
            _Tool(
              icon: Icons.document_scanner_outlined,
              color: Color(0xFF8C7CF0),
              title: tr('نسخ النص من صورة', 'Text from photo'),
              subtitle: defaultTargetPlatform == TargetPlatform.android
                  ? tr('إنجليزي وأرقام، بدون نت', 'English and numbers, offline')
                  : tr('عربي وإنجليزي، بدون نت', 'Arabic and English, offline'),
              trailing: _ProTag(),
              onTap: () => _push(context, const OcrScreen()),
            ),
            if (WatchSync.platformSupported)
              _Tool(
                icon: Icons.watch_outlined,
                color: Color(0xFF3FAE6A),
                title: tr('رموزك عالساعة', 'Codes on watch'),
                subtitle: tr('Apple Watch، بدون الجوال',
                    'Apple Watch, no phone needed'),
                trailing: _ProTag(),
                onTap: () => _push(context, const WatchCodesScreen()),
              ),
          ]),
          _section(tr('للشغل والمحلات', 'For business'), [
            _Tool(
              icon: Icons.workspace_premium_outlined,
              color: Color(0xFFB06AE0),
              title: tr('هوية علامتك', 'Brand kit'),
              subtitle: tr('لوجو وألوان وخط، بتنحط عكل تصميم',
                  'Logo, colors and font on every design'),
              trailing: _ProTag(),
              onTap: () => _push(context, const BrandKitScreen()),
            ),
            _Tool(
              icon: Icons.inventory_2_outlined,
              color: Color(0xFFF2A93B),
              title: tr('الجرد', 'Stock count'),
              subtitle: tr('امسح البضاعة وعدّها، وصدّرها إكسل',
                  'Scan, count and export to Excel'),
              trailing: _ProTag(),
              onTap: () => _push(context, const InventoryScreen()),
            ),
            _Tool(
              icon: Icons.sell_outlined,
              color: Color(0xFF5B8DEF),
              title: tr('ورقة ستيكرات', 'Sticker sheet'),
              subtitle: tr('رموز مرقّمة كثير بصفحة A4',
                  'Many numbered codes on one A4 page'),
              trailing: _ProTag(),
              onTap: () =>
                  _push(context, const BulkCreateScreen(stickers: true)),
            ),
            _Tool(
              icon: Icons.loyalty_outlined,
              color: Color(0xFFE5534B),
              title: tr('بطاقة ولاء', 'Loyalty card'),
              subtitle: tr('ختم مع كل شراء، وهدية بالآخر',
                  'A stamp with every purchase, a reward at the end'),
              trailing: _ProTag(),
              onTap: () => _push(context, const LoyaltyScreen()),
            ),
            _Tool(
              icon: Icons.local_offer_outlined,
              color: Color(0xFF2FB35A),
              title: tr('ملصقات الأسعار', 'Price labels'),
              subtitle: tr('باركود EAN-13 واسم وسعر، على ورق A4',
                  'EAN-13 barcode, name and price, on A4 sheets'),
              trailing: _ProTag(),
              onTap: () => _push(context, const PriceLabelsScreen()),
            ),
          ]),
          _section(tr('للفعاليات والمشاريع', 'Events & projects'), [
            _Tool(
              icon: Icons.grid_view_rounded,
              color: Color(0xFF5B8DEF),
              title: tr('إنشاء بالجملة', 'Bulk create'),
              subtitle: tr('رمز لكل سطر من إكسل، بورقة للطباعة',
                  'A code per Excel row, on a printable sheet'),
              onTap: () => _push(context, const BulkCreateScreen()),
            ),
            _Tool(
              icon: Icons.how_to_reg_outlined,
              color: Color(0xFF3FAE6A),
              title: tr('الحضور', 'Attendance'),
              subtitle: tr('تذاكر للضيوف ومسح عالباب',
                  'Guest tickets and door check-in'),
              onTap: () => _push(context, const AttendanceScreen()),
            ),
            _Tool(
              icon: Icons.emoji_events_outlined,
              color: Color(0xFFF2A93B),
              title: tr('لعبة الكنز', 'Treasure hunt'),
              subtitle: tr('ألغاز ورموز مخبّاة للأولاد',
                  'Hidden riddles and codes for kids'),
              onTap: () => _push(context, const TreasureHuntScreen()),
            ),
          ]),
          _section(tr('التنظيم', 'Organize'), [
            _Tool(
              icon: Icons.folder_outlined,
              color: Color(0xFF5B8DEF),
              title: tr('المجلدات', 'Folders'),
              subtitle: tr('رتّب رموزك: شغل، بيت…', 'Sort codes: work, home…'),
              onTap: () => manageFolders(context),
            ),
            _Tool(
              icon: Icons.table_view_outlined,
              color: Color(0xFF3FAE6A),
              title: tr('تصدير CSV', 'Export CSV'),
              subtitle: tr('السجل كله كملف إكسل', 'All history as a sheet'),
              onTap: () => exportHistoryCsv(context),
            ),
            _Tool(
              icon: Icons.star_outline_rounded,
              color: AppColors.star,
              title: tr('السجل والملاحظات', 'History and notes'),
              subtitle: tr('ابحث بالملاحظات والمجلدات',
                  'Search notes and folders'),
              onTap: () => homeTab.value = Tabs.history,
            ),
          ]),
          _section(tr('الوصول السريع', 'Quick access'), [
            _Tool(
              icon: Icons.qr_code_2_rounded,
              color: Color(0xFFB06AE0),
              title: tr('رمزك عالشاشة الرئيسية', 'Your code on home screen'),
              subtitle: tr('المنيو أو الواي فاي جاهز للمسح دايمًا',
                  'Menu or Wi-Fi always ready to scan'),
              trailing: _ProTag(),
              onTap: () => pickCodeForWidget(context),
            ),
            _Tool(
              icon: Icons.widgets_outlined,
              color: Color(0xFF29B6A6),
              title: tr('ويدجت المسح', 'Scan widget'),
              subtitle: tr('زر عالشاشة الرئيسية بيفتح الكاميرا',
                  'A home-screen button that opens the camera'),
              onTap: () => _howTo(context, widget: true),
            ),
            _Tool(
              icon: Icons.touch_app_outlined,
              color: Color(0xFFB06AE0),
              title: tr('اختصار الأيقونة', 'Icon shortcut'),
              subtitle: tr('اضغط مطوّل على أيقونة رَمز',
                  'Long-press the Ramz icon'),
              onTap: () => _howTo(context, widget: false),
            ),
            _Tool(
              icon: s.isDark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              color: Color(0xFFF2A93B),
              title: tr('الوضع الفاتح', 'Light mode'),
              subtitle: s.isDark
                  ? tr('غيّر للفاتح', 'Switch to light')
                  : tr('غيّر للداكن', 'Switch to dark'),
              trailing: _Pill(on: !s.isDark),
              onTap: () => s.setThemeMode(
                  s.isDark ? ThemeMode.light : ThemeMode.dark),
            ),
            _Tool(
              icon: Icons.translate_rounded,
              color: Color(0xFF5B8DEF),
              title: isEn ? 'العربية' : 'English',
              subtitle: tr('غيّر لغة التطبيق', 'Change app language'),
              onTap: () async {
                await s.setLanguage(isEn ? 'ar' : 'en');
                await LaunchActions.refreshTitles();
              },
            ),
          ]),
          _section(tr('عن رَمز', 'About Ramz'), [
            _Tool(
              icon: Icons.lightbulb_outline_rounded,
              color: AppColors.accent,
              title: tr('كيف بيشتغل QR؟', 'How QR works'),
              subtitle: tr('شرح بسيط وممتع', 'A short, simple guide'),
              onTap: () => _push(context, const QrInfoScreen()),
            ),
            _Tool(
              icon: Icons.tune_rounded,
              color: AppColors.mut,
              title: tr('الإعدادات', 'Settings'),
              subtitle: tr('الشكل، اللغة، المسح', 'Look, language, scanning'),
              onTap: () => showSettingsSheet(context),
            ),
          ]),
          SliverToBoxAdapter(child: SizedBox(height: bottom)),
        ],
      ),
    );
  }

  Color _typeColor(QrType t) => switch (t) {
        QrType.whatsapp => Color(0xFF3FAE6A),
        QrType.sms => Color(0xFF5B8DEF),
        QrType.event => Color(0xFFE5654B),
        QrType.social => Color(0xFFB06AE0),
        QrType.links => Color(0xFF7C5CFF),
        QrType.wifi => Color(0xFF29B6A6),
        QrType.contact => Color(0xFFF2A93B),
        QrType.secret => Color(0xFF8C7CF0),
        _ => AppColors.accent,
      };

  String _typeHint(QrType t) => switch (t) {
        QrType.whatsapp =>
          tr('رمز بيفتح محادثة معك', 'Opens a chat with you'),
        QrType.sms => tr('رسالة جاهزة لرقمك', 'A ready text to your number'),
        QrType.event =>
          tr('موعد بينضاف للتقويم', 'An event for the calendar'),
        QrType.social => tr('حساباتك بضغطة', 'Your accounts in one scan'),
        QrType.links => tr('كل حساباتك برمز واحد', 'All your accounts in one code'),
        QrType.wifi =>
          tr('الضيوف بيتصلوا بدون كلمة سر', 'Guests join without typing'),
        QrType.contact => tr('رقمك بيتحفظ فورًا', 'Saves your number'),
        QrType.secret =>
          tr('بتنفتح بس برَمز وبكلمة سر', 'Opens only in Ramz, with a password'),
        _ => '',
      };

  Widget _section(String title, List<_Tool> tools) {
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(20, 26, 20, 0),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsetsDirectional.only(start: 4, bottom: 10),
              child: Text(title,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.tx2)),
            ),
            LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth > 560 ? 3 : 2;
              const gap = 10.0;
              final w = (c.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final t in tools) SizedBox(width: w, child: t),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  void _howTo(BuildContext context, {required bool widget}) {
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    final steps = widget
        ? (ios
            ? [
                tr('اضغط مطوّل على مكان فاضي بالشاشة الرئيسية',
                    'Long-press an empty spot on the home screen'),
                tr('اضغط "تعديل" ثم "إضافة أدوات"',
                    'Tap Edit, then Add Widget'),
                tr('ابحث عن رَمز واختار ويدجت المسح',
                    'Search for Ramz and pick the Scan widget'),
                tr('بتقدر تحطه كمان على شاشة القفل',
                    'You can also add it to the Lock Screen'),
              ]
            : [
                tr('اضغط مطوّل على مكان فاضي بالشاشة الرئيسية',
                    'Long-press an empty spot on the home screen'),
                tr('اختار "الأدوات" أو "Widgets"', 'Choose Widgets'),
                tr('دوّر على رَمز واسحب ويدجت المسح',
                    'Find Ramz and drag the Scan widget'),
              ])
        : [
            tr('اضغط مطوّل على أيقونة رَمز', 'Long-press the Ramz icon'),
            tr('اختار "امسح رمز"', 'Choose "Scan a code"'),
            tr('الكاميرا بتفتح فورًا', 'The camera opens right away'),
          ];
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                  widget
                      ? tr('ضيف ويدجت المسح', 'Add the scan widget')
                      : tr('اختصار المسح', 'Scan shortcut'),
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tx)),
              SizedBox(height: 16),
              for (var i = 0; i < steps.length; i++)
                Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Row(children: [
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          color: AppColors.limeSoft,
                          borderRadius: BorderRadius.circular(10)),
                      child: Text(arDigits('${i + 1}'),
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.accent)),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                        child: Text(steps[i],
                            style: TextStyle(
                                fontSize: 15, color: AppColors.tx2))),
                  ]),
                ),
              SizedBox(height: 8),
              PrimaryButton(
                  label: tr('تمام', 'Got it'),
                  onTap: () => Navigator.pop(c)),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudioHero extends StatelessWidget {
  final VoidCallback onTap;
  const _StudioHero({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      semanticLabel: tr('استوديو التصاميم', 'Design studio'),
      child: Container(
        height: 148,
        padding: EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [AppColors.lime, Color(0xFF8FD14F), Color(0xFF3FAE6A)],
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.lime.withValues(alpha: .35),
              blurRadius: 30,
              offset: Offset(0, 12),
              spreadRadius: -14,
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.onLime.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(tr('جديد', 'New'),
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.onLime)),
                  ),
                  Spacer(),
                  Text(tr('استوديو التصاميم', 'Design studio'),
                      style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: AppColors.onLime)),
                  SizedBox(height: 4),
                  Text(
                      tr('بوسترات وملصقات وخلفيات فيها رمزك',
                          'Posters, stickers and wallpapers with your code'),
                      maxLines: 2,
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: AppColors.onLime.withValues(alpha: .75))),
                ],
              ),
            ),
            SizedBox(width: 12),
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppColors.onLime,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(Icons.palette_outlined,
                  size: 40, color: AppColors.lime),
            ),
          ],
        ),
      ),
    );
  }
}

/// بطاقة "صمّم من الصفر" (برو، والمجاني بيجرّب).
class _ScratchCard extends StatelessWidget {
  final VoidCallback onTap;
  const _ScratchCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      semanticLabel: tr('تصميم من الصفر', 'Design from scratch'),
      child: Container(
        padding: EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFB57BFF), Color(0xFFFF5C8A)],
                ),
              ),
              child: Icon(Icons.draw_outlined, size: 26, color: Colors.white),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(tr('تصميم من الصفر', 'Design from scratch'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.tx)),
                      ),
                      SizedBox(width: 8),
                      ProBadge(small: true),
                    ],
                  ),
                  SizedBox(height: 3),
                  Text(
                      tr('لوحة فاضية: رمزك ونصوص وأشكال وصور، رتّبها زي ما بدك',
                          'A blank canvas: your code, text, shapes and photos'),
                      maxLines: 2,
                      style: TextStyle(fontSize: 12.5, height: 1.4, color: AppColors.mut)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback onTap;
  const _Tool({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      semanticLabel: title,
      child: Container(
        height: 132,
        padding: EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, size: 21, color: color),
                ),
                Spacer(),
                if (trailing != null) trailing!,
              ],
            ),
            Spacer(),
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.tx)),
            SizedBox(height: 2),
            Text(subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12, height: 1.35, color: AppColors.mut)),
          ],
        ),
      ),
    );
  }
}

/// شارة صغيرة "شغّال / مطفي".
class _Pill extends StatelessWidget {
  final bool on;
  const _Pill({required this.on});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: Duration(milliseconds: 200),
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: on ? AppColors.limeSoft : AppColors.s3,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(on ? tr('شغّال', 'On') : tr('مطفي', 'Off'),
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: on ? AppColors.accent : AppColors.mut)),
    );
  }
}

/// فاحص الروابط اليدوي: الصق رابط وشوف وين بيوديك.
Future<void> showLinkChecker(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (c) => _LinkChecker(),
  );
}

class _LinkChecker extends StatefulWidget {
  @override
  State<_LinkChecker> createState() => _LinkCheckerState();
}

class _LinkCheckerState extends State<_LinkChecker> {
  final _ctl = TextEditingController();
  LinkReport? _report;
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _changed(String v) {
    _t?.cancel();
    _t = Timer(Duration(milliseconds: 250), () {
      if (mounted) setState(() => _report = v.trim().isEmpty ? null : checkLink(v));
    });
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('فاحص الروابط', 'Link checker'),
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tx)),
              SizedBox(height: 4),
              Text(
                  tr('الفحص بيصير على جوالك، وما بنفتح الرابط',
                      "Checked on your phone. We don't open the link."),
                  style: TextStyle(fontSize: 13, color: AppColors.mut)),
              SizedBox(height: 14),
              TextField(
                controller: _ctl,
                autofocus: true,
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.url,
                onChanged: _changed,
                decoration: fieldDecoration(
                  hint: 'https://…',
                  hintDir: TextDirection.ltr,
                  prefix: Icon(Icons.link_rounded, color: AppColors.mut),
                ),
              ),
              SizedBox(height: 14),
              AnimatedSwitcher(
                duration: Duration(milliseconds: 220),
                child: _report == null
                    ? Text(
                        _ctl.text.trim().isEmpty
                            ? tr('الصق رابط من رسالة أو إيميل',
                                'Paste a link from a message or email')
                            : tr('هاد مش رابط', "That isn't a link"),
                        key: ValueKey('hint'),
                        style: TextStyle(color: AppColors.mut))
                    : LinkReportCard(
                        key: ValueKey(_report!.uri.toString()),
                        report: _report!),
              ),
              if (_report != null) ...[
                SizedBox(height: 14),
                PrimaryButton(
                  label: tr('افتح الرابط', 'Open link'),
                  icon: Icons.open_in_new_rounded,
                  onTap: () => openLinkSafely(context, _report!.uri),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}


class _ProTag extends StatelessWidget {
  const _ProTag();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Pro.instance,
        builder: (context, _) =>
            Pro.instance.isPro ? SizedBox.shrink() : ProBadge(small: true),
      );
}
