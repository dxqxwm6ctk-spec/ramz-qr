import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../data/sheet_import.dart';
import '../l10n.dart';
import '../theme.dart';
import 'common.dart';
import 'qr_view.dart';

// أدوات مشتركة لشاشات: الإنشاء بالجملة، الحضور، لعبة الكنز.

/// رأس الشاشة: زر رجوع، عنوان، سطر صغير، وأزرار على الطرف.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing = const [],
    this.busy = false,
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final List<Widget> trailing;
  final bool busy;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          IconBtn(
            icon: isEn ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
            label: tr('رجوع', 'Back'),
            onTap: onBack ?? () => Navigator.of(context).maybePop(),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: AppColors.tx),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: AppColors.mut),
                  ),
              ],
            ),
          ),
          if (busy) ...[
            SizedBox(width: 8),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                  strokeWidth: 2.4, color: AppColors.accent),
            ),
          ],
          for (final t in trailing) ...[SizedBox(width: 8), t],
        ],
      ),
    );
  }
}

/// بطاقة مدوّرة بعنوان صغير.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.title,
    this.trailing,
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 12),
  });

  final String? title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.s1,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null || trailing != null) ...[
            Row(children: [
              Expanded(child: SectionLabel(title ?? '')),
              if (trailing != null) trailing!,
            ]),
            SizedBox(height: 10),
          ],
          child,
        ],
      ),
    );
  }
}

/// شريحة اختيار (ليمونية لما تكون مختارة).
class PickChip extends StatelessWidget {
  const PickChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        semanticLabel: label,
        selected: selected,
        child: AnimatedContainer(
          duration: Duration(milliseconds: 160),
          height: 38,
          padding: EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? AppColors.lime : AppColors.s2,
            borderRadius: BorderRadius.circular(999),
            border:
                Border.all(color: selected ? AppColors.lime : AppColors.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon,
                    size: 16,
                    color: selected ? AppColors.onLime : AppColors.mut),
                SizedBox(width: 6),
              ],
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 180),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: textDirFor(label),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? AppColors.onLime : AppColors.tx2,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

/// زر ثانوي (إطار رمادي) بنفس ارتفاع الزر الرئيسي.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.height = 58,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        semanticLabel: label,
        child: Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.s1,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.line2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon,
                    size: 19,
                    color: onTap == null ? AppColors.dim : AppColors.tx),
                SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: onTap == null ? AppColors.dim : AppColors.tx),
                ),
              ),
            ],
          ),
        ),
      );
}

/// سطر فيه نص ومفتاح تشغيل.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.sub,
  });

  final String label;
  final String? sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.tx)),
                    if (sub != null)
                      Text(sub!,
                          style:
                              TextStyle(fontSize: 12, color: AppColors.mut)),
                  ],
                ),
              ),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      );
}

/// حالة فاضية: أيقونة وعنوان وشرح وزر اختياري.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppColors.limeSoft,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(icon, size: 38, color: AppColors.accent),
            ),
            SizedBox(height: 18),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.tx)),
            SizedBox(height: 8),
            Text(body,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14, color: AppColors.mut, height: 1.5)),
            if (action != null) ...[SizedBox(height: 18), action!],
          ],
        ),
      );
}

/// سطر تنبيه صغير (أصفر أو أحمر).
class NoteLine extends StatelessWidget {
  const NoteLine(this.text, {super.key, this.danger = false, this.icon});
  final String text;
  final bool danger;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = danger ? AppColors.danger : AppColors.warn;
    return Padding(
      padding: EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? Icons.info_outline_rounded, size: 17, color: c),
          SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: TextStyle(fontSize: 13, color: c, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

/// عدّاد الحروف تحت الحقل بأرقام عربية، وبيظهر بس لما تقرّب من الحد.
Widget? arCounter(BuildContext context,
        {required int currentLength,
        required int? maxLength,
        required bool isFocused}) =>
    maxLength == null || currentLength < maxLength * 0.7
        ? null
        : Text(arDigits('$currentLength/$maxLength'),
            style: TextStyle(
                fontSize: 12,
                color: currentLength >= maxLength
                    ? AppColors.warn
                    : AppColors.dim));

/// سؤال تأكيد (للحذف مثلًا). بيرجّع true إذا وافق.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
  bool danger = true,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title,
          style: TextStyle(
              fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.tx)),
      content: Text(body,
          style: TextStyle(fontSize: 14.5, color: AppColors.tx2, height: 1.5)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(tr('لا، خلّيه', 'Cancel'),
              style: TextStyle(color: AppColors.mut)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(confirm,
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: danger ? AppColors.danger : AppColors.accent)),
        ),
      ],
    ),
  );
  return ok == true;
}

