import 'dart:convert';

import '../l10n.dart';

/// حساب تاجر من قوالب EMVCo (الوسوم 02–51).
class EmvAccount {
  /// رقم الوسم (مثلًا 26).
  final String tag;

  /// المعرّف العالمي للشبكة (الوسم الفرعي 00) أو اسم الشبكة للبطاقات.
  final String network;

  /// باقي القيم (اسم مستعار، IBAN، رقم تاجر…).
  final List<String> ids;

  const EmvAccount({required this.tag, required this.network, required this.ids});
}

/// رمز دفع بصيغة EMVCo (التاجر بيعرض الرمز). Jo-QR/CliQ متوافق معها.
///
/// رَمز ما بيدفع: بس بيعرض اللي مكتوب بالرمز.
class EmvPayment {
  final Map<String, String> fields;
  final List<EmvAccount> accounts;

  /// true ثابت (11)، false متغيّر (12)، null غير محدد.
  final bool? isStatic;
  final String? merchantName;

  /// اسم التاجر باللغة البديلة (غالبًا عربي) من الوسم 64.
  final String? merchantNameAlt;
  final String? city;
  final String? cityAlt;
  final String? altLanguage;
  final String? country;
  final String? mcc;
  final String? currencyCode;
  final String? amount;

  /// 01 يطلب منك إكرامية، 02 رسوم ثابتة، 03 نسبة.
  final String? tipIndicator;
  final String? convenienceFee;
  final String? convenienceFeePercent;
  final String? billNumber;
  final String? mobileNumber;
  final String? storeLabel;
  final String? reference;
  final String? terminal;
  final String? purpose;

  /// هل في رمز تحقق (63) أصلًا.
  final bool hasCrc;

  /// رمز التحقق مطابق للمحتوى.
  final bool crcValid;

  const EmvPayment({
    required this.fields,
    required this.accounts,
    required this.isStatic,
    required this.merchantName,
    required this.merchantNameAlt,
    required this.city,
    required this.cityAlt,
    required this.altLanguage,
    required this.country,
    required this.mcc,
    required this.currencyCode,
    required this.amount,
    required this.tipIndicator,
    required this.convenienceFee,
    required this.convenienceFeePercent,
    required this.billNumber,
    required this.mobileNumber,
    required this.storeLabel,
    required this.reference,
    required this.terminal,
    required this.purpose,
    required this.hasCrc,
    required this.crcValid,
  });

  /// الاسم اللي بنعرضه (العربي أول إذا موجود).
  String get displayName {
    final alt = merchantNameAlt?.trim() ?? '';
    final main = merchantName?.trim() ?? '';
    if (alt.isNotEmpty && (_hasArabic(alt) || main.isEmpty)) return alt;
    if (main.isNotEmpty) return main;
    return alt;
  }

  String? get displayCity {
    final alt = cityAlt?.trim() ?? '';
    if (alt.isNotEmpty && (_hasArabic(alt) || (city ?? '').isEmpty)) return alt;
    final c = city?.trim() ?? '';
    return c.isEmpty ? null : c;
  }

  /// اسم العملة (دينار، ريال…) أو رقمها إذا مش معروفة.
  String? get currencyLabel =>
      currencyCode == null ? null : emvCurrencyLabel(currencyCode!);

  /// "12.500 دينار أردني" أو null إذا ما في مبلغ.
  String? get amountLabel {
    final a = amount?.trim() ?? '';
    if (a.isEmpty) return null;
    final cur = currencyLabel;
    return cur == null ? a : '$a $cur';
  }

  String? get countryLabel =>
      country == null ? null : emvCountryLabel(country!);

  /// ملخص للنسخ والمشاركة.
  String summary() {
    final lines = <String>[
      displayName,
      amountLabel ?? tr('المبلغ بتدخله أنت', 'You enter the amount'),
      if (displayCity != null) displayCity!,
      if (billNumber != null) '${tr('رقم الفاتورة', 'Bill no.')}: $billNumber',
      if (reference != null) '${tr('المرجع', 'Reference')}: $reference',
    ];
    return lines.where((e) => e.trim().isNotEmpty).join('\n');
  }

