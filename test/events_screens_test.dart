import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ramz_qr/data/attendance_store.dart';
import 'package:ramz_qr/data/pro.dart';
import 'package:ramz_qr/data/settings.dart';
import 'package:ramz_qr/data/treasure_hunt.dart';
import 'package:ramz_qr/screens/attendance_screen.dart';
import 'package:ramz_qr/screens/bulk_create_screen.dart';
import 'package:ramz_qr/screens/paywall_screen.dart';
import 'package:ramz_qr/screens/tools_screen.dart';
import 'package:ramz_qr/screens/treasure_hunt_screen.dart';
import 'package:ramz_qr/theme.dart';
import 'package:ramz_qr/widgets/event_kit.dart';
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

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

/// يشيل الشاشة ويخلّص أي حركة شغّالة.
Future<void> _done(WidgetTester tester) async {
  // الخطوط بتتحمّل بالخلفية: نستنّاها حتى ما يضل إطار معلّق.
  await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)));
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() async {
    Pro.instance.debugOverride = false;
    SharedPreferences.setMockInitialValues({});
    AppSettings.instance.resetForTest();
    AttendanceStore.instance.resetForTest();
    HuntStore.instance.resetForTest();
  });

  for (final dark in [true, false]) {
    testWidgets('الأدوات فيها قسم الفعاليات ${dark ? 'داكن' : 'فاتح'}',
        (tester) async {
      await _phone(tester);
      await AppSettings.instance
          .setThemeMode(dark ? ThemeMode.dark : ThemeMode.light);
      await tester.pumpWidget(_app(const Scaffold(body: ToolsScreen())));
      await _settle(tester);
      await tester.scrollUntilVisible(find.text('لعبة الكنز'), 300,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('لعبة الكنز'));
      await _settle(tester);
      expect(find.text('للفعاليات والمشاريع'), findsOneWidget);
      expect(find.text('إنشاء بالجملة'), findsOneWidget);
      expect(find.text('الحضور'), findsOneWidget);
      await tester.ensureVisible(find.text('الحضور'));
      await _settle(tester);
      await tester.tap(find.text('الحضور'));
      await _settle(tester);
      expect(find.byType(AttendanceScreen), findsOneWidget);
      expect(find.text('ما في فعاليات لسا'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _done(tester);
    await _done(tester);
    });
  }

  testWidgets('إنشاء بالجملة: لصق قائمة ومعاينة والحد الأقصى', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_app(const BulkCreateScreen()));
    await _settle(tester);
    expect(find.text('إنشاء بالجملة'), findsOneWidget);
    expect(find.text('كيف بتشتغل؟'), findsOneWidget);

    await tester.tap(find.text('الصق قائمة'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField).first,
        'الرابط,الاسم\nhttps://a.co/1, طاولة ١\nhttps://a.co/2, طاولة ٢\n,فاضي');
    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester);
    expect(find.text('رح يطلع ٢ رمز'), findsOneWidget);
    expect(find.text('اطبع ٢ رمز'), findsOneWidget);
    expect(find.textContaining('سطر فاضي'), findsOneWidget);
    // العمود الثاني مختار كاسم تلقائيًا، وبالمعاينة.
    expect(find.text('طاولة ١'), findsWidgets);

    // تغيير عمود المحتوى للاسم.
    await tester.tap(find.widgetWithText(PickChip, 'الاسم').first);
    await _settle(tester);
    expect(find.text('رح يطلع ٣ رمز'), findsOneWidget);

    final many = List.generate(kMaxBulkCodes + 12, (i) => 'https://a.co/$i')
        .join('\n');
    await tester.enterText(find.byType(TextField).first, many);
    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester);
    expect(find.text('اطبع ٥٠٠ رمز'), findsOneWidget);
    expect(find.textContaining('الحد ٥٠٠ رمز بالمرة'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _done(tester);
  });

  testWidgets('الحضور: فعالية جديدة وضيوف وتسجيل يدوي وبحث', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_app(const AttendanceScreen()));
    await _settle(tester);
    expect(find.text('ما في فعاليات لسا'), findsOneWidget);

    await tester.tap(find.text('فعالية جديدة'));
    await _settle(tester);
    await tester.tap(find.text('أنشئ الفعالية'));
    await _settle(tester);
    expect(find.text('اكتب اسم للفعالية'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'حفلة التخرّج');
    await tester.tap(find.text('أنشئ الفعالية'));
    await _settle(tester);
    expect(find.byType(EventScreen), findsOneWidget);
    expect(find.text('حضر ٠ من ٠'), findsOneWidget);
    expect(find.text('ما في ضيوف لسا'), findsOneWidget);

    final store = AttendanceStore.instance;
    final e = store.events.single;
    await tester.runAsync(() =>
        store.addGuests(e.id, guestsFromLines('سارة أحمد\nعمر، 0791234567')));
    await _settle(tester);
    expect(find.text('حضر ٠ من ٢'), findsOneWidget);
    expect(find.text('سارة أحمد'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.radio_button_unchecked_rounded).first);
    await _settle(tester);
    expect(find.text('حضر ١ من ٢'), findsOneWidget);
    expect(store.byId(e.id)!.guests.first.manual, isTrue);

    await tester.enterText(find.byType(TextField), 'عمر');
    await _settle(tester);
    expect(find.text('سارة أحمد'), findsNothing);
    expect(find.text('عمر'), findsWidgets);

    // الرجوع للقائمة: الفعالية والعدّاد ظاهرين.
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await _settle(tester);
    expect(find.text('حفلة التخرّج'), findsOneWidget);
    expect(find.textContaining('حضر ١ من ٢'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _done(tester);
  });

  testWidgets('لعبة الكنز: قالب ومحرّر وأفكار وترتيب', (tester) async {
    Pro.instance.debugOverride = true;
    await _phone(tester);
    await tester.pumpWidget(_app(const TreasureHuntScreen()));
    await _settle(tester);
    expect(find.text('ابدأ من قالب جاهز'), findsOneWidget);
    expect(find.text('ما عندك ألعاب لسا'), findsOneWidget);

    await tester.tap(find.text('كنز بالبيت'));
    await _settle(tester);
    expect(find.byType(HuntEditorScreen), findsOneWidget);
    final store = HuntStore.instance;
    final h = store.hunts.single;
    expect(h.total, 5);
    expect(find.text('لازم بالترتيب'), findsOneWidget);
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('الكنز 🏆 (آخر محطة)'), 200,
        scrollable: list);
    expect(find.text('الكنز 🏆 (آخر محطة)'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('لازم بالترتيب'), -200,
        scrollable: list);

    await tester.tap(find.byType(Switch));
    await _settle(tester);
    expect(store.byId(h.id)!.strict, isFalse);

    await tester.scrollUntilVisible(find.text('من الأفكار'), 300,
        scrollable: list);
    await tester.ensureVisible(find.text('من الأفكار'));
    await _settle(tester);
    await tester.tap(find.text('من الأفكار'));
    await _settle(tester);
    expect(find.text('أفكار ألغاز'), findsOneWidget);
    await tester.tap(find.textContaining('الجواب:').first);
    await _settle(tester);
    expect(store.byId(h.id)!.total, 6);

    await tester.enterText(find.byType(TextField).first, 'كنز عيد ميلاد سلمى');
    await tester.pump(const Duration(milliseconds: 500));
    await _settle(tester);
    expect(store.byId(h.id)!.title, 'كنز عيد ميلاد سلمى');

    // نحذف محطة مع تأكيد.
    await tester.scrollUntilVisible(find.byTooltip('احذف المحطة').first, -300,
        scrollable: list);
    await tester.tap(find.byTooltip('احذف المحطة').first);
    await _settle(tester);
    await tester.tap(find.text('احذف'));
    await _settle(tester);
    expect(store.byId(h.id)!.total, 5);

    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await _settle(tester);
    expect(find.text('كنز عيد ميلاد سلمى'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _done(tester);
  });

  testWidgets('المجاني: محطة زيادة عن ٣ بتفتح شاشة برو', (tester) async {
    await tester.pumpWidget(_app(const TreasureHuntScreen()));
    await _settle(tester);
    await tester.tap(find.text('كنز بالبيت'));
    await _settle(tester);
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('من الأفكار'), 300,
        scrollable: list);
    await tester.ensureVisible(find.text('من الأفكار'));
    await _settle(tester);
    await tester.tap(find.text('من الأفكار'));
    await _settle(tester);
    expect(find.byType(PaywallScreen), findsOneWidget);
    expect(find.text('أفكار ألغاز'), findsNothing);
  });
}
