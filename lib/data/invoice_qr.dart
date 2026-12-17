import 'dart:convert';

import '../l10n.dart';
import 'qr_content.dart' show eventDateLabel;

/// قراءة تجريبية لرمز فاتورة إلكترونية.
///
/// صيغة الفوترة الأردنية (JoFotara) مش منشورة، فبنقرأ:
/// ١) صيغة ZATCA السعودية: base64 لـ TLV (وسم بايت، طول بايت، قيمة UTF-8):
///    1 اسم البائع، 2 الرقم الضريبي، 3 الوقت، 4 الإجمالي مع الضريبة، 5 الضريبة
///    (6–9 بصمات وتواقيع ما بنقرأها).
/// ٢) نص فيه مفتاح:قيمة أو قيم مفصولة بـ | ومعها رقم ضريبي.
///
/// ما بنتحقق من صحة الفاتورة أبدًا.
class InvoiceQr {
  final String? seller;
  final String? taxNumber;

  /// الوقت كما هو مكتوب بالرمز.
  final String? timestamp;
  final DateTime? date;
  final String? total;
  final String? tax;

  /// 'zatca' أو 'text'.
  final String source;

  const InvoiceQr({
    required this.source,
    this.seller,
    this.taxNumber,
    this.timestamp,
    this.date,
    this.total,
    this.tax,
  });

  /// التاريخ للعرض (أو النص الأصلي إذا ما فهمناه).
  String? get dateLabel {
    if (date != null) return eventDateLabel(date!);
    final t = timestamp?.trim() ?? '';
    return t.isEmpty ? null : t;
  }

  String get title =>
      (seller?.trim().isNotEmpty ?? false) ? seller!.trim() : tr('فاتورة إلكترونية', 'E-invoice');

  String summary() => [
        if (seller != null) '${tr('البائع', 'Seller')}: $seller',
        if (taxNumber != null) '${tr('الرقم الضريبي', 'Tax number')}: $taxNumber',
        if (dateLabel != null) '${tr('التاريخ', 'Date')}: $dateLabel',
        if (total != null) '${tr('الإجمالي', 'Total')}: $total',
        if (tax != null) '${tr('الضريبة', 'Tax')}: $tax',
      ].join('\n');

  /// يرجّع null إذا النص مش شكله فاتورة.
  static InvoiceQr? parse(String raw) {
    final s = raw.trim();
    if (s.isEmpty || s.length > 4000) return null;
    return _zatca(s) ?? _keyValue(s) ?? _pipes(s);
  }

  // ---------- ZATCA (base64 → TLV) ----------

  static InvoiceQr? _zatca(String s) {
    final t = s.replaceAll(RegExp(r'\s'), '');
    if (t.length < 24 || !RegExp(r'^[A-Za-z0-9+/_-]+=*$').hasMatch(t)) {
      return null;
    }
    List<int> bytes;
    try {
      bytes = base64.decode(base64.normalize(
          t.replaceAll('-', '+').replaceAll('_', '/')));
    } on FormatException {
      return null;
    }
    final vals = <int, List<int>>{};
    var i = 0;
    while (i < bytes.length) {
      if (i + 2 > bytes.length) return null;
      final tag = bytes[i];
      final len = bytes[i + 1];
      if (tag == 0 || i + 2 + len > bytes.length) return null;
      vals.putIfAbsent(tag, () => bytes.sublist(i + 2, i + 2 + len));
      i += 2 + len;
    }
    String? text(int tag) {
      final v = vals[tag];
      if (v == null) return null;
      try {
        final r = utf8.decode(v).trim();
        return r.isEmpty ? null : r;
      } on FormatException {
        return null;
      }
    }

    final seller = text(1);
    final vat = text(2);
    final time = text(3);
    final total = text(4);
    final tax = text(5);
    // فحوصات معقولية: لازم البائع والرقم الضريبي والإجمالي على الأقل.
    if (seller == null || seller.length > 200) return null;
    if (vat == null || !_taxNumberLike(vat)) return null;
    if (total == null || !_amountLike(total)) return null;
    if (tax != null && !_amountLike(tax)) return null;
    if (time != null && time.length > 40) return null;
    return InvoiceQr(
      source: 'zatca',
      seller: seller,
      taxNumber: vat,
      timestamp: time,
      date: time == null ? null : _parseDate(time),
      total: total,
      tax: tax,
    );
  }

  // ---------- نص مفتاح:قيمة ----------

