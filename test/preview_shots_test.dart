import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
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
import 'package:ramz_qr/data/loyalty_card.dart';
import 'package:ramz_qr/data/loyalty_store.dart';
import 'package:ramz_qr/data/price_labels.dart';
import 'package:ramz_qr/native/nfc_writer.dart';
import 'package:ramz_qr/native/text_reader.dart';
import 'package:ramz_qr/native/watch_sync.dart';
import 'package:ramz_qr/screens/art_qr_screen.dart';
import 'package:ramz_qr/screens/loyalty_screen.dart';
import 'package:ramz_qr/screens/nfc_write_screen.dart';
import 'package:ramz_qr/screens/ocr_screen.dart';
import 'package:ramz_qr/screens/price_labels_screen.dart';
import 'package:ramz_qr/screens/watch_codes_screen.dart';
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

      // ===== الجولة الرابعة =====
      Future<ui.Image> photo(WidgetTester tester, String path) async =>
          (await tester.runAsync(() async {
            final codec = await ui.instantiateImageCodec(
                File(path).readAsBytesSync(), targetWidth: 1000);
            return (await codec.getNextFrame()).image;
          }))!;

      for (final pro in [false, true]) {
        testWidgets('art qr ${pro ? 'pro' : 'free'}', (tester) async {
          await phone(tester, h: 4200);
          Pro.instance.debugOverride = pro;
          ArtQrScreen.debugPhoto = await photo(tester, '/home/claude/r4assets/art_photo.jpg');
          addTearDown(() => ArtQrScreen.debugPhoto = null);
          await tester.pumpWidget(_wrap(
              const ArtQrScreen(initialData: 'https://instagram.com/ramz.cafe'), lang));
          await settle(tester);
          await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
          await settle(tester);
          await shot(tester, '$lang-r4-art-${pro ? 'pro' : 'free'}');
          Pro.instance.debugOverride = false;
        }, skip: !on);
      }

      testWidgets('nfc', (tester) async {
        await phone(tester, h: 3400);
        NfcWriter.debugStatus = 'ready';
        addTearDown(() => NfcWriter.debugStatus = null);
        await tester.pumpWidget(_wrap(
            const NfcWriteScreen(initialData: 'https://instagram.com/ramz.cafe'), lang));
        await settle(tester);
        await shot(tester, '$lang-r4-nfc');
      }, skip: !on);

      for (final android in [false, true]) {
        testWidgets('ocr ${android ? 'android' : 'ios'}', (tester) async {
          await phone(tester, h: 4000);
          debugDefaultTargetPlatformOverride =
              android ? TargetPlatform.android : TargetPlatform.iOS;
          final text = android
              ? 'Al Hara Bakery\nOpen daily 7 AM to 11 PM\nFree delivery over 10 JOD\n+962 79 000 0000'
              : 'مخبز الحارة\nمفتوحين كل يوم من ٧ الصبح لـ ١١ بالليل\nالتوصيل مجاني فوق ١٠ دنانير\nAl Hara Bakery\nOpen daily 7 AM to 11 PM\nFree delivery over 10 JOD\n+962 79 000 0000';
          OcrScreen.debugInitial =
              ('/home/claude/r4assets/ocr_sign.jpg', TextReadResult(text, arabic: !android));
          addTearDown(() => OcrScreen.debugInitial = null);
          await tester.pumpWidget(_wrap(const OcrScreen(), lang));
          await settle(tester);
          await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
          await settle(tester);
          await shot(tester, '$lang-r4-ocr-${android ? 'android' : 'ios'}');
          debugDefaultTargetPlatformOverride = null;
        }, skip: !on);
      }

      testWidgets('watch', (tester) async {
        await phone(tester, h: 3400);
        WatchSync.debugState =
            const WatchState(supported: true, paired: true, installed: true);
        addTearDown(() => WatchSync.debugState = null);
        Pro.instance.debugOverride = true;
        addTearDown(() => Pro.instance.debugOverride = false);
        final extra = [
          (QrType.wifi, lang == 'en' ? 'Home Wi-Fi' : 'واي فاي البيت', 'WIFI:T:WPA;S:Home;P:12345678;;'),
          (QrType.url, lang == 'en' ? 'Gym membership' : 'اشتراك النادي', 'https://example.com/m/4471'),
          (QrType.text, lang == 'en' ? 'Parking spot' : 'موقف السيارة', 'B2-17'),
        ];
        for (var i = 0; i < extra.length; i++) {
          await HistoryStore.instance.add(QrItem(
              id: 'w$i',
              kind: QrKind.create,
              type: extra[i].$1,
              title: extra[i].$2,
              data: extra[i].$3,
              display: extra[i].$2,
              createdAt: DateTime(2026, 12, 17, 17, i)));
        }
        await WatchSync.saveSelection(['p-links', 'w0']);
        await tester.pumpWidget(_wrap(const WatchCodesScreen(), lang));
        await settle(tester);
        await shot(tester, '$lang-r4-watch');
      }, skip: !on);

      Future<LoyaltyStore> loyalty() async {
        final st = LoyaltyStore.instance..resetForTest();
        await st.saveProgram(
            shopName: lang == 'en' ? 'Ramz Cafe' : 'مقهى رَمز',
            goal: 8,
            reward: lang == 'en' ? 'A free coffee' : 'قهوة ببلاش');
        final names = lang == 'en'
            ? ['Sara Haddad', 'Laith Nasser', 'Rana Khalil', 'Omar Saleh', 'Dana Yousef']
            : ['سارة حداد', 'ليث ناصر', 'رنا خليل', 'عمر صالح', 'دانا يوسف'];
        final stamps = [5, 8, 2, 7, 3];
        for (var i = 0; i < names.length; i++) {
          final c = (await st.addCustomer(names[i], pro: true))!;
          for (var k = 0; k < stamps[i]; k++) {
            await st.stamp(c, force: true);
          }
        }
        return st;
      }

      testWidgets('loyalty', (tester) async {
        await phone(tester, h: 3600);
        await loyalty();
        await tester.pumpWidget(_wrap(const LoyaltyScreen(), lang));
        await settle(tester);
        await shot(tester, '$lang-r4-loyalty');
      }, skip: !on);

      testWidgets('loyalty card', (tester) async {
        await phone(tester);
        final st = await loyalty();
        await tester.pumpWidget(_wrap(
            Scaffold(
                backgroundColor: AppColors.bg,
                body: SafeArea(
                    child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                            child: LoyaltyCardView(
                                program: st.program!, customer: st.customers.first))))),
            lang));
        await settle(tester);
        await shot(tester, '$lang-r4-loyalty-card');
        await tester.pumpWidget(_wrap(const LoyaltyScreen(), lang));
        await settle(tester);
        final ctx = tester.element(find.byType(LoyaltyScreen));
        openLoyaltyCustomer(ctx, st.customers[1]);
        await settle(tester);
        await shot(tester, '$lang-r4-loyalty-customer');
      }, skip: !on);

      testWidgets('price labels', (tester) async {
        await phone(tester, h: 4200);
        final st = PriceLabelStore.instance..resetForTest();
        await st.ensureLoaded();
        final items = lang == 'en'
            ? [('Milk 1L', '1.25'), ('Arabic bread', '0.50'), ('Coffee beans 250g', '4.75'), ('Orange juice', '1.10')]
            : [('حليب ١ لتر', '1.25'), ('خبز عربي', '0.50'), ('بن محمّص ٢٥٠ غ', '4.75'), ('عصير برتقال', '1.10')];
        final codes = ['4006381333931', '5901234123457', st.nextInternalCode(), 'SKU-1042'];
        for (var i = 0; i < items.length; i++) {
          await st.upsert(PriceProduct(
              name: items[i].$1,
              price: items[i].$2,
              code: codes[i],
              type: i == 3 ? LabelCode.code128 : LabelCode.ean13,
              copies: [6, 6, 3, 6][i]));
        }
        await tester.pumpWidget(_wrap(const PriceLabelsScreen(), lang));
        await settle(tester);
        await shot(tester, '$lang-r4-labels');
        if (lang != 'ar') return;
        // ورقة الـ PDF الحقيقية.
        await tester.runAsync(() async {
          final pdf = await buildPriceLabelsPdf(st.products,
              sheet: LabelSheet.l24, currency: 'JOD');
          File('/tmp/v14-shots/labels.pdf').writeAsBytesSync(pdf);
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
