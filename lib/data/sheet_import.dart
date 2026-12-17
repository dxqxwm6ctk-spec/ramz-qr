import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// جدول بسيط مقروء من ملف CSV أو Excel أو نص ملصوق.
///
/// كل صف قائمة نصوص. الصفوف الفاضية تمامًا بتنشال.
class SheetTable {
  final List<List<String>> rows;
  SheetTable(List<List<String>> rows)
      : rows = [
          for (final r in rows)
            if (r.any((c) => c.trim().isNotEmpty))
              [for (final c in r) c.trim()],
        ];

  bool get isEmpty => rows.isEmpty;

  /// أكبر عدد أعمدة بأي صف.
  int get columnCount =>
      rows.fold(0, (m, r) => r.length > m ? r.length : m);

  /// خانة بأمان (فاضية إذا الصف أقصر).
  static String cell(List<String> row, int col) =>
      col >= 0 && col < row.length ? row[col] : '';

  /// تخمين: هل الصف الأول عناوين؟
  ///
  /// نعتبره عناوين إذا في أكثر من صف، وكل خاناته المعبّاة نصوص قصيرة
  /// مش أرقام ومش روابط، ومختلفة عن بعض.
  bool get looksLikeHeader {
    if (rows.length < 2) return false;
    final first = rows.first.where((c) => c.isNotEmpty).toList();
    if (first.isEmpty) return false;
    if (first.toSet().length != first.length) return false;
    for (final c in first) {
      if (c.length > 40) return false;
      if (RegExp(r'^[\d\s.,+\-/:٠-٩]+$').hasMatch(c)) return false;
      if (RegExp(r'^(https?://|www\.)', caseSensitive: false).hasMatch(c)) {
        return false;
      }
    }
    if (first.any((c) => _knownHeader(c))) return true;
    // إذا عمود فيه أرقام بالصفوف اللي بعده والصف الأول نص: غالبًا عناوين.
    final second = rows[1];
    for (var i = 0; i < first.length && i < second.length; i++) {
      if (RegExp(r'^[\d٠-٩]+$').hasMatch(second[i])) return true;
    }
    return rows.first.length > 1;
  }

  /// أسماء الأعمدة: من الصف الأول إذا عناوين، وإلا "عمود ١" …
  List<String> columnNames({
    required bool header,
    required String Function(int n) fallback,
  }) {
    return [
      for (var i = 0; i < columnCount; i++)
        header && cell(rows.first, i).isNotEmpty
            ? cell(rows.first, i)
            : fallback(i + 1),
    ];
  }

  /// الصفوف بدون العناوين.
  List<List<String>> dataRows({required bool header}) =>
      header && rows.isNotEmpty ? rows.sublist(1) : rows;

  /// يخمّن رقم العمود اللي اسمه يشبه أحد [names] (أو -1).
  int guessColumn(List<String> names, {required bool header}) {
    if (!header || rows.isEmpty) return -1;
    final first = rows.first.map(_norm).toList();
    for (final n in names) {
      final i = first.indexOf(_norm(n));
      if (i >= 0) return i;
    }
    for (final n in names) {
      final k = _norm(n);
      for (var i = 0; i < first.length; i++) {
        if (first[i].contains(k)) return i;
      }
    }
    return -1;
  }

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[ًٌٍَُِّْـ]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .trim();

  static bool _knownHeader(String c) {
    const known = [
      'name', 'title', 'label', 'code', 'link', 'url', 'id', 'phone',
      'mobile', 'number', 'no', 'sku', 'table', 'email', 'content',
      'الاسم', 'اسم', 'العنوان', 'الرمز', 'كود', 'الكود', 'رابط', 'الرابط',
      'رقم', 'الرقم', 'هاتف', 'الهاتف', 'موبايل', 'جوال', 'المحتوى',
      'طاولة', 'الطاولة', 'المنتج', 'منتج', 'الموظف', 'ملاحظة',
    ];
    final n = _norm(c);
    return known.any((k) => n == _norm(k));
  }
}

/// أسباب فشل الاستيراد (عشان نعرض رسالة مفهومة).
enum SheetError { unsupported, empty, broken }

class SheetImportException implements Exception {
  final SheetError error;
  const SheetImportException(this.error);
  @override
  String toString() => 'SheetImportException($error)';
}

/// يقرأ ملف حسب امتداده: .xlsx أو .csv/.txt/.tsv.
SheetTable importSheet(Uint8List bytes, String fileName) {
  final name = fileName.toLowerCase();
  if (bytes.isEmpty) throw const SheetImportException(SheetError.empty);
  final isZip = bytes.length > 4 && bytes[0] == 0x50 && bytes[1] == 0x4B;
  if (name.endsWith('.xlsx') || name.endsWith('.xlsm') || isZip) {
    if (!isZip) throw const SheetImportException(SheetError.broken);
    final t = parseXlsx(bytes);
    if (t.isEmpty) throw const SheetImportException(SheetError.empty);
    return t;
  }
  if (name.endsWith('.xls') || name.endsWith('.numbers') ||
      name.endsWith('.ods')) {
    throw const SheetImportException(SheetError.unsupported);
  }
  final t = parseCsv(decodeText(bytes));
  if (t.isEmpty) throw const SheetImportException(SheetError.empty);
  return t;
}

