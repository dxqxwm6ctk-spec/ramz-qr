import 'dart:convert';
import 'dart:ui' show Color;

import 'package:barcode/barcode.dart';
import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart' hide PdfFont;
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n.dart';
import 'attendance_store.dart' show shortId;
import 'sheet_pdf.dart' show PdfTextKit, PdfFont, PdfLabel;

// ───────────────────────── EAN-13 ─────────────────────────

/// يحوّل الأرقام العربية (٠١٢…) والفارسية للإنجليزية ويشيل الفراغات.
String westernDigits(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0x0660 && r <= 0x0669) {
      b.writeCharCode(0x30 + r - 0x0660);
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      b.writeCharCode(0x30 + r - 0x06F0);
    } else if (r == 0x066B) {
      b.write('.'); // الفاصلة العشرية العربية
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

/// رقم التحقق (آخر رقم) لـ EAN-13 من أول ١٢ رقم.
int ean13CheckDigit(String twelve) {
  assert(twelve.length == 12);
  var sum = 0;
  for (var i = 0; i < 12; i++) {
    final d = twelve.codeUnitAt(i) - 0x30;
    sum += i.isEven ? d : d * 3;
  }
  return (10 - sum % 10) % 10;
}

/// نتيجة فحص رقم EAN-13.
enum EanCheck { ok, completed, badCheck, wrongLength, notDigits }

class EanResult {
  final EanCheck check;

  /// الرقم الكامل (١٣ خانة) لما يكون صالح أو انكمّل.
  final String? code;

  /// رقم التحقق الصح (لما يكون المكتوب غلط).
  final int? expected;
  const EanResult(this.check, {this.code, this.expected});
  bool get usable => code != null;
}

/// بيفحص المكتوب: ١٢ رقم بنكمّله، ١٣ رقم بنتأكد من آخر رقم.
EanResult checkEan13(String input) {
  final s = westernDigits(input).replaceAll(RegExp(r'[\s-]'), '');
  if (s.isEmpty || !RegExp(r'^\d+$').hasMatch(s)) {
    return const EanResult(EanCheck.notDigits);
  }
  if (s.length == 12) {
    return EanResult(EanCheck.completed, code: '$s${ean13CheckDigit(s)}');
  }
  if (s.length != 13) return const EanResult(EanCheck.wrongLength);
  final want = ean13CheckDigit(s.substring(0, 12));
  if (want != s.codeUnitAt(12) - 0x30) {
    return EanResult(EanCheck.badCheck, expected: want);
  }
  return EanResult(EanCheck.ok, code: s);
}

/// Code128 بياخذ حروف وأرقام إنجليزية ورموز عادية بس.
bool code128Ok(String s) =>
    s.isNotEmpty && s.length <= 40 && RegExp(r'^[\x20-\x7E]+$').hasMatch(s);

/// رقم داخلي للمحل: بيبدأ بـ 200 (أرقام 20-29 محجوزة للاستعمال
/// جوّا المحل، ما بتتعارض مع باركودات الشركات المسجّلة).
String internalEan13(int n) {
  final body = '200${(n % 1000000000).toString().padLeft(9, '0')}';
  return '$body${ean13CheckDigit(body)}';
}

// ───────────────────────── المنتجات ─────────────────────────

enum LabelCode { ean13, code128 }

/// منتج عليه ملصق سعر.
class PriceProduct {
  PriceProduct({
    String? id,
    this.name = '',
    this.price = '',
    this.code = '',
    this.type = LabelCode.ean13,
    this.copies = 1,
  }) : id = id ?? shortId(8);

  final String id;
  String name;

  /// السعر كما انكتب (أرقام إنجليزية بعد التنظيف).
  String price;
  String code;
  LabelCode type;
  int copies;

  bool get codeValid => switch (type) {
        LabelCode.ean13 => checkEan13(code).check == EanCheck.ok,
        LabelCode.code128 => code128Ok(code),
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'n': name,
        'p': price,
        'c': code,
        't': type.name,
        'k': copies,
      };

  static PriceProduct fromJson(Map<String, dynamic> j) => PriceProduct(
        id: j['id'] as String?,
        name: j['n'] as String? ?? '',
        price: j['p'] as String? ?? '',
        code: j['c'] as String? ?? '',
        type: j['t'] == 'code128' ? LabelCode.code128 : LabelCode.ean13,
        copies: ((j['k'] as num?)?.toInt() ?? 1).clamp(1, 999),
      );
}

/// ينظّف السعر: أرقام إنجليزية، نقطة عشرية وحدة.
String cleanPrice(String input) {
  var s = westernDigits(input).trim().replaceAll(',', '.');
  s = s.replaceAll(RegExp(r'[^0-9.]'), '');
  final i = s.indexOf('.');
  if (i >= 0) s = s.substring(0, i + 1) + s.substring(i + 1).replaceAll('.', '');
  if (s.startsWith('.')) s = '0$s';
  return s;
}

/// العملة الافتراضية حسب لغة التطبيق.
String defaultCurrency() => tr('د.أ', 'JOD');

// ───────────────────────── ورق الملصقات ─────────────────────────

/// ورق ملصقات A4 الشائع (المقاسات بالمليمتر، مثل ورق Avery).
enum LabelSheet {
  l21(3, 7, 63.5, 38.1, 15.15, 7.25, 66.04, 38.1, 'L7160'),
  l24(3, 8, 63.5, 33.9, 12.9, 7.25, 66.04, 33.9, 'L7159'),
  l40(4, 10, 45.7, 25.4, 21.5, 9.7, 48.26, 25.4, 'L7654'),
  l65(5, 13, 38.1, 21.2, 10.7, 4.65, 40.64, 21.2, 'L7651');

  const LabelSheet(this.cols, this.rows, this.w, this.h, this.top, this.left,
      this.pitchX, this.pitchY, this.avery);
  final int cols, rows;

  /// مقاس الملصق، والهامش، والمسافة من بداية ملصق للي بعده.
  final double w, h, top, left, pitchX, pitchY;
  final String avery;

  int get perPage => cols * rows;
  bool get small => h < 26;
}

/// مكان ملصق على الصفحة (بالمليمتر من الزاوية فوق-يسار).
class LabelSlot {
  final double x, y;
  const LabelSlot(this.x, this.y);
}

LabelSlot slotOf(LabelSheet s, int i) {
  final r = (i % s.perPage) ~/ s.cols;
  final c = i % s.cols;
  return LabelSlot(s.left + c * s.pitchX, s.top + r * s.pitchY);
}

/// كل الملصقات بالترتيب (كل منتج بعدد نسخه).
List<PriceProduct> expandCopies(List<PriceProduct> list) => [
      for (final p in list)
        for (var k = 0; k < p.copies; k++) p,
    ];

const _mm = PdfPageFormat.mm;

/// ملف PDF: ورق ملصقات A4 فيه اسم المنتج وسعره وباركوده.
/// [skip] = كم ملصق مستعمل بأول ورقة (بنبدأ بعدهم).
Future<Uint8List> buildPriceLabelsPdf(
  List<PriceProduct> products, {
  LabelSheet sheet = LabelSheet.l24,
  String currency = '',
  int skip = 0,
  bool outlines = false,
  PdfTextKit? kit,
}) async {
  final k = kit ?? PdfTextKit();
  final labels = expandCopies(products.where((p) => p.codeValid).toList());
  final doc = pw.Document(title: tr('ملصقات أسعار', 'Price labels'), author: 'Ramz');
  final first = skip.clamp(0, sheet.perPage - 1);
  final total = first + labels.length;
  final pages = total == 0 ? 0 : (total + sheet.perPage - 1) ~/ sheet.perPage;

  final w = sheet.w * _mm, h = sheet.h * _mm;
  final pad = (sheet.small ? 1.6 : 2.4) * _mm;
  final nameSize = sheet.small ? 6.0 : 8.0;
  final priceSize = sheet.small ? 10.0 : 14.0;

  // النصوص كصور (عشان العربي يطلع صح).
  final names = <String, PdfLabel>{};
  final prices = <String, PdfLabel>{};
  for (final p in labels) {
    names[p.id] ??= await k.render(p.name,
        size: nameSize,
        font: PdfFont.bold,
        maxWidth: (w - pad * 2),
        maxLines: sheet.small ? 1 : 2);
    final pr = p.price.isEmpty ? '' : '${p.price} $currency'.trim();
    prices[p.id] ??= await k.render(pr,
        size: priceSize,
        font: PdfFont.bold,
        color: const Color(0xFF000000),
        maxWidth: w - pad * 2,
        maxLines: 1);
  }

  pw.Widget label(PriceProduct p) {
    final bc = p.type == LabelCode.ean13 ? Barcode.ean13() : Barcode.code128();
    return pw.Container(
      width: w,
      height: h,
      padding: pw.EdgeInsets.all(pad),
      decoration: outlines
          ? pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300, width: 0.4),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)))
          : null,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          if (names[p.id]!.image != null) names[p.id]!.widget(),
          if (prices[p.id]!.image != null) ...[
            pw.SizedBox(height: 0.6 * _mm),
            prices[p.id]!.widget(),
          ],
          pw.SizedBox(height: 0.6 * _mm),
          pw.Expanded(
            child: pw.BarcodeWidget(
              barcode: bc,
              data: p.code,
              drawText: true,
              textPadding: 0.4,
              textStyle: pw.TextStyle(fontSize: sheet.small ? 5.5 : 7),
            ),
          ),
        ],
      ),
    );
  }

  for (var pg = 0; pg < pages; pg++) {
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      build: (_) => pw.Stack(children: [
        for (var i = 0; i < sheet.perPage; i++)
          if (pg * sheet.perPage + i >= first &&
              pg * sheet.perPage + i < total)
            pw.Positioned(
              left: slotOf(sheet, i).x * _mm,
              top: slotOf(sheet, i).y * _mm,
              child: label(labels[pg * sheet.perPage + i - first]),
            ),
      ]),
    ));
  }
  return doc.save();
}

