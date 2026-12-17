import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../widgets/qr_view.dart';

/// الرمز الفني: الرمز مدموج جوا صورة أو لوجو، وبضل ينمسح.
///
/// الفكرة: الماسح بيقرا لون **نص** كل مربع. فبنرسم الصورة كاملة، وبنحط
/// بنص كل مربع نقطة صغيرة بلونه الصح (غامق أو فاتح)، وبنخلي العيون
/// والأنماط الثابتة صلبة. وبنستعمل تصحيح أخطاء عالي (H) عشان يتحمّل.
enum ArtStyle {
  /// نقاط صغيرة فوق الصورة (هافتون).
  dots,

  /// كل مربع ملوّن من الصورة نفسها، أغمق أو أفتح حسب الرمز.
  blend,
}

class ArtQrOptions {
  const ArtQrOptions({
    this.style = ArtStyle.dots,
    this.dot = 0.46,
    this.dark = const Color(0xFF0B0E12),
    this.round = true,
  });

  final ArtStyle style;

  /// حجم النقطة من المربع (٠٫٣ فني أكثر، ٠٫٦ أوضح للمسح).
  final double dot;
  final Color dark;
  final bool round;

  ArtQrOptions copyWith(
          {ArtStyle? style, double? dot, Color? dark, bool? round}) =>
      ArtQrOptions(
        style: style ?? this.style,
        dot: dot ?? this.dot,
        dark: dark ?? this.dark,
        round: round ?? this.round,
      );
}

const kArtMinDot = 0.36;
const kArtMaxDot = 0.62;

/// أطول نص بنقترحه للرمز الفني (بعده الرمز بيصير ناعم كثير).
const kArtSoftLimit = 120;

/// هامش حول الرمز بالوحدات (المنطقة الهادية اللي بحتاجها الماسح).
const kArtQuiet = 3;

/// مراكز أنماط المحاذاة لكل نسخة (معيار QR).
const _alignCenters = <List<int>>[
  [], [6, 18], [6, 22], [6, 26], [6, 30], [6, 34], //
  [6, 22, 38], [6, 24, 42], [6, 26, 46], [6, 28, 50], [6, 30, 54],
  [6, 32, 58], [6, 34, 62], [6, 26, 46, 66], [6, 26, 48, 70],
  [6, 26, 50, 74], [6, 30, 54, 78], [6, 30, 56, 82], [6, 30, 58, 86],
  [6, 34, 62, 90], [6, 28, 50, 72, 94], [6, 26, 50, 74, 98],
  [6, 30, 54, 78, 102], [6, 28, 54, 80, 106], [6, 32, 58, 84, 110],
  [6, 30, 58, 86, 114], [6, 34, 62, 90, 118], [6, 26, 50, 74, 98, 122],
  [6, 30, 54, 78, 102, 126], [6, 26, 52, 78, 104, 130],
  [6, 30, 56, 82, 108, 134], [6, 34, 60, 86, 112, 138],
  [6, 30, 58, 86, 114, 142], [6, 34, 62, 90, 118, 146],
  [6, 30, 54, 78, 102, 126, 150], [6, 24, 50, 76, 102, 128, 154],
  [6, 28, 54, 80, 106, 132, 158], [6, 32, 58, 84, 110, 136, 162],
  [6, 26, 54, 82, 110, 138, 166], [6, 30, 58, 86, 114, 142, 170],
];