  /// يقرأ رمز EMVCo. يرجّع null إذا مش بالصيغة (ما بيبدأ بـ 000201 أو TLV مكسور).
  static EmvPayment? parse(String raw) {
    final s = raw.trim();
    if (!s.startsWith('000201')) return null;
    final top = _tlv(s);
    if (top == null || top.isEmpty) return null;
    if (top.first.$1 != '00' || top.first.$2 != '01') return null;

    final map = <String, String>{};
    for (final (k, v, _) in top) {
      map.putIfAbsent(k, () => v);
    }

    // رمز التحقق لازم يكون آخر حقل.
    final hasCrc = map.containsKey('63');
    var crcOk = false;
    if (hasCrc) {
      final last = top.last;
      if (last.$1 == '63' && last.$2.length == 4) {
        final body = s.substring(0, last.$3 + 4); // لحد "6304" وبيشملها
        crcOk = emvCrc(body) == last.$2.toUpperCase();
      }
    }

    final accounts = <EmvAccount>[];
    for (final (k, v, _) in top) {
      final n = int.tryParse(k) ?? -1;
      if (n >= 2 && n <= 25) {
        accounts.add(EmvAccount(tag: k, network: _cardNetwork(n), ids: [v]));
      } else if (n >= 26 && n <= 51) {
        final sub = _tlv(v);
        if (sub == null) {
          accounts.add(EmvAccount(tag: k, network: '', ids: [v]));
          continue;
        }
        var guid = '';
        final ids = <String>[];
        for (final (sk, sv, _) in sub) {
          if (sk == '00') {
            guid = sv;
          } else if (sv.trim().isNotEmpty) {
            ids.add(sv);
          }
        }
        accounts.add(EmvAccount(tag: k, network: guid, ids: ids));
      }
    }

    Map<String, String> sub(String tag) {
      final v = map[tag];
      if (v == null) return const {};
      final t = _tlv(v);
      if (t == null) return const {};
      return {for (final (k, val, _) in t) k: val};
    }

    final add = sub('62');
    final alt = sub('64');
    String? nz(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();

    return EmvPayment(
      fields: map,
      accounts: accounts,
      isStatic: switch (map['01']) {
        '11' => true,
        '12' => false,
        _ => null,
      },
      merchantName: nz(map['59']),
      merchantNameAlt: nz(alt['01']),
      city: nz(map['60']),
      cityAlt: nz(alt['02']),
      altLanguage: nz(alt['00']),
      country: nz(map['58']),
      mcc: nz(map['52']),
      currencyCode: nz(map['53']),
      amount: nz(map['54']),
      tipIndicator: nz(map['55']),
      convenienceFee: nz(map['56']),
      convenienceFeePercent: nz(map['57']),
      billNumber: nz(add['01']),
      mobileNumber: nz(add['02']),
      storeLabel: nz(add['03']),
      reference: nz(add['05']),
      terminal: nz(add['07']),
      purpose: nz(add['08']),
      hasCrc: hasCrc,
      crcValid: crcOk,
    );
  }

  /// يقرأ TLV: وسم برقمين + طول برقمين + القيمة. يرجّع (وسم، قيمة، مكان بداية الوسم).
  /// الطول بعدد الحروف، وإذا فشل بنجرّب بعدد البايتات (UTF-8).
  static List<(String, String, int)>? _tlv(String s) =>
      _tlvChars(s) ?? _tlvBytes(s);

  static List<(String, String, int)>? _tlvChars(String s) {
    final out = <(String, String, int)>[];
    var i = 0;
    while (i < s.length) {
      if (i + 4 > s.length) return null;
      final tag = s.substring(i, i + 2);
      final len = s.substring(i + 2, i + 4);
      if (!_digits2.hasMatch(tag) || !_digits2.hasMatch(len)) return null;
      final n = int.parse(len);
      if (i + 4 + n > s.length) return null;
      out.add((tag, s.substring(i + 4, i + 4 + n), i));
      i += 4 + n;
    }
    return out;
  }

  static List<(String, String, int)>? _tlvBytes(String s) {
    // بس لما في حروف مش ASCII (وإلا النتيجة نفسها).
    if (!s.runes.any((r) => r > 127)) return null;
    final b = utf8.encode(s);
    final out = <(String, String, int)>[];
    var i = 0;
    while (i < b.length) {
      if (i + 4 > b.length) return null;
      final head = String.fromCharCodes(b.sublist(i, i + 4));
      if (!RegExp(r'^\d{4}$').hasMatch(head)) return null;
      final n = int.parse(head.substring(2));
      if (i + 4 + n > b.length) return null;
      final String v;
      try {
        v = utf8.decode(b.sublist(i + 4, i + 4 + n));
      } on FormatException {
        return null;
      }
      // المكان بالحروف (حتى نقص النص لحساب رمز التحقق).
      final charPos = utf8.decode(b.sublist(0, i)).length;
      out.add((head.substring(0, 2), v, charPos));
      i += 4 + n;
    }
    return out;
  }

  static final _digits2 = RegExp(r'^\d\d$');

  static String _cardNetwork(int tag) => switch (tag) {
        2 || 3 => 'Visa',
        4 || 5 => 'Mastercard',
        6 || 7 || 8 => 'EMVCo',
        9 || 10 => 'Discover',
        11 || 12 => 'American Express',
        13 || 14 => 'JCB',
        15 || 16 => 'UnionPay',
        _ => '',
      };
}

/// CRC-16/CCITT-FALSE (poly 0x1021، البداية 0xFFFF) بأحرف hex كبيرة.
String emvCrc(String data) {
  var crc = 0xFFFF;
  for (final b in utf8.encode(data)) {
    crc ^= b << 8;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 0x8000) != 0 ? ((crc << 1) ^ 0x1021) : (crc << 1);
      crc &= 0xFFFF;
    }
  }
  return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
}

