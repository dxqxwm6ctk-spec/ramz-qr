import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../data/price_labels.dart';
import '../data/pro.dart';
import '../l10n.dart';
import '../native/capture_guard.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/event_kit.dart';
import '../widgets/qr_view.dart';
import 'paywall_screen.dart';

/// ملصقات الأسعار: اسم المنتج وسعره وباركود حقيقي (EAN-13 أو Code128)
/// على ورق ملصقات A4. المجاني بيشوف الورقة كاملة بالمعاينة، والطباعة
/// و PDF من برو.
class PriceLabelsScreen extends StatefulWidget {
  const PriceLabelsScreen({super.key});

  @override
  State<PriceLabelsScreen> createState() => _PriceLabelsScreenState();
}

class _PriceLabelsScreenState extends State<PriceLabelsScreen> {
  final _store = PriceLabelStore.instance;
  final _currency = TextEditingController();
  int _skip = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Pro.instance.addListener(_onPro);
    unawaited(_store.ensureLoaded().then((_) {
      if (!mounted) return;
      _currency.text =
          _store.currency.isEmpty ? defaultCurrency() : _store.currency;
      setState(() {});
    }));
  }

  void _onPro() => setState(() {});

  @override
  void dispose() {
    Pro.instance.removeListener(_onPro);
    _currency.dispose();
    super.dispose();
  }

  String get _cur => _currency.text.trim();

  Future<void> _edit([PriceProduct? p]) async {
    final r = await showModalBottomSheet<PriceProduct>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProductSheet(product: p),
    );
    if (r != null) await _store.upsert(r);
  }

  Future<void> _output(BuildContext btn, {required bool print}) async {
    if (_store.labelCount == 0) {
      showToast(context, tr('ضيف منتج أول', 'Add a product first'));
      return;
    }
    final origin = originOf(btn);
    if (!await requirePro(context, ProFeature.labels) || !mounted) return;
    setState(() => _busy = true);
    try {
      final pdf = await buildPriceLabelsPdf(_store.products,
          sheet: _store.sheet, currency: _cur, skip: _skip);
      if (!mounted) return;
      final name = tr('ملصقات-أسعار', 'price-labels');
      if (print) {
        await printPdf(context, pdf, name);
      } else {
        await sharePdf(context, pdf, '$name.pdf', origin: origin);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _sheetLabel(LabelSheet s) =>
      tr('${arDigits('${s.perPage}')} ملصق', '${s.perPage} labels');

  String _sheetSize(LabelSheet s) =>
      '${_mmText(s.w)}×${_mmText(s.h)} ${tr('مم', 'mm')} · ${s.avery}';

  @override
  Widget build(BuildContext context) {
    final pro = Pro.instance.isPro;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _store,
          builder: (context, _) {
            final list = _store.products;
            final count = _store.labelCount;
            final pages = count == 0
                ? 0
                : ((count + _skip) + _store.sheet.perPage - 1) ~/
                    _store.sheet.perPage;
            return Column(children: [
              ScreenHeader(
                title: tr('ملصقات الأسعار', 'Price labels'),
                subtitle: tr('باركود حقيقي، اسم وسعر، على ورق A4',
                    'Real barcodes, name and price, on A4 sheets'),
                busy: _busy,
                trailing: [if (!pro) const ProBadge()],
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.only(bottom: 24),
                  children: [
                    Panel(
                      title: tr('المنتجات', 'Products'),
                      trailing: Tap(
                        onTap: _edit,
                        semanticLabel: tr('أضف منتج', 'Add a product'),
                        child: Icon(Icons.add_circle_rounded,
                            color: AppColors.accent, size: 28),
                      ),
                      child: list.isEmpty
                          ? EmptyState(
                              icon: Icons.sell_outlined,
                              title: tr('ضيف أول منتج', 'Add your first product'),
                              body: tr(
                                  'اكتب الاسم والسعر، وامسح باركود المنتج أو خلّي رَمز يعطيك رقم للمحل.',
                                  'Type the name and price, then scan the product barcode or let Ramz make a shop number.'),
                              action: PrimaryButton(
                                label: tr('أضف منتج', 'Add a product'),
                                icon: Icons.add_rounded,
                                iconFirst: true,
                                onTap: _edit,
                              ),
                            )
                          : Column(children: [
                              for (final p in list)
                                _ProductRow(
                                  product: p,
                                  currency: _cur,
                                  onTap: () => _edit(p),
                                  onCopies: (n) {
                                    p.copies = n;
                                    unawaited(_store.upsert(p));
                                  },
                                ),
                            ]),
                    ),
                    Panel(
                      title: tr('ورق الملصقات', 'Label sheet'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            for (final s in LabelSheet.values)
                              PickChip(
                                label: _sheetLabel(s),
                                selected: _store.sheet == s,
                                onTap: () {
                                  if (_skip >= s.perPage) _skip = 0;
                                  unawaited(_store.setSheet(s));
                                },
                              ),
                          ]),
                          SizedBox(height: 8),
                          Text(_sheetSize(_store.sheet),
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                  color: AppColors.mut, fontSize: 12.5)),
                          SizedBox(height: 14),
                          Row(children: [
                            Expanded(
                              child: Text(tr('العملة', 'Currency'),
                                  style: TextStyle(
                                      color: AppColors.tx, fontSize: 14.5)),
                            ),
                            SizedBox(
                              width: 120,
                              child: TextField(
                                controller: _currency,
                                textAlign: TextAlign.center,
                                maxLength: 8,
                                style: TextStyle(color: AppColors.tx),
                                decoration: fieldDecoration().copyWith(
                                    counterText: '', isDense: true),
                                onChanged: (v) {
                                  setState(() {});
                                  unawaited(_store.setCurrency(v));
                                },
                              ),
                            ),
                          ]),
                          SizedBox(height: 10),
                          Row(children: [
                            Expanded(
                              child: Text(
                                  tr('ملصقات مستعملة بأول ورقة',
                                      'Labels already used on the first sheet'),
                                  style: TextStyle(
                                      color: AppColors.tx, fontSize: 14.5)),
                            ),
                            _Stepper(
                              value: _skip,
                              min: 0,
                              max: _store.sheet.perPage - 1,
                              onChanged: (v) => setState(() => _skip = v),
                            ),
                          ]),
                        ],
                      ),
                    ),
                    Panel(
                      title: tr('المعاينة', 'Preview'),
                      trailing: Text(
                          count == 0
                              ? ''
                              : tr(
                                  '${arDigits('$count')} ملصق · ${arDigits('$pages')} ${pages == 1 ? 'ورقة' : 'ورقات'}',
                                  '$count labels · $pages ${pages == 1 ? 'sheet' : 'sheets'}'),
                          style: TextStyle(
                              color: AppColors.mut, fontSize: 12.5)),
                      child: Column(children: [
                        ProCaptureGuard(
                          active: !pro,
                          feature: ProFeature.labels,
                          child: Center(
                            child: SizedBox(
                              width: 260,
                              child: LabelSheetPreview(
                                products: list,
                                sheet: _store.sheet,
                                currency: _cur,
                                skip: _skip,
                                watermark: !pro,
                              ),
                            ),
                          ),
                        ),
                        if (!pro) ...[
                          SizedBox(height: 10),
                          Text(
                              tr('هاي ورقتك الحقيقية. الطباعة وملف PDF بدون علامة من برو.',
                                  'This is your real sheet. Printing and the PDF without the mark are part of Pro.'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: AppColors.mut,
                                  fontSize: 12.5,
                                  height: 1.5)),
                        ],
                      ]),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Row(children: [
                        Expanded(
                          child: Builder(
                            builder: (b) => PrimaryButton(
                              label: tr('اطبع', 'Print'),
                              icon: Icons.print_rounded,
                              iconFirst: true,
                              onTap: _busy ? null : () => _output(b, print: true),
                            ),
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Builder(
                            builder: (b) => SecondaryButton(
                              label: tr('شارك PDF', 'Share PDF'),
                              icon: Icons.picture_as_pdf_outlined,
                              onTap:
                                  _busy ? null : () => _output(b, print: false),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ],
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

String _mmText(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

class _ProductRow extends StatelessWidget {
  const _ProductRow({
    required this.product,
    required this.currency,
    required this.onTap,
    required this.onCopies,
  });
  final PriceProduct product;
  final String currency;
  final VoidCallback onTap;
  final ValueChanged<int> onCopies;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return Tap(
      onTap: onTap,
      semanticLabel: p.name,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Container(
            width: 70,
            height: 42,
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(6)),
            child: p.codeValid
                ? CustomPaint(
                    painter: _BarcodePaint(
                        p.type == LabelCode.ean13 ? 'ean13' : 'code128', p.code))
                : Icon(Icons.error_outline_rounded, color: AppColors.mut),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name.isEmpty ? tr('بدون اسم', 'No name') : p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppColors.tx,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
                Text(
                    [
                      if (p.price.isNotEmpty) '${p.price} $currency'.trim(),
                      p.code,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.mut, fontSize: 12.5)),
              ],
            ),
          ),
          _Stepper(value: p.copies, min: 1, max: 999, onChanged: onCopies),
        ]),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper(
      {required this.value,
      required this.min,
      required this.max,
      required this.onChanged});
  final int value, min, max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData i, String label, int to) => Tap(
          onTap: to < min || to > max ? null : () => onChanged(to),
          semanticLabel: label,
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
                color: AppColors.s2, borderRadius: BorderRadius.circular(10)),
            child: Icon(i,
                size: 18,
                color: to < min || to > max ? AppColors.dim : AppColors.tx),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      btn(Icons.remove_rounded, tr('أقل', 'Less'), value - 1),
      SizedBox(
        width: 36,
        child: Text(arDigits('$value'),
            textAlign: TextAlign.center,
            style: TextStyle(
                color: AppColors.tx,
                fontSize: 15,
                fontWeight: FontWeight.w700)),
      ),
      btn(Icons.add_rounded, tr('أكثر', 'More'), value + 1),
    ]);
  }
}

class _BarcodePaint extends CustomPainter {
  _BarcodePaint(this.format, this.data);
  final String format, data;
  @override
  void paint(Canvas canvas, Size size) =>
      paintBarcode(canvas, size, format, data);
  @override
  bool shouldRepaint(_BarcodePaint o) => o.format != format || o.data != data;
}

/// معاينة أول ورقة A4 بنفس أماكن الملصقات بالـ PDF.
class LabelSheetPreview extends StatelessWidget {
  const LabelSheetPreview({
    super.key,
    required this.products,
    required this.sheet,
    required this.currency,
    this.skip = 0,
    this.watermark = false,
  });
  final List<PriceProduct> products;
  final LabelSheet sheet;
  final String currency;
  final int skip;
  final bool watermark;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 210 / 297,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(4),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 10)
          ],
        ),
        child: CustomPaint(
          painter: _SheetPainter(
              expandCopies(products.where((p) => p.codeValid).toList()),
              sheet,
              currency,
              skip,
              watermark),
        ),
      ),
    );
  }
}

