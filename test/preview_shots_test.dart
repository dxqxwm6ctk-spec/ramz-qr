import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:ramz_qr/data/history_store.dart';
import 'package:ramz_qr/data/pro.dart';
import 'package:ramz_qr/data/qr_item.dart';
import 'package:ramz_qr/data/settings.dart';
import 'package:ramz_qr/design/design_samples.dart';
import 'package:ramz_qr/native/capture_guard.dart';
import 'package:ramz_qr/screens/create_screen.dart';
import 'package:ramz_qr/screens/design_editor_screen.dart';
import 'package:ramz_qr/screens/home_shell.dart';
import 'package:ramz_qr/screens/nav.dart';
import 'package:ramz_qr/screens/paywall_screen.dart';
import 'package:ramz_qr/screens/poster_studio_screen.dart';
import 'package:ramz_qr/posters/poster_templates.dart';
import 'package:ramz_qr/screens/result_screen.dart';
import 'package:ramz_qr/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// صور معاينة نسخة 1.4 للمراجعة: PREVIEW=1 flutter test test/preview_shots_test.dart
Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(
          Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await loader.load();
  }

  const g = 'assets/google_fonts';
  await load('ReadexPro_300', ['$g/ReadexPro-Light.ttf']);
  await load('ReadexPro_regular', ['$g/ReadexPro-Regular.ttf']);
  await load('ReadexPro_500', ['$g/ReadexPro-Medium.ttf']);
  await load('ReadexPro_600', ['$g/ReadexPro-SemiBold.ttf']);
  await load('ReadexPro_700', ['$g/ReadexPro-Bold.ttf']);
  await load('ReadexPro_800', ['$g/ReadexPro-Bold.ttf']);
  await load('ReadexPro_900', ['$g/ReadexPro-Bold.ttf']);
  await load('Readex Pro', ['$g/ReadexPro-Regular.ttf']);
  await load('Readex', [
    '$g/ReadexPro-Regular.ttf',
    '$g/ReadexPro-Medium.ttf',
    '$g/ReadexPro-SemiBold.ttf',
    '$g/ReadexPro-Bold.ttf'
  ]);
  await load('Amiri',
      ['assets/fonts/Amiri-Regular.ttf', 'assets/fonts/Amiri-Bold.ttf']);
  await load('Marhey',
      ['assets/fonts/Marhey-Regular.ttf', 'assets/fonts/Marhey-Bold.ttf']);
  await load('Lalezar', ['assets/fonts/Lalezar-Regular.ttf']);
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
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

Widget _wrap(Widget child, String lang) => RepaintBoundary(
    key: const ValueKey('shot'),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: Locale(lang),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    ));

