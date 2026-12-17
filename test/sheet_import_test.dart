import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramz_qr/data/settings.dart';
import 'package:ramz_qr/data/sheet_import.dart';
import 'package:ramz_qr/data/sheet_pdf.dart';

/// يبني ملف xlsx صغير (نفس بنية إكسل الحقيقية) داخل الاختبار.
Uint8List buildXlsx({bool withWorkbook = true}) {
  final a = Archive();
  void add(String name, String text) =>
      a.add(ArchiveFile.bytes(name, utf8.encode(text)));
  add('[Content_Types].xml',
      '<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"/>');
  if (withWorkbook) {
    add('xl/workbook.xml',
        '<?xml version="1.0" encoding="UTF-8"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="الضيوف" sheetId="1" r:id="rId7"/></sheets></workbook>');
    add('xl/_rels/workbook.xml.rels',
        '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId7" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/guests.xml"/></Relationships>');
  }
  add('xl/sharedStrings.xml',
      '<?xml version="1.0" encoding="UTF-8"?><sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="5" uniqueCount="5">'
      '<si><t>الاسم</t></si>'
      '<si><t>الهاتف</t></si>'
      '<si><t>سارة أحمد</t></si>'
      '<si><r><t>محمد </t></r><r><rPr><b/></rPr><t>علي</t></r></si>'
      '<si><t xml:space="preserve">Lina, "Jr" </t></si>'
      '</sst>');
  final sheet =
      '<?xml version="1.0" encoding="UTF-8"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>'
      '<row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c></row>'
      '<row r="2"><c r="A2" t="s"><v>2</v></c><c r="B2"><v>962790000000</v></c></row>'
      '<row r="4"><c r="A4" t="s"><v>3</v></c><c r="C4" t="inlineStr"><is><t>ملاحظة</t></is></c></row>'
      '<row r="5"><c r="B5"><v>1.2E+3</v></c><c r="A5" t="s"><v>4</v></c></row>'
      '</sheetData></worksheet>';
  add(withWorkbook ? 'xl/worksheets/guests.xml' : 'xl/worksheets/sheet1.xml',
      sheet);
  return ZipEncoder().encodeBytes(a);
}