class _SheetPainter extends CustomPainter {
  _SheetPainter(this.labels, this.sheet, this.currency, this.skip, this.watermark);
  final List<PriceProduct> labels;
  final LabelSheet sheet;
  final String currency;
  final int skip;
  final bool watermark;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 210; // بكسل لكل مم
    final line = Paint()
      ..color = const Color(0xFFDADDE2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    final used = Paint()..color = const Color(0xFFF0F1F3);
    for (var i = 0; i < sheet.perPage; i++) {
      final s = slotOf(sheet, i);
      final r = Rect.fromLTWH(s.x * k, s.y * k, sheet.w * k, sheet.h * k);
      final rr = RRect.fromRectAndRadius(r, Radius.circular(2 * k));
      if (i < skip) {
        canvas.drawRRect(rr, used);
        continue;
      }
      canvas.drawRRect(rr, line);
      final idx = i - skip;
      if (idx < labels.length) paintPriceLabel(canvas, r, labels[idx], currency, sheet.small);
    }
    if (watermark) paintProTiles(canvas, size);
  }

  @override
  bool shouldRepaint(_SheetPainter o) => true;
}

/// يرسم ملصق واحد بمستطيل (نفس ترتيب الـ PDF: الاسم، السعر، الباركود).
void paintPriceLabel(
    Canvas canvas, Rect r, PriceProduct p, String currency, bool small) {
  final pad = r.height * (small ? 0.07 : 0.06);
  var y = r.top + pad;
  final w = r.width - pad * 2;
  TextPainter text(String s, double size, int lines) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(
              color: Colors.black,
              fontSize: size,
              fontWeight: FontWeight.w700,
              height: 1.15)),
      textAlign: TextAlign.center,
      textDirection: textDirFor(s),
      maxLines: lines,
      ellipsis: '…',
    )..layout(maxWidth: w);
    return tp;
  }

  if (p.name.isNotEmpty) {
    final t = text(p.name, r.height * (small ? 0.13 : 0.1), small ? 1 : 2);
    t.paint(canvas, Offset(r.left + pad + (w - t.width) / 2, y));
    y += t.height;
  }
  if (p.price.isNotEmpty) {
    final t = text('${p.price} $currency'.trim(), r.height * (small ? 0.2 : 0.17), 1);
    t.paint(canvas, Offset(r.left + pad + (w - t.width) / 2, y));
    y += t.height;
  }
  final bh = r.bottom - pad - y;
  if (bh > 4) {
    canvas.save();
    canvas.translate(r.left + pad, y);
    paintBarcode(canvas, Size(w, bh),
        p.type == LabelCode.ean13 ? 'ean13' : 'code128', p.code);
    canvas.restore();
  }
}

