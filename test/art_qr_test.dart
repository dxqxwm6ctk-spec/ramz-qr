import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramz_qr/data/art_qr.dart';

Future<ui.Image> _decode(List<int> bytes) async {
  final codec = await ui.instantiateImageCodec(Uint8List.fromList(bytes));
  return (await codec.getNextFrame()).image;
}

void main() {
  test('function mask covers finders, timing and alignment', () {
    // نسخة ٢ (٢٥×٢٥): محاذاة وحدة حول (١٨،١٨).
    final m = artFunctionMask(25);
    expect(m[0][0], isTrue);
    expect(m[8][8], isTrue); // معلومات الشكل
    expect(m[6][12], isTrue); // خط التوقيت
    expect(m[18][18], isTrue);
    expect(m[16][16], isTrue);
    expect(m[12][12], isFalse);
    expect(m[20][13], isFalse);
    // نسخة ٧ فيها معلومات النسخة.
    final v7 = artFunctionMask(45);
    expect(v7[2][45 - 10], isTrue);
    expect(v7[45 - 10][2], isTrue);
    expect(v7[22][22], isTrue); // محاذاة بالنص
  });

  test('art matrix uses high error correction and refuses huge text', () {
    expect(artMatrix('https://example.com'), isNotNull);
    expect(artMatrix('x' * 5000), isNull);
  });

  test('renders PNGs (written out when ART_OUT is set)', () async {
    final out = Platform.environment['ART_OUT'];
    // ignore: avoid_print
    print('ART_OUT=$out');
    final photos = <String, ui.Image?>{'none': null};
    if (out != null) {
      for (final f in ['photo1', 'photo2']) {
        final file = File('$out/$f.png');
        if (file.existsSync()) photos[f] = await _decode(file.readAsBytesSync());
      }
    }
    const data = 'https://ramz.app/menu/cafe-amman';
    for (final p in photos.entries) {
      for (final style in ArtStyle.values) {
        for (final dot in [kArtMinDot, 0.46, kArtMaxDot]) {
          final png = await renderArtQrPng(
              data, ArtQrOptions(style: style, dot: dot),
              photo: p.value, size: 600);
          expect(png, isNotNull);
          expect(png!.length, greaterThan(1000));
          if (out != null) {
            File('$out/${p.key}_${style.name}_${(dot * 100).round()}.png')
                .writeAsBytesSync(png);
          }
        }
      }
      // معاينة المجاني (مخرّبة).
      final s = await renderArtQrPng(data, const ArtQrOptions(),
          photo: p.value, size: 600, scramble: true);
      if (out != null) File('$out/${p.key}_scrambled.png').writeAsBytesSync(s!);
    }
    // ألوان غامقة ثانية.
    final navy = await renderArtQrPng(
        data, const ArtQrOptions(dark: Color(0xFF14213D), round: false),
        photo: photos['photo1'], size: 600);
    if (out != null) File('$out/navy_square.png').writeAsBytesSync(navy!);
  });
}
