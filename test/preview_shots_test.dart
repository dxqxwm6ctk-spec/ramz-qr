import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:ramz_qr/data/animated_export.dart';
import 'package:ramz_qr/data/attendance_store.dart';
import 'package:ramz_qr/data/brand_kit.dart';
import 'package:ramz_qr/data/inventory_store.dart';
import 'package:ramz_qr/posters/poster_painter.dart';
import 'package:ramz_qr/screens/attendance_screen.dart';
import 'package:ramz_qr/screens/brand_kit_screen.dart';
import 'package:ramz_qr/screens/bulk_create_screen.dart';
import 'package:ramz_qr/screens/inventory_screen.dart';
import 'package:ramz_qr/widgets/animated_export_sheet.dart';
import 'package:ramz_qr/widgets/code_widget_sheet.dart';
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

Future<ui.Image> _rgbaImage(Uint8List rgba, int w, int h) {
  final c = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, c.complete);
  return c.future;
}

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

      // ───── الجولة الثالثة: ميزات برو للشغل ─────

      testWidgets('brand kit', (tester) async {
        await phone(tester, h: 4000);
        BrandKit.instance.resetForTest();
        await BrandKit.instance.save(
            name: lang == 'en' ? 'Ramz Cafe' : 'مقهى رَمز',
            primary: const Color(0xFF3B1E7A),
            secondary: const Color(0xFFE1306C));
        await tester.pumpWidget(_wrap(const BrandKitScreen(), lang));
        await settle(tester);
        await shot(tester, '$lang-r3-brand');
        BrandKit.instance.resetForTest();
      }, skip: !on);

      testWidgets('studio with brand', (tester) async {
        await phone(tester);
        Pro.instance.debugOverride = true;
        addTearDown(() => Pro.instance.debugOverride = false);
        BrandKit.instance.resetForTest();
        await BrandKit.instance.save(
            name: lang == 'en' ? 'Ramz Cafe' : 'مقهى رَمز',
            primary: const Color(0xFF3B1E7A),
            secondary: const Color(0xFFE1306C));
        await tester.pumpWidget(_wrap(PosterStudioScreen(item: links(lang)), lang));
        await settle(tester);
        final menu = find.text(lang == 'en' ? 'Elegant menu' : 'منيو أنيق');
        if (menu.evaluate().isNotEmpty) {
          await tester.tap(menu.first);
          await settle(tester);
        }
        await shot(tester, '$lang-r3-studio-brand');
        BrandKit.instance.resetForTest();
      }, skip: !on);

      testWidgets('inventory', (tester) async {
        await phone(tester, h: 3600);
        final inv = InventoryStore.instance..resetForTest();
        final c = await inv.create(lang == 'en' ? 'Shop count, December' : 'جرد المحل، كانون الأول');
        final names = lang == 'en'
            ? ['Mineral water 500ml', 'Coffee beans 250g', 'Milk 1L', 'Croissant', 'Orange juice', 'Paper cups']
            : ['مي معدنية ٥٠٠ مل', 'بن محمّص ٢٥٠ غ', 'حليب ١ لتر', 'كرواسون', 'عصير برتقال', 'كاسات ورق'];
        final qty = [24, 9, 12, 30, 7, 150];
        for (var i = 0; i < names.length; i++) {
          final code = '62${(1000000000 + i * 7919).toString()}$i';
          await inv.add(c, code, format: 'ean13', by: qty[i]);
          final line = c.find(code)!;
          await inv.setName(c, line, names[i]);
        }
        await tester.pumpWidget(_wrap(StockCountScreen(countId: c.id), lang));
        await settle(tester);
        await shot(tester, '$lang-r3-inventory');
      }, skip: !on);

      testWidgets('event tickets by count', (tester) async {
        await phone(tester, h: 4600);
        final st = AttendanceStore.instance..resetForTest();
        await st.load();
        final e = await st.create(
            lang == 'en' ? 'Graduation party' : 'حفلة التخرج', DateTime(2026, 12, 24, 19));
        final guests = numberedGuests(40, label: lang == 'en' ? 'Ticket' : 'تذكرة');
        await st.addGuests(e.id, guests);
        for (final g in guests.take(17)) {
          await st.setAttended(e.id, g.ticketId, true);
        }
        await tester.pumpWidget(_wrap(EventScreen(eventId: e.id), lang));
        await settle(tester);
        await shot(tester, '$lang-r3-event');
        final btn = find.text(lang == 'en' ? 'Tickets by count' : 'تذاكر بالعدد');
        await tester.ensureVisible(btn.first);
        await tester.tap(btn.first);
        await settle(tester);
        await shot(tester, '$lang-r3-event-count');
      }, skip: !on);

      testWidgets('sticker sheet', (tester) async {
        await phone(tester, h: 4400);
        await tester.pumpWidget(_wrap(const BulkCreateScreen(stickers: true), lang));
        await settle(tester);
        await shot(tester, '$lang-r3-stickers');
      }, skip: !on);

      testWidgets('home widget sheet', (tester) async {
        await phone(tester);
        await tester.pumpWidget(_wrap(const ResultScreen(itemId: 'p-links'), lang));
        await settle(tester);
        final ctx = tester.element(find.byType(ResultScreen));
        showCodeWidgetSheet(ctx, links(lang));
        await settle(tester);
        await shot(tester, '$lang-r3-widget');
      }, skip: !on);

      testWidgets('animated story', (tester) async {
        await phone(tester);
        debugStoryVideoSupported = true;
        addTearDown(() => debugStoryVideoSupported = null);
        final t = templateById('biz_menu')!;
        final item = links(lang);
        final o = PosterOptions.defaultsFor(t, item: item);
        final png = await tester.runAsync(
            () => renderPosterPng(t, item, o, watermark: true));
        await tester.pumpWidget(_wrap(
            Scaffold(
              backgroundColor: AppColors.bg,
              body: SafeArea(
                child: AnimatedExportSheet(png: () async => png!, fileName: 'p'),
              ),
            ),
            lang));
        await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
        // نوقف على ثانية ١٫٤ (خط المسح بالنص).
        await tester.pump(const Duration(milliseconds: 1400));
        await settle(tester);
        await shot(tester, '$lang-r3-animate');

        if (lang != 'ar') return;
        // إطارات وعيّنات (عربي بس): /tmp/v14-story
        await tester.runAsync(() async {
          final clean = await renderPosterPng(t, item, o);
          final base = await decodeStoryBase(clean);
          final dir = Directory('/tmp/v14-story')..createSync(recursive: true);
          for (final s in [0.3, 1.2, 2.2, 3.15, 3.9]) {
            final rgba = await storyFrameRgba(base, kStoryVideoW, kStoryVideoH, s);
            final im = await _rgbaImage(rgba, kStoryVideoW, kStoryVideoH);
            final bd = await im.toByteData(format: ui.ImageByteFormat.png);
            File('${dir.path}/frame_${(s * 100).round()}.png')
                .writeAsBytesSync(bd!.buffer.asUint8List());
          }
          final raw = File('${dir.path}/frames.rgba').openSync(mode: FileMode.write);
          final n = (kStorySeconds * kStoryVideoFps).round();
          for (var i = 0; i < n; i++) {
            raw.writeFromSync(await storyFrameRgba(
                base, kStoryVideoW, kStoryVideoH, i / kStoryVideoFps));
          }
          raw.closeSync();
          final sw = Stopwatch()..start();
          final gif = await buildStoryGif(base);
          File('${dir.path}/story.gif').writeAsBytesSync(gif);
          File('${dir.path}/gif_ms.txt').writeAsStringSync('${sw.elapsedMilliseconds}');
        });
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
