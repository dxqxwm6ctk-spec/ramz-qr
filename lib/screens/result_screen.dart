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

import '../data/history_store.dart';
import '../data/link_check.dart';
import '../data/pro.dart';
import '../data/qr_content.dart';
import '../data/qr_item.dart';
import '../data/settings.dart';
import '../l10n.dart';
import '../native/code_widget.dart';
import '../theme.dart';
import '../widgets/code_widget_sheet.dart';
import '../widgets/common.dart';
import '../widgets/folder_sheet.dart';
import '../widgets/link_guard.dart';
import '../widgets/qr_view.dart';
import '../widgets/social_badge.dart';
import '../widgets/special_cards.dart';
import '../widgets/wifi_join_button.dart';
import 'create_screen.dart';
import 'paywall_screen.dart' show ProBadge;
import 'art_qr_screen.dart';
import 'nfc_write_screen.dart';
import 'poster_studio_screen.dart';

// ---------------------------------------------------------------------------
// أدوات مشتركة (تستخدمها شاشة السجل كمان)

/// مكان العنصر على الشاشة (iPad يحتاجه لنافذة المشاركة).
Rect? shareOriginOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize || box.size.isEmpty) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// يكتب صورة الرمز بملف مؤقت.
Future<File?> itemPngFile(QrItem item, {double size = 1024}) async {
  final png = await renderItemPng(item, size: size);
  if (png == null) return null;
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/ramz_${item.id}.png');
  await file.writeAsBytes(png, flush: true);
  return file;
}

/// يشارك صورة الرمز (ومعها الرابط إذا كان رابط ويب).
Future<void> shareItemImage(QrItem item, {Rect? origin}) async {
  final file = await itemPngFile(item);
  if (file == null) return;
  final parsed = QrContent.parse(item.data, format: item.format);
  final u = parsed.openUri;
  final web = u != null && (u.scheme == 'http' || u.scheme == 'https');
  await SharePlus.instance.share(ShareParams(
    files: [XFile(file.path, mimeType: 'image/png')],
    text: web ? parsed.copyText : item.title,
    subject: item.title,
    sharePositionOrigin: origin,
  ));
}

/// ملف تقويم (.ics) كامل من نص الحدث المخزّن بالرمز (BEGIN:VEVENT…).
String eventIcs(String data, {String uid = ''}) {
  final body = data.trim().replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  if (body.toUpperCase().startsWith('BEGIN:VCALENDAR')) {
    return '${body.split('\n').join('\r\n')}\r\n';
  }
  final lines = body.split('\n').where((l) => l.trim().isNotEmpty).toList();
  bool has(String k) => lines.any((l) => l.toUpperCase().startsWith(k));
  if (!has('BEGIN:VEVENT')) lines.insert(0, 'BEGIN:VEVENT');
  if (!has('END:VEVENT')) lines.add('END:VEVENT');
  final at =
      lines.indexWhere((l) => l.toUpperCase().startsWith('BEGIN:VEVENT')) + 1;
  if (!has('DTSTAMP')) {
    final n = DateTime.now().toUtc();
    String two(int x) => x.toString().padLeft(2, '0');
    lines.insert(at,
        'DTSTAMP:${n.year}${two(n.month)}${two(n.day)}T${two(n.hour)}${two(n.minute)}${two(n.second)}Z');
  }
  if (!has('UID')) {
    final id = uid.isEmpty ? '${DateTime.now().microsecondsSinceEpoch}' : uid;
    lines.insert(at, 'UID:$id@ramz.app');
  }
  final all = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Ramz//Ramz QR//AR',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    ...lines,
    'END:VCALENDAR',
  ];
  return '${all.join('\r\n')}\r\n';
}

/// اتجاه النص: إذا ما فيه حروف عربية نعرضه من اليسار (روابط، أرقام).
TextDirection? textDirFor(String s) =>
    RegExp(r'[؀-ۿ]').hasMatch(s) ? null : TextDirection.ltr;

/// اسم الشبكة من نص WIFI:
String? _wifiSsid(QrItem item) {
  final f = item.fields['main'];
  if (f != null && f.trim().isNotEmpty) return f.trim();
  final m = RegExp(r'(?:^|[:;])S:((?:\\.|[^;])*)', caseSensitive: false)
      .firstMatch(item.data);
  final v = m?[1]?.replaceAllMapped(RegExp(r'\\(.)'), (x) => x[1]!);
  return (v == null || v.isEmpty) ? null : v;
}