/// المربعات الثابتة بالرمز (العيون، خطوط التوقيت، المحاذاة، معلومات
/// الشكل والنسخة). هذول بنرسمهم صلبين عشان الماسح يلقى الرمز بسرعة.
List<List<bool>> artFunctionMask(int n) {
  final m = List.generate(n, (_) => List.filled(n, false));
  void box(int r0, int c0, int size) {
    for (var r = r0; r < r0 + size; r++) {
      for (var c = c0; c < c0 + size; c++) {
        if (r >= 0 && c >= 0 && r < n && c < n) m[r][c] = true;
      }
    }
  }

  // العيون مع الفاصل حولها ومعلومات الشكل جنبها.
  box(0, 0, 9);
  box(0, n - 8, 8);
  box(n - 8, 0, 8);
  for (var i = 0; i < 8; i++) {
    m[8][n - 1 - i] = true;
    m[n - 1 - i][8] = true;
  }
  // خطوط التوقيت.
  for (var i = 0; i < n; i++) {
    m[6][i] = true;
    m[i][6] = true;
  }
  final version = (n - 17) ~/ 4;
  if (version >= 1 && version <= 40) {
    final centers = _alignCenters[version - 1];
    for (final r in centers) {
      for (final c in centers) {
        final nearFinder = (r < 9 && c < 9) ||
            (r < 9 && c > n - 10) ||
            (r > n - 10 && c < 9);
        if (!nearFinder) box(r - 2, c - 2, 5);
      }
    }
    if (version >= 7) {
      // معلومات النسخة: ٦×٣ فوق يمين و ٣×٦ تحت يسار.
      for (var r = 0; r < 6; r++) {
        for (var c = n - 11; c < n - 8; c++) {
          m[r][c] = true;
        }
      }
      for (var r = n - 11; r < n - 8; r++) {
        for (var c = 0; c < 6; c++) {
          m[r][c] = true;
        }
      }
    }
  }
  return m;
}

/// يرسم الصورة لتغطي [dst] (قص من النص).
void paintCover(Canvas canvas, Rect dst, ui.Image img, {Paint? paint}) {
  final iw = img.width.toDouble(), ih = img.height.toDouble();
  final scale = math.max(dst.width / iw, dst.height / ih);
  final sw = dst.width / scale, sh = dst.height / scale;
  final src = Rect.fromLTWH((iw - sw) / 2, (ih - sh) / 2, sw, sh);
  canvas.drawImageRect(img, src, dst,
      paint ?? (Paint()..filterQuality = FilterQuality.medium));
}

/// خلفية لطيفة لما المستخدم لسا ما اختار صورة.
void paintArtPlaceholder(Canvas canvas, Rect r) {
  canvas.drawRect(
      r,
      Paint()
        ..shader = ui.Gradient.linear(r.topLeft, r.bottomRight, const [
          Color(0xFF2B5876),
          Color(0xFF4E4376),
          Color(0xFFC8F23C),
        ], const [0, .6, 1]));
  final blob = Paint()
    ..shader = ui.Gradient.radial(
        r.center + Offset(-r.width * .18, r.height * .1),
        r.width * .45,
        const [Color(0xAAFF8A65), Color(0x00FF8A65)]);
  canvas.drawRect(r, blob);
}

/// مصفوفة لتعديل الصورة: تباين أعلى شوي عشان الألوان تبين.
const _contrast = <double>[
  1.15, 0, 0, 0, -12, //
  0, 1.15, 0, 0, -12,
  0, 0, 1.15, 0, -12,
  0, 0, 0, 1, 0,
];

