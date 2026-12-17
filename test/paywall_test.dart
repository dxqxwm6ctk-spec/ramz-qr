import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:ramz_qr/data/pro.dart';
import 'package:ramz_qr/data/settings.dart';
import 'package:ramz_qr/screens/paywall_screen.dart';
import 'package:ramz_qr/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(
          Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await loader.load();
  }

  final g = 'assets/google_fonts';
  await load('ReadexPro_regular', ['$g/ReadexPro-Regular.ttf']);
  await load('ReadexPro_500', ['$g/ReadexPro-Medium.ttf']);
  await load('ReadexPro_600', ['$g/ReadexPro-SemiBold.ttf']);
  await load('ReadexPro_700', ['$g/ReadexPro-Bold.ttf']);
  await load('Readex Pro', ['$g/ReadexPro-Regular.ttf']);
  await load('Marhey',
      ['assets/fonts/Marhey-Regular.ttf', 'assets/fonts/Marhey-Bold.ttf']);
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter';
  await load('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
  ]);
}

ProductDetails _p(ProPlan plan, String price, double raw) => ProductDetails(
    id: plan.productId,
    title: plan.name,
    description: '',
    price: price,
    rawPrice: raw,
    currencyCode: 'USD');

Widget _app() => MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const RepaintBoundary(
          key: ValueKey('shot'), child: PaywallScreen()),
    );

void main() {
  final shots = Platform.environment['SHOTS'] == '1';

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    if (shots) await _loadFonts();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppSettings.instance.resetForTest();
    final pro = Pro.instance
      ..debugOverride = false
      ..trialEligible = true;
    pro.products
      ..clear()
      ..[ProPlan.yearly] = _p(ProPlan.yearly, r'$14.99', 14.99)
      ..[ProPlan.monthly] = _p(ProPlan.monthly, r'$2.99', 2.99)
      ..[ProPlan.lifetime] = _p(ProPlan.lifetime, r'$29.99', 29.99);
  });

  tearDown(() => Pro.instance.products.clear());

  testWidgets('شاشة الاشتراك بالأسعار والتجربة', (tester) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    await AppSettings.instance.setThemeMode(ThemeMode.dark);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('رَمز برو'), findsWidgets);
    expect(find.text(r'$14.99', skipOffstage: false), findsOneWidget);
    expect(find.text(r'$2.99', skipOffstage: false), findsOneWidget);
    expect(find.text(r'$29.99', skipOffstage: false), findsOneWidget);
    expect(find.text('جرّب ٣ أيام مجانًا', skipOffstage: false), findsOneWidget);
    expect(find.text('استرجاع المشتريات'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // نخلّي تحميل الخطوط يخلص قبل نهاية الاختبار.
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    if (shots) {
      await tester.runAsync(() async {
        final ro = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const ValueKey('shot')));
        final img = await ro.toImage(pixelRatio: 3);
        final bd = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('/tmp/paywall-shot').createSync(recursive: true);
        File('/tmp/paywall-shot/paywall.png')
            .writeAsBytesSync(bd!.buffer.asUint8List());
      });
    }
  });
}
