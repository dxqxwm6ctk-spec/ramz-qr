import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../data/brand_kit.dart';
import '../data/history_store.dart';
import '../data/pro.dart';
import '../data/settings.dart';
import '../data/qr_item.dart';
import '../l10n.dart';
import '../native/capture_guard.dart';
import '../posters/poster_painter.dart';
import '../posters/poster_templates.dart';
import '../theme.dart';
import '../widgets/animated_export_sheet.dart';
import '../widgets/common.dart';
import '../widgets/qr_view.dart';
import 'brand_kit_screen.dart';
import 'design_editor_screen.dart';
import 'paywall_screen.dart';

/// استوديو التصاميم: يحوّل رمز من رموز المستخدم لبوستر أو ملصق أو خلفية.
class PosterStudioScreen extends StatefulWidget {
  const PosterStudioScreen({super.key, this.item});

  /// الرمز المراد تصميمه. إذا null نعرض قائمة رموز المستخدم ليختار.
  final QrItem? item;

  @override
  State<PosterStudioScreen> createState() => _PosterStudioScreenState();
}

class _PosterStudioScreenState extends State<PosterStudioScreen> {
  QrItem? _item;
  PosterCategory _cat = PosterCategory.business;
  PosterTemplate _t = kPosterTemplates.first;
  final Map<String, PosterOptions> _opts = {};

  /// نص كتبه المستخدم بنفسه: ينتقل معه لقوالب الفضول والملصقات.
  String? _customCaption;

