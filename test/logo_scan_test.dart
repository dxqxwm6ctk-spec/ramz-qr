import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramz_qr/data/qr_style.dart';
import 'package:ramz_qr/widgets/qr_view.dart';

/// يطلع صور رموز بلوجو بكل حجم، عشان نفحص قراءتها برّا بقارئ حقيقي.
/// LOGO_SCAN=1 flutter test test/logo_scan_test.dart
void main() {
  final on = Platform.environment['LOGO_SCAN'] != null;
  testWidgets('صور اللوجو للفحص', (tester) async {
    await tester.runAsync(() async {
      final flutterRoot =
          Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/flutter';
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(File(
                '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
            .readAsBytesSync())));
      await loader.load();
      final dir = Directory('/tmp/logo-scan')..createSync(recursive: true);
      final datas = {
        'short': 'https://ramz.app',
        'mid': 'https://instagram.com/ramz.cafe?utm_source=qr&utm_medium=poster',
        'long': 'BEGIN:VCARD\nVERSION:3.0\nFN:Ramz Cafe\nN:;Ramz Cafe;;;\n'
            'URL;TYPE=INSTAGRAM:https://instagram.com/ramz.cafe\n'
            'TEL;TYPE=CELL:+962790000000\n'
            'URL;TYPE=TIKTOK:https://tiktok.com/@ramzcafe\n'
            'URL;TYPE=WEBSITE:https://ramz.cafe\nEND:VCARD',
      };
      final styles = {
        'square': const QrStyle(fg: Color(0xFF0D1014), bg: Colors.white),
        'dot': const QrStyle(
            fg: Color(0xFF2B1B6B),
            bg: Colors.white,
            shape: QrShape.dot,
            eyeShape: EyeShape.circle),
        'diamond_gold': const QrStyle(
            fg: Color(0xFFE9C46A),
            fg2: Color(0xFFB8860B),
            bg: Color(0xFF111111),
            shape: QrShape.diamond,
            eyeShape: EyeShape.circle),
      };
      final logos = {
        'icon': 'icon:${Icons.restaurant_rounded.codePoint}',
        'social': 'social:instagram',
      };
      for (final d in datas.entries) {
        for (final st in styles.entries) {
          for (final lg in logos.entries) {
            for (final size in LogoSize.values) {
              final style = st.value.copyWith(logo: lg.value, logoSize: size);
              final m = QrMatrix.forStyle(d.value, style)!;
              const px = 600.0;
              final rec = ui.PictureRecorder();
              final c = Canvas(rec);
              c.drawRect(const Rect.fromLTWH(0, 0, px, px),
                  Paint()..color = style.bg);
              paintQrCode(c, const Rect.fromLTWH(60, 60, 480, 480), m, style);
              final img = await rec.endRecording().toImage(px.toInt(), px.toInt());
              final bd = await img.toByteData(format: ui.ImageByteFormat.png);
              File('${dir.path}/${d.key}__${st.key}__${lg.key}__${size.name}.png')
                  .writeAsBytesSync(bd!.buffer.asUint8List());
            }
          }
        }
      }
    });
  }, skip: !on);
}
