import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramz_qr/theme.dart';
import 'package:ramz_qr/data/history_store.dart';
import 'package:ramz_qr/data/qr_item.dart';
import 'package:ramz_qr/screens/result_screen.dart';
import 'package:ramz_qr/screens/create_screen.dart';
import 'package:ramz_qr/screens/history_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget child) => MaterialApp(
      // ثيم بدون الخط المضمّن، حتى ما ينتظر الاختبار تحميل الخط.
      theme: ThemeData.dark(useMaterial3: true),
      home: Directionality(
          textDirection: TextDirection.rtl, child: Scaffold(body: child)),
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await HistoryStore.instance.load();
    await HistoryStore.instance.clear();
  });

  testWidgets('شاشة الإنشاء تنشئ رمزًا وتحفظه في السجل', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(const CreateScreen()));
    expect(find.text('إنشاء رمز جديد'), findsOneWidget);
    expect(find.text('معاينة مباشرة'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'example.com/menu');
    await tester.tap(find.text('أنشئ الرمز'));
    await tester.pumpAndSettle();

    expect(HistoryStore.instance.items, hasLength(1));
    expect(HistoryStore.instance.items.first.data, 'https://example.com/menu');
    expect(find.text('رمزك جاهز'), findsOneWidget);
    expect(find.text('تم الحفظ في السجل'), findsOneWidget);
  });

  testWidgets('السجل الفاضي يعرض رسالة', (tester) async {
    await tester.pumpWidget(_wrap(const HistoryScreen()));
    expect(find.text('لا توجد عناصر'), findsOneWidget);
    expect(find.text('لا يوجد شيء هنا'), findsOneWidget);
  });

  testWidgets('السجل والتذكرة على شاشة صغيرة بدون أخطاء', (tester) async {
    tester.view.physicalSize = const Size(720, 1280); // 360×640
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    for (final (i, t) in QrType.values.indexed) {
      await HistoryStore.instance.add(QrItem(
        id: 'i$i',
        kind: i.isEven ? QrKind.scan : QrKind.create,
        type: t,
        title: 'عنصر رقم $i باسم طويل شوي حتى نجرب القص',
        data: 'https://example.com/$i',
        display: 'example.com/$i',
        createdAt: now.subtract(Duration(hours: i * 10)),
        favorite: i == 2,
      ));
    }

    await tester.pumpWidget(_wrap(const HistoryScreen()));
    expect(find.textContaining(arDigits(QrType.values.length)), findsWidgets);
    final fav = find.text('المفضلة', skipOffstage: false);
    await tester.ensureVisible(fav);
    await tester.pump();
    await tester.tap(fav);
    await tester.pump();
    expect(find.text('عنصر واحد'), findsOneWidget);

    await tester
        .pumpWidget(_wrap(const ResultScreen(itemId: 'i1', justSaved: true)));
    await tester.pump();
    expect(find.text('رمزك جاهز'), findsOneWidget);
    expect(find.text('نسخ النص', skipOffstage: false), findsOneWidget);
  });
}