void main() {
  setUp(() => AppSettings.instance.resetForTest());

  group('CSV', () {
    test('فواصل وعلامات تنصيص وأسطر جديدة وعربي', () {
      final t = parseCsv(
          'الاسم,الرابط\r\n"أحمد, الأول",https://a.co\n"سطر\nثاني","قال ""مرحبا"""\n\n');
      expect(t.rows.length, 3);
      expect(t.rows[1], ['أحمد, الأول', 'https://a.co']);
      expect(t.rows[2], ['سطر\nثاني', 'قال "مرحبا"']);
      expect(t.looksLikeHeader, isTrue);
    });

    test('فاصلة منقوطة (إكسل الأوروبي) و BOM', () {
      final bytes = Uint8List.fromList(
          [0xEF, 0xBB, 0xBF, ...utf8.encode('كود;اسم\nA1;طاولة ١\nA2;طاولة ٢')]);
      final t = importSheet(bytes, 'tables.csv');
      expect(t.rows.first, ['كود', 'اسم']);
      expect(t.rows[2], ['A2', 'طاولة ٢']);
      expect(t.columnNames(header: true, fallback: (n) => 'عمود $n'),
          ['كود', 'اسم']);
      expect(t.dataRows(header: true).length, 2);
    });

    test('تاب و UTF-16 (نص يونيكود من إكسل)', () {
      final text = 'name\tcode\nسامي\t42';
      final units = <int>[0xFF, 0xFE];
      for (final u in text.codeUnits) {
        units
          ..add(u & 0xFF)
          ..add(u >> 8);
      }
      final t = importSheet(Uint8List.fromList(units), 'x.txt');
      expect(t.rows[1], ['سامي', '42']);
    });

    test('Windows-1256 للملفات العربية القديمة', () {
      // "مرحبا,1" بترميز ويندوز العربي.
      final b = Uint8List.fromList([0xE3, 0xD1, 0xCD, 0xC8, 0xC7, 0x2C, 0x31]);
      expect(parseCsv(decodeText(b)).rows.first, ['مرحبا', '1']);
    });

    test('سطر واحد بدون عناوين', () {
      final t = parseCsv('https://ramz.app/1\nhttps://ramz.app/2');
      expect(t.looksLikeHeader, isFalse);
      expect(t.columnCount, 1);
      expect(t.dataRows(header: false).length, 2);
    });

    test('كتابة CSV مع BOM وتنصيص', () {
      final s = buildCsv([
        ['a,b', 'قال "لا"'],
      ]);
      expect(s, '﻿"a,b","قال ""لا"""\r\n');
      expect(parseCsv(s).rows.first, ['a,b', 'قال "لا"']);
    });
  });

  group('Excel', () {
    test('يقرأ أول ورقة حسب workbook والنصوص المشتركة', () {
      final t = importSheet(buildXlsx(), 'guests.xlsx');
      expect(t.rows.length, 4);
      expect(t.rows[0], ['الاسم', 'الهاتف']);
      expect(t.rows[1], ['سارة أحمد', '962790000000']);
      expect(t.rows[2], ['محمد علي', '', 'ملاحظة']);
      expect(t.rows[3], ['Lina, "Jr"', '1200']);
      expect(t.looksLikeHeader, isTrue);
      expect(t.guessColumn(['phone', 'الهاتف'], header: true), 1);
      expect(t.guessColumn(['name', 'الاسم'], header: true), 0);
    });

    test('بدون workbook.xml بيرجع لـ sheet1.xml', () {
      final t = importSheet(buildXlsx(withWorkbook: false), 'x.xlsx');
      expect(t.rows[1].first, 'سارة أحمد');
    });

    test('ملفات مش مدعومة أو خربانة', () {
      expect(() => importSheet(Uint8List.fromList([1, 2, 3]), 'a.xls'),
          throwsA(isA<SheetImportException>()));
      expect(
          () => importSheet(
              Uint8List.fromList([0x50, 0x4B, 3, 4, 9, 9, 9]), 'a.xlsx'),
          throwsA(isA<SheetImportException>()));
      expect(() => importSheet(Uint8List(0), 'a.csv'),
          throwsA(isA<SheetImportException>()));
    });
  });

  testWidgets('ورقة PDF بالعربي بتنبني بدون أخطاء', (tester) async {
    final codes = [
      for (var i = 1; i <= 25; i++)
        SheetCode('https://ramz.app/t/$i', label: 'طاولة رقم $i', number: i),
      SheetCode('x' * 4000, label: 'طويل', number: 26),
    ];
    expect(qrFits('x' * 4000), isFalse);
    expect(qrFits('مرحبا'), isTrue);
    await tester.runAsync(() async {
      final kit = PdfTextKit(scale: 2);
      final l = await kit.render('مرحبا بالجميع', size: 12);
      expect(l.image, isNotNull);
      expect(l.width, greaterThan(0));
      expect(identical(await kit.render('مرحبا بالجميع', size: 12), l), isTrue);
      for (final g in SheetGrid.values) {
        final pdf = await buildQrSheetPdf(codes,
            grid: g, showNumber: true, title: 'قائمة الطاولات', kit: kit);
        expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
      }
    });
  });

  testWidgets('ورقة ستيكرات مرقّمة', (tester) async {
    final codes = [
      for (var i = 1; i <= 70; i++)
        SheetCode('INV-${'$i'.padLeft(3, '0')}',
            label: 'INV-${'$i'.padLeft(3, '0')}', number: i),
    ];
    await tester.runAsync(() async {
      for (final g in SheetGrid.stickers) {
        expect(g.sticker, isTrue);
        final pdf = await buildQrSheetPdf(codes,
            grid: g, showNumber: true, title: 'ستيكرات', kit: PdfTextKit(scale: 3));
        expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
        const out = String.fromEnvironment('STICKER_SAMPLES');
        if (out.isNotEmpty) File('$out/${g.name}.pdf').writeAsBytesSync(pdf);
      }
    });
    for (final g in SheetGrid.sheets) {
      expect(g.sticker, isFalse);
    }
  });
}
