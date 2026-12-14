import 'dart:convert';

import 'package:flutter/material.dart';

import '../theme.dart';

/// هل الرمز ممسوح أم من إنشاء المستخدم.
enum QrKind { scan, create }

/// أنواع المحتوى.
enum QrType { url, text, wifi, contact, email, place }

extension QrTypeInfo on QrType {
  String get label => switch (this) {
        QrType.url => 'رابط',
        QrType.text => 'نص',
        QrType.wifi => 'واي فاي',
        QrType.contact => 'جهة اتصال',
        QrType.email => 'بريد',
        QrType.place => 'موقع',
      };

  IconData get icon => switch (this) {
        QrType.url => Icons.link_rounded,
        QrType.text => Icons.notes_rounded,
        QrType.wifi => Icons.wifi_rounded,
        QrType.contact => Icons.person_outline_rounded,
        QrType.email => Icons.mail_outline_rounded,
        QrType.place => Icons.place_outlined,
      };

  /// ألوان أيقونة العنصر في السجل.
  Color get tileBg => switch (this) {
        QrType.url => AppColors.lime,
        QrType.text => const Color(0xFFE6E9E2),
        QrType.wifi => const Color(0xFFBFE3FF),
        QrType.contact => const Color(0xFFD9D0FF),
        QrType.email => const Color(0xFFFFE6A3),
        QrType.place => const Color(0xFFFFC9B8),
      };

  Color get tileFg => switch (this) {
        QrType.url => const Color(0xFF0D1014),
        QrType.text => const Color(0xFF0D1014),
        QrType.wifi => const Color(0xFF0B2E4A),
        QrType.contact => const Color(0xFF2B1B6B),
        QrType.email => const Color(0xFF4A3500),
        QrType.place => const Color(0xFF5A1A10),
      };
}

/// ألوان الرمز المتاحة.
class QrPalette {
  final String id;
  final String name;
  final Color fg;
  final Color bg;
  const QrPalette(this.id, this.name, this.fg, this.bg);

  static const all = [
    QrPalette('lime', 'ليموني على أسود', Color(0xFFC8F23C), Color(0xFF0D1014)),
    QrPalette('ink', 'أسود على أبيض', Color(0xFF0D1014), Color(0xFFF2F4F0)),
    QrPalette('violet', 'بنفسجي', Color(0xFF2B1B6B), Color(0xFFD9D0FF)),
    QrPalette('coral', 'مرجاني', Color(0xFF5A1A10), Color(0xFFFFC9B8)),
    QrPalette('sky', 'سماوي', Color(0xFF0B2E4A), Color(0xFFBFE3FF)),
  ];

  static QrPalette byId(String id) =>
      all.firstWhere((p) => p.id == id, orElse: () => all.first);
}

/// شكل نقاط الرمز.
enum QrShape { square, round, dot }

extension QrShapeInfo on QrShape {
  String get label => switch (this) {
        QrShape.square => 'مربّع',
        QrShape.round => 'ناعم',
        QrShape.dot => 'نقاط',
      };
}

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
  final String colorId;
  final QrShape shape;

  /// الحقول التي أدخلها المستخدم (للتعديل لاحقًا).
  final Map<String, String> fields;

  const QrItem({
    required this.id,
    required this.kind,
    required this.type,
    required this.title,
    required this.data,
    required this.display,
    required this.createdAt,
    this.favorite = false,
    this.colorId = 'lime',
    this.shape = QrShape.round,
    this.fields = const {},
  });

  QrPalette get palette => QrPalette.byId(colorId);

  QrItem copyWith({bool? favorite, String? title}) => QrItem(
        id: id,
        kind: kind,
        type: type,
        title: title ?? this.title,
        data: data,
        display: display,
        createdAt: createdAt,
        favorite: favorite ?? this.favorite,
        colorId: colorId,
        shape: shape,
        fields: fields,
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
        'colorId': colorId,
        'shape': shape.name,
        'fields': fields,
      };

  factory QrItem.fromJson(Map<String, dynamic> j) => QrItem(
        id: j['id'] as String,
        kind: QrKind.values.byName(j['kind'] as String),
        type: QrType.values.byName(j['type'] as String),
        title: j['title'] as String? ?? '',
        data: j['data'] as String? ?? '',
        display: j['display'] as String? ?? '',
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ??
            DateTime.now(),
        favorite: j['favorite'] as bool? ?? false,
        colorId: j['colorId'] as String? ?? 'lime',
        shape: QrShape.values.asNameMap()[j['shape']] ?? QrShape.round,
        fields: (j['fields'] as Map?)?.map(
              (k, v) => MapEntry(k.toString(), v.toString()),
            ) ??
            const {},
      );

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