// ───────────────────────── النصوص ─────────────────────────

/// يحوّل بايتات ملف نصي لنص: UTF-8 (مع أو بدون BOM)، UTF-16،
/// وإذا فشل UTF-8 نجرب Windows-1256 (إكسل العربي على ويندوز).
String decodeText(Uint8List b) {
  if (b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) {
    return utf8.decode(b.sublist(3), allowMalformed: true);
  }
  if (b.length >= 2 && b[0] == 0xFF && b[1] == 0xFE) {
    return _utf16(b.sublist(2), little: true);
  }
  if (b.length >= 2 && b[0] == 0xFE && b[1] == 0xFF) {
    return _utf16(b.sublist(2), little: false);
  }
  try {
    return utf8.decode(b);
  } on FormatException {
    return _cp1256(b);
  }
}

String _utf16(Uint8List b, {required bool little}) {
  final units = <int>[];
  for (var i = 0; i + 1 < b.length; i += 2) {
    units.add(little ? b[i] | (b[i + 1] << 8) : (b[i] << 8) | b[i + 1]);
  }
  return String.fromCharCodes(units);
}

const _cp1256High =
    '€پ‚ƒ„…†‡ˆ‰ٹ‹'
    'Œچژڈگ‘’“”•–—'
    'ک™ڑ›œ‌‍ں ،¢£'
    '¤¥¦§¨©ھ«¬­®¯'
    '°±²³´µ¶·¸¹؛»'
    '¼½¾؟ہءآأؤإئا'
    'بةتثجحخدذرزس'
    'شصض×طظعغـفقك'
    'àلâمنهوçèéêë'
    'ىيîïًٌٍَôُِ÷'
    'ّùْûü‎‏ے';

String _cp1256(Uint8List b) {
  final sb = StringBuffer();
  for (final x in b) {
    sb.write(x < 0x80 ? String.fromCharCode(x) : _cp1256High[x - 0x80]);
  }
  return sb.toString();
}

// ───────────────────────── CSV ─────────────────────────

/// يخمّن الفاصل من أول سطر (خارج علامات التنصيص): فاصلة، فاصلة منقوطة،
/// أو تاب. (الفاصلة العربية «،» ما بنعتبرها فاصل لأنها بتيجي بالجمل.)
String guessDelimiter(String text) {
  final counts = {',': 0, ';': 0, '\t': 0};
  var quoted = false;
  // نمشي حرف حرف بدون ما نقسم كل الملف (الملفات الكبيرة بتصير بطيئة).
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (ch == '"') quoted = !quoted;
    if (!quoted && (ch == '\n' || ch == '\r')) break;
    if (!quoted && counts.containsKey(ch)) counts[ch] = counts[ch]! + 1;
  }
  var best = ',';
  var max = 0;
  counts.forEach((k, v) {
    if (v > max) {
      max = v;
      best = k;
    }
  });
  return best;
}

/// يقرأ نص CSV: يدعم الخانات بين "…" (فيها فواصل وأسطر جديدة و"" للتنصيص)،
/// وأي نهاية سطر (\n أو \r\n أو \r)، وBOM ببداية النص.
SheetTable parseCsv(String text, {String? delimiter}) {
  if (text.startsWith('﻿')) text = text.substring(1);
  final d = delimiter ?? guessDelimiter(text);
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  var i = 0;
  void endCell() {
    row.add(cell.toString());
    cell.clear();
  }

  void endRow() {
    endCell();
    rows.add(row);
    row = <String>[];
  }

  while (i < text.length) {
    final ch = text[i];
    if (quoted) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i += 2;
          continue;
        }
        quoted = false;
      } else {
        cell.write(ch);
      }
      i++;
      continue;
    }
    if (ch == '"' && cell.toString().trim().isEmpty) {
      cell.clear();
      quoted = true;
    } else if (ch == d) {
      endCell();
    } else if (ch == '\r' || ch == '\n') {
      endRow();
      if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
    } else {
      cell.write(ch);
    }
    i++;
  }
  if (cell.isNotEmpty || row.isNotEmpty) endRow();
  return SheetTable(rows);
}

/// يكتب خانة CSV (مع تنصيص إذا لزم).
String csvCell(String s) {
  final needs = s.contains(RegExp(r'[",;\n\r]'));
  final v = s.replaceAll('"', '""');
  return needs ? '"$v"' : v;
}

/// يبني ملف CSV كامل مع BOM (حتى يفتحه إكسل بالعربي صح).
String buildCsv(List<List<String>> rows) {
  final b = StringBuffer('﻿');
  for (final r in rows) {
    b.write(r.map(csvCell).join(','));
    b.write('\r\n');
  }
  return b.toString();
}

