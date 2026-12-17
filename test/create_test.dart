import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramz_qr/data/history_store.dart';
import 'package:ramz_qr/data/pro.dart';
import 'package:ramz_qr/data/qr_item.dart';
import 'package:ramz_qr/screens/create_screen.dart';
import 'package:ramz_qr/widgets/color_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: Directionality(
          textDirection: TextDirection.rtl, child: Scaffold(body: child)),
    );

void _bigScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// ينزل لحد ما يبين العنصر بنص الشاشة (مش تحت المعاينة المثبتة).
Future<void> _reveal(WidgetTester tester, Finder f) async {
  final list = find.byType(CustomScrollView);
  for (var i = 0; i < 30 && f.evaluate().isEmpty; i++) {
    await tester.drag(list, const Offset(0, -200));
    await tester.pump();
  }
  await Scrollable.ensureVisible(tester.element(f), alignment: 0.6);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await HistoryStore.instance.load();
    Pro.instance.debugOverride = false;
  });

  test('صلّحها بيشيل تحذير المسح', () {
    const bad = QrStyle(fg: Color(0xFFDDDDDD), bg: Color(0xFFFFFFFF));
    expect(scanWarning(bad), isNotNull);
    expect(scanWarning(fixScanContrast(bad)), isNull);
    // ليموني على أسود (معكوس) يصير أسود على ليموني.
    final fixed = fixScanContrast(const QrStyle());
    expect(scanWarning(fixed), isNull);
    const grad = QrStyle(
        fg: Color(0xFF333333),
        fg2: Color(0xFF444444),
        bg: Color(0xFF222222),
        eye: Color(0xFF555555));
    expect(scanWarning(fixScanContrast(grad)), isNull);
  });

  test('قراءة الألوان السداسية', () {
    expect(parseHex('#C8F23C'), const Color(0xFFC8F23C));
    expect(parseHex('fff'), const Color(0xFFFFFFFF));
    expect(parseHex('zzz'), isNull);
    expect(colorHex(const Color(0xFF0D1014)), '#0D1014');
  });

  testWidgets('نبدأ بنوع واتساب وننشئ رمز', (tester) async {
    _bigScreen(tester);
    await tester.pumpWidget(
        _wrap(const CreateScreen(startType: QrType.whatsapp)));
    expect(find.text('رقم واتساب مع رمز الدولة'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '+962 79 000 0000');
    await tester.tap(find.text('أنشئ الرمز'));
    await tester.pumpAndSettle();
    final item = HistoryStore.instance.items.first;
    expect(item.type, QrType.whatsapp);
    expect(item.data, 'https://wa.me/962790000000');
  });

  testWidgets('المجاني: قالب برو بينحفظ بالتصميم المجاني', (tester) async {
    _bigScreen(tester);
    await tester.pumpWidget(_wrap(const CreateScreen()));
    final before = HistoryStore.instance.items.length;
    await tester.enterText(find.byType(TextField).first, 'example.com');
    await _reveal(tester, find.text('محيط'));
    await tester.tap(find.text('محيط'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أنشئ الرمز'));
    await tester.pumpAndSettle();
    expect(find.text('هذا التصميم فيه ميزات برو'), findsOneWidget);
    expect(HistoryStore.instance.items.length, before);
    await tester.tap(find.text('احفظه مجانًا'));
    await tester.pumpAndSettle();
    final item = HistoryStore.instance.items.first;
    expect(item.style.usesPro, isFalse);
    expect(item.style.fg2, isNull);
    expect(item.data, 'https://example.com');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
  });

  testWidgets('القالب يتطبّق وينحفظ مع الرمز', (tester) async {
    Pro.instance.debugOverride = true;
    _bigScreen(tester);
    await tester.pumpWidget(_wrap(const CreateScreen()));
    await tester.enterText(find.byType(TextField).first, 'example.com');
    await _reveal(tester, find.text('محيط'));
    await tester.tap(find.text('محيط'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أنشئ الرمز'));
    await tester.pumpAndSettle();
    final item = HistoryStore.instance.items.first;
    expect(item.style.fg, const Color(0xFF0061FF));
    expect(item.style.fg2, const Color(0xFF00C2D1));
    expect(item.style.eyeShape, EyeShape.leaf);
    // نخلّي تحميل الخط (لنص الإطار بالمعاينات) يخلص قبل نهاية الاختبار.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
  });

  testWidgets('تبويبات التصميم تفتح بدون أخطاء', (tester) async {
    _bigScreen(tester);
    await tester.pumpWidget(_wrap(const CreateScreen()));
    for (final t in ['الألوان', 'الأشكال', 'الشعار', 'الإطار والنص']) {
      final f = find.text(t);
      await _reveal(tester, f);
      await tester.tap(f);
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('شاشة صغيرة والنزول للأسفل بدون أخطاء', (tester) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(CreateScreen(onBack: () {})));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('أنشئ'), findsOneWidget);
  });
}