// ───────────────────────── الحفظ ─────────────────────────

/// منتجات الملصقات وإعداداتها، محفوظة على الجوال.
class PriceLabelStore extends ChangeNotifier {
  PriceLabelStore._();
  static final instance = PriceLabelStore._();

  static const _key = 'price_labels_v1';

  final List<PriceProduct> products = [];
  String currency = '';
  LabelSheet sheet = LabelSheet.l24;
  int _seq = 0;
  bool loaded = false;

  Future<void> ensureLoaded() async {
    if (loaded) return;
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw != null) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        products
          ..clear()
          ..addAll([
            for (final x in (j['items'] as List? ?? const []))
              if (x is Map) PriceProduct.fromJson(x.cast<String, dynamic>()),
          ]);
        currency = j['cur'] as String? ?? '';
        _seq = (j['seq'] as num?)?.toInt() ?? 0;
        sheet = LabelSheet.values.firstWhere((s) => s.name == j['sheet'],
            orElse: () => LabelSheet.l24);
      }
    } catch (_) {}
    loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(
        _key,
        jsonEncode({
          'items': [for (final x in products) x.toJson()],
          'cur': currency,
          'seq': _seq,
          'sheet': sheet.name,
        }));
  }

  /// رقم داخلي جديد ما انستعمل.
  String nextInternalCode() {
    final used = {for (final p in products) p.code};
    String c;
    do {
      _seq++;
      c = internalEan13(_seq);
    } while (used.contains(c));
    return c;
  }

  Future<void> upsert(PriceProduct p) async {
    final i = products.indexWhere((x) => x.id == p.id);
    if (i >= 0) {
      products[i] = p;
    } else {
      products.insert(0, p);
    }
    await _save();
  }

  Future<void> remove(String id) async {
    products.removeWhere((x) => x.id == id);
    await _save();
  }

  Future<void> setCurrency(String c) async {
    currency = c.trim();
    await _save();
  }

  Future<void> setSheet(LabelSheet s) async {
    sheet = s;
    await _save();
  }

  int get labelCount =>
      products.where((p) => p.codeValid).fold(0, (a, p) => a + p.copies);

  @visibleForTesting
  void resetForTest() {
    products.clear();
    currency = '';
    _seq = 0;
    sheet = LabelSheet.l24;
    loaded = true;
  }
}