// ───────────────────────── الملفات ─────────────────────────

/// جدول مقروء من ملف مع اسم الملف.
class PickedSheet {
  final SheetTable table;
  final String name;
  const PickedSheet(this.table, this.name);
}

/// رسالة مفهومة لخطأ الاستيراد.
String sheetErrorText(SheetError e) => switch (e) {
      SheetError.unsupported => tr(
          'هالنوع من الملفات مش مدعوم. احفظ الملف من إكسل كـ .xlsx أو .csv وجرّب مرة ثانية.',
          'This file type isn\'t supported. Save it from Excel as .xlsx or .csv and try again.'),
      SheetError.empty => tr('الملف فاضي، ما فيه ولا سطر.',
          'The file is empty.'),
      SheetError.broken => tr(
          'ما قدرنا نقرأ الملف. ممكن يكون خربان أو مش ملف إكسل.',
          "We couldn't read the file. It may be damaged or not a spreadsheet."),
    };

const _sheetExts = {
  '', 'csv', 'tsv', 'txt', 'xlsx', 'xlsm', 'xls', 'ods', 'numbers'
};

/// يختار ملف إكسل أو CSV ويقرأه. بيعرض رسالة ويرجّع null إذا ما زبط.
Future<PickedSheet?> pickSheet(BuildContext context) async {
  PlatformFile? f;
  try {
    // أي نوع: بعض مدراء الملفات ما بيعرفوا csv، وبنتحقق بعدين.
    f = await FilePicker.pickFile(type: FileType.any);
  } catch (_) {
    if (context.mounted) {
      showToast(context, tr('ما قدرنا نفتح الملفات', "Couldn't open your files"));
    }
    return null;
  }
  if (f == null || !context.mounted) return null;
  final ext = (f.extension ?? '').toLowerCase();
  if (!_sheetExts.contains(ext)) {
    showToast(context, sheetErrorText(SheetError.unsupported));
    return null;
  }
  try {
    final size = await f.length();
    if (size != null && size > 15 * 1024 * 1024) {
      if (context.mounted) {
        showToast(
            context,
            tr('الملف كبير كثير (أكثر من ١٥ ميغا)',
                'The file is too big (over 15 MB)'));
      }
      return null;
    }
    final bytes = await f.readAsBytes();
    return PickedSheet(importSheet(bytes, f.name), f.name);
  } on SheetImportException catch (e) {
    if (context.mounted) showToast(context, sheetErrorText(e.error));
  } catch (_) {
    if (context.mounted) showToast(context, sheetErrorText(SheetError.broken));
  }
  return null;
}

/// معاينة أول صفوف الجدول، مع تمييز الأعمدة المختارة.
class SheetPreview extends StatelessWidget {
  const SheetPreview({
    super.key,
    required this.table,
    required this.header,
    this.highlight = const {},
    this.maxRows = 6,
  });

  final SheetTable table;
  final bool header;
  final Set<int> highlight;
  final int maxRows;

  @override
  Widget build(BuildContext context) {
    final names = table.columnNames(
        header: header, fallback: (n) => tr('عمود ${arDigits(n)}', 'Col $n'));
    final rows = table.dataRows(header: header).take(maxRows).toList();
    return LayoutBuilder(builder: (context, c) {
      // الأعمدة بتعبّي العرض، وإذا كثيرة بنمرر أفقيًا.
      final w = names.isEmpty
          ? 140.0
          : ((c.maxWidth - 2) / names.length).clamp(120.0, 220.0);
      return _table(names, rows, w);
    });
  }

