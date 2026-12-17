import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n.dart';
import 'attendance_store.dart' show shortId;
import 'xlsx_writer.dart';

/// أقصى عدد أصناف بالجرد الواحد.
const kMaxStockItems = 3000;

/// المجاني بيجرّب الجرد لحد هالعدد من الأصناف، والتصدير من برو.
const kFreeStockItems = 15;

/// صنف واحد بالجرد.
class StockLine {
  StockLine({
    required this.code,
    this.format = '',
    this.name = '',
    this.qty = 1,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  /// النص اللي بالباركود أو الرمز.
  final String code;

  /// نوع الباركود (ean13، qrCode…).
  final String format;
  String name;
  int qty;
  DateTime updatedAt;

  Map<String, dynamic> toJson() => {
        'c': code,
        if (format.isNotEmpty) 'f': format,
        if (name.isNotEmpty) 'n': name,
        'q': qty,
        't': updatedAt.millisecondsSinceEpoch,
      };

  static StockLine fromJson(Map<String, dynamic> j) => StockLine(
        code: j['c'] as String? ?? '',
        format: j['f'] as String? ?? '',
        name: j['n'] as String? ?? '',
        qty: (j['q'] as num?)?.toInt() ?? 1,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
            (j['t'] as num?)?.toInt() ?? 0),
      );
}

/// جرد واحد (مثلًا: جرد المستودع آخر الشهر).
class StockCount {
  StockCount({
    required this.id,
    required this.name,
    DateTime? createdAt,
    List<StockLine>? lines,
  })  : createdAt = createdAt ?? DateTime.now(),
        lines = lines ?? [];

  final String id;
  String name;
  final DateTime createdAt;
  final List<StockLine> lines;

  int get units => lines.fold(0, (a, l) => a + l.qty);

  StockLine? find(String code) {
    for (final l in lines) {
      if (l.code == code) return l;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'at': createdAt.millisecondsSinceEpoch,
        'lines': [for (final l in lines) l.toJson()],
      };

  static StockCount fromJson(Map<String, dynamic> j) => StockCount(
        id: j['id'] as String? ?? shortId(8),
        name: j['name'] as String? ?? '',
        createdAt:
            DateTime.fromMillisecondsSinceEpoch((j['at'] as num?)?.toInt() ?? 0),
        lines: [
          for (final l in (j['lines'] as List? ?? const []))
            if (l is Map) StockLine.fromJson(l.cast<String, dynamic>()),
        ],
      );
}

/// نتيجة مسح بالجرد.
enum StockAdd { added, increased, full }

/// كل الجرود، محفوظة على الجوال.
class InventoryStore extends ChangeNotifier {
  InventoryStore._();
  static final instance = InventoryStore._();

  static const _key = 'inventory_v1';

  final List<StockCount> counts = [];
  bool loaded = false;

  Future<void> ensureLoaded() async {
    if (loaded) return;
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw != null) {
        counts
          ..clear()
          ..addAll([
            for (final c in (jsonDecode(raw) as List))
              if (c is Map) StockCount.fromJson(c.cast<String, dynamic>()),
          ]);
      }
    } catch (_) {}
    loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode([for (final c in counts) c.toJson()]));
  }

  StockCount? byId(String id) {
    for (final c in counts) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<StockCount> create(String name) async {
    final c = StockCount(id: shortId(8), name: name.trim());
    counts.insert(0, c);
    await _save();
    return c;
  }

  Future<void> rename(StockCount c, String name) async {
    c.name = name.trim();
    await _save();
  }

  Future<void> delete(String id) async {
    counts.removeWhere((c) => c.id == id);
    await _save();
  }

  /// مسحة وحدة: صنف جديد أو زيادة على الموجود.
  Future<StockAdd> add(StockCount c, String code,
      {String format = '', int by = 1, int? limit}) async {
    final existing = c.find(code);
    if (existing != null) {
      existing.qty = (existing.qty + by).clamp(0, 999999);
      existing.updatedAt = DateTime.now();
      // الأحدث فوق.
      c.lines
        ..remove(existing)
        ..insert(0, existing);
      await _save();
      return StockAdd.increased;
    }
    if (c.lines.length >= (limit ?? kMaxStockItems)) return StockAdd.full;
    c.lines.insert(0, StockLine(code: code, format: format, qty: by.clamp(1, 999999)));
    await _save();
    return StockAdd.added;
  }

  Future<void> setQty(StockCount c, StockLine l, int qty) async {
    l.qty = qty.clamp(0, 999999);
    l.updatedAt = DateTime.now();
    await _save();
  }

  Future<void> setName(StockCount c, StockLine l, String name) async {
    l.name = name.trim();
    await _save();
  }

  Future<void> remove(StockCount c, StockLine l) async {
    c.lines.remove(l);
    await _save();
  }

  @visibleForTesting
  void resetForTest() {
    counts.clear();
    loaded = true;
  }
}

/// صفوف الجدول للتصدير (إكسل أو CSV).
List<List<Object?>> stockRows(StockCount c) {
  String two(int n) => n.toString().padLeft(2, '0');
  String at(DateTime d) =>
      '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  return [
    [
      tr('الكود', 'Code'),
      tr('الاسم', 'Name'),
      tr('الكمية', 'Quantity'),
      tr('النوع', 'Type'),
      tr('آخر تعديل', 'Last change'),
    ],
    for (final l in c.lines.reversed)
      [l.code, l.name, l.qty, l.format, at(l.updatedAt)],
    [],
    [tr('المجموع', 'Total'), '${c.lines.length} ${tr('صنف', 'items')}', c.units],
  ];
}

Uint8List stockXlsx(StockCount c) => buildXlsx(stockRows(c),
    sheetName: c.name.isEmpty ? tr('جرد', 'Stock') : c.name,
    rtl: !isEn,
    widths: const [22, 26, 10, 12, 18]);

Uint8List stockCsv(StockCount c) => buildCsvBytes(stockRows(c));
