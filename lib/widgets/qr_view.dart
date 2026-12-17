import 'dart:math' as math;
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:barcode/barcode.dart' as bc;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr/qr.dart';

import '../data/qr_item.dart';
import '../data/qr_content.dart';
import '../l10n.dart';
import 'social_badge.dart';

/// مصفوفة الرمز الجاهزة للرسم.
class QrMatrix {
  final int size;
  final List<List<bool>> dark;
  QrMatrix(this.size, this.dark);

  static final _cache = <String, QrMatrix?>{};

  /// يرجّع null إذا كان النص طويلًا جدًا.
  /// [high]: تصحيح أخطاء عالي (H) لما يكون في شعار بالنص.
  static QrMatrix? tryCreate(String data, {bool high = false}) {
    final key = '${high ? 'H' : 'M'}|$data';
    if (_cache.containsKey(key)) return _cache[key];
    QrMatrix? m;
    try {
      final code = QrCode.fromData(
        data: data,
        errorCorrectLevel:
            high ? QrErrorCorrectLevel.H : QrErrorCorrectLevel.M,
      );
      final img = QrImage(code);
      final n = img.moduleCount;
      m = QrMatrix(
        n,
        List.generate(n, (r) => List.generate(n, (c) => img.isDark(r, c))),
      );
    } catch (_) {
      m = null;
    }
    if (_cache.length > 64) _cache.clear();
    _cache[key] = m;
    return m;
  }

  static QrMatrix? forStyle(String data, QrStyle style) =>
      tryCreate(data, high: style.needsHighEc);
}

/// هل النص فيه حروف عربية؟ (لاتجاه الكتابة).
bool hasArabic(String s) => RegExp(r'[؀-ۿ]').hasMatch(s);

TextDirection textDirFor(String s) =>
    hasArabic(s) ? TextDirection.rtl : TextDirection.ltr;

/// معاينة برو للمجاني: بنقلب جزء صغير من نقاط الرمز عشان شكله يضل
/// زي ما هو، بس لقطة الشاشة ما تنقرا.
bool _scrambleQr = false;

/// يرسم [paint] والرمز مخرّب إذا [on].
void withScrambledQr(bool on, void Function() paint) {
  if (!on) return paint();
  final prev = _scrambleQr;
  _scrambleQr = true;
  try {
    paint();
  } finally {
    _scrambleQr = prev;
  }
}

/// نفس قلب المربعات بمعاينة برو، لرسّامين ثانيين (الرمز الفني).
bool previewFlipCell(int r, int c) => _flipCell(r, c);

bool _flipCell(int r, int c) => (r * 92821 + c * 68917 + r * c * 31) % 997 < 120;

/// علامة "رَمز برو" مكررة بالمايل على كل المعاينة.
void paintProTiles(Canvas canvas, Size size) {
  final w = size.width, h = size.height;
  final fs = math.max(10.0, math.min(w, h) * 0.06);
  final tp = TextPainter(
    text: TextSpan(
      text: tr('رَمز برو', 'RAMZ PRO'),
      style: TextStyle(
        fontFamily: 'Readex',
        fontSize: fs,
        fontWeight: FontWeight.w700,
        color: const Color(0x3DFFFFFF),
        letterSpacing: isEn ? fs * 0.08 : 0,
        shadows: const [Shadow(color: Color(0x33000000), blurRadius: 2)],
      ),
    ),
    textDirection: TextDirection.rtl,
  )..layout();
  final stepX = tp.width + fs * 2.2, stepY = fs * 3.2;
  canvas.save();
  canvas.clipRect(Offset.zero & size);
  canvas.translate(w / 2, h / 2);
  canvas.rotate(-0.5);
  final span = math.sqrt(w * w + h * h) / 2 + stepX;
  var row = 0;
  for (var y = -span; y <= span; y += stepY, row++) {
    final shift = row.isEven ? 0.0 : stepX / 2;
    for (var x = -span - shift; x <= span; x += stepX) {
      tp.paint(canvas, Offset(x, y - tp.height / 2));
    }
  }
  canvas.restore();
}