// ───────────────────────── Excel (.xlsx) ─────────────────────────

/// يقرأ أول ورقة من ملف .xlsx (هو ملف zip فيه XML).
SheetTable parseXlsx(Uint8List bytes) {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const SheetImportException(SheetError.broken);
  }

  String? read(String path) {
    final f = zip.find(path);
    final data = f?.readBytes();
    if (data == null) return null;
    return utf8.decode(data, allowMalformed: true);
  }

  // النصوص المشتركة.
  final shared = <String>[];
  final ss = read('xl/sharedStrings.xml');
  if (ss != null) {
    try {
      final doc = XmlDocument.parse(ss);
      for (final si in doc.findAllElements('si')) {
        shared.add(_runText(si));
      }
    } catch (_) {
      throw const SheetImportException(SheetError.broken);
    }
  }

  final sheetXml = read(_firstSheetPath(read)) ?? read('xl/worksheets/sheet1.xml');
  if (sheetXml == null) throw const SheetImportException(SheetError.broken);

  final XmlDocument doc;
  try {
    doc = XmlDocument.parse(sheetXml);
  } catch (_) {
    throw const SheetImportException(SheetError.broken);
  }

  final rows = <List<String>>[];
  var nextRow = 1;
  for (final r in doc.findAllElements('row')) {
    final rIndex = int.tryParse(r.getAttribute('r') ?? '') ?? nextRow;
    // صفوف فاضية بالنص: نحافظ على الترتيب بس ما بنضيفها (بتنشال لاحقًا).
    nextRow = rIndex + 1;
    final cells = <String>[];
    var nextCol = 0;
    for (final c in r.findElements('c')) {
      final ref = c.getAttribute('r');
      final col = ref == null ? nextCol : _colIndex(ref);
      nextCol = col + 1;
      while (cells.length < col) {
        cells.add('');
      }
      final type = c.getAttribute('t');
      String v;
      if (type == 'inlineStr') {
        final isEl = c.getElement('is');
        v = isEl == null ? '' : _runText(isEl);
      } else {
        final raw = c.getElement('v')?.innerText ?? '';
        if (type == 's') {
          final i = int.tryParse(raw);
          v = i != null && i >= 0 && i < shared.length ? shared[i] : '';
        } else if (type == 'b') {
          v = raw == '1' ? 'TRUE' : 'FALSE';
        } else if (type == 'str' || type == 'e') {
          v = raw;
        } else {
          v = _cleanNumber(raw);
        }
      }
      if (col < cells.length) {
        cells[col] = v;
      } else {
        cells.add(v);
      }
    }
    rows.add(cells);
  }
  return SheetTable(rows);
}

/// مسار أول ورقة حسب workbook.xml وعلاقاته (مش دايمًا sheet1.xml).
String _firstSheetPath(String? Function(String) read) {
  const fallback = 'xl/worksheets/sheet1.xml';
  try {
    final wb = read('xl/workbook.xml');
    final rels = read('xl/_rels/workbook.xml.rels');
    if (wb == null || rels == null) return fallback;
    final sheet = XmlDocument.parse(wb).findAllElements('sheet').firstOrNull;
    if (sheet == null) return fallback;
    String? rid;
    for (final a in sheet.attributes) {
      if (a.name.local == 'id') rid = a.value;
    }
    if (rid == null) return fallback;
    for (final rel in XmlDocument.parse(rels).findAllElements('Relationship')) {
      if (rel.getAttribute('Id') == rid) {
        var target = rel.getAttribute('Target') ?? '';
        if (target.isEmpty) return fallback;
        if (target.startsWith('/')) return target.substring(1);
        return target.startsWith('xl/') ? target : 'xl/$target';
      }
    }
  } catch (_) {}
  return fallback;
}

/// نص الخانة (يتجاهل نطق الحروف الياباني rPh).
String _runText(XmlElement el) {
  final sb = StringBuffer();
  for (final t in el.findAllElements('t')) {
    final parent = t.parentElement;
    if (parent != null && parent.name.local == 'rPh') continue;
    if (parent?.parentElement?.name.local == 'rPh') continue;
    sb.write(t.innerText);
  }
  return sb.toString();
}

/// "AB12" → ٢٧ (من الصفر).
int _colIndex(String ref) {
  var n = 0;
  for (final ch in ref.toUpperCase().codeUnits) {
    if (ch < 65 || ch > 90) break;
    n = n * 26 + (ch - 64);
  }
  return n == 0 ? 0 : n - 1;
}

/// أرقام إكسل: 12.0 → 12، و 1.2E+3 → 1200 (للأكواد الطويلة).
String _cleanNumber(String raw) {
  if (raw.isEmpty) return raw;
  final d = double.tryParse(raw);
  if (d == null) return raw;
  if (d == d.roundToDouble() && d.abs() < 1e15) return d.toInt().toString();
  return raw;
}
