import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramz_qr/data/history_store.dart';
import 'package:ramz_qr/data/qr_item.dart';
import 'package:ramz_qr/screens/history_screen.dart';
import 'package:ramz_qr/screens/result_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: Directionality(
          textDirection: TextDirection.rtl, child: Scaffold(body: child)),
    );

QrItem _item(String id,
        {QrType type = QrType.url,
        String data = 'https://example.com',
        String note = '',
        String folder = '',
        String format = 'qrCode',
        QrKind kind = QrKind.scan}) =>
    QrItem(
      id: id,
      kind: kind,
      type: type,
      title: 'عنصر $id',
      data: data,
      display: data,
      createdAt: DateTime.now(),
      note: note,
      folderId: folder,
      format: format,
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await HistoryStore.instance.load();
  });

  test('البحث يشمل الملاحظة', () {
    final it = _item('a', note: 'منيو فرع عبدون');
    expect(historyItemMatches(it, 'عبدون'), isTrue);
    expect(historyItemMatches(it, 'EXAMPLE'), isTrue);
    expect(historyItemMatches(it, 'غير موجود'), isFalse);
    expect(historyItemMatches(it, '  '), isTrue);
  });

  test('الباركود يعرض نوعه بالسطر الثاني', () {
    final b = QrItem(
      id: 'b',
      kind: QrKind.scan,
      type: QrType.product,
      title: 'باركود',
      data: '6291041500213',
      display: '6291041500213',
      createdAt: DateTime.now(),
      format: 'ean13',
    );
    expect(historySubtitle(b), 'EAN-13 · 6291041500213');
    expect(historySubtitle(_item('c')), 'https://example.com');
  });

  test('ملف التقويم يغلّف الحدث', () {
    final ics = eventIcs(
        'BEGIN:VEVENT\nSUMMARY:Party\nDTSTART:20261220T180000\nEND:VEVENT',
        uid: 'x1');
    expect(ics.startsWith('BEGIN:VCALENDAR\r\nVERSION:2.0'), isTrue);
    expect(ics, contains('UID:x1@ramz.app'));
    expect(ics, contains('DTSTAMP:'));
    expect(ics, contains('SUMMARY:Party'));
    expect(ics.trimRight().endsWith('END:VCALENDAR'), isTrue);
    expect(ics.indexOf('UID:'), greaterThan(ics.indexOf('BEGIN:VEVENT')));
  });

  testWidgets('المجلدات والملاحظات بالسجل', (tester) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final store = HistoryStore.instance;
    final f = await store.addFolder('شغل', QrFolder.colors[1]);
    await store.add(_item('1', note: 'ملاحظة مهمة', folder: f.id));
    await store
        .add(_item('2', data: 'hello', type: QrType.text, kind: QrKind.create));

    await tester.pumpWidget(_wrap(const HistoryScreen()));
    expect(find.text('شغل'), findsOneWidget);
    expect(find.text('ملاحظة مهمة'), findsOneWidget);
    expect(find.text('عنصران'), findsOneWidget);

    await tester.tap(find.text('شغل'));
    await tester.pump();
    expect(find.text('عنصر واحد'), findsOneWidget);

    // ضغط مطوّل يفتح قائمة الخيارات.
    await tester.longPress(find.text('عنصر 1'));
    await tester.pumpAndSettle();
    expect(find.text('نقل إلى مجلد'), findsOneWidget);
    expect(find.text('تعديل الملاحظة'), findsOneWidget);
  });

  testWidgets('شاشة النتيجة لكل الأنواع بدون أخطاء', (tester) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final samples = <(QrType, String, String)>[
      (QrType.url, 'https://example.com/menu', 'qrCode'),
      (QrType.wifi, 'WIFI:T:WPA;S:Home;P:12345678;;', 'qrCode'),
      (
        QrType.event,
        'BEGIN:VEVENT\nSUMMARY:Ramz\nDTSTART:20261220T180000\nEND:VEVENT',
        'qrCode'
      ),
      (QrType.sms, 'SMSTO:+962790000000:hi', 'qrCode'),
      (QrType.whatsapp, 'https://wa.me/962790000000', 'qrCode'),
      (QrType.product, '6291041500213', 'ean13'),
      (QrType.text, 'مرحبا', 'qrCode'),
    ];
    for (final (i, s) in samples.indexed) {
      final it = _item('r$i', type: s.$1, data: s.$2, format: s.$3);
      await HistoryStore.instance.add(it);
      await tester
          .pumpWidget(_wrap(ResultScreen(key: ValueKey(it.id), itemId: it.id)));
      await tester.pump();
      expect(tester.takeException(), isNull);
      if (s.$1 == QrType.product) {
        expect(find.text('ابحث عن المنتج'), findsOneWidget);
      }
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pump();
      expect(find.text('ملاحظة'), findsOneWidget);
    }
  });
}
