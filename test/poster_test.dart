import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramz_qr/data/history_store.dart';
import 'package:ramz_qr/data/qr_item.dart';
import 'package:ramz_qr/posters/poster_painter.dart';
import 'package:ramz_qr/posters/poster_templates.dart';
import 'package:ramz_qr/screens/poster_studio_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _item = QrItem(
  id: 'sample',
  kind: QrKind.create,
  type: QrType.url,
  title: 'مقهى رَمز',
  data: 'https://example.com/menu',
  display: 'example.com/menu',
  createdAt: DateTime(2026, 12, 15),
);

final _barcode = QrItem(
  id: 'bar',
  kind: QrKind.scan,
  type: QrType.product,
  title: 'منتج',
  data: '6291041500213',
  display: '6291041500213',
  createdAt: DateTime(2026, 12, 15),
  format: 'ean13',
);

/// عرض وارتفاع الصورة من ترويسة PNG.
(int, int) _pngSize(Uint8List b) {
  final d = ByteData.sublistView(b);
  return (d.getUint32(16), d.getUint32(20));
}

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File(f).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await load('Marhey',
      ['assets/fonts/Marhey-Regular.ttf', 'assets/fonts/Marhey-Bold.ttf']);
  await load('Lalezar', ['assets/fonts/Lalezar-Regular.ttf']);
  await load('Amiri',
      ['assets/fonts/Amiri-Regular.ttf', 'assets/fonts/Amiri-Bold.ttf']);
  const g = 'assets/google_fonts';
  await load('Readex', [
    '$g/ReadexPro-Regular.ttf',
    '$g/ReadexPro-Medium.ttf',
    '$g/ReadexPro-SemiBold.ttf',
    '$g/ReadexPro-Bold.ttf',
  ]);
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
  await load('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
  ]);
}