  static InvoiceQr? _keyValue(String s) {
    final parts = s
        .split(RegExp(r'[\r\n|;]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length < 2) return null;
    String? seller, taxNo, date, total, tax;
    var keyed = 0;
    for (final p in parts) {
      final m = RegExp(r'^([^:=]{1,40}?)\s*[:=]\s*(.+)$').firstMatch(p);
      if (m == null) continue;
      final k = m[1]!.trim().toLowerCase();
      final v = m[2]!.trim();
      keyed++;
      if (_isTaxNumberKey(k) && _taxNumberLike(v)) {
        taxNo ??= v;
      } else if (_isTaxAmountKey(k) && _amountLike(v)) {
        tax ??= v;
      } else if (_isTotalKey(k)) {
        total ??= v;
      } else if (_isDateKey(k)) {
        date ??= v;
      } else if (_isSellerKey(k)) {
        seller ??= v;
      }
    }
    if (keyed < 2 || taxNo == null || !_taxNumberLike(taxNo)) return null;
    if (seller == null && total == null) return null;
    return InvoiceQr(
      source: 'text',
      seller: seller,
      taxNumber: taxNo,
      timestamp: date,
      date: date == null ? null : _parseDate(date),
      total: total,
      tax: tax,
    );
  }

  static bool _isTaxNumberKey(String k) =>
      RegExp(r'(vat|tax|tin|trn)[\s_.-]*(no|num|number|id|reg)|^(tin|trn|vatno|taxno|taxid)$|registration')
          .hasMatch(k) ||
      k.contains('الرقم الضريبي') ||
      k.contains('رقم ضريبي') ||
      k.contains('الرقم الضريبى') ||
      k.contains('رقم التسجيل');

  static bool _isTaxAmountKey(String k) =>
      RegExp(r'^(vat|tax)\b').hasMatch(k) ||
      k.contains('قيمة الضريبة') ||
      k.contains('مبلغ الضريبة') ||
      k == 'الضريبة' ||
      k == 'ضريبة';

  static bool _isTotalKey(String k) =>
      RegExp(r'total|amount|grand|sum').hasMatch(k) ||
      k.contains('الإجمالي') ||
      k.contains('الاجمالي') ||
      k.contains('المجموع') ||
      k.contains('المبلغ');

  static bool _isDateKey(String k) =>
      RegExp(r'date|time|issued').hasMatch(k) ||
      k.contains('التاريخ') ||
      k.contains('تاريخ') ||
      k.contains('الوقت');

  static bool _isSellerKey(String k) =>
      RegExp(r'seller|supplier|merchant|vendor|company|name|store').hasMatch(k) ||
      k.contains('البائع') ||
      k.contains('المورد') ||
      k.contains('التاجر') ||
      k.contains('الشركة') ||
      k.contains('اسم');

  // ---------- قيم مفصولة بـ | بدون مفاتيح ----------

  static InvoiceQr? _pipes(String s) {
    if (!s.contains('|')) return null;
    final parts = s.split('|').map((e) => e.trim()).toList();
    if (parts.length < 4 || parts.length > 12) return null;
    String? taxNo, seller, date;
    final nums = <String>[];
    for (final p in parts) {
      if (p.isEmpty) continue;
      if (taxNo == null && RegExp(r'^\d{9,15}$').hasMatch(p)) {
        taxNo = p;
      } else if (date == null && _parseDate(p) != null) {
        date = p;
      } else if (_amountLike(p)) {
        nums.add(p);
      } else if (seller == null && RegExp(r'[A-Za-z؀-ۿ]').hasMatch(p)) {
        seller = p;
      }
    }
    if (taxNo == null || seller == null || nums.isEmpty) return null;
    nums.sort((a, b) => _num(b).compareTo(_num(a)));
    return InvoiceQr(
      source: 'text',
      seller: seller,
      taxNumber: taxNo,
      timestamp: date,
      date: date == null ? null : _parseDate(date),
      total: nums.first,
      tax: nums.length > 1 ? nums[1] : null,
    );
  }

  // ---------- أدوات ----------

  static bool _taxNumberLike(String v) {
    final t = v.replaceAll(RegExp(r'[\s-]'), '');
    if (t.length < 6 || t.length > 20) return false;
    final digits = t.replaceAll(RegExp(r'\D'), '').length;
    return digits >= 6 && digits >= t.length - 3;
  }

  static bool _amountLike(String v) =>
      RegExp(r'^\d{1,12}([.,]\d{1,3})?$').hasMatch(v.trim());

  static double _num(String v) =>
      double.tryParse(v.trim().replaceAll(',', '.')) ?? 0;

  static DateTime? _parseDate(String v) {
    final t = v.trim();
    final iso = DateTime.tryParse(t.replaceFirst(' ', 'T'));
    if (iso != null) return iso.isUtc ? iso.toLocal() : iso;
    final m = RegExp(r'^(\d{1,2})[/.-](\d{1,2})[/.-](\d{4})(?:[ T](\d{1,2}):(\d{2})(?::(\d{2}))?)?$')
        .firstMatch(t);
    if (m == null) return null;
    int g(int i) => int.tryParse(m[i] ?? '') ?? 0;
    final d = g(1), mo = g(2), y = g(3);
    if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
    return DateTime(y, mo, d, g(4), g(5), g(6));
  }
}

/// يبني رمز فاتورة بصيغة ZATCA (للاختبارات والأمثلة).
String buildZatcaQr({
  required String seller,
  required String taxNumber,
  required String timestamp,
  required String total,
  required String tax,
}) {
  final out = <int>[];
  void add(int tag, String v) {
    final b = utf8.encode(v);
    out
      ..add(tag)
      ..add(b.length)
      ..addAll(b);
  }

  add(1, seller);
  add(2, taxNumber);
  add(3, timestamp);
  add(4, total);
  add(5, tax);
  return base64.encode(out);
}
