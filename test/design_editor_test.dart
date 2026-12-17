import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramz_qr/data/history_store.dart';
import 'package:ramz_qr/data/pro.dart';
import 'package:ramz_qr/data/qr_item.dart';
import 'package:ramz_qr/design/design_doc.dart';
import 'package:ramz_qr/design/design_samples.dart';
import 'package:ramz_qr/posters/poster_painter.dart';
import 'package:ramz_qr/posters/poster_templates.dart';
import 'package:ramz_qr/widgets/qr_view.dart';
import 'package:ramz_qr/screens/design_editor_screen.dart';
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

QrItem? _lookup(String id) => id == _item.id ? _item : null;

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
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    if (Platform.environment['DESIGN_SAMPLES'] != null) await _loadFonts();
  });

  test('التصميم بينحفظ ويرجع زي ما هو', () {
    final d = sampleOpeningDesign(_item.id, size: PosterSize.portrait);
    final back = DesignDoc.decode(d.encode())!;
    expect(back.encode(), d.encode());
    expect(back.layers.length, d.layers.length);
    expect(back.size, PosterSize.portrait);
    expect(DesignDoc.decode('مش json'), isNull);
    final c = back.layers[3].copy(id: 'x');
    expect(c.id, 'x');
    expect(c.text, back.layers[3].text);
  });

  test('اللمس بيلاقي الطبقة حتى لو ملفوفة', () {
    const canvas = Size(300, 533);
    final l = DesignLayer(
        id: 'a', kind: LayerKind.shape, x: .5, y: .5, w: .4, h: .1, rot: 1.5708);
    // ملفوفة ٩٠ درجة: صارت طويلة عموديًا.
    expect(hitLayer(l, const Offset(150, 266 + 50), canvas, slop: 0), isTrue);
    expect(hitLayer(l, const Offset(150 + 50, 266), canvas, slop: 0), isFalse);
  });

  test('التصدير بالمقاس الكامل لكل المقاسات', () async {
    final out = Platform.environment['DESIGN_SAMPLES'];
    for (final s in [
      PosterSize.story,
      PosterSize.portrait,
      PosterSize.square,
      PosterSize.a4,
      PosterSize.card,
    ]) {
      final d = sampleOpeningDesign(_item.id, size: s);
      final png = await renderDesignPng(d, _lookup, watermark: s == PosterSize.card);
      final codec = await ui.instantiateImageCodec(Uint8List.fromList(png));
      final frame = await codec.getNextFrame();
      expect(frame.image.width, s.pixels.width.round());
      expect(frame.image.height, s.pixels.height.round());
      if (out != null) {
        Directory(out).createSync(recursive: true);
        File('$out/design_${s.name}.png').writeAsBytesSync(png);
      }
    }
  });

  test('معاينة برو: علامة مكررة ورمز مخرّب (للفحص بـ zxing)', () async {
    final out = Platform.environment['DESIGN_SAMPLES'];
    Future<Uint8List> draw(Size size, void Function(Canvas) paint) async {
      final rec = ui.PictureRecorder();
      paint(Canvas(rec));
      final img = await rec.endRecording().toImage(size.width.round(), size.height.round());
      final b = await img.toByteData(format: ui.ImageByteFormat.png);
      return b!.buffer.asUint8List();
    }

    final t = templateById('biz_menu')!;
    final o = PosterOptions.defaultsFor(t, item: _item);
    final ps = o.size.pixels;
    final d = sampleOpeningDesign(_item.id);
    final ds = d.size.pixels;
    final m = QrMatrix.forStyle(_item.data, _item.style)!;
    for (final guard in [false, true]) {
      final shots = {
        'poster': await draw(ps, (c) => PosterPainter(
                template: t, item: _item, options: o, guard: guard)
            .paint(c, ps)),
        'design': await draw(ds, (c) => paintDesign(c, ds, d, _lookup, guard: guard)),
        'code': await draw(const Size(800, 800), (c) {
          withScrambledQr(guard,
              () => paintQrDesign(c, const Size(800, 800), m, _item.style));
          if (guard) paintProTiles(c, const Size(800, 800));
        }),
      };
      for (final e in shots.entries) {
        expect(e.value, isNotEmpty);
        if (out != null) {
          Directory(out).createSync(recursive: true);
          File('$out/guard_${guard ? 'on' : 'off'}_${e.key}.png')
              .writeAsBytesSync(e.value);
        }
      }
    }
  });

  testWidgets('المحرر: إضافة نص وحذفه والتراجع', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await HistoryStore.instance.load();
    Pro.instance.debugOverride = false;
    addTearDown(() => Pro.instance.debugOverride = null);
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
          textDirection: TextDirection.rtl,
          child: DesignEditorScreen(item: _item)),
    ));
    await tester.pump();
    expect(find.text('تصميمك'), findsOneWidget);
    // المجاني بيشوف إنه بيقدر يجرّب.
    expect(find.textContaining('جرّب كل اشي'), findsOneWidget);

    await tester.tap(find.text('نص'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'أهلا وسهلا');
    await tester.pump();
    Navigator.of(tester.element(find.byType(TextField))).pop();
    await tester.pumpAndSettle();

    // الطبقة الجديدة مختارة ولوحتها ظاهرة.
    expect(find.text('عدّل النص'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('احذف'));
    await tester.pump();
    expect(find.text('عدّل النص'), findsNothing);

    await tester.tap(find.bySemanticsLabel('تراجع'));
    await tester.pump();
    expect(tester.takeException(), isNull);

    // الحفظ للمجاني بيفتح صفحة برو.
    await tester.tap(find.text('احفظ'));
    await tester.pumpAndSettle();
    expect(find.text('رَمز برو'), findsWidgets);
  });

  testWidgets('المحرر: سحب الطبقة بيحركها', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await HistoryStore.instance.load();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final doc = DesignDoc(layers: [
      DesignLayer(id: 'box', kind: LayerKind.shape, w: .4, h: .4, color: 0xFFFF0000),
    ]);
    await tester.pumpWidget(MaterialApp(
      home: DesignEditorScreen(item: _item, initial: doc),
    ));
    await tester.pump();
    final canvas = find.byType(GestureDetector).evaluate().map((e) => e.widget)
        .whereType<GestureDetector>()
        .firstWhere((g) => g.onScaleStart != null);
    final box = tester.getRect(find.byWidget(canvas));
    final before = doc.layers.first.x;
    await tester.dragFrom(box.center, const Offset(40, 0));
    await tester.pump();
    expect(doc.layers.first.x, greaterThan(before));
    expect(find.text('الحجم'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });
}