// ───────────────────────── إضافة منتج ─────────────────────────

class ProductSheet extends StatefulWidget {
  const ProductSheet({super.key, this.product});
  final PriceProduct? product;

  @override
  State<ProductSheet> createState() => _ProductSheetState();
}

class _ProductSheetState extends State<ProductSheet> {
  late final _name = TextEditingController(text: widget.product?.name ?? '');
  late final _price = TextEditingController(text: widget.product?.price ?? '');
  late final _code = TextEditingController(text: widget.product?.code ?? '');
  late LabelCode _type = widget.product?.type ?? LabelCode.ean13;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _code.dispose();
    super.dispose();
  }

  /// الكود الجاهز للحفظ (أو null مع رسالة).
  (String?, String, bool) _status() {
    final raw = _code.text.trim();
    if (raw.isEmpty) {
      return (null, tr('اكتب رقم الباركود أو امسحه', 'Type or scan the barcode'), false);
    }
    if (_type == LabelCode.code128) {
      return code128Ok(raw)
          ? (raw, tr('Code128 جاهز', 'Code128 ready'), true)
          : (
              null,
              tr('Code128 بياخذ حروف وأرقام إنجليزية بس (لحد ٤٠)',
                  'Code128 takes English letters and digits only (up to 40)'),
              false
            );
    }
    final r = checkEan13(raw);
    return switch (r.check) {
      EanCheck.ok => (r.code, tr('رقم EAN-13 صحيح', 'Valid EAN-13'), true),
      EanCheck.completed => (
          r.code,
          tr('كمّلنا آخر رقم: ${r.code}', 'We added the check digit: ${r.code}'),
          true
        ),
      EanCheck.badCheck => (
          null,
          tr('آخر رقم غلط، المفروض يكون ${r.expected}',
              'The last digit is wrong, it should be ${r.expected}'),
          false
        ),
      EanCheck.wrongLength => (
          null,
          tr('EAN-13 لازم ١٢ أو ١٣ رقم', 'EAN-13 needs 12 or 13 digits'),
          false
        ),
      EanCheck.notDigits => (
          null,
          tr('EAN-13 أرقام بس. للحروف اختار Code128',
              'EAN-13 is digits only. Use Code128 for letters'),
          false
        ),
    };
  }

  Future<void> _scan() async {
    final r = await Navigator.of(context, rootNavigator: true).push<(String, String)>(
        MaterialPageRoute(builder: (_) => const ScanOnceScreen()));
    if (r == null || !mounted) return;
    var code = r.$1;
    // UPC-A (أمريكي) هو نفسه EAN-13 بصفر بالأول.
    if (r.$2 == 'upcA' && RegExp(r'^\d{12}$').hasMatch(code)) code = '0$code';
    setState(() {
      _code.text = code;
      _type = checkEan13(code).check == EanCheck.ok
          ? LabelCode.ean13
          : LabelCode.code128;
    });
  }

  void _auto() {
    setState(() {
      _type = LabelCode.ean13;
      _code.text = PriceLabelStore.instance.nextInternalCode();
    });
  }

  void _save() {
    final (code, _, ok) = _status();
    if (!ok || code == null) return;
    final p = widget.product ?? PriceProduct();
    p
      ..name = _name.text.trim()
      ..price = cleanPrice(_price.text)
      ..type = _type
      ..code = code;
    Navigator.of(context).pop(p);
  }

  @override
  Widget build(BuildContext context) {
    final (_, msg, ok) = _status();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                    widget.product == null
                        ? tr('منتج جديد', 'New product')
                        : tr('عدّل المنتج', 'Edit product'),
                    style: TextStyle(
                        color: AppColors.tx,
                        fontSize: 18,
                        fontWeight: FontWeight.w700)),
                SizedBox(height: 14),
                TextField(
                  controller: _name,
                  maxLength: 40,
                  style: TextStyle(color: AppColors.tx),
                  decoration: fieldDecoration(hint: tr('اسم المنتج', 'Product name'))
                      .copyWith(counterText: ''),
                ),
                SizedBox(height: 10),
                TextField(
                  controller: _price,
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [LengthLimitingTextInputFormatter(10)],
                  style: TextStyle(color: AppColors.tx),
                  decoration: fieldDecoration(hint: tr('السعر', 'Price')),
                ),
                SizedBox(height: 14),
                Row(children: [
                  PickChip(
                    label: 'EAN-13',
                    selected: _type == LabelCode.ean13,
                    onTap: () => setState(() => _type = LabelCode.ean13),
                  ),
                  SizedBox(width: 8),
                  PickChip(
                    label: 'Code128',
                    selected: _type == LabelCode.code128,
                    onTap: () => setState(() => _type = LabelCode.code128),
                  ),
                ]),
                SizedBox(height: 10),
                TextField(
                  controller: _code,
                  textDirection: TextDirection.ltr,
                  keyboardType: _type == LabelCode.ean13
                      ? TextInputType.number
                      : TextInputType.text,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(color: AppColors.tx, letterSpacing: 1),
                  decoration: fieldDecoration(
                      hint: _type == LabelCode.ean13 ? '6251234567890' : 'SKU-1042',
                      hintDir: TextDirection.ltr),
                ),
                SizedBox(height: 6),
                Text(msg,
                    style: TextStyle(
                        color: ok ? AppColors.accent : AppColors.mut,
                        fontSize: 12.5)),
                SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: SecondaryButton(
                      label: tr('امسح باركود المنتج', 'Scan product barcode'),
                      icon: Icons.qr_code_scanner_rounded,
                      onTap: _scan,
                    ),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: SecondaryButton(
                      label: tr('رقم للمحل', 'Shop number'),
                      icon: Icons.auto_awesome_rounded,
                      onTap: _auto,
                    ),
                  ),
                ]),
                SizedBox(height: 6),
                Text(
                    tr('رقم المحل بيبدأ بـ 200، وهاي الأرقام للاستعمال جوّا محلك بس.',
                        'Shop numbers start with 200, which is kept for use inside your shop.'),
                    style: TextStyle(color: AppColors.dim, fontSize: 11.5)),
                if (ok) ...[
                  SizedBox(height: 14),
                  Center(
                    child: Container(
                      width: 220,
                      height: 120,
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8)),
                      child: CustomPaint(
                        painter: _LabelPaint(PriceProduct(
                          name: _name.text.trim(),
                          price: cleanPrice(_price.text),
                          code: _status().$1 ?? '',
                          type: _type,
                        )),
                      ),
                    ),
                  ),
                ],
                SizedBox(height: 16),
                Row(children: [
                  if (widget.product != null) ...[
                    SecondaryButton(
                      label: tr('احذف', 'Delete'),
                      icon: Icons.delete_outline_rounded,
                      onTap: () async {
                        await PriceLabelStore.instance.remove(widget.product!.id);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                    ),
                    SizedBox(width: 10),
                  ],
                  Expanded(
                    child: PrimaryButton(
                      label: tr('احفظ', 'Save'),
                      icon: Icons.check_rounded,
                      iconFirst: true,
                      onTap: ok ? _save : null,
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LabelPaint extends CustomPainter {
  _LabelPaint(this.p);
  final PriceProduct p;
  @override
  void paint(Canvas canvas, Size size) => paintPriceLabel(
      canvas,
      Offset.zero & size,
      p,
      PriceLabelStore.instance.currency.isEmpty
          ? defaultCurrency()
          : PriceLabelStore.instance.currency,
      false);
  @override
  bool shouldRepaint(_LabelPaint o) => true;
}

/// شاشة مسح سريعة بترجع أول باركود ونوعه.
class ScanOnceScreen extends StatefulWidget {
  const ScanOnceScreen({super.key});

  @override
  State<ScanOnceScreen> createState() => _ScanOnceScreenState();
}

class _ScanOnceScreenState extends State<ScanOnceScreen> {
  String _format = '';
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.camBg,
      body: Stack(fit: StackFit.expand, children: [
        CodeScanner(
          onCode: (raw) {
            if (_done) return;
            _done = true;
            Navigator.of(context).pop((raw.trim(), _format));
          },
          onFormat: (f) => _format = f,
          formats: const [
            BarcodeFormat.ean13,
            BarcodeFormat.ean8,
            BarcodeFormat.upcA,
            BarcodeFormat.upcE,
            BarcodeFormat.code128,
            BarcodeFormat.code39,
          ],
        ),
        SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 76, 0),
            child: Row(children: [
              IconBtn(
                icon: isEn ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                label: tr('رجوع', 'Back'),
                onTap: () => Navigator.of(context).maybePop(),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(tr('وجّه الكاميرا على الباركود', 'Point at the barcode'),
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