  final _caption = TextEditingController();
  final _header = TextEditingController();
  final _footer = TextEditingController();
  final _shop = TextEditingController();
  final _thumbs = ScrollController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    final start = _startTemplate(_item);
    if (start != null) {
      _t = start;
      _cat = start.category;
    }
    _syncFields();
    Pro.instance.addListener(_onPro);
  }

  void _onPro() {
    if (mounted) setState(() {});
  }

  bool get _pro => Pro.instance.isPro;

  /// أول قالب بيناسب نوع الرمز (واي فاي ← لافتة واي فاي، كرت ← كرت شخصي...).
  static PosterTemplate? _startTemplate(QrItem? item) {
    final id = switch (item?.type) {
      QrType.wifi => 'biz_wifi',
      QrType.contact => 'biz_card',
      QrType.links => 'biz_links',
      QrType.social => 'biz_social',
      _ => null,
    };
    if (id == null) return null;
    for (final t in kPosterTemplates) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// قوالب الشخصيات والأفكار كلها برو، إلا القليل المجاني.
  bool _locked(PosterTemplate t) =>
      !_pro &&
      ((t.category.isProCategory && !kFreeTemplateIds.contains(t.id)) ||
          _optsFor(t).palette < 0);

  /// المقفول بس عشان ألوان الهوية (القالب نفسه مجاني).
  bool get _brandOnly =>
      !_pro &&
      _o.palette < 0 &&
      !(_t.category.isProCategory && !kFreeTemplateIds.contains(_t.id));

  /// قبل الحفظ أو المشاركة أو الطباعة: القالب لازم يكون مفتوح.
  Future<bool> _unlocked() async {
    if (!_locked(_t)) return true;
    return requirePro(
        context, _brandOnly ? ProFeature.brand : ProFeature.templates);
  }

  @override
  void dispose() {
    Pro.instance.removeListener(_onPro);
    _caption.dispose();
    _header.dispose();
    _footer.dispose();
    _shop.dispose();
    _thumbs.dispose();
    super.dispose();
  }

  bool _carriesCaption(PosterTemplate t) =>
      t.category == PosterCategory.curiosity ||
      t.category == PosterCategory.ideas ||
      t.category == PosterCategory.sticker ||
      (t.category == PosterCategory.characters &&
          t.scene != PosterScene.charBear);

  PosterOptions _optsFor(PosterTemplate t) {
    final existing = _opts[t.id];
    if (existing != null) return existing;
    var o = PosterOptions.defaultsFor(t, item: _item);
    if (_customCaption != null && _carriesCaption(t)) {
      o = o.copyWith(caption: _customCaption);
    }
    return o;
  }

  PosterOptions get _o => _optsFor(_t);

  void _update(PosterOptions o) => setState(() => _opts[_t.id] = o);

  void _syncFields() {
    final o = _o;
    _caption.text = o.caption;
    _header.text = o.header;
    _footer.text = o.footer;
    _shop.text = o.shopName;
  }

  void _select(PosterTemplate t) {
    if (t.id == _t.id) return;
    setState(() {
      _t = t;
      _opts[t.id] = _optsFor(t);
    });
    _syncFields();
  }

  void _selectCategory(PosterCategory c) {
    if (c == _cat) return;
    setState(() => _cat = c);
    _select(templatesIn(c).first);
    if (_thumbs.hasClients) _thumbs.jumpTo(0);
  }

  void _pickItem(QrItem item) {
    setState(() {
      _item = item;
      _opts.clear();
    });
    _syncFields();
  }

  // ------------------- الحفظ والمشاركة والطباعة -------------------

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } catch (_) {
      if (mounted) showToast(context, tr('صار خطأ، جرّب مرة ثانية', 'Something went wrong, try again'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// المجاني بيطلع بعلامة رَمز. الطباعة العادية بنص الدقة (١٥٠ نقطة)،
  /// وبرو بالدقة الكاملة (٣٠٠ نقطة على A4).
  Future<Uint8List> _png({bool forPrint = false}) => renderPosterPng(
      _t, _item!, _o,
      watermark: !_pro, pixelRatio: forPrint && !_pro ? 0.5 : 1);

  String get _fileName =>
      'ramz_${_t.id}_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';

  Future<void> _save() async {
    if (!await _unlocked()) return;
    await _run(() async {
        final png = await _png();
        if (!await Gal.hasPermission()) {
          final ok = await Gal.requestPermission();
          if (!ok) {
            if (mounted) {
              showToast(context,
                  tr('لازم تسمح بحفظ الصور من الإعدادات', 'Allow saving photos in Settings'));
            }
            return;
          }
        }
        try {
          await Gal.putImageBytes(png, name: _fileName);
          if (mounted) showToast(context, tr('انحفظ التصميم بالصور', 'Saved to Photos'));
        } catch (_) {
          if (mounted) showToast(context, tr('ما قدرنا نحفظ الصورة', "Couldn't save the image"));
        }
      });
  }

  Future<void> _share(Rect? origin) async {
    if (!await _unlocked()) return;
    await _run(() async {
        final png = await _png();
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/$_fileName.png');
        await file.writeAsBytes(png, flush: true);
        await SharePlus.instance.share(ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          sharePositionOrigin: origin,
        ));
      });
  }

  Future<Uint8List> _pdf(Uint8List png) {
    final doc = pw.Document(title: _t.name, creator: 'Ramz');
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      build: (_) => pw.FullPage(
        ignoreMargins: true,
        child: pw.Image(pw.MemoryImage(png),
            fit: pw.BoxFit.cover, dpi: _pro ? 300 : 150),
      ),
    ));
    return doc.save();
  }

  /// الطباعة: اطبع مباشرة، أو (برو) احفظ PDF جاهز للمطبعة.
  Future<void> _print() async {
    if (!await _unlocked()) return;
    if (!mounted) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      backgroundColor: AppColors.s1,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, 14, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.print_outlined, color: AppColors.tx),
                title: Text(tr('اطبع', 'Print'),
                    style: TextStyle(color: AppColors.tx)),
                subtitle: Text(
                    _pro
                        ? tr('جودة عالية، ٣٠٠ نقطة', 'High quality, 300 dpi')
                        : tr('جودة عادية مع علامة رَمز',
                            'Standard quality with the Ramz mark'),
                    style: TextStyle(color: AppColors.mut)),
                onTap: () => Navigator.pop(c, 'print'),
              ),
              ListTile(
                leading:
                    Icon(Icons.picture_as_pdf_outlined, color: AppColors.tx),
                title: Row(children: [
                  Text(tr('ملف PDF للمطبعة', 'PDF for the print shop'),
                      style: TextStyle(color: AppColors.tx)),
                  if (!_pro) ...[SizedBox(width: 8), ProBadge(small: true)],
                ]),
                subtitle: Text(tr('A4 بجودة عالية، ابعته للمطبعة',
                        'High-quality A4, send it to the print shop'),
                    style: TextStyle(color: AppColors.mut)),
                onTap: () => Navigator.pop(c, 'pdf'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'pdf') {
      if (!await requirePro(context, ProFeature.print)) return;
      await _run(() async {
        final png = await _png(forPrint: true);
        await Printing.sharePdf(
            bytes: await _pdf(png), filename: '$_fileName.pdf');
      });
      return;
    }
    await _run(() async {
        final png = await _png(forPrint: true);
        try {
          await Printing.layoutPdf(
            name: _fileName,
            format: PdfPageFormat.a4,
            onLayout: (_) => _pdf(png),
          );
        } catch (_) {
          if (mounted) {
            showToast(context, tr('الطباعة مش متاحة على هذا الجهاز', 'Printing is not available on this device'));
          }
        }
      });
  }

  Future<void> _pickLogo() async {
    try {
      final x = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      final name = await LogoStore.instance.save(bytes);
      await LogoStore.instance.load(name);
      _update(_o.copyWith(logo: () => name, showLogo: true));
    } catch (_) {
      if (mounted) showToast(context, tr('ما قدرنا نفتح الصورة', "Couldn't open the image"));
    }
  }

  // ------------------- الواجهة -------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            _topBar(),
            Expanded(child: _item == null ? _picker() : _studio()),
          ],
        ),
      ),
    );
  }

  Widget _topBar() => Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          children: [
            IconBtn(
              icon: Directionality.of(context) == TextDirection.rtl
                  ? Icons.arrow_forward_rounded
                  : Icons.arrow_back_rounded,
              label: tr('رجوع', 'Back'),
              onTap: () {
                if (_item != null && widget.item == null) {
                  setState(() => _item = null);
                } else {
                  Navigator.of(context).maybePop();
                }
              },
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tr('استوديو التصاميم', 'Design studio'),
                    style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: AppColors.tx),
                  ),
                  if (_item != null)
                    Text(
                      _item!.title.isEmpty ? _item!.display : _item!.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: AppColors.mut),
                    ),
                ],
              ),
            ),
            if (_busy)
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                    strokeWidth: 2.4, color: AppColors.accent),
              )
            else if (_item != null)
              IconBtn(
                icon: Icons.draw_outlined,
                label: tr('تصميم من الصفر', 'Design from scratch'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => DesignEditorScreen(item: _item))),
              ),
          ],
        ),
      );

  // ---------- اختيار الرمز ----------

  Widget _picker() => ListenableBuilder(
        listenable: HistoryStore.instance,
        builder: (context, _) {
          final items = [...HistoryStore.instance.items]
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          if (items.isEmpty) return _emptyState();
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(4, 4, 4, 12),
                child: SectionLabel(tr('اختر الرمز اللي بدك تصمّمه',
                    'Pick the code you want to design')),
              ),
              for (final item in items) _pickTile(item),
            ],
          );
        },
      );

  Widget _pickTile(QrItem item) => Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: Tap(
          onTap: () => _pickItem(item),
          semanticLabel: item.title,
          child: Container(
            padding: EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.s1,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: FittedBox(
                      child: SizedBox(
                          width: 120, child: ItemCodeView(item: item)),
                    ),
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title.isEmpty ? item.type.label : item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.tx),
                      ),
                      SizedBox(height: 2),
                      Text(
                        item.display,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: textDirFor(item.display),
                        style: TextStyle(fontSize: 12.5, color: AppColors.mut),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.auto_awesome_rounded, color: AppColors.accent, size: 20),
              ],
            ),
          ),
        ),
      );

  Widget _emptyState() => Center(
        child: Padding(
          padding: EdgeInsets.all(32),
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
                child: Icon(Icons.qr_code_2_rounded,
                    size: 38, color: AppColors.accent),
              ),
              SizedBox(height: 18),
              Text(
                tr('ما عندك رموز لسا', 'No codes yet'),
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.tx),
              ),
              SizedBox(height: 8),
              Text(
                tr('أنشئ رمز أو امسح واحد أول، وبعدين ارجع هون وصمّم منه بوستر أو ملصق.',
                    'Create or scan a code first, then come back here to turn it into a poster or sticker.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: AppColors.mut, height: 1.5),
              ),
            ],
          ),
        ),
      );

  // ---------- الاستوديو ----------

  Widget _studio() => LayoutBuilder(builder: (context, c) {
        final previewH = (c.maxHeight * 0.4).clamp(200.0, 520.0);
        return Column(
          children: [
            SizedBox(
                height: previewH,
                child: ProCaptureGuard(
                    active: _locked(_t),
                    feature: ProFeature.templates,
                    child: _preview())),
            SizedBox(height: 10),
            Expanded(
              child: ListView(
                padding: EdgeInsets.only(bottom: 16),
                children: [
                  _categoryChips(),
                  SizedBox(height: 12),
                  _thumbStrip(),
                  SizedBox(height: 14),
                  _editor(),
                ],
              ),
            ),
            _actions(),
          ],
        );
      });

  Widget _posterPaint(PosterTemplate t, PosterOptions o,
          {bool watermark = false, bool guard = false}) =>
      ListenableBuilder(
        listenable: LogoStore.instance,
        builder: (context, _) => CustomPaint(
          painter: PosterPainter(
            template: t,
            item: _item!,
            options: o,
            logo: t.supportsLogo && o.showLogo
                ? LogoStore.instance.image(o.logo)
                : null,
            codeLogo: LogoStore.instance.image(_item!.style.logoFile),
            watermark: watermark,
            guard: guard,
          ),
        ),
      );

  Widget _preview() {
    final o = _o;
    final transparent = _t.paletteAt(o.palette).transparent;
    return LayoutBuilder(builder: (context, c) {
      final aspect = o.size.aspect;
      var h = c.maxHeight - 8;
      var w = h / aspect;
      if (w > c.maxWidth - 40) {
        w = c.maxWidth - 40;
        h = w * aspect;
      }
      return Center(
        child: Semantics(
          image: true,
          label: '${_t.name}: ${o.caption}',
          child: AnimatedContainer(
            duration: Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: w,
            height: h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: AppSettings.instance.isDark ? .45 : .16),
                  blurRadius: 30,
                  offset: Offset(0, 14),
                  spreadRadius: -10,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (transparent) CustomPaint(painter: _Checker()),
                  RepaintBoundary(
                      child: _posterPaint(_t, o,
                          watermark: !_pro, guard: _locked(_t))),
                  if (_locked(_t))
                    PositionedDirectional(
                        top: 10, end: 10, child: ProBadge()),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _categoryChips() => SizedBox(
        height: 42,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: 16),
          itemCount: PosterCategory.values.length,
          separatorBuilder: (_, __) => SizedBox(width: 8),
          itemBuilder: (_, i) {
            final c = PosterCategory.values[i];
            final on = c == _cat;
            return Tap(
              onTap: () => _selectCategory(c),
              semanticLabel: c.label,
              selected: on,
              child: AnimatedContainer(
                duration: Duration(milliseconds: 180),
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: on ? AppColors.lime : AppColors.s1,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: on ? AppColors.lime : AppColors.line),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(c.icon,
                      size: 16, color: on ? AppColors.onLime : AppColors.mut),
                  SizedBox(width: 6),
                  Text(
                    c.label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                      color: on ? AppColors.onLime : AppColors.tx2,
                    ),
                  ),
                ]),
              ),
            );
          },
        ),
      );

  Widget _thumbStrip() {
    final list = templatesIn(_cat);
    const thumbH = 104.0;
    return SizedBox(
      height: thumbH + 26,
      child: ListView.separated(
        controller: _thumbs,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 16),
        itemCount: list.length,
        separatorBuilder: (_, __) => SizedBox(width: 10),
        itemBuilder: (context, i) {
          final t = list[i];
          final o = _optsFor(t);
          final sel = t.id == _t.id;
          final w = thumbH / o.size.aspect;
          return Tap(
            onTap: () => _select(t),
            semanticLabel: t.name,
            selected: sel,
            child: Column(
              children: [
                AnimatedContainer(
                  duration: Duration(milliseconds: 160),
                  width: w + 6,
                  height: thumbH + 6,
                  padding: EdgeInsets.all(sel ? 2.5 : 1),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: sel ? AppColors.lime : AppColors.line,
                        width: sel ? 2.5 : 1),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Stack(fit: StackFit.expand, children: [
                      if (t.paletteAt(o.palette).transparent)
                        CustomPaint(painter: _Checker(cell: 6)),
                      RepaintBoundary(child: _posterPaint(t, o)),
                      if (_locked(t))
                        PositionedDirectional(
                            top: 5, end: 5, child: ProBadge(small: true)),
                    ]),
                  ),
                ),
                SizedBox(height: 4),
                SizedBox(
                  width: w + 22,
                  child: Text(
                    t.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: sel ? FontWeight.w600 : FontWeight.w400,
                        color: sel ? AppColors.tx : AppColors.mut),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _panel({required String title, required Widget child, Widget? trailing}) =>
      Container(
        margin: EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: EdgeInsets.fromLTRB(14, 12, 14, 14),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(child: SectionLabel(title)),
              if (trailing != null) trailing,
            ]),
            SizedBox(height: 10),
            child,
          ],
        ),
      );

  Widget _field(TextEditingController c, String hint, ValueChanged<String> onChanged,
          {int maxLines = 1, bool hand = false}) =>
      TextField(
        controller: c,
        onChanged: onChanged,
        minLines: 1,
        maxLines: maxLines,
        textCapitalization: TextCapitalization.sentences,
        style: TextStyle(
          color: AppColors.tx,
          fontSize: hand ? 17 : 15,
          fontFamily: hand ? kHandFont : null,
          height: 1.4,
        ),
        decoration: fieldDecoration(hint: hint),
      );

  /// قوالب بتعرض "السطر الأخير" كبطاقات تفاصيل.
  static bool _chipFooter(PosterTemplate t) =>
      t.scene == PosterScene.bizChips || t.scene == PosterScene.bizListing;

  Widget _editor() {
    final o = _o;
    final t = _t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _panel(
          title: tr('النص', 'Caption'),
          trailing: _ResetButton(onTap: () {
            _customCaption = null;
            _update(PosterOptions.defaultsFor(t, item: _item).copyWith(
                palette: o.palette, size: o.size, logo: () => o.logo, showLogo: o.showLogo));
            _syncFields();
          }),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(_caption, tr('اكتب جملة تشد الانتباه', 'Write a catchy line'), (v) {
                if (_carriesCaption(t)) _customCaption = v;
                _update(o.copyWith(caption: v));
              }, maxLines: 3, hand: true),
              SizedBox(height: 10),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final p in captionPresetsFor(t))
                      Padding(
                        padding: EdgeInsetsDirectional.only(end: 6),
                        child: _Chip(
                          label: p,
                          small: true,
                          selected: _caption.text == p,
                          onTap: () {
                            _caption.text = p;
                            if (_carriesCaption(t)) _customCaption = p;
                            _update(_o.copyWith(caption: p));
                          },
                        ),
                      ),
                  ],
                ),
              ),
              if (t.hasHeader || t.category.isBusiness) ...[
                SizedBox(height: 12),
                _label(tr('العنوان', 'Title')),
                _field(_header, t.defaultHeader.isEmpty ? tr('اختياري', 'Optional') : t.defaultHeader,
                    (v) => _update(_o.copyWith(header: v))),
              ],
              if (t.hasShopName) ...[
                SizedBox(height: 12),
                _label(t.id == 'print_wifi'
                    ? tr('اسم الشبكة أو المكان', 'Network or place name')
                    : t.shopAr.isNotEmpty
                        ? tr('النص الكبير', 'Main text')
                        : tr('اسم المحل أو الحساب', 'Shop or account name')),
                _field(
                    _shop,
                    t.shopAr.isNotEmpty
                        ? tr(t.shopAr, t.shopEn)
                        : tr('مثلًا: مقهى الحارة', 'e.g. Corner Café'),
                    (v) => _update(_o.copyWith(shopName: v))),
              ],
              if (t.hasFooter || t.category.isBusiness) ...[
                SizedBox(height: 12),
                _label(_chipFooter(t)
                    ? tr('التفاصيل (كل سطر بطاقة لحاله)', 'Details (one per line)')
                    : tr('السطر الأخير', 'Footer')),
                _field(
                    _footer,
                    t.defaultFooter.isEmpty ? tr('اختياري', 'Optional') : t.defaultFooter,
                    (v) => _update(_o.copyWith(footer: v)),
                    maxLines: t.defaultFooter.contains('\n') || _chipFooter(t) ? 4 : 1),
              ],
            ],
          ),
        ),
        _panel(
          title: tr('الألوان', 'Colours'),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (t.supportsBrand)
                ListenableBuilder(
                  listenable: BrandKit.instance,
                  builder: (context, _) => _BrandSwatch(
                    selected: o.palette < 0,
                    onTap: () async {
                      if (!BrandKit.instance.isSet) {
                        await Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const BrandKitScreen()));
                        if (!mounted || !BrandKit.instance.isSet) return;
                      }
                      final b = BrandKit.instance;
                      var next = _o.copyWith(palette: kBrandPalette);
                      if (t.supportsLogo && b.logo != null) {
                        next = next.copyWith(logo: () => b.logo, showLogo: true);
                      }
                      if (t.hasShopName && t.shopAr.isEmpty && b.name.trim().isNotEmpty) {
                        next = next.copyWith(shopName: b.name.trim());
                        _shop.text = b.name.trim();
                      }
                      _update(next);
                    },
                  ),
                ),
              for (final (i, p) in t.palettes.indexed)
                _Swatch(
                  palette: p,
                  selected: i == o.palette,
                  onTap: () => _update(_o.copyWith(palette: i)),
                ),
            ],
          ),
        ),
        if (t.sizes.length > 1)
          _panel(
            title: tr('المقاس', 'Size'),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in t.sizes)
                  _Chip(
                    label: '${s.longLabel}  ${s.label}',
                    selected: s == o.size,
                    onTap: () => _update(_o.copyWith(size: s)),
                  ),
              ],
            ),
          ),
        if (t.supportsLogo) _logoPanel(o),
      ],
    );
  }

  Widget _label(String s) => Padding(
        padding: EdgeInsets.only(bottom: 6),
        child: Text(s, style: TextStyle(fontSize: 12.5, color: AppColors.mut)),
      );

  Widget _logoPanel(PosterOptions o) {
    final has = o.logo != null;
    return _panel(
      title: tr('شعارك', 'Your logo'),
      trailing: has
          ? Switch(
              value: o.showLogo,
              onChanged: (v) => _update(_o.copyWith(showLogo: v)),
            )
          : null,
      child: Row(
        children: [
          ListenableBuilder(
            listenable: LogoStore.instance,
            builder: (context, _) {
              final img = LogoStore.instance.image(o.logo);
              return Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.s2,
                  border: Border.all(color: AppColors.line2),
                ),
                clipBehavior: Clip.antiAlias,
                child: img == null
                    ? Icon(Icons.add_photo_alternate_outlined, color: AppColors.mut)
                    : RawImage(image: img, fit: BoxFit.cover),
              );
            },
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              has
                  ? tr('الشعار بيطلع فوق العنوان', 'The logo shows above the title')
                  : tr('ضيف شعار محلك (اختياري)', 'Add your shop logo (optional)'),
              style: TextStyle(fontSize: 13.5, color: AppColors.tx2, height: 1.4),
            ),
          ),
          SizedBox(width: 8),
          _SmallButton(
            label: has ? tr('تغيير', 'Change') : tr('اختيار صورة', 'Pick image'),
            icon: Icons.image_outlined,
            onTap: _pickLogo,
          ),
        ],
      ),
    );
  }

  Widget _actions() {
    final canPrint = _o.size == PosterSize.a4;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: AppColors.bg,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (!_pro)
          Tap(
            onTap: () => showPaywall(context,
                feature: _locked(_t)
                    ? (_brandOnly ? ProFeature.brand : ProFeature.templates)
                    : ProFeature.watermark),
            semanticLabel: tr('رَمز برو', 'Ramz Pro'),
            child: Container(
              margin: EdgeInsets.only(bottom: 10),
              padding: EdgeInsets.symmetric(
                  horizontal: _locked(_t) ? 12 : 0, vertical: _locked(_t) ? 9 : 0),
              decoration: _locked(_t)
                  ? BoxDecoration(
                      color: AppColors.lime.withValues(alpha: .10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: AppColors.lime.withValues(alpha: .55)),
                    )
                  : null,
              child: Row(children: [
                ProBadge(small: true),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _locked(_t)
                        ? tr('عم تجرّبه على رمزك. افتحه لما يعجبك',
                            "You're trying it on your code. Unlock it when you love it")
                        : tr('مع برو بتحفظ بدون علامة رَمز',
                            'With Pro you save without the Ramz mark'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12.5,
                        color: _locked(_t) ? AppColors.tx : AppColors.mut),
                  ),
                ),
                Icon(isEn ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
                    size: 18, color: AppColors.mut),
              ]),
            ),
          ),
        Row(
        children: [
          Expanded(
            flex: 3,
            child: _ActionButton(
              label: _locked(_t)
                  ? tr('افتحه واحفظه', 'Unlock')
                  : tr('حفظ بالصور', 'Save to Photos'),
              icon: _locked(_t) ? Icons.lock_open_rounded : Icons.download_rounded,
              primary: true,
              onTap: _busy ? null : _save,
            ),
          ),
          SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: Builder(
              builder: (ctx) => _ActionButton(
                label: tr('مشاركة', 'Share'),
                icon: Icons.ios_share_rounded,
                onTap: _busy
                    ? null
                    : () {
                        final box = ctx.findRenderObject() as RenderBox?;
                        _share(box == null
                            ? null
                            : box.localToGlobal(Offset.zero) & box.size);
                      },
              ),
            ),
          ),
          if (canPrint) ...[
            SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: _ActionButton(
                label: tr('طباعة', 'Print'),
                icon: Icons.print_outlined,
                onTap: _busy ? null : _print,
              ),
            ),
          ],
        ],
      ),
        SizedBox(height: 8),
        _AnimateLink(
          pro: _pro,
          onTap: _busy || _item == null
              ? null
              : () => showAnimatedExportSheet(context,
                  png: _png, fileName: '${_fileName}_story'),
        ),
      ]),
    );
  }
}