/// يرسم نقاط الرمز وعيونه وشعاره داخل [rect] (بدون الخلفية).
void paintQrCode(
  Canvas canvas,
  Rect rect,
  QrMatrix matrix,
  QrStyle style, {
  ui.Image? logoImage,
}) {
  final n = matrix.size;
  final m = rect.shortestSide / n;
  final o = rect.topLeft;

  Paint fill(Color c, [Color? c2]) {
    final p = Paint()
      ..isAntiAlias = true
      ..color = c;
    if (c2 != null) {
      p.shader = ui.Gradient.linear(
          rect.topLeft, rect.bottomRight, [c, c2]);
    }
    return p;
  }

  final body = fill(style.fg, style.fg2);
  final eyePaint =
      style.eye != null ? fill(style.eye!) : fill(style.fg, style.fg2);

  bool inFinder(int r, int c) =>
      (r < 7 && c < 7) || (r < 7 && c >= n - 7) || (r >= n - 7 && c < 7);

  // مساحة الشعار بالنص (بالوحدات).
  var logoCells = 0;
  if (style.hasLogo) {
    logoCells = (n * style.logoSize.fraction).round();
    if ((n - logoCells).isOdd) logoCells++;
  }
  final ls = (n - logoCells) ~/ 2;
  bool inLogo(int r, int c) =>
      logoCells > 0 &&
      r >= ls &&
      r < ls + logoCells &&
      c >= ls &&
      c < ls + logoCells;

  final path = Path();
  for (var r = 0; r < n; r++) {
    for (var c = 0; c < n; c++) {
      final dark = _scrambleQr && _flipCell(r, c)
          ? !matrix.dark[r][c]
          : matrix.dark[r][c];
      if (inFinder(r, c) || inLogo(r, c) || !dark) continue;
      final cell = Rect.fromLTWH(o.dx + c * m, o.dy + r * m, m, m);
      switch (style.shape) {
        case QrShape.square:
          // تكبير بسيط لمنع الخطوط الرفيعة بين المربعات.
          path.addRect(cell.inflate(0.25));
        case QrShape.round:
          path.addRRect(RRect.fromRectAndRadius(
              cell.deflate(m * 0.04), Radius.circular(m * 0.3)));
        case QrShape.dot:
          path.addOval(Rect.fromCircle(center: cell.center, radius: m * 0.46));
        case QrShape.diamond:
          final cx = cell.center.dx, cy = cell.center.dy, h = m * 0.54;
          path
            ..moveTo(cx, cy - h)
            ..lineTo(cx + h, cy)
            ..lineTo(cx, cy + h)
            ..lineTo(cx - h, cy)
            ..close();
      }
    }
  }
  canvas.drawPath(path, body);

  // العيون الثلاث.
  final eyes = [
    (Offset.zero, 0),
    (Offset((n - 7) * m, 0), 1),
    (Offset(0, (n - 7) * m), 2),
  ];
  for (final (pos, which) in eyes) {
    final outer = Rect.fromLTWH(o.dx + pos.dx, o.dy + pos.dy, 7 * m, 7 * m);
    final hole = outer.deflate(m);
    final inner = outer.deflate(2 * m);
    final eyePath = Path()..fillType = PathFillType.evenOdd;
    switch (style.eyeShape) {
      case EyeShape.square:
        eyePath
          ..addRect(outer)
          ..addRect(hole)
          ..addRect(inner);
      case EyeShape.rounded:
        eyePath
          ..addRRect(RRect.fromRectAndRadius(outer, Radius.circular(m * 1.8)))
          ..addRRect(RRect.fromRectAndRadius(hole, Radius.circular(m * 1.1)))
          ..addRRect(RRect.fromRectAndRadius(inner, Radius.circular(m * 0.9)));
      case EyeShape.circle:
        eyePath
          ..addOval(outer)
          ..addOval(hole)
          ..addOval(inner);
      case EyeShape.leaf:
        RRect leaf(Rect r, double big, double small) {
          final b = Radius.circular(big), s = Radius.circular(small);
          // الورقة: زاويتين متقابلتين مدوّرات.
          return switch (which) {
            1 => RRect.fromRectAndCorners(r,
                topLeft: s, topRight: b, bottomLeft: b, bottomRight: s),
            _ => RRect.fromRectAndCorners(r,
                topLeft: b, topRight: s, bottomLeft: s, bottomRight: b),
          };
        }
        eyePath
          ..addRRect(leaf(outer, m * 3, m * 0.5))
          ..addRRect(leaf(hole, m * 2.2, m * 0.2))
          ..addRRect(leaf(inner, m * 1.4, m * 0.3));
    }
    canvas.drawPath(eyePath, eyePaint);
  }

  // الشعار.
  if (logoCells > 0) {
    final box = Rect.fromLTWH(
        o.dx + ls * m, o.dy + ls * m, logoCells * m, logoCells * m);
    final plate = box.deflate(m * 0.35);
    final rr = RRect.fromRectAndRadius(plate, Radius.circular(m * 1.2));
    canvas.drawRRect(rr, Paint()..color = style.bg);
    final icon = style.logoIcon;
    final social = style.logoSocial;
    if (social != null) {
      paintSocialBadge(canvas, plate.deflate(m * 0.3), SocialNet.byId(social),
          rounded: true);
    } else if (logoImage != null) {
      canvas.save();
      final imgRect = plate.deflate(m * 0.35);
      canvas.clipRRect(
          RRect.fromRectAndRadius(imgRect, Radius.circular(m * 0.9)));
      paintImage(
        canvas: canvas,
        rect: imgRect,
        image: logoImage,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      );
      canvas.restore();
    } else if (icon != null) {
      final tp = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontSize: plate.width * 0.72,
            color: style.eyeColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas,
          plate.center - Offset(tp.width / 2, tp.height / 2));
    }
  }
}