/// اسم العملة من رقمها حسب ISO 4217.
String emvCurrencyLabel(String code) => switch (code.trim()) {
      '400' => tr('دينار أردني', 'JOD'),
      '682' => tr('ريال سعودي', 'SAR'),
      '784' => tr('درهم إماراتي', 'AED'),
      '414' => tr('دينار كويتي', 'KWD'),
      '634' => tr('ريال قطري', 'QAR'),
      '512' => tr('ريال عُماني', 'OMR'),
      '048' => tr('دينار بحريني', 'BHD'),
      '818' => tr('جنيه مصري', 'EGP'),
      '840' => tr('دولار أمريكي', 'USD'),
      '978' => tr('يورو', 'EUR'),
      final c => c,
    };

String emvCountryLabel(String code) => switch (code.trim().toUpperCase()) {
      'JO' => tr('الأردن', 'Jordan'),
      'SA' => tr('السعودية', 'Saudi Arabia'),
      'AE' => tr('الإمارات', 'UAE'),
      'KW' => tr('الكويت', 'Kuwait'),
      'QA' => tr('قطر', 'Qatar'),
      'OM' => tr('عُمان', 'Oman'),
      'BH' => tr('البحرين', 'Bahrain'),
      'EG' => tr('مصر', 'Egypt'),
      'PS' => tr('فلسطين', 'Palestine'),
      'US' => tr('أمريكا', 'USA'),
      final c => c,
    };

bool _hasArabic(String s) => RegExp(r'[؀-ۿ]').hasMatch(s);

/// يبني نص EMVCo من حقول (للاختبارات والأمثلة): بيضيف 6304 ورمز التحقق.
String buildEmvPayload(List<(String, String)> fields) {
  final b = StringBuffer();
  for (final (tag, value) in fields) {
    b
      ..write(tag)
      ..write(value.length.toString().padLeft(2, '0'))
      ..write(value);
  }
  b.write('6304');
  final body = b.toString();
  return '$body${emvCrc(body)}';
}
