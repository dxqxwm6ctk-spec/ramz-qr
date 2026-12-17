import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// ملف إكسل (xlsx) بسيط بورقة وحدة، بدون أي مكتبة إضافية.
/// الأرقام بتنكتب كأرقام (عشان تنجمع بإكسل)، والباقي نصوص.
Uint8List buildXlsx(
  List<List<Object?>> rows, {
  String sheetName = 'Sheet1',
  bool rtl = false,
  List<double>? widths,
}) {
  String esc(String s) => const HtmlEscape(HtmlEscapeMode.element)
      .convert(s)
      .replaceAll('"', '&quot;')
      // محارف التحكم ممنوعة بـ XML.
      .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');

  String col(int i) {
    var n = i + 1;
    var s = '';
    while (n > 0) {
      final m = (n - 1) % 26;
      s = String.fromCharCode(65 + m) + s;
      n = (n - 1) ~/ 26;
    }
    return s;
  }

  final sheet = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write(
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">')
    ..write('<sheetViews><sheetView workbookViewId="0"')
    ..write(rtl ? ' rightToLeft="1"' : '')
    ..write('><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>')
    ..write('</sheetView></sheetViews>');
  if (widths != null && widths.isNotEmpty) {
    sheet.write('<cols>');
    for (final (i, w) in widths.indexed) {
      sheet.write('<col min="${i + 1}" max="${i + 1}" width="$w" customWidth="1"/>');
    }
    sheet.write('</cols>');
  }
  sheet.write('<sheetData>');
  for (final (r, row) in rows.indexed) {
    sheet.write('<row r="${r + 1}">');
    for (final (c, v) in row.indexed) {
      if (v == null || (v is String && v.isEmpty)) continue;
      final ref = '${col(c)}${r + 1}';
      final style = r == 0 ? ' s="1"' : '';
      if (v is num && v.isFinite) {
        sheet.write('<c r="$ref"$style><v>$v</v></c>');
      } else {
        sheet.write(
            '<c r="$ref" t="inlineStr"$style><is><t xml:space="preserve">${esc('$v')}</t></is></c>');
      }
    }
    sheet.write('</row>');
  }
  sheet.write('</sheetData></worksheet>');

  final safeName = sheetName
      .replaceAll(RegExp(r'[\\/*?:\[\]]'), ' ')
      .trim();
  final name = esc(safeName.isEmpty
      ? 'Sheet1'
      : (safeName.length > 31 ? safeName.substring(0, 31) : safeName));

  const contentTypes =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '</Types>';
  const rels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>';
  final workbook = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets><sheet name="$name" sheetId="1" r:id="rId1"/></sheets></workbook>';
  const workbookRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>';
  // نمط ١ = خط عريض لسطر العناوين.
  const styles = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><name val="Calibri"/></font></fonts>'
      '<fills count="2"><fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill></fills>'
      '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="2"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/></cellXfs>'
      '</styleSheet>';

  final archive = Archive()
    ..add(ArchiveFile.string('[Content_Types].xml', contentTypes))
    ..add(ArchiveFile.string('_rels/.rels', rels))
    ..add(ArchiveFile.string('xl/workbook.xml', workbook))
    ..add(ArchiveFile.string('xl/_rels/workbook.xml.rels', workbookRels))
    ..add(ArchiveFile.string('xl/styles.xml', styles))
    ..add(ArchiveFile.string('xl/worksheets/sheet1.xml', sheet.toString()));
  return ZipEncoder().encodeBytes(archive);
}

/// CSV مع BOM عشان إكسل يقرا العربي صح.
Uint8List buildCsvBytes(List<List<Object?>> rows) {
  String cell(Object? v) {
    final s = v == null ? '' : '$v';
    if (s.contains(RegExp(r'[",\n\r]'))) return '"${s.replaceAll('"', '""')}"';
    return s;
  }

  final body = rows.map((r) => r.map(cell).join(',')).join('\r\n');
  return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(body)]);
}
