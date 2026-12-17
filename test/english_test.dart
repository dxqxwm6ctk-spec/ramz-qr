import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ramz_qr/data/history_store.dart';
import 'package:ramz_qr/data/qr_content.dart';
import 'package:ramz_qr/data/qr_item.dart';
import 'package:ramz_qr/data/settings.dart';
import 'package:ramz_qr/screens/create_screen.dart';
import 'package:ramz_qr/screens/paywall_screen.dart';
import 'package:ramz_qr/screens/poster_studio_screen.dart';
import 'package:ramz_qr/screens/qr_info_screen.dart';
import 'package:ramz_qr/screens/result_screen.dart';
import 'package:ramz_qr/screens/settings_sheet.dart';
import 'package:ramz_qr/screens/tools_screen.dart';
import 'package:ramz_qr/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// بالإنجليزي: ولا نص عربي ظاهر على الشاشة (إلا اللي كتبه المستخدم).
final _arabic = RegExp('[\u0621-\u064A]');

List<String> _arabicTexts(WidgetTester tester, {Set<String> allow = const {}}) {
  final out = <String>{};
  for (final w in tester.allWidgets) {
    String? s;
    if (w is Text) s = w.data ?? w.textSpan?.toPlainText();
    if (w is RichText) s = w.text.toPlainText();
    if (w is EditableText) s = w.controller.text;
    if (s != null && _arabic.hasMatch(s) && !allow.any(s.contains)) out.add(s);
  }
  return out.toList();
}

Widget _wrap(Widget child) => MaterialApp(
      theme: buildTheme(),
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: RepaintBoundary(key: const ValueKey('shot'), child: child),
    );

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
  await load('ReadexPro_regular', ['$g/ReadexPro-Regular.ttf']);
  await load('ReadexPro_500', ['$g/ReadexPro-Medium.ttf']);
  await load('ReadexPro_600', ['$g/ReadexPro-SemiBold.ttf']);
  await load('ReadexPro_700', ['$g/ReadexPro-Bold.ttf']);
  await load('Readex Pro', ['$g/ReadexPro-Regular.ttf']);
  await load('Readex', ['$g/ReadexPro-Regular.ttf', '$g/ReadexPro-Bold.ttf']);
  await load('Amiri',
      ['assets/fonts/Amiri-Regular.ttf', 'assets/fonts/Amiri-Bold.ttf']);
  await load('Marhey',
      ['assets/fonts/Marhey-Regular.ttf', 'assets/fonts/Marhey-Bold.ttf']);
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await load('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
  ]);
}

void main() {
  final shots = Platform.environment['SHOTS'] == '1';
  final item = QrItem(
    id: 'en1',
    kind: QrKind.create,
    type: QrType.links,
    title: 'Ramz Cafe',
    data: 'BEGIN:VCARD\nVERSION:3.0\nFN:Ramz Cafe\nEND:VCARD',
    display: 'Ramz Cafe',
    createdAt: DateTime(2026, 12, 17),
    fields: {
      'main': 'Ramz Cafe',
      'links': 'instagram|ramz.cafe\nwhatsapp|+962790000000\nwebsite|ramz.cafe',
    },
  );

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    if (shots) await _loadFonts();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppSettings.instance.resetForTest();
    await AppSettings.instance.setLanguage('en');
    await HistoryStore.instance.load();
    await HistoryStore.instance.clear();
    await HistoryStore.instance.add(item);
  });

  Future<void> shot(WidgetTester tester, String name) async {
    if (!shots) return;
    await tester.runAsync(() async {
      final ro = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('shot')));
      final img = await ro.toImage(pixelRatio: 1);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('/tmp/en-shots').createSync(recursive: true);
      File('/tmp/en-shots/$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
    });
  }

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
  }

  final screens = <String, Widget Function()>{
    'tools': () => const ToolsScreen(),
    'create': () => const CreateScreen(),
    'create_links': () => const CreateScreen(startType: QrType.links),
    'paywall': () => const PaywallScreen(),
    'studio': () => PosterStudioScreen(item: item),
    'result': () => const ResultScreen(itemId: 'en1'),
    'info': () => const QrInfoScreen(),
  };
  for (final e in screens.entries) {
    testWidgets('English: ${e.key}', (tester) async {
      await phone(tester);
      await tester.pumpWidget(_wrap(e.value()));
      await tester.pump(const Duration(milliseconds: 800));
      expect(Directionality.of(tester.element(find.byWidget(e.value()).evaluate().isEmpty
              ? find.byType(Scaffold).first
              : find.byWidget(e.value()))),
          TextDirection.ltr);
      await shot(tester, e.key);
      final ar = _arabicTexts(tester, allow: {'العربية', 'رَمز'});
      expect(ar, isEmpty, reason: ar.join(' | '));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    });
  }

  testWidgets('حسب الجهاز: جهاز إنجليزي بياخذ إنجليزي وجهاز عربي عربي',
      (tester) async {
    await AppSettings.instance.setLanguage('system');
    tester.platformDispatcher.localesTestValue = const [Locale('fr')];
    expect(AppSettings.instance.language, 'en');
    tester.platformDispatcher.localesTestValue = const [Locale('ar', 'JO')];
    expect(AppSettings.instance.language, 'ar');
    await AppSettings.instance.setLanguage('en');
    expect(AppSettings.instance.language, 'en');
    tester.platformDispatcher.localesTestValue = const [Locale('ar')];
  });

  test('روابطي: كرت جهة اتصال فيه كل الروابط', () {
    final v = QrContent.build(QrType.links, {
      'main': 'Ramz Cafe',
      'links': 'instagram|@ramz.cafe\nwhatsapp|+962 79 000 0000\nemail|hi@ramz.app',
    })!;
    expect(v, contains('BEGIN:VCARD'));
    expect(v, contains('FN:Ramz Cafe'));
    expect(v, contains('instagram.com/ramz.cafe'));
    expect(v, contains('TEL;TYPE=CELL:+962790000000'));
    expect(v, contains('EMAIL:hi@ramz.app'));
    final links = LinkEntry.decode('whatsapp|+962790000000');
    expect(links.single.handle, '+962790000000');
  });

  testWidgets('English: settings', (tester) async {
    await phone(tester);
    await tester.pumpWidget(_wrap(Builder(
        builder: (c) => Scaffold(
            body: Center(
                child: TextButton(
                    onPressed: () => showSettingsSheet(c),
                    child: const Text('open')))))));
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(milliseconds: 800));
    await shot(tester, 'settings');
    final ar = _arabicTexts(tester, allow: {'العربية'});
    expect(ar, isEmpty, reason: ar.join(' | '));
  });
}