void main() {
  final on = Platform.environment['PREVIEW'] != null;

  QrItem links(String lang) => QrItem(
        id: 'p-links',
        kind: QrKind.create,
        type: QrType.links,
        title: lang == 'en' ? 'Ramz Cafe' : 'مقهى رَمز',
        data: 'BEGIN:VCARD\nVERSION:3.0\nFN:Ramz Cafe\n'
            'URL;TYPE=INSTAGRAM:https://instagram.com/ramz.cafe\n'
            'TEL;TYPE=CELL:+962790000000\n'
            'URL;TYPE=TIKTOK:https://www.tiktok.com/@ramzcafe\nEND:VCARD',
        display: lang == 'en' ? 'Ramz Cafe' : 'مقهى رَمز',
        createdAt: DateTime(2026, 12, 17, 18, 30),
        style: const QrStyle(
            fg: Color(0xFF3B1E7A),
            fg2: Color(0xFFE1306C),
            bg: Colors.white,
            shape: QrShape.dot,
            eyeShape: EyeShape.circle,
            logo: 'social:instagram',
            logoSize: LogoSize.large),
        fields: {
          'main': lang == 'en' ? 'Ramz Cafe' : 'مقهى رَمز',
          'links':
              'instagram|ramz.cafe\nwhatsapp|+962790000000\ntiktok|ramzcafe',
        },
      );

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      final ro = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('shot')));
      final img = await ro.toImage(pixelRatio: 2);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('/tmp/v14-shots').createSync(recursive: true);
      File('/tmp/v14-shots/$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
    });
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 300));
  }

  for (final lang in ['ar', 'en']) {
    group(lang, () {
      setUpAll(() async {
        GoogleFonts.config.allowRuntimeFetching = false;
        await _loadFonts();
      });
      setUp(() async {
        SharedPreferences.setMockInitialValues({});
        AppSettings.instance.resetForTest();
        await AppSettings.instance.setLanguage(lang);
        final pro = Pro.instance
          ..debugOverride = false
          ..trialEligible = true;
        pro.products
          ..clear()
          ..[ProPlan.yearly] = _p(ProPlan.yearly, r'$14.99', 14.99)
          ..[ProPlan.monthly] = _p(ProPlan.monthly, r'$2.99', 2.99)
          ..[ProPlan.lifetime] = _p(ProPlan.lifetime, r'$29.99', 29.99);
        await HistoryStore.instance.load();
        await HistoryStore.instance.clear();
        await HistoryStore.instance.add(links(lang));
      });

      Future<void> phone(WidgetTester tester, {double h = 2556}) async {
        tester.view.physicalSize = Size(1179, h);
        tester.view.devicePixelRatio = 3;
        tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
        addTearDown(tester.view.reset);
      }

      testWidgets('paywall', (tester) async {
        await phone(tester, h: 7400);
        await tester.pumpWidget(_wrap(const PaywallScreen(), lang));
        await settle(tester);
        await shot(tester, '$lang-paywall');
      }, skip: !on);

      testWidgets('studio business locked', (tester) async {
        await phone(tester);
        await tester.pumpWidget(_wrap(PosterStudioScreen(item: links(lang)), lang));
        await settle(tester);
        final menu = find.text(lang == 'en' ? 'Elegant menu' : 'منيو أنيق');
        if (menu.evaluate().isNotEmpty) {
          await tester.tap(menu.first);
          await settle(tester);
        }
        await shot(tester, '$lang-studio');
      }, skip: !on);

      testWidgets('create links + logo', (tester) async {
        await phone(tester, h: 5200);
        await tester.pumpWidget(_wrap(CreateScreen(initial: links(lang)), lang));
        await settle(tester);
        final logoTab = find.text(lang == 'en' ? 'Logo' : 'الشعار');
        if (logoTab.evaluate().isNotEmpty) {
          await tester.tap(logoTab.first);
          await settle(tester);
        }
        await shot(tester, '$lang-create');
      }, skip: !on);

      testWidgets('result links', (tester) async {
        await phone(tester, h: 3300);
        await tester.pumpWidget(_wrap(const ResultScreen(itemId: 'p-links'), lang));
        await settle(tester);
        await shot(tester, '$lang-result');
      }, skip: !on);

      testWidgets('editor starter', (tester) async {
        await phone(tester);
        await tester.pumpWidget(_wrap(DesignEditorScreen(item: links(lang)), lang));
        await settle(tester);
        await shot(tester, '$lang-editor-start');
      }, skip: !on);

      testWidgets('editor sample selected', (tester) async {
        await phone(tester);
        await tester.pumpWidget(_wrap(
            DesignEditorScreen(
                item: links(lang),
                initial: sampleOpeningDesign('p-links'),
                selected: 'deal'),
            lang));
        await settle(tester);
        await shot(tester, '$lang-editor-sample');
      }, skip: !on);

      testWidgets('editor portrait pro', (tester) async {
        await phone(tester);
        Pro.instance.debugOverride = true;
        addTearDown(() => Pro.instance.debugOverride = false);
        await tester.pumpWidget(_wrap(
            DesignEditorScreen(
                item: links(lang),
                initial: sampleOpeningDesign('p-links', size: PosterSize.portrait),
                selected: 'title'),
            lang));
        await settle(tester);
        await shot(tester, '$lang-editor-pro');
      }, skip: !on);

      testWidgets('screenshot prompt', (tester) async {
        await phone(tester);
        await tester.pumpWidget(_wrap(
            DesignEditorScreen(
                item: links(lang), initial: sampleOpeningDesign('p-links')),
            lang));
        await settle(tester);
        final ctx = tester.element(find.byType(DesignEditorScreen));
        showScreenshotProPrompt(ctx, ProFeature.design);
        await settle(tester);
        await shot(tester, '$lang-prompt');
      }, skip: !on);

      testWidgets('studio work fields', (tester) async {
        await phone(tester, h: 6400);
        await tester.pumpWidget(_wrap(PosterStudioScreen(item: links(lang)), lang));
        await settle(tester);
        final chip = find.text(lang == 'en' ? 'Work & jobs' : 'شغل ووظائف');
        await tester.tap(chip.first);
        await settle(tester);
        final apply = find.text(lang == 'en' ? 'Apply for a job' : 'قدّم على وظيفة');
        if (apply.evaluate().isNotEmpty) {
          await tester.ensureVisible(apply.first);
          await tester.tap(apply.first);
          await settle(tester);
        }
        await shot(tester, '$lang-studio-work');
      }, skip: !on);

      testWidgets('tools', (tester) async {
        await phone(tester, h: 4200);
        homeTab.value = Tabs.tools;
        await tester.pumpWidget(_wrap(const HomeShell(), lang));
        await settle(tester);
        await shot(tester, '$lang-tools');
      }, skip: !on);
    });
  }
}