/// نص على الرسم بخط رَمز.
TextPainter _text(String s, double size, Color color, double maxW,
    {FontWeight weight = FontWeight.w700}) {
  return TextPainter(
    text: TextSpan(
      text: s,
      style: GoogleFonts.readexPro(
          fontSize: size, fontWeight: weight, color: color, height: 1.2),
    ),
    textDirection: textDirFor(s),
    textAlign: TextAlign.center,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxW);
}

/// يرسم التصميم كامل: الخلفية والإطار والنص والرمز.
/// الحجم المطلوب: عرض W وارتفاع W × style.aspect.
void paintQrDesign(
  Canvas canvas,
  Size size,
  QrMatrix matrix,
  QrStyle style, {
  ui.Image? logoImage,
  bool rounded = true,
}) {
  final w = size.width;
  final radius = rounded ? w * 0.08 : 0.0;
  final bgPaint = Paint()..color = style.bg;
  final caption = style.caption.trim().isEmpty
      ? (style.frame == FrameStyle.none || style.frame == FrameStyle.label
          ? ''
          : tr('امسحني', 'Scan me'))
      : style.caption.trim();
  final tint = style.frameTint;

  switch (style.frame) {
    case FrameStyle.none:
      canvas.drawRRect(
          RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
          bgPaint);
      final pad = w * 0.09;
      paintQrCode(canvas, Rect.fromLTWH(pad, pad, w - pad * 2, w - pad * 2),
          matrix, style,
          logoImage: logoImage);

    case FrameStyle.label:
      canvas.drawRRect(
          RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
          bgPaint);
      final pad = w * 0.09;
      paintQrCode(canvas, Rect.fromLTWH(pad, pad, w - pad * 2, w - pad * 2),
          matrix, style,
          logoImage: logoImage);
      if (caption.isNotEmpty) {
        final tp = _text(caption, w * 0.085, tint, w - pad * 2);
        final top = w - pad * 0.35 + (size.height - w + pad * 0.35 - tp.height) / 2 - w * 0.02;
        tp.paint(canvas, Offset((w - tp.width) / 2, top));
      }

    case FrameStyle.banner:
      canvas.drawRRect(
          RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
          bgPaint);
      final pad = w * 0.08;
      paintQrCode(canvas, Rect.fromLTWH(pad, pad, w - pad * 2, w - pad * 2),
          matrix, style,
          logoImage: logoImage);
      final barTop = w - pad * 0.2;
      final bar = Rect.fromLTWH(
          pad, barTop, w - pad * 2, size.height - barTop - pad * 0.9);
      canvas.drawRRect(
          RRect.fromRectAndRadius(bar, Radius.circular(bar.height / 2)),
          Paint()..color = tint);
      final tp = _text(caption, w * 0.075, style.bg, bar.width - w * 0.08);
      tp.paint(canvas,
          Offset(bar.center.dx - tp.width / 2, bar.center.dy - tp.height / 2));

    case FrameStyle.bubble:
      // بطاقة بإطار ملوّن وعنوان فوق.
      final tabH = w * 0.2;
      final card = Rect.fromLTWH(0, tabH * 0.55, w, size.height - tabH * 0.55);
      final rr = RRect.fromRectAndRadius(card, Radius.circular(radius));
      canvas.drawRRect(rr, Paint()..color = tint);
      final innerCard = card.deflate(w * 0.035);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              innerCard, Radius.circular(radius * 0.75)),
          bgPaint);
      final tp = _text(caption, w * 0.072, style.bg, w * 0.7);
      final tabW = (tp.width + w * 0.12).clamp(w * 0.35, w * 0.85);
      final tab = Rect.fromCenter(
          center: Offset(w / 2, tabH * 0.55), width: tabW, height: tabH * 0.8);
      canvas.drawRRect(
          RRect.fromRectAndRadius(tab, Radius.circular(tab.height / 2)),
          Paint()..color = tint);
      // سهم صغير تحت العنوان.
      canvas.drawPath(
          Path()
            ..moveTo(w / 2 - w * 0.03, tab.bottom - 1)
            ..lineTo(w / 2 + w * 0.03, tab.bottom - 1)
            ..lineTo(w / 2, tab.bottom + w * 0.03)
            ..close(),
          Paint()..color = tint);
      tp.paint(canvas,
          Offset(tab.center.dx - tp.width / 2, tab.center.dy - tp.height / 2));
      final qrSide = innerCard.width - w * 0.13;
      final top = tab.bottom + (innerCard.bottom - tab.bottom - qrSide) / 2;
      paintQrCode(
          canvas,
          Rect.fromLTWH((w - qrSide) / 2, top, qrSide, qrSide),
          matrix,
          style,
          logoImage: logoImage);
  }
}

