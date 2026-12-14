import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/history_store.dart';
import '../data/qr_content.dart';
import '../data/qr_item.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/qr_view.dart';
import 'create_screen.dart';

/// شاشة ٣: رمزك جاهز (تفتح بعد الإنشاء أو المسح أو من السجل).
class ResultScreen extends StatefulWidget {
  final String itemId;

  /// نعرض "تم الحفظ في السجل" إذا انحفظ للتو.
  final bool justSaved;

  /// جئنا من شاشة الإنشاء: زر التعديل يرجع لها.
  final bool fromCreate;

  const ResultScreen({
    super.key,
    required this.itemId,
    this.justSaved = false,
    this.fromCreate = false,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _copied = false;
  bool _busy = false;
  Timer? _copyTimer;

  @override
  void dispose() {
    _copyTimer?.cancel();
    super.dispose();
  }

  String _copyLabel(QrItem item) => switch (item.type) {
        QrType.url => 'نسخ الرابط',
        QrType.wifi =>
          item.data.contains(';P:') ? 'نسخ كلمة السر' : 'نسخ الاسم',
        QrType.contact => 'نسخ الرقم',
        QrType.email => 'نسخ البريد',
        QrType.place => 'نسخ الموقع',
        QrType.text => 'نسخ النص',
      };

  (String, IconData) _openAction(QrType t) => switch (t) {
        QrType.url => ('فتح الرابط', Icons.open_in_new_rounded),
        QrType.contact => ('اتصال', Icons.call_outlined),
        QrType.email => ('إرسال بريد', Icons.mail_outline_rounded),
        QrType.place => ('فتح الخريطة', Icons.map_outlined),
        _ => ('فتح', Icons.open_in_new_rounded),
      };

  Future<void> _copy(QrItem item) async {
    await Clipboard.setData(
        ClipboardData(text: QrContent.parse(item.data).copyText));
    _copyTimer?.cancel();
    setState(() => _copied = true);
    _copyTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _open(Uri uri) async {
    bool ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && mounted) showToast(context, 'ما في تطبيق يفتح هذا الرمز');
  }

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveImage(QrItem item) => _run(() async {
        final png = await renderQrPng(item);
        if (png == null) return;
        try {
          if (!await Gal.hasPermission()) {
            final ok = await Gal.requestPermission();
            if (!ok) {
              if (mounted) {
                showToast(context, 'لازم تسمح بحفظ الصور من الإعدادات');
              }
              return;
            }
          }
          await Gal.putImageBytes(png, name: 'ramz_${item.id}');
          if (mounted) showToast(context, 'انحفظت الصورة في المعرض');
        } catch (_) {
          if (mounted) showToast(context, 'ما قدرنا نحفظ الصورة');
        }
      });

  Future<File?> _pngFile(QrItem item) async {
    final png = await renderQrPng(item);
    if (png == null) return null;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/ramz_${item.id}.png');
    await file.writeAsBytes(png, flush: true);
    return file;
  }

  Future<void> _share(QrItem item, Rect? origin) => _run(() async {
        final file = await _pngFile(item);
        if (file == null) return;
        final parsed = QrContent.parse(item.data);
        await SharePlus.instance.share(ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: item.type == QrType.url ? parsed.copyText : item.title,
          subject: item.title,
          sharePositionOrigin: origin,
        ));
      });

  Future<void> _print(QrItem item) => _run(() async {
        final png = await renderQrPng(item, size: 1200);
        if (png == null) return;
        try {
          await Printing.layoutPdf(
            name: 'ramz_${item.id}',
            onLayout: (PdfPageFormat format) async {
              final doc = pw.Document();
              doc.addPage(pw.Page(
                pageFormat: format,
                build: (_) => pw.Center(
                  child: pw.Image(pw.MemoryImage(png),
                      width: format.availableWidth * 0.6),
                ),
              ));
              return doc.save();
            },
          );
        } catch (_) {
          if (mounted) showToast(context, 'الطباعة مش متاحة على هذا الجهاز');
        }
      });

  Future<void> _edit(QrItem item) async {
    if (widget.fromCreate) {
      Navigator.of(context).pop(true);
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CreateScreen(initial: item),
    ));
  }

  Future<void> _more(QrItem item) async {
    final store = HistoryStore.instance;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  item.favorite
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: AppColors.star,
                ),
                title: Text(
                    item.favorite ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة'),
                onTap: () => Navigator.pop(c, 'fav'),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: AppColors.danger),
                title: const Text('حذف من السجل',
                    style: TextStyle(color: AppColors.danger)),
                onTap: () => Navigator.pop(c, 'delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == 'fav') {
      await store.toggleFavorite(item.id);
    } else if (choice == 'delete') {
      await store.remove(item.id);
      if (mounted) {
        Navigator.of(context).pop();
        showToast(context, 'انحذف الرمز');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: HistoryStore.instance,
      builder: (context, _) {
        final item = HistoryStore.instance.byId(widget.itemId);
        if (item == null) return const Scaffold();
        return _build(item);
      },
    );
  }

