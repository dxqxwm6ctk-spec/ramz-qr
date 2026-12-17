import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:ramz_qr/data/animated_export.dart';
import 'package:ramz_qr/data/pro.dart';
import 'package:ramz_qr/data/settings.dart';
import 'package:ramz_qr/native/launch_actions.dart';
import 'package:ramz_qr/screens/paywall_screen.dart';
import 'package:ramz_qr/theme.dart';
import 'package:ramz_qr/widgets/animated_export_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// صورة تصميم وهمية: أبيض ومربع أسود بالنص.
Future<Uint8List> _designPng(int w, int h) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..color = Colors.white);
  c.drawRect(Rect.fromCenter(center: Offset(w / 2, h / 2), width: w / 2, height: w / 2),
      Paint()..color = Colors.black);
  final im = await rec.endRecording().toImage(w, h);
  final bd = await im.toByteData(format: ui.ImageByteFormat.png);
  return bd!.buffer.asUint8List();
}

int _lum(Uint8List rgba, int w, int x, int y) {
  final o = (y * w + x) * 4;
  return (rgba[o] * 299 + rgba[o + 1] * 587 + rgba[o + 2] * 114) ~/ 1000;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('مدد إطارات الـ GIF مجموعها ٤ ثواني', () {
    final n = (kStorySeconds * kStoryGifFps).round();
    final d = gifDurations(n, kStoryGifFps);
    expect(d.length, 48);
    expect(d.fold<int>(0, (a, b) => a + b), 400);
    expect(d.every((x) => x == 8 || x == 9), isTrue);
  });

  test('التصميم بيتحط جوا الستوري بنفس نسبته', () {
    const size = Size(720, 1280);
    final a4 = storyDesignRect(size, 2480, 3508);
    expect(a4.width / a4.height, closeTo(2480 / 3508, .001));
    expect(a4.left, greaterThan(0));
    expect(a4.top, greaterThan(0));
    expect(a4.right, lessThan(720));
    expect(a4.bottom, lessThan(1280));
    final square = storyDesignRect(size, 1080, 1080);
    expect(square.width, closeTo(576, .5)); // ٨٠٪ من العرض
  });

  test('رابط ويدجت "رمزي" بيفتح الرمز الصح', () {
    expect(LaunchActions.codeLinkId(Uri.parse('ramz://code?homeWidget&id=abc')), 'abc');
    expect(LaunchActions.codeLinkId(Uri.parse('ramz://code?homeWidget')), '');
    expect(LaunchActions.codeLinkId(Uri.parse('ramz://scan')), isNull);
    expect(LaunchActions.codeLinkId(Uri.parse('https://code?id=1')), isNull);
  });

  test('مقاس الفيديو مضاعفات ١٦', () {
    expect(kStoryVideoW % 16, 0);
    expect(kStoryVideoH % 16, 0);
    expect(kStoryVideoW / kStoryVideoH, closeTo(9 / 16, .001));
  });

  testWidgets('الإطارات: بالأول غامق، وبالآخر التصميم واضح', (tester) async {
    await tester.runAsync(() async {
      final base = await decodeStoryBase(await _designPng(400, 560));
      const w = 180, h = 320;
      final first = await storyFrameRgba(base, w, h, 0);
      final last = await storyFrameRgba(base, w, h, kStorySeconds - .01);
      expect(first.length, w * h * 4);
      final r = storyDesignRect(const Size(w * 1.0, h * 1.0), 400, 560);
      // زاوية التصميم البيضا (مش بالنص الأسود).
      final cx = (r.left + r.width * .12).round();
      final cy = (r.top + r.height * .12).round();
      expect(_lum(first, w, cx, cy), lessThan(60), reason: 'لسا ما ظهر');
      expect(_lum(last, w, cx, cy), greaterThan(200), reason: 'ظاهر وثابت');
      expect(_lum(last, w, r.center.dx.round(), r.center.dy.round()), lessThan(40));
      // الخلفية غامقة.
      expect(_lum(last, w, 2, 2), lessThan(30));
      // كل الإطارات معتمة.
      for (var i = 3; i < last.length; i += 4) {
        if (last[i] != 255) fail('شفاف عند $i');
      }
    });
  });

  testWidgets('الـ GIF بيطلع بعدد الإطارات الصح', (tester) async {
    await tester.runAsync(() async {
      final base = await decodeStoryBase(await _designPng(200, 200));
      final frames = [
        for (final s in [0.0, 1.0, 3.5])
          TransferableTypedData.fromList([await storyFrameRgba(base, 90, 160, s)])
      ];
      final gif = encodeStoryGif(frames, 90, 160, [10, 10, 80]);
      final anim = img.decodeGif(gif)!;
      expect(anim.numFrames, 3);
      expect(anim.width, 90);
      expect(anim.height, 160);
    });
  });

  testWidgets('الصورة الكبيرة بتصغر قبل الحركة', (tester) async {
    await tester.runAsync(() async {
      final im = await decodeStoryBase(await _designPng(1600, 900), maxWidth: 800);
      expect(im.width, 800);
      expect(im.height, 450);
    });
  });

  group('الشيت', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      AppSettings.instance.resetForTest();
      Pro.instance.debugOverride = false;
    });
    tearDown(() => Pro.instance.debugOverride = null);

    Future<void> open(WidgetTester tester, {required bool pro}) async {
      Pro.instance.debugOverride = pro;
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final png = await tester.runAsync(() => _designPng(300, 420));
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: AnimatedExportSheet(png: () async => png!, fileName: 't'),
        ),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> close(WidgetTester tester) async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    }

    testWidgets('المجاني بيشوف المعاينة وزر برو', (tester) async {
      await open(tester, pro: false);
      expect(find.byType(CustomPaint), findsWidgets);
      expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is StoryPainter),
          findsOneWidget);
      expect(find.byType(ProBadge), findsOneWidget);
      expect(find.text('افتح برو واحفظه'), findsOneWidget);
      expect(find.text('GIF'), findsOneWidget);
      await close(tester);
    });

    testWidgets('برو بيشوف احفظ بدون شارة', (tester) async {
      await open(tester, pro: true);
      expect(find.byType(ProBadge), findsNothing);
      expect(find.text('احفظ بالصور'), findsOneWidget);
      expect(find.text('شارك عالستوري'), findsOneWidget);
      await close(tester);
    });
  });
}