/// يحمّل صور الشعارات المحفوظة على الجهاز.
class LogoStore extends ChangeNotifier {
  LogoStore._();
  static final instance = LogoStore._();

  final _images = <String, ui.Image>{};
  final _loading = <String>{};
  Directory? _dir;

  Future<Directory> dir() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/logos');
    if (!await d.exists()) await d.create(recursive: true);
    return _dir = d;
  }

  /// ينسخ صورة اختارها المستخدم ويرجّع اسمها.
  Future<String> save(Uint8List bytes) async {
    final d = await dir();
    final name = '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}.img';
    await File('${d.path}/$name').writeAsBytes(bytes, flush: true);
    return name;
  }

  ui.Image? image(String? name) {
    if (name == null) return null;
    final img = _images[name];
    if (img == null && !_loading.contains(name)) unawaited(_load(name));
    return img;
  }

  Future<ui.Image?> load(String? name) async {
    if (name == null) return null;
    if (_images[name] != null) return _images[name];
    await _load(name);
    return _images[name];
  }

  Future<void> _load(String name) async {
    _loading.add(name);
    try {
      final d = await dir();
      final f = File('${d.path}/$name');
      if (await f.exists()) {
        final codec = await ui.instantiateImageCodec(await f.readAsBytes(),
            targetWidth: 512);
        final frame = await codec.getNextFrame();
        _images[name] = frame.image;
        notifyListeners();
      }
    } catch (_) {
    } finally {
      _loading.remove(name);
    }
  }
}

class _DesignPainter extends CustomPainter {
  final QrMatrix matrix;
  final QrStyle style;
  final ui.Image? logo;
  final bool guard;
  _DesignPainter(this.matrix, this.style, this.logo, {this.guard = false});

  @override
  void paint(Canvas canvas, Size size) {
    withScrambledQr(guard,
        () => paintQrDesign(canvas, size, matrix, style, logoImage: logo));
    if (guard) paintProTiles(canvas, size);
  }

  @override
  bool shouldRepaint(_DesignPainter old) =>
      old.matrix != matrix ||
      old.style != style ||
      old.logo != logo ||
      old.guard != guard;
}

/// عرض الرمز بتصميمه الكامل (يحسب ارتفاعه من عرضه).
class QrDesignView extends StatelessWidget {
  final String data;
  final QrStyle style;
  final String? semanticLabel;

  /// معاينة برو للمجاني: علامة مكررة ورمز ما بينقرا من لقطة شاشة.
  final bool guard;

  const QrDesignView({
    super.key,
    required this.data,
    required this.style,
    this.semanticLabel,
    this.guard = false,
  });

  @override
  Widget build(BuildContext context) {
    final matrix = QrMatrix.forStyle(data, style);
    if (matrix == null) {
      return AspectRatio(
        aspectRatio: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
              color: style.bg, borderRadius: BorderRadius.circular(16)),
          child: Center(
            child: Text(
              tr('النص طويل جدًا', 'Text is too long'),
              textAlign: TextAlign.center,
              style: TextStyle(color: style.fg, fontSize: 12),
            ),
          ),
        ),
      );
    }
    return Semantics(
      label: semanticLabel ?? tr('رمز QR', 'QR code'),
      image: true,
      child: AspectRatio(
        aspectRatio: 1 / style.aspect,
        child: ListenableBuilder(
          listenable: LogoStore.instance,
          builder: (context, _) => CustomPaint(
            painter: _DesignPainter(
                matrix, style, LogoStore.instance.image(style.logoFile),
                guard: guard),
          ),
        ),
      ),
    );
  }
}

