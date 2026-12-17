import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ramz_qr/data/attendance_store.dart';
import 'package:ramz_qr/data/brand_kit.dart';
import 'package:ramz_qr/data/inventory_store.dart';
import 'package:ramz_qr/data/pro.dart';
import 'package:ramz_qr/data/settings.dart';
import 'package:ramz_qr/data/sheet_import.dart';
import 'package:ramz_qr/data/xlsx_writer.dart';
import 'package:ramz_qr/posters/poster_templates.dart';
import 'package:ramz_qr/screens/inventory_screen.dart';
import 'package:ramz_qr/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() {
    Pro.instance.debugOverride = false;
    SharedPreferences.setMockInitialValues({});
    AppSettings.instance.resetForTest();
    InventoryStore.instance.resetForTest();
    BrandKit.instance.resetForTest();
  });

  test('xlsx we write reads back with our own importer', () {
    final bytes = buildXlsx([
      ['الكود', 'الاسم', 'الكمية'],
      ['6251234567890', 'حليب <1L> & "طازج"', 12],
      ['A-1', '', 3.5],
    ], sheetName: 'جرد: [محل]', rtl: true, widths: const [20, 20, 8]);
    final t = importSheet(bytes, 'stock.xlsx');
    expect(t.rows[0], ['الكود', 'الاسم', 'الكمية']);
    expect(t.rows[1], ['6251234567890', 'حليب <1L> & "طازج"', '12']);
    expect(t.rows[2][0], 'A-1');
    expect(t.rows[2][2], '3.5');
  });

  test('csv has a BOM and quotes commas', () {
    final b = buildCsvBytes([
      ['a,b', 'x"y', 3]
    ]);
    expect(b.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
    expect(utf8.decode(b.sublist(3)), '"a,b","x""y",3');
  });

  test('numbered tickets: unique codes, padded numbers, Excel export',
      () async {
    final g = numberedGuests(120, start: 1);
    expect(g.length, 120);
    expect(g.first.name, 'تذكرة ٠٠١');
    expect(g.last.name, 'تذكرة ١٢٠');
    expect({for (final x in g) x.ticketId}.length, 120);
    final v = numberedGuests(2, label: 'VIP', start: 9);
    expect(v.map((x) => x.name), ['VIP ٠٠٩', 'VIP ٠١٠']);

    final st = AttendanceStore.instance..resetForTest();
    final e = await st.create('حفلة', DateTime(2026, 12, 20));
    await st.addGuests(e.id, g.take(3).toList());
    final ev = st.byId(e.id)!;
    await st.checkIn(ev.id, encodeTicket(ev.id, ev.guests[1].ticketId, ev.guests[1].name));
    final t = importSheet(attendanceXlsx(st.byId(e.id)!), 'a.xlsx');
    expect(t.rows.first.first, 'الاسم');
    expect(t.rows[2][3], 'نعم');
    expect(t.rows.last, ['حضر', '1', 'من', '3']);
  });

  test('westernDigits turns Arabic digits back', () {
    expect(westernDigits('١٢٣ و۴5'), '123 و45');
  });

  test('stock count: scans add up, free limit, export rows', () async {
    final s = InventoryStore.instance;
    final c = await s.create('محل');
    expect(await s.add(c, '111', format: 'ean13'), StockAdd.added);
    expect(await s.add(c, '111'), StockAdd.increased);
    expect(await s.add(c, '222', by: 5), StockAdd.added);
    expect(c.find('111')!.qty, 2);
    expect(c.units, 7);
    expect(c.lines.first.code, '222');
    for (var i = 0; i < kFreeStockItems; i++) {
      await s.add(c, 'x$i', limit: kFreeStockItems);
    }
    expect(c.lines.length, kFreeStockItems);
    expect(await s.add(c, 'new', limit: kFreeStockItems), StockAdd.full);
    // اللي موجود بيضل يزيد حتى بعد الحد.
    expect(await s.add(c, '111', limit: kFreeStockItems), StockAdd.increased);

    await s.setQty(c, c.find('111')!, -4);
    expect(c.find('111')!.qty, 0);

    final t = importSheet(stockXlsx(c), 'x.xlsx');
    expect(t.rows.first.first, 'الكود');
    expect(t.rows.last.first, 'المجموع');

    // بيتحفظ وبيرجع.
    s.loaded = false;
    s.counts.clear();
    await s.ensureLoaded();
    expect(s.byId(c.id)!.lines.length, kFreeStockItems);
  });

  test('brand palette keeps text readable and code dark', () {
    final light = brandPalette(const Color(0xFFFFF4D6), const Color(0xFFF2A93B));
    expect(light.text.computeLuminance(), lessThan(.2));
    final dark = brandPalette(const Color(0xFF1F3A5F), const Color(0xFFF2A93B));
    expect(dark.text.computeLuminance(), greaterThan(.8));
    expect(dark.code.computeLuminance(), lessThan(.2));
  });

  test('templates pick the brand only for Pro with a set brand', () async {
    final b = BrandKit.instance;
    final t = kPosterTemplates.firstWhere((t) => t.supportsBrand && t.id.startsWith('biz_'));
    expect(PosterOptions.defaultsFor(t).palette, isNot(kBrandPalette));
    await b.save(name: 'مخبز السلام', primary: const Color(0xFF6A1B1B));
    expect(b.active, isTrue);
    expect(PosterOptions.defaultsFor(t).palette, isNot(kBrandPalette));
    Pro.instance.debugOverride = true;
    expect(PosterOptions.defaultsFor(t).palette, kBrandPalette);
    expect(t.paletteAt(kBrandPalette).id, 'brand');
    Pro.instance.debugOverride = false;
  });

  testWidgets('stock screens: list, count, scan button, free note',
      (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final s = InventoryStore.instance;
    final c = await s.create('جرد المستودع');
    await s.add(c, '6251234567890', format: 'ean13', by: 4);
    await s.add(c, 'QR-77');
    await s.setName(c, c.find('6251234567890')!, 'حليب ١ لتر');

    await tester.pumpWidget(_app(const InventoryScreen()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('جرد المستودع'), findsOneWidget);
    expect(find.text('٢ صنف · ٥ قطعة'), findsOneWidget);

    await tester.pumpWidget(_app(StockCountScreen(countId: c.id)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('حليب ١ لتر'), findsOneWidget);
    expect(find.text('٤'), findsOneWidget);
    expect(find.text('امسح'), findsOneWidget);
    expect(find.textContaining('جرّبه ببلاش'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('زيد واحد').first);
    await tester.pump(const Duration(milliseconds: 200));
    expect(c.units, 6);

    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