/// يرسم الرمز الفني كامل داخل [size] (مربع).
///
/// [scramble]: معاينة برو للمجاني (الرمز ما بينقرا من لقطة الشاشة).
void paintArtQr(
  Canvas canvas,
  Size size,
  QrMatrix matrix,
  ArtQrOptions o, {
  ui.Image? photo,
  bool scramble = false,
}) {
  final n = matrix.size;
  final total = n + kArtQuiet * 2;
  final side = size.shortestSide;
  final m = side / total;
  final full = Offset.zero & Size(side, side);
  final code = Rect.fromLTWH(kArtQuiet * m, kArtQuiet * m, n * m, n * m);
  final light = const Color(0xFFFFFFFF);
  final mask = artFunctionMask(n);

  // ١) الصورة كاملة.
  canvas.save();
  canvas.clipRRect(RRect.fromRectAndRadius(full, Radius.circular(m * 1.6)));
  if (photo != null) {
    paintCover(canvas, full, photo,
        paint: Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = const ColorFilter.matrix(_contrast));
  } else {
    paintArtPlaceholder(canvas, full);
  }

  // ٢) الهامش فاتح عشان الماسح يعرف وين الرمز.
  final quiet = Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(full)
    ..addRect(code.inflate(m * 0.5));
  canvas.drawPath(quiet, Paint()..color = const Color(0xD9FFFFFF));

  final darkP = Paint()
    ..isAntiAlias = true
    ..color = o.dark;
  final lightP = Paint()
    ..isAntiAlias = true
    ..color = light;

  bool isDark(int r, int c) {
    final d = matrix.dark[r][c];
    return scramble && previewFlipCell(r, c) ? !d : d;
  }

  // ٣) كل مربع بيغمق أو بيفتح شوي من الصورة (بالدمج أقوى).
  {
    final blend = o.style == ArtStyle.blend;
    final shadeD = Paint()..color = o.dark.withValues(alpha: blend ? .52 : .2);
    final shadeL = Paint()..color = light.withValues(alpha: blend ? .5 : .22);
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (mask[r][c]) continue;
        final cell =
            Rect.fromLTWH(code.left + c * m, code.top + r * m, m, m);
        canvas.drawRect(cell, isDark(r, c) ? shadeD : shadeL);
      }
    }
  }

  // ٤) النقاط بنص كل مربع.
  final dotS = m * o.dot.clamp(kArtMinDot, kArtMaxDot);
  final dots = Path();
  final lights = Path();
  for (var r = 0; r < n; r++) {
    for (var c = 0; c < n; c++) {
      if (mask[r][c]) continue;
      final center =
          Offset(code.left + (c + .5) * m, code.top + (r + .5) * m);
      final rect = Rect.fromCenter(center: center, width: dotS, height: dotS);
      final target = isDark(r, c) ? dots : lights;
      if (o.round) {
        target.addOval(rect);
      } else {
        target.addRRect(
            RRect.fromRectAndRadius(rect, Radius.circular(dotS * .18)));
      }
    }
  }
  canvas.drawPath(lights, lightP);
  canvas.drawPath(dots, darkP);

  // ٥) الأنماط الثابتة صلبة. العيون بشكل دائري ناعم.
  for (var r = 0; r < n; r++) {
    for (var c = 0; c < n; c++) {
      if (!mask[r][c] || _inEye(r, c, n)) continue;
      final cell = Rect.fromLTWH(code.left + c * m, code.top + r * m, m, m)
          .inflate(.3);
      canvas.drawRect(cell, isDark(r, c) ? darkP : lightP);
    }
  }
  for (final e in [
    Offset(0, 0),
    Offset((n - 7).toDouble(), 0),
    Offset(0, (n - 7).toDouble()),
  ]) {
    _paintEye(canvas, code.topLeft + e * m, m, darkP, lightP);
  }
  canvas.restore();
}

/// العين نفسها (٧×٧) مع الفاصل الأبيض حولها.
bool _inEye(int r, int c, int n) {
  bool inBox(int r0, int c0) =>
      r >= r0 - 1 && r <= r0 + 7 && c >= c0 - 1 && c <= c0 + 7;
  return inBox(0, 0) || inBox(0, n - 7) || inBox(n - 7, 0);
}

void _paintEye(Canvas canvas, Offset o, double m, Paint dark, Paint light) {
  final outer = Rect.fromLTWH(o.dx - m, o.dy - m, m * 9, m * 9);
  canvas.drawRRect(
      RRect.fromRectAndRadius(outer, Radius.circular(m * 1.6)), light);
  final ring = Rect.fromLTWH(o.dx, o.dy, m * 7, m * 7);
  canvas.drawRRect(
      RRect.fromRectAndRadius(ring, Radius.circular(m * 2)), dark);
  canvas.drawRRect(
      RRect.fromRectAndRadius(ring.deflate(m), Radius.circular(m * 1.3)),
      light);
  canvas.drawRRect(
      RRect.fromRectAndRadius(ring.deflate(m * 2), Radius.circular(m * .9)),
      dark);
}

/// الرمز بتصحيح أخطاء عالي، أو null إذا النص طويل كثير.
QrMatrix? artMatrix(String data) => QrMatrix.tryCreate(data, high: true);

/// يرسم الرمز الفني كصورة PNG.
Future<Uint8List?> renderArtQrPng(
  String data,
  ArtQrOptions o, {
  ui.Image? photo,
  double size = 1200,
  bool scramble = false,
  void Function(Canvas, Size)? overlay,
}) async {
  final matrix = artMatrix(data);
  if (matrix == null) return null;
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  final s = Size(size, size);
  paintArtQr(canvas, s, matrix, o, photo: photo, scramble: scramble);
  overlay?.call(canvas, s);
  final pic = rec.endRecording();
  final img = await pic.toImage(size.round(), size.round());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  pic.dispose();
  return bytes?.buffer.asUint8List();
}
