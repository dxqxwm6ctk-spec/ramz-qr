import 'dart:convert';

import 'package:flutter/material.dart';

import '../l10n.dart';
import 'qr_style.dart';

export 'qr_style.dart';

/// هل الرمز ممسوح أم من إنشاء المستخدم.
enum QrKind { scan, create }

/// أنواع المحتوى.
enum QrType {
  url,
  text,
  wifi,
  contact,
  email,
  place,
  sms,
  whatsapp,
  event,
  social,

  /// بطاقة "روابطي": كذا حساب ورابط برمز واحد (vCard فيه كل الروابط).
  links,
  product,

  /// رمز دفع (EMVCo / Jo-QR): رَمز بيعرضه بس، ما بيدفع.
  payment,

  /// فاتورة إلكترونية (قراءة تجريبية).
  invoice,

  /// رسالة مشفّرة بكلمة سر (RAMZ1).
  secret,
}

extension QrTypeInfo on QrType {
  /// هل بنقدر ننشئ هالنوع من شاشة الإنشاء؟ (الدفع والفاتورة والباركود للمسح بس).
  bool get canCreate =>
      this != QrType.product && this != QrType.payment && this != QrType.invoice;

  String get label => switch (this) {
        QrType.url => tr('رابط', 'Link'),
        QrType.text => tr('نص', 'Text'),
        QrType.wifi => tr('واي فاي', 'Wi-Fi'),
        QrType.contact => tr('جهة اتصال', 'Contact'),
        QrType.email => tr('بريد', 'Email'),
        QrType.place => tr('موقع', 'Location'),
        QrType.sms => tr('رسالة SMS', 'SMS'),
        QrType.whatsapp => tr('واتساب', 'WhatsApp'),
        QrType.event => tr('حدث', 'Event'),
        QrType.social => tr('سوشال ميديا', 'Social'),
        QrType.links => tr('روابطي', 'My links'),
        QrType.product => tr('باركود', 'Barcode'),
        QrType.payment => tr('دفع', 'Payment'),
        QrType.invoice => tr('فاتورة', 'Invoice'),
        QrType.secret => tr('رسالة سرية', 'Secret message'),
      };

  IconData get icon => switch (this) {
        QrType.url => Icons.link_rounded,
        QrType.text => Icons.notes_rounded,
        QrType.wifi => Icons.wifi_rounded,
        QrType.contact => Icons.person_outline_rounded,
        QrType.email => Icons.mail_outline_rounded,
        QrType.place => Icons.place_outlined,
        QrType.sms => Icons.sms_outlined,
        QrType.whatsapp => Icons.chat_outlined,
        QrType.event => Icons.event_outlined,
        QrType.social => Icons.alternate_email_rounded,
        QrType.links => Icons.hub_outlined,
        QrType.product => Icons.barcode_reader,
        QrType.payment => Icons.payments_outlined,
        QrType.invoice => Icons.receipt_long_outlined,
        QrType.secret => Icons.lock_outline_rounded,
      };

  /// ألوان أيقونة العنصر في السجل.
  Color get tileBg => switch (this) {
        QrType.url => const Color(0xFFC8F23C),
        QrType.text => const Color(0xFFE6E9E2),
        QrType.wifi => const Color(0xFFBFE3FF),
        QrType.contact => const Color(0xFFD9D0FF),
        QrType.email => const Color(0xFFFFE6A3),
        QrType.place => const Color(0xFFFFC9B8),
        QrType.sms => const Color(0xFFC9F0E1),
        QrType.whatsapp => const Color(0xFFB9F5C8),
        QrType.event => const Color(0xFFFFD6E8),
        QrType.social => const Color(0xFFFFDCC2),
        QrType.links => const Color(0xFFE3D7FF),
        QrType.product => const Color(0xFFDCE3EA),
        QrType.payment => const Color(0xFFCDEFD9),
        QrType.invoice => const Color(0xFFF1E4C8),
        QrType.secret => const Color(0xFF2A2F38),
      };

  Color get tileFg => switch (this) {
        QrType.url => const Color(0xFF0D1014),
        QrType.text => const Color(0xFF0D1014),
        QrType.wifi => const Color(0xFF0B2E4A),
        QrType.contact => const Color(0xFF2B1B6B),
        QrType.email => const Color(0xFF4A3500),
        QrType.place => const Color(0xFF5A1A10),
        QrType.sms => const Color(0xFF0E4D3A),
        QrType.whatsapp => const Color(0xFF0B4A1E),
        QrType.event => const Color(0xFF6B0F3A),
        QrType.social => const Color(0xFF5E2A00),
        QrType.links => const Color(0xFF3B1E7A),
        QrType.product => const Color(0xFF1F2A36),
        QrType.payment => const Color(0xFF0D4227),
        QrType.invoice => const Color(0xFF4D3708),
        QrType.secret => const Color(0xFFC8F23C),
      };
}

/// صيغ الباركود اللي بنفهمها (أسماء BarcodeFormat من mobile_scanner).
const linearFormats = {
  'ean13',
  'ean8',
  'upcA',
  'upcE',
  'code128',
  'code39',
  'code93',
  'codabar',
  'itf14',
  'itf2of5',
};