// ---------------- الباركود الخطي ----------------

bc.Barcode? _barcodeFor(String format) => switch (format) {
      'ean13' => bc.Barcode.ean13(),
      'ean8' => bc.Barcode.ean8(),
      'upcA' => bc.Barcode.upcA(),
      'upcE' => bc.Barcode.upcE(),
      'code128' => bc.Barcode.code128(),
      'code39' => bc.Barcode.code39(),
      'code93' => bc.Barcode.code93(),
      'codabar' => bc.Barcode.codabar(),
      'itf14' => bc.Barcode.itf14(),
      'itf2of5' => bc.Barcode.itf(),
      _ => null,
    };

/// يرسم باركود خطي (أسود على أبيض دائمًا حتى ينقرا).
void paintBarcode(Canvas canvas, Size size, String format, String data) {
  canvas.drawRRect(
      RRect.fromRectAndRadius(
          Offset.zero & size, Radius.circular(size.width * 0.05)),
      Paint()..color = Colors.white);
  final code = _barcodeFor(format);
  final pad = size.width * 0.07;
  final area = Rect.fromLTWH(
      pad, pad, size.width - pad * 2, size.height - pad * 2);
  if (code == null) return;
  try {
    final els = code.make(data,
        width: area.width,
        height: area.height,
        drawText: true,
        fontHeight: area.height * 0.16);
    final p = Paint()..color = Colors.black;
    for (final e in els) {
      if (e is bc.BarcodeBar && e.black) {
        canvas.drawRect(
            Rect.fromLTWH(area.left + e.left, area.top + e.top, e.width,
                e.height),
            p);
      } else if (e is bc.BarcodeText) {
        final tp = TextPainter(
          text: TextSpan(
              text: e.text,
              style: TextStyle(
                  color: Colors.black,
                  fontSize: e.height,
                  fontFamily: 'monospace',
                  height: 1)),
          textDirection: TextDirection.ltr,
        )..layout();
        final dx = switch (e.align) {
          bc.BarcodeTextAlign.left => 0.0,
          bc.BarcodeTextAlign.center => (e.width - tp.width) / 2,
          bc.BarcodeTextAlign.right => e.width - tp.width,
        };
        tp.paint(canvas, Offset(area.left + e.left + dx, area.top + e.top));
      }
    }
  } catch (_) {}
}

class _BarcodePainter extends CustomPainter {
  final String format, data;
  _BarcodePainter(this.format, this.data);
  @override
  void paint(Canvas canvas, Size size) =>
      paintBarcode(canvas, size, format, data);
  @override
  bool shouldRepaint(_BarcodePainter o) => o.format != format || o.data != data;
}

class BarcodeView extends StatelessWidget {
  final String format, data;
  const BarcodeView({super.key, required this.format, required this.data});

  @override
  Widget build(BuildContext context) => Semantics(
        label: '${formatLabel(format)} $data',
        image: true,
        child: AspectRatio(
          aspectRatio: 1.7,
          child: CustomPaint(painter: _BarcodePainter(format, data)),
        ),
      );
}

/// عرض أي عنصر من السجل (QR بتصميمه أو باركود).
class ItemCodeView extends StatelessWidget {
  final QrItem item;
  const ItemCodeView({super.key, required this.item});

  @override
  Widget build(BuildContext context) => item.isLinear
      ? BarcodeView(format: item.format, data: item.data)
      : QrDesignView(
          data: item.data,
          style: item.style,
          semanticLabel: '${tr('رمز QR', 'QR code')}: ${item.display}');
}

/// يحوّل العنصر إلى صورة PNG (للحفظ والمشاركة والطباعة).
Future<Uint8List?> renderItemPng(QrItem item, {double size = 1024}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  late Size s;
  if (item.isLinear) {
    s = Size(size, size / 1.7);
    paintBarcode(canvas, s, item.format, item.data);
  } else {
    final matrix = QrMatrix.forStyle(item.data, item.style);
    if (matrix == null) return null;
    final logo = await LogoStore.instance.load(item.style.logoFile);
    s = Size(size, size * item.style.aspect);
    paintQrDesign(canvas, s, matrix, item.style, logoImage: logo);
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(s.width.round(), s.height.round());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return bytes?.buffer.asUint8List();
}