bool _wifiHasPassword(QrItem item) =>
    RegExp(r'(?:^|[:;])P:(?:\\.|[^;])+', caseSensitive: false)
        .hasMatch(item.data);

/// إجراء خاص بنوع الرمز (فتح الرابط، اتصال، أضف للتقويم…).
class _TypeAction {
  final String key;
  final String label;
  final IconData icon;
  final Future<void> Function(Rect? origin) run;
  const _TypeAction(this.label, this.icon, this.run, {this.key = 'type'});
}

// ---------------------------------------------------------------------------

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
  String? _copied;
  bool _busy = false;
  Timer? _copyTimer;

  final _note = TextEditingController();
  final _noteFocus = FocusNode();
  Timer? _noteTimer;
  Timer? _flashTimer;
  String _savedNote = '';
  bool _noteSavedFlash = false;

  @override
  void initState() {
    super.initState();
    _savedNote = HistoryStore.instance.byId(widget.itemId)?.note ?? '';
    _note.text = _savedNote;
    _noteFocus.addListener(() {
      if (!_noteFocus.hasFocus) _saveNote();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _copyTimer?.cancel();
    _noteTimer?.cancel();
    _flashTimer?.cancel();
    // نحفظ آخر تعديل بعد ما يخلص الإطار (ما بنقدر نبلّغ المستمعين وقت الإغلاق).
    final pending = _note.text.trim();
    if (pending != _savedNote) {
      final id = widget.itemId;
      Future.microtask(() => HistoryStore.instance.setNote(id, pending));
    }
    _note.dispose();
    _noteFocus.dispose();
    super.dispose();
  }

  // ---------- الملاحظة ----------

  void _onNoteChanged(String _) {
    _noteTimer?.cancel();
    _noteTimer = Timer(Duration(milliseconds: 800), _saveNote);
  }

  Future<void> _saveNote() async {
    _noteTimer?.cancel();
    final v = _note.text.trim();
    if (v == _savedNote) return;
    _savedNote = v;
    await HistoryStore.instance.setNote(widget.itemId, v);
    if (!mounted) return;
    setState(() => _noteSavedFlash = true);
    _flashTimer?.cancel();
    _flashTimer = Timer(Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _noteSavedFlash = false);
    });
  }

  // ---------- النسخ ----------

  String _copyLabel(QrItem item, ParsedQr p) => switch (item.type) {
        QrType.url => tr('نسخ الرابط', 'Copy link'),
        QrType.text => tr('نسخ النص', 'Copy text'),
        QrType.wifi => tr('نسخ اسم الشبكة', 'Copy network name'),
        QrType.contact => tr('نسخ الرقم', 'Copy number'),
        QrType.email => tr('نسخ البريد', 'Copy email'),
        QrType.place => tr('نسخ الموقع', 'Copy location'),
        QrType.sms => p.title.contains(p.copyText)
            ? tr('نسخ الرقم', 'Copy number')
            : tr('نسخ الرسالة', 'Copy message'),
        QrType.whatsapp => tr('نسخ الرابط', 'Copy link'),
        QrType.event => tr('نسخ التفاصيل', 'Copy details'),
        QrType.social => tr('نسخ الرابط', 'Copy link'),
        QrType.links => tr('نسخ الروابط', 'Copy links'),
        QrType.product => tr('نسخ الرقم', 'Copy number'),
        QrType.payment => tr('نسخ الكود', 'Copy code'),
        QrType.invoice => tr('نسخ التفاصيل', 'Copy details'),
        QrType.secret => tr('نسخ الكود المشفّر', 'Copy encrypted code'),
      };

  String _copyText(QrItem item, ParsedQr p) {
    if (item.type == QrType.wifi) return _wifiSsid(item) ?? p.title;
    if (item.type == QrType.product || item.isLinear) return item.data.trim();
    if (item.type == QrType.links) {
      final l = LinkEntry.decode(item.fields['links']);
      if (l.isNotEmpty) return l.map((e) => e.url).join('\n');
    }
    return p.copyText;
  }

  Future<void> _copy(String key, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    _copyTimer?.cancel();
    if (!mounted) return;
    setState(() => _copied = key);
    _copyTimer = Timer(Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _copied = null);
    });
  }

  // ---------- الفتح ----------

  Future<void> _open(Uri uri) async {
    final ok = await openLinkSafely(context, uri);
    if (ok || !mounted) return;
    // إذا المستخدم رفض فتح رابط مشبوه ما بنعرض خطأ.
    final web = uri.scheme == 'http' || uri.scheme == 'https';
    final warned = web &&
        AppSettings.instance.linkCheck &&
        (checkLink(uri.toString())?.level ?? LinkRisk.safe) != LinkRisk.safe;
    if (!warned) {
      showToast(
          context, tr('ما في تطبيق يفتح هذا الرمز', 'No app can open this'));
    }
  }

  _TypeAction? _typeAction(QrItem item, ParsedQr p) {
    final uri = p.openUri;
    switch (item.type) {
      case QrType.url:
        if (uri == null) return null;
        return _TypeAction(tr('فتح الرابط', 'Open link'),
            Icons.open_in_new_rounded, (_) => _open(uri));
      case QrType.social:
        if (uri == null) return null;
        return _TypeAction(tr('فتح الحساب', 'Open profile'),
            Icons.open_in_new_rounded, (_) => _open(uri));
      case QrType.place:
        if (uri == null) return null;
        return _TypeAction(tr('فتح الخريطة', 'Open map'), Icons.map_outlined,
            (_) => _open(uri));
      case QrType.sms:
        if (uri == null) return null;
        return _TypeAction(tr('إرسال رسالة', 'Send message'),
            Icons.sms_outlined, (_) => _open(uri));
      case QrType.whatsapp:
        final raw = item.data.trim();
        final wa = uri ??
            Uri.tryParse(raw.startsWith('http')
                ? raw
                : 'https://wa.me/${raw.replaceAll(RegExp(r'[^\d]'), '')}');
        if (wa == null) return null;
        return _TypeAction(tr('فتح واتساب', 'Open WhatsApp'),
            Icons.chat_outlined, (_) => _open(wa));
      case QrType.contact:
        if (uri == null) return null;
        return _TypeAction(
            tr('اتصال', 'Call'), Icons.call_outlined, (_) => _open(uri));
      case QrType.email:
        if (uri == null) return null;
        return _TypeAction(tr('إرسال بريد', 'Send email'),
            Icons.mail_outline_rounded, (_) => _open(uri));
      case QrType.event:
        return _TypeAction(tr('أضف للتقويم', 'Add to calendar'),
            Icons.event_available_outlined, (o) => _addToCalendar(item, o));
      case QrType.product:
        final code = item.data.trim();
        if (code.isEmpty) return null;
        return _TypeAction(
            tr('ابحث عن المنتج', 'Search online'),
            Icons.travel_explore_rounded,
            (_) => _open(Uri.https('www.google.com', '/search', {'q': code})));
      case QrType.wifi:
        if (!_wifiHasPassword(item)) return null;
        return _TypeAction(tr('نسخ كلمة السر', 'Copy password'),
            Icons.key_rounded, (_) => _copy('wifiPass', p.copyText),
            key: 'wifiPass');
      case QrType.text:
      case QrType.links:
        return null;
      // الدفع: رَمز ما بيفتح تطبيقات بنوك ولا بيدفع.
      case QrType.payment:
      case QrType.invoice:
      case QrType.secret:
        return null;
    }
  }

  // ---------- الصورة والمشاركة ----------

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
        final png = await renderItemPng(item);
        if (png == null) {
          if (mounted) {
            showToast(context,
                tr('ما قدرنا نجهّز الصورة', "Couldn't make the image"));
          }
          return;
        }
        try {
          if (!await Gal.hasPermission()) {
            final ok = await Gal.requestPermission();
            if (!ok) {
              if (mounted) {
                showToast(
                    context,
                    tr('لازم تسمح بحفظ الصور من الإعدادات',
                        'Allow photo access in Settings to save'));
              }
              return;
            }
          }
          await Gal.putImageBytes(png, name: 'ramz_${item.id}');
          if (mounted) {
            showToast(
                context, tr('انحفظت الصورة في المعرض', 'Saved to Photos'));
          }
        } catch (_) {
          if (mounted) {
            showToast(
                context, tr('ما قدرنا نحفظ الصورة', "Couldn't save the image"));
          }
        }
      });

  Future<void> _share(QrItem item, Rect? origin) => _run(() async {
        try {
          await shareItemImage(item, origin: origin);
        } catch (_) {
          if (mounted) {
            showToast(context, tr('ما قدرنا نشارك', "Couldn't share"));
          }
        }
      });

  Future<void> _shareText(QrItem item, Rect? origin) async {
    final p = QrContent.parse(item.data, format: item.format);
    try {
      await SharePlus.instance.share(ShareParams(
        text: p.copyText,
        subject: item.title,
        sharePositionOrigin: origin,
      ));
    } catch (_) {
      if (mounted) showToast(context, tr('ما قدرنا نشارك', "Couldn't share"));
    }
  }

  Future<void> _addToCalendar(QrItem item, Rect? origin) => _run(() async {
        try {
          final dir = await getTemporaryDirectory();
          final file = File('${dir.path}/ramz-event-${item.id}.ics');
          await file.writeAsString(eventIcs(item.data, uid: item.id),
              flush: true);
          await SharePlus.instance.share(ShareParams(
            files: [XFile(file.path, mimeType: 'text/calendar')],
            subject: item.title,
            sharePositionOrigin: origin,
          ));
        } catch (_) {
          if (mounted) {
            showToast(
                context,
                tr('ما قدرنا نجهّز ملف التقويم',
                    "Couldn't make the calendar file"));
          }
        }
      });

  Future<void> _print(QrItem item) => _run(() async {
        final png = await renderItemPng(item, size: 1200);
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
          if (mounted) {
            showToast(
                context,
                tr('الطباعة مش متاحة على هذا الجهاز',
                    "Printing isn't available on this device"));
          }
        }
      });

  // ---------- التنقل ----------

  Future<void> _edit(QrItem item) async {
    if (widget.fromCreate) {
      Navigator.of(context).pop(true);
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CreateScreen(initial: item),
    ));
  }

  void _poster(QrItem item) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PosterStudioScreen(item: item),
    ));
  }

  Future<void> _moveToFolder(QrItem item) async {
    final id = await pickFolder(context, current: item.folderId);
    if (id == null || id == item.folderId) return;
    await HistoryStore.instance.setFolder(item.id, id);
    if (!mounted) return;
    final f = HistoryStore.instance.folderById(id);
    showToast(
        context,
        f == null
            ? tr('انشال من المجلد', 'Removed from folder')
            : tr('انتقل إلى "${f.name}"', 'Moved to "${f.name}"'));
  }

  Future<void> _delete(QrItem item) async {
    final store = HistoryStore.instance;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    await store.remove(item.id);
    nav.pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(tr('انحذف الرمز', 'Code deleted')),
        action: SnackBarAction(
          label: tr('تراجع', 'Undo'),
          textColor: AppColors.lime,
          onPressed: () => store.restore(item),
        ),
      ));
  }

  Future<void> _more(QrItem item, Rect? origin) async {
    final folder = HistoryStore.instance.folderById(item.folderId);
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (c) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetRow(
              leading: Icon(
                item.favorite ? Icons.star_rounded : Icons.star_border_rounded,
                size: 20,
                color: AppColors.star,
              ),
              title: item.favorite
                  ? tr('إزالة من المفضلة', 'Remove from favourites')
                  : tr('إضافة إلى المفضلة', 'Add to favourites'),
              onTap: () => Navigator.pop(c, 'fav'),
            ),
            SheetRow(
              leading: folder == null
                  ? Icon(Icons.drive_file_move_outline,
                      size: 20, color: AppColors.tx2)
                  : FolderDot(color: folder.color, size: 16),
              title: tr('نقل إلى مجلد', 'Move to folder'),
              subtitle: folder?.name,
              onTap: () => Navigator.pop(c, 'folder'),
            ),
            if (!item.isLinear && CodeWidget.supported)
              SheetRow(
                leading: Icon(Icons.widgets_outlined,
                    size: 20, color: AppColors.tx2),
                title: tr('عالشاشة الرئيسية', 'On the home screen'),
                subtitle: tr('ويدجت فيه هالرمز', 'A widget showing this code'),
                trailing: Pro.instance.isPro ? null : ProBadge(small: true),
                onTap: () => Navigator.pop(c, 'widget'),
              ),
            if (!item.isLinear)
              SheetRow(
                leading: Icon(Icons.palette_outlined,
                    size: 20, color: AppColors.tx2),
                title: tr('رمز فني', 'Artistic version'),
                subtitle: tr('هالرمز جوا صورتك أو لوجوك',
                    'This code inside your photo or logo'),
                trailing: Pro.instance.isPro ? null : ProBadge(small: true),
                onTap: () => Navigator.pop(c, 'art'),
              ),
            SheetRow(
              leading: Icon(Icons.nfc_rounded, size: 20, color: AppColors.tx2),
              title: tr('اكتبه على ستيكر NFC', 'Write to an NFC sticker'),
              trailing: Pro.instance.isPro ? null : ProBadge(small: true),
              onTap: () => Navigator.pop(c, 'nfc'),
            ),
            SheetRow(
              leading: Icon(Icons.text_snippet_outlined,
                  size: 20, color: AppColors.tx2),
              title: tr('مشاركة كنص', 'Share as text'),
              onTap: () => Navigator.pop(c, 'text'),
            ),
            Divider(height: 17),
            SheetRow(
              leading: Icon(Icons.delete_outline_rounded,
                  size: 20, color: AppColors.danger),
              title: tr('حذف من السجل', 'Delete from history'),
              color: AppColors.danger,
              onTap: () => Navigator.pop(c, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'fav':
        await HistoryStore.instance.toggleFavorite(item.id);
      case 'folder':
        await _moveToFolder(item);
      case 'widget':
        await showCodeWidgetSheet(context, item);
      case 'art':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => ArtQrScreen(initialData: item.data)));
      case 'nfc':
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => NfcWriteScreen(initialData: item.data)));
      case 'text':
        await _shareText(item, origin);
      case 'delete':
        await _delete(item);
    }
  }

  // ---------- البناء ----------

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: HistoryStore.instance,
      builder: (context, _) {
        final item = HistoryStore.instance.byId(widget.itemId);
        if (item == null) return Scaffold(body: SizedBox.shrink());
        return _build(item);
      },
    );
  }

  Widget _build(QrItem item) {
    final parsed = QrContent.parse(item.data, format: item.format);
    final scanned = item.kind == QrKind.scan;
    final action = _typeAction(item, parsed);
    final uri = parsed.openUri;
    final isWeb = uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        item.type != QrType.whatsapp;
    final report = isWeb ? checkLink(uri.toString()) : null;
    // رمز واي فاي ممسوح: زر "اتصل بالشبكة".
    final wifiJoin = scanned && item.type == QrType.wifi
        ? WifiJoinButton.fromQrData(item.data)
        : null;

    // الإجراء الرئيسي: للممسوح "فتح/اتصال…"، للمُنشأ "مشاركة".
    final primary = scanned ? action : null;

    final tiles = <_Tile>[
      _Tile(
        key: 'copy',
        icon: Icons.copy_rounded,
        label: _copyLabel(item, parsed),
        onTap: (_) => _copy('copy', _copyText(item, parsed)),
      ),
      if (action != null && primary == null)
        _Tile(
          key: action.key,
          icon: action.icon,
          label: action.label,
          onTap: action.run,
        ),
      _Tile(
        key: 'save',
        icon: Icons.download_rounded,
        label: tr('حفظ صورة', 'Save image'),
        onTap: (_) => _saveImage(item),
      ),
      _Tile(
        key: 'print',
        icon: Icons.print_outlined,
        label: tr('طباعة', 'Print'),
        onTap: (_) => _print(item),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 10),
              child: Row(
                children: [
                  IconBtn(
                    icon: Icons.arrow_back_rounded,
                    label: tr('رجوع', 'Back'),
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      scanned
                          ? tr('الرمز الممسوح', 'Scanned code')
                          : tr('رمزك جاهز', 'Your code is ready'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          height: 1.35),
                    ),
                  ),
                  _HeaderBtn(
                    icon: item.favorite
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: item.favorite ? AppColors.star : AppColors.tx,
                    label: item.favorite
                        ? tr('إزالة من المفضلة', 'Remove from favourites')
                        : tr('إضافة إلى المفضلة', 'Add to favourites'),
                    selected: item.favorite,
                    onTap: () => HistoryStore.instance.toggleFavorite(item.id),
                  ),
                  SizedBox(width: 8),
                  Builder(
                    builder: (b) => _HeaderBtn(
                      icon: Icons.more_horiz_rounded,
                      label: tr('خيارات إضافية', 'More options'),
                      onTap: () => _more(item, shareOriginOf(b)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.only(bottom: 20),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  if (widget.justSaved) _savedPill(),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: _Ticket(item: item),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: _metaRow(item),
                  ),
                  if (report != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                      child: LinkReportCard(report: report),
                    ),
                  if (wifiJoin != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                      child: wifiJoin,
                    ),
                  if (parsed.payment != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                      child: PaymentCard(payment: parsed.payment!),
                    ),
                  if (parsed.invoice != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                      child: InvoiceCard(invoice: parsed.invoice!),
                    ),
                  if (item.type == QrType.links &&
                      LinkEntry.decode(item.fields['links']).isNotEmpty)
                    Padding(
                      padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                      child: _linksCard(
                          LinkEntry.decode(item.fields['links'])),
                    ),
                  if (parsed.type == QrType.secret)
                    Padding(
                      padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                      child: SecretUnlockCard(data: item.data),
                    ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: _grid(tiles),
                  ),
                  if (item.isQr)
                    Padding(
                      padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
                      child: _posterCard(item),
                    ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
                    child: _noteCard(),
                  ),
                ],
              ),
            ),
            // الأزرار السفلية تختفي وقت الكتابة بالملاحظة.
            if (MediaQuery.viewInsetsOf(context).bottom == 0)
              Padding(
                padding: EdgeInsets.fromLTRB(20, 10, 20, 16),
                child: Builder(
                  builder: (btnCtx) {
                    if (primary != null) {
                      final done = _copied == primary.key;
                      return Row(
                        children: [
                          Expanded(
                            child: _MainButton(
                              label: done
                                  ? tr('تم النسخ', 'Copied')
                                  : primary.label,
                              icon: done ? Icons.check_rounded : primary.icon,
                              onTap: _busy
                                  ? null
                                  : () => primary.run(shareOriginOf(btnCtx)),
                            ),
                          ),
                          SizedBox(width: 10),
                          IconBtn(
                            icon: Icons.ios_share_rounded,
                            label: tr('مشاركة الصورة', 'Share image'),
                            size: 58,
                            onTap: _busy
                                ? null
                                : () => _share(item, shareOriginOf(btnCtx)),
                          ),
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(
                          child: _MainButton(
                            label: tr('مشاركة', 'Share'),
                            icon: Icons.ios_share_rounded,
                            onTap: _busy
                                ? null
                                : () => _share(item, shareOriginOf(btnCtx)),
                          ),
                        ),
                        if (!scanned) ...[
                          SizedBox(width: 10),
                          IconBtn(
                            icon: Icons.edit_outlined,
                            label: tr('تعديل التصميم', 'Edit design'),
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

  Widget _savedPill() {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 2, 20, 14),
      child: Center(
        child: Container(
          height: 34,
          padding: EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.limeSoft,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_rounded, size: 16, color: AppColors.accent),
              SizedBox(width: 8),
              Text(tr('تم الحفظ في السجل', 'Saved to history'),
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.accent)),
            ],
          ),
        ),
      ),
    );
  }

  /// شريحة المجلد + صيغة الباركود.
  Widget _metaRow(QrItem item) {
    final folder = HistoryStore.instance.folderById(item.folderId);
    final label = folder?.name ?? tr('أضف لمجلد', 'Add to folder');
    return Row(
      children: [
        Flexible(
          child: Tap(
            onTap: () => _moveToFolder(item),
            semanticLabel: folder == null
                ? label
                : '${tr('المجلد', 'Folder')}: ${folder.name}',
            child: Container(
              height: 44,
              padding: EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: AppColors.s1,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (folder == null)
                    Icon(Icons.create_new_folder_outlined,
                        size: 18, color: AppColors.mut)
                  else
                    FolderDot(color: folder.color, size: 12),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color:
                                folder == null ? AppColors.tx2 : AppColors.tx)),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.expand_more_rounded,
                      size: 18, color: AppColors.mut),
                ],
              ),
            ),
          ),
        ),
        if (item.format != 'qrCode') ...[
          SizedBox(width: 8),
          Container(
            height: 44,
            padding: EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.s2,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                    item.isLinear
                        ? Icons.barcode_reader
                        : Icons.qr_code_2_rounded,
                    size: 16,
                    color: AppColors.mut),
                SizedBox(width: 6),
                Text(formatLabel(item.format),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.tx2)),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// مربعات الإجراءات، موزعة على صفوف متوازنة (٣ كحد أقصى بالصف).
  Widget _grid(List<_Tile> tiles) {
    final n = tiles.length;
    final rows = (n / 3).ceil();
    final base = n ~/ rows;
    final extra = n % rows;
    final out = <Widget>[];
    var i = 0;
    for (var r = 0; r < rows; r++) {
      final k = base + (r < extra ? 1 : 0);
      final row = tiles.sublist(i, i + k);
      i += k;
      if (r > 0) out.add(SizedBox(height: 10));
      out.add(Row(
        children: [
          for (final (j, t) in row.indexed) ...[
            if (j > 0) SizedBox(width: 10),
            Expanded(child: _action(t)),
          ],
        ],
      ));
    }
    return Column(children: out);
  }

  Widget _action(_Tile t) {
    final done = _copied == t.key;
    final color = done ? AppColors.accent : AppColors.tx;
    final label = done ? tr('تم النسخ', 'Copied') : t.label;
    return Builder(
      builder: (b) => Tap(
        onTap: _busy ? null : () => t.onTap(shareOriginOf(b)),
        semanticLabel: label,
        child: Container(
          constraints: BoxConstraints(minHeight: 82),
          padding: EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: AppColors.s1,
            borderRadius: BorderRadius.circular(22),
            border:
                Border.all(color: done ? AppColors.limeLine : AppColors.line),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                    color: done ? AppColors.limeSoft : AppColors.s3,
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(done ? Icons.check_rounded : t.icon,
                    size: 18, color: color),
              ),
              SizedBox(height: 8),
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

  Widget _posterCard(QrItem item) {
    return Tap(
      onTap: () => _poster(item),
      semanticLabel: tr('صمّم بوستر', 'Design a poster'),
      child: Container(
        padding: EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.limeLine),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.lime,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.auto_awesome_rounded,
                  size: 22, color: AppColors.onLime),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('صمّم بوستر', 'Design a poster'),
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  SizedBox(height: 2),
                  Text(
                      tr('حوّل الرمز لبوستر أو ملصق جاهز للطباعة',
                          'Turn the code into a print-ready poster or sticker'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12.5, color: AppColors.mut, height: 1.45)),
                ],
              ),
            ),
            SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: AppColors.mut),
          ],
        ),
      ),
    );
  }

  Widget _linksCard(List<LinkEntry> links) {
    return Container(
      padding: EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        color: AppColors.s1,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('الروابط بهذا الرمز', 'Links in this code'),
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.mut)),
          SizedBox(height: 6),
          for (final l in links)
            Tap(
              onTap: () {
                final u = Uri.tryParse(l.url);
                if (u != null) _open(u);
              },
              semanticLabel: '${l.net.name} ${l.handle}',
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 7),
                child: Row(children: [
                  SocialBadge(l.net, size: 30),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(l.handle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.ltr,
                        textAlign: isEn ? TextAlign.left : TextAlign.right,
                        style: TextStyle(fontSize: 14.5, color: AppColors.tx)),
                  ),
                  Icon(Icons.open_in_new_rounded,
                      size: 18, color: AppColors.mut),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _noteCard() {
    final focused = _noteFocus.hasFocus;
    return GestureDetector(
      onTap: () => _noteFocus.requestFocus(),
      child: AnimatedContainer(
        duration: Duration(milliseconds: 160),
        padding: EdgeInsets.fromLTRB(14, 12, 14, 4),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
              color: focused ? AppColors.limeLine : AppColors.line,
              width: focused ? 1.5 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.sticky_note_2_outlined,
                    size: 16, color: AppColors.mut),
                SizedBox(width: 8),
                Expanded(
                  child: Text(tr('ملاحظة', 'Note'),
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppColors.mut)),
                ),
                AnimatedOpacity(
                  opacity: _noteSavedFlash ? 1 : 0,
                  duration: Duration(milliseconds: 200),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_rounded,
                          size: 14, color: AppColors.accent),
                      SizedBox(width: 4),
                      Text(tr('انحفظت', 'Saved'),
                          style:
                              TextStyle(fontSize: 12, color: AppColors.accent)),
                    ],
                  ),
                ),
              ],
            ),
            TextField(
              controller: _note,
              focusNode: _noteFocus,
              minLines: 1,
              maxLines: 5,
              maxLength: 300,
              onChanged: _onNoteChanged,
              onTapOutside: (_) => _noteFocus.unfocus(),
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(fontSize: 15, height: 1.5, color: AppColors.tx),
              decoration: InputDecoration(
                isDense: true,
                counterText: '',
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 10),
                hintText: tr('أضف ملاحظة تساعدك تتذكر هالرمز…',
                    'Add a note to remember this code…'),
                hintStyle: TextStyle(color: AppColors.dim),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile {
  final String key;
  final IconData icon;
  final String label;
  final Future<void> Function(Rect? origin) onTap;
  const _Tile({
    required this.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
}

/// الزر الليموني الرئيسي (مثل PrimaryButton بس النص بيتقصّ إذا طويل).
class _MainButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  const _MainButton({required this.label, required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        height: 58,
        padding: EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: onTap == null
              ? AppColors.lime.withValues(alpha: .5)
              : AppColors.lime,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: AppColors.lime.withValues(alpha: .35),
              blurRadius: 28,
              offset: Offset(0, 10),
              spreadRadius: -14,
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: AppColors.onLime),
            SizedBox(width: 10),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.onLime,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// زر مربع بالترويسة يقبل لون أيقونة.
class _HeaderBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  final bool? selected;
  const _HeaderBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.selected,
  });

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.line),
        ),
        child: Icon(icon, size: 20, color: color ?? AppColors.tx),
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
    final when = dayLabel(item.createdAt);
    final dated = RegExp(r'[0-9٠-٩]').hasMatch(when);
    final scanned = item.kind == QrKind.scan;
    final whenText = scanned
        ? (dated
            ? tr('مُسح في $when', 'Scanned on $when')
            : tr('مُسح $when', 'Scanned $when'))
        : (dated
            ? tr('أُنشئ في $when', 'Created on $when')
            : tr('أُنشئ $when', 'Created $when'));
    const ink = AppColors.onLime;
    final codeW = item.isLinear ? 264.0 : 224.0;
    final codeR = item.isLinear ? codeW * 0.05 : codeW * 0.08;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.lime,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: AppColors.lime.withValues(alpha: .4),
            blurRadius: 50,
            offset: Offset(0, 24),
            spreadRadius: -28,
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(22, 20, 22, 0),
            child: Row(
              children: [
                RamzLogo(size: 18, bg: ink, fg: AppColors.lime),
                SizedBox(width: 7),
                Text(tr('رَمز', 'Ramz'),
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700, color: ink)),
                Spacer(),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: ink, width: 1.5),
                  ),
                  child: Text(
                      item.isLinear
                          ? formatLabel(item.format)
                          : item.type.label,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: ink)),
                ),
              ],
            ),
          ),
          SizedBox(height: 18),
          Container(
            width: codeW,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(codeR),
              boxShadow: [
                BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                    spreadRadius: -14),
              ],
            ),
            child: ItemCodeView(item: item),
          ),
          SizedBox(height: 16),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 22),
            child: Text(
              item.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                  color: ink),
            ),
          ),
          SizedBox(height: 2),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 22),
            child: Text(
              item.display,
              textAlign: TextAlign.center,
              textDirection: textDirFor(item.display),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: ink.withValues(alpha: .75)),
            ),
          ),
          SizedBox(height: 18),
          _Perforation(),
          Padding(
            padding: EdgeInsets.fromLTRB(22, 12, 22, 16),
            child: Row(
              children: [
                Icon(Icons.calendar_today_outlined, size: 14, color: ink),
                SizedBox(width: 6),
                Flexible(
                  child: Text(whenText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: ink)),
                ),
                Spacer(),
                Icon(Icons.schedule_rounded, size: 14, color: ink),
                SizedBox(width: 6),
                Text(timeLabel(item.createdAt),
                    style: TextStyle(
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
                decoration:
                    BoxDecoration(color: AppColors.bg, shape: BoxShape.circle),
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