// ======================= عناصر صغيرة =======================

/// "متحرك للستوري" تحت أزرار الحفظ.
class _AnimateLink extends StatelessWidget {
  const _AnimateLink({required this.pro, required this.onTap});
  final bool pro;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = tr('متحرك للستوري (فيديو أو GIF)', 'Animated for stories (video or GIF)');
    return Tap(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        height: 40,
        padding: EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(children: [
          Icon(Icons.movie_filter_outlined, size: 19, color: AppColors.accent),
          SizedBox(width: 8),
          Expanded(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.tx)),
          ),
          if (!pro) ProBadge(small: true),
        ]),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.small = false,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool small;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        semanticLabel: label,
        selected: selected,
        child: AnimatedContainer(
          duration: Duration(milliseconds: 160),
          padding: EdgeInsets.symmetric(horizontal: small ? 12 : 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.lime : AppColors.s1,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? AppColors.lime : AppColors.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                textDirection: textDirFor(label),
                style: TextStyle(
                  fontSize: small ? 13 : 14,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? AppColors.onLime : AppColors.tx2,
                ),
              ),
            ],
          ),
        ),
      );
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.palette, required this.selected, required this.onTap});
  final PosterPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        semanticLabel: palette.id,
        selected: selected,
        child: AnimatedContainer(
          duration: Duration(milliseconds: 160),
          width: 46,
          height: 46,
          padding: EdgeInsets.all(selected ? 3 : 0),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
                color: selected ? AppColors.lime : AppColors.line2,
                width: selected ? 2.5 : 1),
          ),
          child: ClipOval(
            child: CustomPaint(painter: _SwatchPainter(palette)),
          ),
        ),
      );
}