  Widget _table(List<String> names, List<List<String>> rows, double width) {
    Widget cell(String s, int col, {bool head = false}) {
      final on = highlight.contains(col);
      return Container(
        width: width,
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        color: on ? AppColors.limeSoft : null,
        child: Text(
          s.isEmpty ? '—' : s.replaceAll('\n', ' '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textDirection: textDirFor(s),
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: head ? FontWeight.w700 : FontWeight.w400,
            color: head
                ? (on ? AppColors.accent : AppColors.tx2)
                : (s.isEmpty ? AppColors.dim : AppColors.tx),
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(14),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                color: AppColors.s2,
                child: Row(children: [
                  for (var c = 0; c < names.length; c++)
                    cell(names[c], c, head: true),
                ]),
              ),
              for (final r in rows)
                DecoratedBox(
                  decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: AppColors.line))),
                  child: Row(children: [
                    for (var c = 0; c < names.length; c++)
                      cell(SheetTable.cell(r, c), c),
                  ]),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── الطباعة والمشاركة ─────────────────────────

/// مستطيل الزر اللي انضغط (لنافذة المشاركة على الآيباد).
Rect? originOf(BuildContext context) {
  final box = context.findRenderObject();
  return box is RenderBox && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : null;
}

/// يفتح شاشة الطباعة لملف PDF جاهز.
Future<void> printPdf(BuildContext context, Uint8List pdf, String name) async {
  try {
    await Printing.layoutPdf(name: name, onLayout: (_) async => pdf);
  } catch (_) {
    if (context.mounted) {
      showToast(
          context,
          tr('الطباعة مش متاحة على هذا الجهاز',
              'Printing is not available on this device'));
    }
  }
}

/// يشارك ملف PDF (واتساب، إيميل، حفظ بالملفات…).
Future<void> sharePdf(BuildContext context, Uint8List pdf, String fileName,
    {Rect? origin}) async {
  try {
    await Printing.sharePdf(bytes: pdf, filename: fileName, bounds: origin);
  } catch (_) {
    if (context.mounted) showToast(context, tr('ما قدرنا نشارك', "Couldn't share"));
  }
}

/// يشارك بايتات كملف (صورة PNG أو CSV).
Future<void> shareBytes(
  BuildContext context,
  Uint8List bytes, {
  required String fileName,
  required String mimeType,
  String? text,
  Rect? origin,
}) async {
  try {
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(bytes, mimeType: mimeType, name: fileName)],
      fileNameOverrides: [fileName],
      text: text,
      sharePositionOrigin: origin,
    ));
  } catch (_) {
    if (context.mounted) showToast(context, tr('ما قدرنا نشارك', "Couldn't share"));
  }
}

/// اسم ملف آمن من نص (بدون رموز ممنوعة).
String safeFileName(String s, String fallback) {
  final t = s
      .trim()
      .replaceAll(RegExp(r'[\\/:*?"<>|\n\r\t]+'), ' ')
      .replaceAll(RegExp(r'\s+'), '_');
  if (t.isEmpty) return fallback;
  return t.length > 40 ? t.substring(0, 40) : t;
}

// ───────────────────────── الكاميرا ─────────────────────────

/// لون رسالة المسح.
enum BannerTone { ok, warn, bad }

/// رسالة كبيرة فوق الكاميرا بعد كل مسح.
class ScanBanner {
  final BannerTone tone;
  final String title;
  final String subtitle;
  final IconData icon;
  const ScanBanner(this.tone, this.title,
      {this.subtitle = '', required this.icon});
}

/// ألوان ثابتة لرسائل الكاميرا (الكاميرا دايمًا غامقة).
Color bannerColor(BannerTone t) => switch (t) {
      BannerTone.ok => Color(0xFF2FB35A),
      BannerTone.warn => Color(0xFFF2A93B),
      BannerTone.bad => Color(0xFFE5534B),
    };

Color bannerInk(BannerTone t) =>
    t == BannerTone.bad ? Colors.white : AppColors.onLime;

/// اهتزاز حسب النتيجة.
void bannerHaptic(BannerTone t) {
  try {
    switch (t) {
      case BannerTone.ok:
        unawaited(HapticFeedback.mediumImpact());
      case BannerTone.warn:
        unawaited(HapticFeedback.heavyImpact());
      case BannerTone.bad:
        unawaited(HapticFeedback.vibrate());
    }
  } catch (_) {}
}

/// بطاقة الرسالة الكبيرة.
class ScanBannerCard extends StatelessWidget {
  const ScanBannerCard({super.key, required this.banner});
  final ScanBanner banner;

