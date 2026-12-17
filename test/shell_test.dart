import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ramz_qr/data/history_store.dart';
import 'package:ramz_qr/data/link_check.dart';
import 'package:ramz_qr/data/qr_content.dart';
import 'package:ramz_qr/data/qr_item.dart';
import 'package:ramz_qr/data/settings.dart';
import 'package:ramz_qr/screens/home_shell.dart';
import 'package:ramz_qr/screens/nav.dart';
import 'package:ramz_qr/screens/tools_screen.dart';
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
  await load('Readex Pro', [
    '$g/ReadexPro-Regular.ttf',
  ]);
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/flutter';
  await load('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
  ]);
}

Widget _app() => ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) => MaterialApp(
        theme: buildTheme(),
        locale: Locale(AppSettings.instance.language),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const RepaintBoundary(key: ValueKey('shot'), child: HomeShell()),
      ),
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
    await HistoryStore.instance.load();
    await HistoryStore.instance.clear();
    homeTab.value = Tabs.tools;
  });

  test('أنواع جديدة: واتساب ورسالة وحدث وسوشال', () {
    final wa = QrContent.build(
        QrType.whatsapp, {'main': '+962 79 000 0000', 'message': 'مرحبا'})!;
    expect(wa, startsWith('https://wa.me/962790000000?text='));
    expect(QrContent.parse(wa).type, QrType.whatsapp);
    final sms = QrContent.build(QrType.sms, {'main': '0790000000', 'message': 'hi'})!;
    expect(QrContent.parse(sms).type, QrType.sms);
    final ev = QrContent.build(QrType.event, {
      'main': 'عرس سامي',
      'start': DateTime(2027, 1, 2, 18).toIso8601String(),
      'location': 'عمّان'
    })!;
    final p = QrContent.parse(ev);
    expect(p.type, QrType.event);
    expect(p.title, 'عرس سامي');
    final so = QrContent.build(QrType.social, {'main': '@ramz', 'network': 'instagram'})!;
    expect(so, 'https://instagram.com/ramz');
    expect(QrContent.parse(so).type, QrType.social);
    expect(QrContent.parse('6291041500213', format: 'ean13').type, QrType.product);
  });

  test('فحص الروابط على الجهاز', () {
    expect(checkLink('https://example.com')!.level, LinkRisk.safe);
    expect(checkLink('http://bit.ly/abc')!.level, isNot(LinkRisk.safe));
    expect(checkLink('https://paypal.com.secure-login.xyz/verify')!.level,
        LinkRisk.danger);
    expect(checkLink('https://menu.shop.co.uk/x')!.site, 'shop.co.uk');
  });

  Future<void> shot(WidgetTester tester, String name) async {
    if (!shots) return;
    await tester.runAsync(() async {
      final ro = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('shot')));
      final img = await ro.toImage(pixelRatio: 1);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('/tmp/shell-shots').createSync(recursive: true);
      File('/tmp/shell-shots/$name.png')
          .writeAsBytesSync(bd!.buffer.asUint8List());
    });
  }

  for (final dark in [true, false]) {
    for (final lang in ['ar', 'en']) {
      for (final tab in [Tabs.create, Tabs.tools, Tabs.history]) {
        testWidgets('شاشة $tab ${dark ? 'داكن' : 'فاتح'} $lang', (tester) async {
          tester.view.physicalSize = const Size(1179, 2556);
          tester.view.devicePixelRatio = 3;
          tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
          addTearDown(tester.view.reset);
          await AppSettings.instance
              .setThemeMode(dark ? ThemeMode.dark : ThemeMode.light);
          await AppSettings.instance.setLanguage(lang);
          if (tab == Tabs.history) {
            for (final (i, t) in [QrType.url, QrType.wifi, QrType.product, QrType.event].indexed) {
              await HistoryStore.instance.add(QrItem(
                id: 'h$i',
                kind: i.isEven ? QrKind.scan : QrKind.create,
                type: t,
                title: ['قائمة المقهى', 'شبكة البيت', 'علبة حليب', 'عرس سامي'][i],
                data: t == QrType.product ? '6291041500213' : 'https://example.com/$i',
                display: 'example.com/$i',
                format: t == QrType.product ? 'ean13' : 'qrCode',
                note: i == 1 ? 'كلمة السر عند أبو محمد' : '',
                createdAt: DateTime.now().subtract(Duration(hours: i * 13)),
              ));
            }
          }
          homeTab.value = tab;
          await tester.pumpWidget(_app());
          await tester.pump(const Duration(milliseconds: 800));
          await shot(tester, 'tab$tab-${dark ? 'dark' : 'light'}-$lang');
          if (tab == Tabs.tools) {
            await tester.drag(find.descendant(of: find.byType(ToolsScreen), matching: find.byType(CustomScrollView)), const Offset(0, -900));
            await tester.pump(const Duration(milliseconds: 800));
            await shot(tester, 'tab$tab-${dark ? 'dark' : 'light'}-$lang-b');
          }
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 200)));
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