/// "هويتي": ألوان العلامة المحفوظة.
class _BrandSwatch extends StatelessWidget {
  const _BrandSwatch({required this.selected, required this.onTap});
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = BrandKit.instance;
    return Tap(
      onTap: onTap,
      semanticLabel: tr('ألوان هويتي', 'My brand colours'),
      selected: selected,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedContainer(
          duration: Duration(milliseconds: 160),
          width: 46,
          height: 46,
          padding: EdgeInsets.all(selected ? 3 : 0),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
                color: selected ? AppColors.lime : AppColors.line2,
                width: selected ? 2.5 : 1),
          ),
          child: ClipOval(
            child: b.isSet
                ? CustomPaint(painter: _SwatchPainter(b.palette))
                : Container(
                    color: AppColors.s2,
                    child: Icon(Icons.add_rounded, color: AppColors.mut, size: 20)),
          ),
        ),
      ]),
    );
  }
}

class _SwatchPainter extends CustomPainter {
  _SwatchPainter(this.p);
  final PosterPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    if (p.transparent) {
      _Checker(cell: size.width / 5).paint(canvas, size);
    } else {
      canvas.drawRect(r, Paint()..color = p.bg);
    }
    final path = Path()
      ..moveTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = p.accent);
    canvas.drawCircle(r.center, size.width * 0.16, Paint()..color = p.accent2);
  }

  @override
  bool shouldRepaint(_SwatchPainter o) => o.p != p;
}