  @override
  Widget build(BuildContext context) {
    final ink = bannerInk(banner.tone);
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(18, 18, 18, 18),
        decoration: BoxDecoration(
          color: bannerColor(banner.tone),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: .35),
                blurRadius: 24,
                offset: Offset(0, 10)),
          ],
        ),
        child: Row(
          children: [
            Icon(banner.icon, size: 44, color: ink),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(banner.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 24,
                          height: 1.3,
                          fontWeight: FontWeight.w800,
                          color: ink)),
                  if (banner.subtitle.isNotEmpty)
                    Text(banner.subtitle,
                        maxLines: 3,
                        style: TextStyle(
                            fontSize: 15,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                            color: ink.withValues(alpha: .85))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// كاميرا QR بسيطة بملء المساحة، إلها controller خاص فيها.
///
/// نفس الرمز إذا انقرا مرة ثانية خلال [repeatGap] بنتجاهله (الكاميرا
/// بتشوف نفس التذكرة كذا مرة بالثانية).
class CodeScanner extends StatefulWidget {
  const CodeScanner({
    super.key,
    required this.onCode,
    this.repeatGap = const Duration(seconds: 2),
    this.formats = const [BarcodeFormat.qrCode],
    this.onFormat,
  });

  final FutureOr<void> Function(String raw) onCode;
  final Duration repeatGap;

  /// أنواع الرموز (QR بس، أو كل الباركودات للجرد).
  final List<BarcodeFormat> formats;

  /// نوع آخر رمز انمسح (بيتنادى قبل onCode).
  final void Function(String format)? onFormat;

  @override
  State<CodeScanner> createState() => _CodeScannerState();
}

class _CodeScannerState extends State<CodeScanner> {
  late final _controller = MobileScannerController(
    formats: widget.formats,
    detectionSpeed: DetectionSpeed.normal,
  );
  String? _lastRaw;
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _busy = false;
  bool _torch = false;

  @override
  void dispose() {
    unawaited(_controller.dispose().catchError((Object _) {}));
    super.dispose();
  }

  Future<void> _detect(BarcodeCapture cap) async {
    if (_busy) return;
    String? raw;
    var format = '';
    for (final b in cap.barcodes) {
      final v = b.rawValue;
      if (v != null && v.trim().isNotEmpty) {
        raw = v;
        format = b.format.name;
        break;
      }
    }
    if (raw == null) return;
    final now = DateTime.now();
    if (raw == _lastRaw && now.difference(_lastAt) < widget.repeatGap) {
      _lastAt = now; // التذكرة لسا قدام الكاميرا: نمدد المهلة.
      return;
    }
    _lastRaw = raw;
    _lastAt = now;
    _busy = true;
    try {
      widget.onFormat?.call(format);
      await widget.onCode(raw);
    } finally {
      _busy = false;
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _controller.toggleTorch();
      if (mounted) setState(() => _torch = !_torch);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.camBg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _detect,
            placeholderBuilder: (_) => ColoredBox(color: AppColors.camBg),
            errorBuilder: (context, error) => _error(error),
          ),
          IgnorePointer(
            child: Center(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(
                      color: AppColors.lime.withValues(alpha: .9), width: 3),
                ),
              ),
            ),
          ),
          PositionedDirectional(
            top: 12,
            end: 12,
            child: Tap(
              onTap: _toggleTorch,
              semanticLabel: tr('الضو', 'Torch'),
              selected: _torch,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _torch
                      ? AppColors.lime
                      : Colors.black.withValues(alpha: .45),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                    _torch
                        ? Icons.flashlight_on_rounded
                        : Icons.flashlight_off_rounded,
                    color: _torch ? AppColors.onLime : Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _error(MobileScannerException e) {
    final denied = e.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: AppColors.camBg,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.no_photography_outlined,
                  size: 44, color: Colors.white70),
              SizedBox(height: 12),
              Text(
                denied
                    ? tr('رَمز بحاجة لإذن الكاميرا. فعّله من إعدادات الجوال.',
                        'Ramz needs camera access. Turn it on in Settings.')
                    : tr('الكاميرا مش شغّالة هلأ. سكّر الشاشة وجرّب مرة ثانية.',
                        "The camera isn't working right now. Close and try again."),
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 15, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
