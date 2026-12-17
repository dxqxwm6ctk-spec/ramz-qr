import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../data/backup.dart';
import '../data/history_store.dart';
import '../data/settings.dart';
import '../data/pro.dart';
import 'paywall_screen.dart';
import '../l10n.dart';
import '../native/app_lock.dart';
import '../native/launch_actions.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'qr_info_screen.dart';

const appVersion = '1.2.2';

/// نافذة الإعدادات (تفتح من زر الترس أو من شاشة الأدوات).
Future<void> showSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (context) => ListenableBuilder(
      listenable: Listenable.merge(
          [HistoryStore.instance, AppSettings.instance, AppLock.instance]),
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
              ProCard(),
              SizedBox(height: 18),
              SectionLabel(tr('الشكل', 'Appearance')),
              SizedBox(height: 8),
              Segmented<ThemeMode>(
                value: s.themeMode,
                onChanged: s.setThemeMode,
                options: [
                  (ThemeMode.dark, tr('داكن', 'Dark'), Icons.dark_mode_rounded),
                  (
                    ThemeMode.light,
                    tr('فاتح', 'Light'),
                    Icons.light_mode_rounded
                  ),
                  (
                    ThemeMode.system,
                    tr('حسب الجهاز', 'System'),
                    Icons.brightness_auto_rounded
                  ),
                ],
              ),
              SizedBox(height: 16),
              SectionLabel(tr('اللغة', 'Language')),
              SizedBox(height: 8),
              Segmented<String>(
                value: s.languagePref,
                onChanged: (l) async {
                  await s.setLanguage(l);
                  await LaunchActions.refreshTitles();
                },
                options: [
                  ('system', tr('حسب الجهاز', 'System'), Icons.phone_iphone_rounded),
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
                subtitle: tr('ينبهك قبل ما تفتح رابط مشبوه، والفحص على جوالك',
                    'Warns you before opening a suspicious link, checked on your phone'),
                value: s.linkCheck,
                onChanged: s.setLinkCheck,
              ),
              SizedBox(height: 14),
              SectionLabel(tr('الخصوصية', 'Privacy')),
              SizedBox(height: 4),
              _Switch(
                icon: Icons.lock_outline_rounded,
                title: tr('قفل السجل ببصمة الوجه أو الإصبع',
                    'Lock history with Face ID or fingerprint'),
                subtitle: tr(
                    'بيضل مقفول لحد ما تفتحه، وبيرجع يتقفل لما تطلع من التطبيق',
                    'Stays locked until you unlock it, and locks again when you leave the app'),
                value: s.lockHistory,
                onChanged: AppLock.instance.busy
                    ? null
                    : (v) => _toggleLock(context, v),
              ),
              SizedBox(height: 14),
              SectionLabel(tr('النسخ الاحتياطي', 'Backup')),
              SizedBox(height: 4),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.save_alt_rounded, color: AppColors.tx2),
                title: Text(tr('حفظ نسخة', 'Save a backup')),
                subtitle: Text(
                    tr('ملف فيه السجل والمجلدات والملاحظات والإعدادات، بتحفظه وين ما بدك',
                        'A file with your history, folders, notes and settings, saved wherever you like'),
                    style: TextStyle(color: AppColors.mut)),
                onTap: () => _saveBackup(context),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.settings_backup_restore_rounded,
                    color: AppColors.tx2),
                title: Text(tr('استرجاع نسخة', 'Restore a backup')),
                subtitle: Text(
                    tr('من ملف نسخة رَمز (.json)',
                        'From a Ramz backup file (.json)'),
                    style: TextStyle(color: AppColors.mut)),
                onTap: () => _restoreBackup(context),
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
                            tr('رَمز · الإصدار ١٫٢٫٢',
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

// ---------- الخصوصية ----------

/// تشغيل أو إطفاء قفل السجل: بالحالتين لازم بصمة ناجحة أولًا.
Future<void> _toggleLock(BuildContext context, bool on) async {
  final s = AppSettings.instance;
  // إطفاء القفل دايمًا مسموح، حتى لو انتهى الاشتراك.
  if (on && !await requirePro(context, ProFeature.lock)) return;
  if (!context.mounted) return;
  if (on) {
    final available = await AppLock.authenticator.isAvailable();
    if (!available) {
      if (context.mounted) {
        await _info(
          context,
          tr('ما في قفل على جهازك', 'No lock on your device'),
          tr('حتى نقفل السجل لازم يكون على جهازك بصمة وجه أو إصبع أو رمز قفل. فعّل واحد من إعدادات الجهاز وارجع جرّب.',
              'To lock your history, your device needs Face ID, a fingerprint or a passcode. Turn one on in the device settings, then try again.'),
        );
      }
      return;
    }
  }
  final r = await AppLock.instance.confirm(on
      ? tr('أكّد إنك صاحب الجهاز حتى نقفل السجل',
          "Confirm it's you to lock your history")
      : tr('أكّد إنك صاحب الجهاز حتى نشيل القفل',
          "Confirm it's you to remove the lock"));
  switch (r) {
    case AuthOutcome.success:
      await s.setLockHistory(on);
      if (context.mounted) {
        showToast(
            context,
            on
                ? tr('انقفل السجل', 'History is now locked')
                : tr('انشال القفل عن السجل', 'History lock is off'));
      }
    case AuthOutcome.unavailable when !on:
      // البصمة والرمز انشالوا عن الجهاز: ما في طريقة نتأكد، فبنسمح بإطفاء القفل.
      await s.setLockHistory(false);
    case AuthOutcome.unavailable:
    case AuthOutcome.lockedOut:
      if (context.mounted) showToast(context, authOutcomeMessage(r)!);
    case AuthOutcome.failed:
      break;
  }
}

/// السجل مقفول؟ بنطلب البصمة قبل ما نصدّره أو نغيّره.
Future<bool> _ensureHistoryUnlocked(BuildContext context) async {
  if (!AppLock.instance.historyLocked) return true;
  final r = await AppLock.instance.unlock();
  final msg = authOutcomeMessage(r);
  if (msg != null && context.mounted) showToast(context, msg);
  return r == AuthOutcome.success;
}

Future<void> _info(BuildContext context, String title, String body) {
  return showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child:
              Text(tr('تمام', 'OK'), style: TextStyle(color: AppColors.accent)),
        ),
      ],
    ),
  );
}