/// مربعات رمادية تدل على الخلفية الشفافة.
class _Checker extends CustomPainter {
  _Checker({this.cell = 12});
  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFF2F2F2));
    final p = Paint()..color = const Color(0xFFDADADA);
    for (var y = 0; y * cell < size.height; y++) {
      for (var x = y.isEven ? 0 : 1; x * cell < size.width; x += 2) {
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), p);
      }
    }
  }

  @override
  bool shouldRepaint(_Checker o) => o.cell != cell;
}

class _ResetButton extends StatelessWidget {
  const _ResetButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        semanticLabel: tr('النص الأصلي', 'Reset text'),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.restart_alt_rounded, size: 16, color: AppColors.accent),
            SizedBox(width: 4),
            Text(tr('النص الأصلي', 'Reset'),
                style: TextStyle(fontSize: 12.5, color: AppColors.accent)),
          ]),
        ),
      );
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        semanticLabel: label,
        child: Container(
          height: 40,
          padding: EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.s2,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.line2),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 18, color: AppColors.tx),
            SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.tx)),
          ]),
        ),
      );
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? AppColors.onLime : AppColors.tx;
    return Tap(
      onTap: onTap,
      semanticLabel: label,
      child: AnimatedOpacity(
        duration: Duration(milliseconds: 150),
        opacity: onTap == null ? 0.55 : 1,
        child: Container(
          height: 54,
          padding: EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: primary ? AppColors.lime : AppColors.s1,
            borderRadius: BorderRadius.circular(18),
            border: primary ? null : Border.all(color: AppColors.line2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: fg),
              SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 14.5, fontWeight: FontWeight.w600, color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