  Widget _build(QrItem item) {
    final parsed = QrContent.parse(item.data);
    final scanned = item.kind == QrKind.scan;
    final openUri = parsed.openUri;
    final (openLabel, openIcon) = _openAction(item.type);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
              child: Row(
                children: [
                  IconBtn(
                    icon: Icons.arrow_back_rounded,
                    label: 'رجوع',
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      scanned ? 'الرمز الممسوح' : 'رمزك جاهز',
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          height: 1.35),
                    ),
                  ),
                  IconBtn(
                    icon: Icons.more_horiz_rounded,
                    label: 'خيارات إضافية',
                    onTap: () => _more(item),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  if (widget.justSaved)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
                      child: Center(
                        child: Container(
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: AppColors.limeSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_rounded,
                                  size: 16, color: AppColors.lime),
                              SizedBox(width: 8),
                              Text('تم الحفظ في السجل',
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.lime)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _Ticket(item: item),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Row(
                      children: [
                        _action(Icons.download_rounded, 'حفظ صورة',
                            () => _saveImage(item)),
                        const SizedBox(width: 10),
                        _action(
                          _copied ? Icons.check_rounded : Icons.copy_rounded,
                          _copied ? 'تم النسخ' : _copyLabel(item),
                          () => _copy(item),
                          color: _copied ? AppColors.lime : AppColors.tx,
                        ),
                        const SizedBox(width: 10),
                        _action(
                            Icons.print_outlined, 'طباعة', () => _print(item)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
              child: Builder(
                builder: (btnCtx) {
                  Rect? origin() {
                    final box = btnCtx.findRenderObject() as RenderBox?;
                    return box == null
                        ? null
                        : box.localToGlobal(Offset.zero) & box.size;
                  }

                  if (scanned && openUri != null) {
                    return Row(
                      children: [
                        Expanded(
                          child: PrimaryButton(
                            label: openLabel,
                            icon: openIcon,
                            iconFirst: true,
                            onTap: () => _open(openUri),
                          ),
                        ),
                        const SizedBox(width: 10),
                        IconBtn(
                          icon: Icons.share_outlined,
                          label: 'مشاركة',
                          size: 58,
                          onTap: () => _share(item, origin()),
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(
                        child: PrimaryButton(
                          label: 'مشاركة',
                          icon: Icons.share_outlined,
                          iconFirst: true,
                          onTap: () => _share(item, origin()),
                        ),
                      ),
                      if (!scanned) ...[
                        const SizedBox(width: 10),
                        IconBtn(
                          icon: Icons.edit_outlined,
                          label: 'تعديل التصميم',
                          size: 58,
                          onTap: () => _edit(item),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback onTap,
      {Color color = AppColors.tx}) {
    return Expanded(
      child: Tap(
        onTap: _busy ? null : onTap,
        semanticLabel: label,
        child: Container(
          constraints: const BoxConstraints(minHeight: 82),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: AppColors.s1,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                    color: AppColors.s3,
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w500, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// البطاقة الليمونية (التذكرة) التي تحمل الرمز.
class _Ticket extends StatelessWidget {
  final QrItem item;
  const _Ticket({required this.item});

  @override
  Widget build(BuildContext context) {
    final pal = item.palette;
    final ltr = item.type == QrType.url ||
        item.type == QrType.email ||
        item.type == QrType.contact;
    final when = dayLabel(item.createdAt);
    final verb = item.kind == QrKind.scan ? 'مُسح' : 'أُنشئ';
    const ink = AppColors.onLime;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.lime,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: AppColors.lime.withValues(alpha: .4),
            blurRadius: 50,
            offset: const Offset(0, 24),
            spreadRadius: -28,
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 0),
            child: Row(
              children: [
                const RamzLogo(size: 18, bg: ink, fg: AppColors.lime),
                const SizedBox(width: 7),
                const Text('رَمز',
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700, color: ink)),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: ink, width: 1.5),
                  ),
                  child: Text(item.type.label,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: ink)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            width: 220,
            height: 220,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: pal.bg,
              borderRadius: BorderRadius.circular(26),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x99000000),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                    spreadRadius: -14),
              ],
            ),
            child: QrView(
              data: item.data,
              color: pal.fg,
              shape: item.shape,
              semanticLabel: 'رمز QR: ${item.display}',
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Text(
              item.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                  color: ink),
            ),
          ),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Text(
              item.display,
              textAlign: TextAlign.center,
              textDirection: ltr ? TextDirection.ltr : null,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: ink.withValues(alpha: .75)),
            ),
          ),
          const SizedBox(height: 18),
          const _Perforation(),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_outlined, size: 14, color: ink),
                const SizedBox(width: 6),
                Text(
                    '$verb ${when == 'اليوم' || when == 'أمس' ? when : 'في $when'}',
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: ink)),
                const Spacer(),
                const Icon(Icons.schedule_rounded, size: 14, color: ink),
                const SizedBox(width: 6),
                Text(timeLabel(item.createdAt),
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// خط التذكرة المنقّط مع نصف دائرتين على الأطراف.
class _Perforation extends StatelessWidget {
  const _Perforation();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 24,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          const Positioned(
            left: 22,
            right: 22,
            child: CustomPaint(
                size: Size(double.infinity, 2), painter: _DashPainter()),
          ),
          for (final left in [true, false])
            Positioned(
              left: left ? -12 : null,
              right: left ? null : -12,
              child: Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                    color: AppColors.bg, shape: BoxShape.circle),
              ),
            ),
        ],
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = AppColors.onLime.withValues(alpha: .3)
      ..strokeWidth = 2;
    for (double x = 0; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, 1), Offset(x + 5, 1), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