void main() {
  test('أول اقتراح هو نص المستخدم بالحرف', () {
    expect(kCaptionPresets.first, 'بعرف فضولك ما بيسمح لك ما تمسحه');
    expect(kFeaturedCaption, kCaptionPresets.first);
    for (final t in templatesIn(PosterCategory.curiosity)) {
      expect(t.captionAr, kFeaturedCaption, reason: t.id);
    }
  });

  test('عدد القوالب والفئات', () {
    expect(kPosterTemplates.length, greaterThanOrEqualTo(20));
    expect(templatesIn(PosterCategory.curiosity).length, greaterThanOrEqualTo(8));
    final ids = kPosterTemplates.map((t) => t.id).toSet();
    expect(ids.length, kPosterTemplates.length, reason: 'ids must be unique');
    for (final t in kPosterTemplates) {
      expect(t.palettes.length, inInclusiveRange(5, 8), reason: t.id);
      if (t.isPrint) expect(t.sizes, [PosterSize.a4]);
    }
  });

  test('اسم شبكة الواي فاي', () {
    expect(wifiName(r'WIFI:T:WPA;S:Cafe\;Ramz;P:1234;;'), 'Cafe;Ramz');
    expect(wifiName('https://x.com'), isNull);
  });

  testWidgets('كل قالب يطلع صورة PNG بالمقاس الصحيح', (tester) async {
    await tester.runAsync(() async {
      for (final t in kPosterTemplates) {
        for (final size in t.sizes) {
          for (final item in [_item, _barcode]) {
            final o = PosterOptions.defaultsFor(t, item: item)
                .copyWith(size: size, palette: t.palettes.length - 1);
            final png = await renderPosterPng(t, item, o, pixelRatio: 0.2);
            final (w, h) = _pngSize(png);
            expect(w, (size.pixels.width * 0.2).round(), reason: t.id);
            expect(h, (size.pixels.height * 0.2).round(), reason: t.id);
          }
        }
      }
    });
  });

  testWidgets('التصدير بالدقة الكاملة', (tester) async {
    await tester.runAsync(() async {
      for (final id in ['teaser_peace', 'print_pay', 'sticker_blob']) {
        final t = templateById(id)!;
        final png = await renderPosterPng(
            t, _item, PosterOptions.defaultsFor(t, item: _item));
        final (w, h) = _pngSize(png);
        expect(Size(w.toDouble(), h.toDouble()), t.defaultSize.pixels);
      }
      expect(PosterSize.a4.pixels, const Size(2480, 3508));
      expect(PosterSize.story.pixels, const Size(1080, 1920));
      expect(PosterSize.square.pixels, const Size(1080, 1080));
    });
  });

  testWidgets('شاشة الاستوديو تفتح بدون أخطاء', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await HistoryStore.instance.load();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: Directionality(
          textDirection: TextDirection.rtl,
          child: PosterStudioScreen(item: _item)),
    ));
    await tester.pump();
    expect(find.text('استوديو التصاميم'), findsOneWidget);
    expect(find.text(captionPresetsFor(kPosterTemplates.first).first), findsWidgets);
    expect(tester.takeException(), isNull);

    // نبدّل لفئة الطباعة.
    await tester.scrollUntilVisible(find.text('للطباعة'), 120,
        scrollable: find
            .descendant(
                of: find.byWidgetPredicate((w) =>
                    w is ListView && w.scrollDirection == Axis.horizontal),
                matching: find.byType(Scrollable))
            .first);
    await tester.tap(find.text('للطباعة'));
    await tester.pump();
    expect(find.text('طباعة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('الاستوديو بدون رموز يعرض رسالة', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await HistoryStore.instance.load();
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: const Directionality(
          textDirection: TextDirection.rtl, child: PosterStudioScreen()),
    ));
    await tester.pump();
    expect(find.textContaining('أنشئ رمز'), findsWidgets);
  });

  // صور تجريبية للمراجعة بالعين: POSTER_SAMPLES=1 flutter test test/poster_test.dart
  final samples = Platform.environment['POSTER_SAMPLES'];
  testWidgets('صور تجريبية', (tester) async {
    await tester.runAsync(() async {
      await _loadFonts();
      final dir = Directory('/tmp/poster-samples')..createSync(recursive: true);
      final wifi = QrItem(
        id: 'wifi',
        kind: QrKind.create,
        type: QrType.wifi,
        title: 'واي فاي',
        data: 'WIFI:T:WPA;S:Ramz Cafe;P:12345678;;',
        display: 'Ramz Cafe',
        createdAt: DateTime(2026),
      );
      final only = samples == 'all' ? null : samples?.split(',');
      for (final t in kPosterTemplates) {
        if (only != null && only.isNotEmpty && only.first != '1' && !only.contains(t.id)) {
          continue;
        }
        final links = QrItem(
          id: 'links',
          kind: QrKind.create,
          type: QrType.links,
          title: 'مقهى رَمز',
          data: 'BEGIN:VCARD',
          display: 'مقهى رَمز',
          createdAt: DateTime(2026),
          fields: {
            'main': 'مقهى رَمز',
            'links':
                'instagram|ramz.cafe\nwhatsapp|+962790000000\ntiktok|ramzcafe\nwebsite|ramz.cafe',
          },
        );
        final item = switch (t.id) {
          'print_wifi' || 'biz_wifi' => wifi,
          'biz_links' || 'biz_social' => links,
          _ => _item,
        };
        final o = PosterOptions.defaultsFor(t, item: item);
        final png = await renderPosterPng(t, item, o,
            pixelRatio: t.isPrint ? 0.3 : 0.6);
        File('${dir.path}/${t.id}.png').writeAsBytesSync(png);
        if (Platform.environment['POSTER_ALL_SIZES'] != null) {
          for (final sz in t.sizes) {
            final p2 = await renderPosterPng(t, item, o.copyWith(size: sz), pixelRatio: 0.5);
            File('${dir.path}/${t.id}__${sz.name}.png').writeAsBytesSync(p2);
          }
        }
      }
    });
  }, skip: samples == null);
}