String formatLabel(String f) => switch (f) {
      'qrCode' => 'QR',
      'ean13' => 'EAN-13',
      'ean8' => 'EAN-8',
      'upcA' => 'UPC-A',
      'upcE' => 'UPC-E',
      'code128' => 'Code 128',
      'code39' => 'Code 39',
      'code93' => 'Code 93',
      'codabar' => 'Codabar',
      'itf14' || 'itf2of5' => 'ITF',
      'dataMatrix' => 'Data Matrix',
      'pdf417' => 'PDF417',
      'aztec' => 'Aztec',
      _ => f,
    };

/// عنصر واحد في السجل.
class QrItem {
  final String id;
  final QrKind kind;
  final QrType type;
  final String title;

  /// النص الكامل المخزّن داخل الرمز.
  final String data;

  /// نص قصير للعرض (مثلاً example.com/menu).
  final String display;
  final DateTime createdAt;
  final bool favorite;
  final QrStyle style;

  /// الحقول التي أدخلها المستخدم (للتعديل لاحقًا).
  final Map<String, String> fields;

  /// ملاحظة المستخدم.
  final String note;

  /// المجلد ('' بدون مجلد).
  final String folderId;

  /// صيغة الرمز الممسوح (qrCode، ean13…).
  final String format;

  const QrItem({
    required this.id,
    required this.kind,
    required this.type,
    required this.title,
    required this.data,
    required this.display,
    required this.createdAt,
    this.favorite = false,
    this.style = const QrStyle(),
    this.fields = const {},
    this.note = '',
    this.folderId = '',
    this.format = 'qrCode',
  });

  /// باركود خطي (منتجات) مش QR.
  bool get isLinear => linearFormats.contains(format);

  /// رمز ثنائي الأبعاد غير QR (Data Matrix…): نعرضه كـ QR بنفس المحتوى.
  bool get isQr => !isLinear;

  QrItem copyWith({
    bool? favorite,
    String? title,
    String? note,
    String? folderId,
    QrStyle? style,
  }) =>
      QrItem(
        id: id,
        kind: kind,
        type: type,
        title: title ?? this.title,
        data: data,
        display: display,
        createdAt: createdAt,
        favorite: favorite ?? this.favorite,
        style: style ?? this.style,
        fields: fields,
        note: note ?? this.note,
        folderId: folderId ?? this.folderId,
        format: format,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'type': type.name,
        'title': title,
        'data': data,
        'display': display,
        'createdAt': createdAt.toIso8601String(),
        'favorite': favorite,
        'style': style.toJson(),
        'fields': fields,
        if (note.isNotEmpty) 'note': note,
        if (folderId.isNotEmpty) 'folder': folderId,
        if (format != 'qrCode') 'format': format,
      };

  factory QrItem.fromJson(Map<String, dynamic> j) {
    QrStyle style;
    if (j['style'] is Map) {
      style = QrStyle.fromJson(Map<String, dynamic>.from(j['style'] as Map));
    } else {
      // سجل من نسخة ١٫٠: لون جاهز + شكل.
      final pal = QrPalette.byId(j['colorId'] as String? ?? 'lime');
      style = QrStyle(
        fg: pal.fg,
        bg: pal.bg,
        shape: QrShape.values.asNameMap()[j['shape']] ?? QrShape.round,
        eyeShape: switch (j['shape']) {
          'square' => EyeShape.square,
          _ => EyeShape.rounded,
        },
      );
    }
    return QrItem(
      id: j['id'] as String,
      kind: QrKind.values.byName(j['kind'] as String),
      type: QrType.values.asNameMap()[j['type']] ?? QrType.text,
      title: j['title'] as String? ?? '',
      data: j['data'] as String? ?? '',
      display: j['display'] as String? ?? '',
      createdAt:
          DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      favorite: j['favorite'] as bool? ?? false,
      style: style,
      fields: (j['fields'] as Map?)?.map(
            (k, v) => MapEntry(k.toString(), v.toString()),
          ) ??
          const {},
      note: j['note'] as String? ?? '',
      folderId: j['folder'] as String? ?? '',
      format: j['format'] as String? ?? 'qrCode',
    );
  }

  static String encodeList(List<QrItem> items) =>
      jsonEncode(items.map((e) => e.toJson()).toList());

  static List<QrItem> decodeList(String raw) {
    final list = jsonDecode(raw) as List;
    return list
        .whereType<Map>()
        .map((m) => QrItem.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }
}

/// مجلد لتنظيم الرموز.
class QrFolder {
  final String id;
  final String name;
  final int color;
  const QrFolder({required this.id, required this.name, required this.color});

  QrFolder copyWith({String? name, int? color}) =>
      QrFolder(id: id, name: name ?? this.name, color: color ?? this.color);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'color': color};

  factory QrFolder.fromJson(Map<String, dynamic> j) => QrFolder(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        color: j['color'] as int? ?? 0xFFC8F23C,
      );

  static const colors = [
    0xFFC8F23C,
    0xFFBFE3FF,
    0xFFD9D0FF,
    0xFFFFC9B8,
    0xFFFFE6A3,
    0xFFB9F5C8,
    0xFFFFD6E8,
  ];
}