// ---------- النسخ الاحتياطي ----------

Future<void> _saveBackup(BuildContext context) async {
  // الاسترجاع بيضل مجاني حتى ما حد يخسر نسخته.
  if (!await requirePro(context, ProFeature.backup)) return;
  if (!context.mounted) return;
  if (!await _ensureHistoryUnlocked(context)) return;
  if (!context.mounted) return;
  final box = context.findRenderObject();
  final origin = box is RenderBox && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : null;
  try {
    await Backup.share(origin: origin, subject: tr('نسخة رَمز', 'Ramz backup'));
  } catch (_) {
    if (context.mounted) {
      showToast(
          context, tr('ما قدرنا نعمل النسخة', "Couldn't make the backup"));
    }
  }
}

Future<void> _restoreBackup(BuildContext context) async {
  if (!await _ensureHistoryUnlocked(context)) return;
  PlatformFile? file;
  try {
    // أي نوع ملف: بعض مدراء الملفات ما بيعرفوا .json، وبنتحقق من المحتوى بعدين.
    file = await FilePicker.pickFile(type: FileType.any);
  } catch (_) {
    if (context.mounted) {
      showToast(
          context, tr('ما قدرنا نفتح الملفات', "Couldn't open your files"));
    }
    return;
  }
  if (file == null || !context.mounted) return;

  BackupData data;
  try {
    final size = await file.length();
    // ملف نسخة رَمز صغير؛ ملف ضخم أكيد مش إله.
    if (size != null && size > 20 * 1024 * 1024) {
      throw const BackupFormatException(BackupProblem.notRamz);
    }
    final bytes = await file.readAsBytes();
    data = Backup.parse(utf8.decode(bytes, allowMalformed: true));
  } on BackupFormatException catch (e) {
    if (context.mounted) {
      await _info(
        context,
        tr('الملف مش نسخة رَمز', 'Not a Ramz backup'),
        e.problem == BackupProblem.tooNew
            ? tr('هالنسخة من إصدار أحدث من رَمز. حدّث التطبيق وجرّب مرة ثانية.',
                'This backup is from a newer version of Ramz. Update the app and try again.')
            : tr(
                'اختار ملف النسخة اللي حفظته من «حفظ نسخة» (اسمه بيبدأ بـ ramz-backup).',
                'Pick a file you saved with "Save a backup" (its name starts with ramz-backup).'),
      );
    }
    return;
  } catch (_) {
    if (context.mounted) {
      showToast(context, tr('ما قدرنا نقرأ الملف', "Couldn't read the file"));
    }
    return;
  }
  if (!context.mounted) return;

  final store = HistoryStore.instance;
  final n = data.items.length;
  final current = store.items.length;
  final replace = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(tr('استرجاع النسخة', 'Restore backup')),
      content: Text(tr(
          'بالنسخة ${arDigits(n)} عنصر و${arDigits(data.folders.length)} مجلد، وبالسجل الآن ${arDigits(current)} عنصر.\n\nالدمج بيضيف الجديد بس. الاستبدال بيمسح السجل الحالي وبيرجّع الإعدادات من النسخة.',
          'The backup has $n items and ${data.folders.length} folders. Your history has $current items now.\n\nMerge adds only what is new. Replace deletes your current history and restores the settings from the backup.')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: Text(tr('إلغاء', 'Cancel'),
              style: TextStyle(color: AppColors.tx2)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(tr('استبدال', 'Replace'),
              style: TextStyle(color: AppColors.danger)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(tr('دمج مع السجل الحالي', 'Merge with current history'),
              style: TextStyle(color: AppColors.accent)),
        ),
      ],
    ),
  );
  if (replace == null || !context.mounted) return;

  if (replace && current > 0) {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('استبدال السجل؟', 'Replace history?')),
        content: Text(tr(
            'رح تنحذف ${arDigits(current)} عنصر من السجل الحالي، وما بنقدر نرجعهم.',
            "$current items in your current history will be deleted, and we can't bring them back.")),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(tr('إلغاء', 'Cancel'),
                style: TextStyle(color: AppColors.tx2)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr('استبدل', 'Replace'),
                style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (sure != true || !context.mounted) return;
  }

  try {
    final report = await Backup.apply(data, replace: replace);
    if (replace) await LaunchActions.refreshTitles();
    if (!context.mounted) return;
    final parts = <String>[
      tr('انضاف ${arDigits(report.added)} عنصر', '${report.added} items added'),
      if (report.alreadyThere > 0)
        tr('${arDigits(report.alreadyThere)} كانوا موجودين أصلًا',
            '${report.alreadyThere} were already there'),
      if (report.foldersAdded > 0)
        tr('${arDigits(report.foldersAdded)} مجلد جديد',
            '${report.foldersAdded} new folders'),
      if (report.invalid > 0)
        tr('${arDigits(report.invalid)} ما قدرنا نقرأهم',
            "${report.invalid} couldn't be read"),
    ];
    await _info(context, tr('رجعت النسخة', 'Backup restored'),
        parts.join(tr('، ', ', ')));
  } catch (_) {
    if (context.mounted) {
      showToast(
          context, tr('ما قدرنا نسترجع النسخة', "Couldn't restore the backup"));
    }
  }
}

class _Switch extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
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
