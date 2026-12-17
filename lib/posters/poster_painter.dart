import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/brand_kit.dart';
import '../data/qr_content.dart';
import '../data/qr_item.dart';
import '../l10n.dart';
import '../widgets/social_badge.dart';
import '../widgets/qr_view.dart';
import 'doodles.dart';
import 'poster_templates.dart';

part 'characters.dart';
part 'ideas.dart';
part 'business.dart';

/// خط اليد (عربي + لاتيني).
const kHandFont = 'Marhey';

/// خط العناوين العريض.
const kDisplayFont = 'Lalezar';

/// يرسم البوستر بأي مقاس (كل شي نسبي لعرض الكانفس).
class PosterPainter extends CustomPainter {
  PosterPainter({
    required this.template,
    required this.item,
    required this.options,
    this.logo,
    this.codeLogo,
    this.watermark = false,
    this.guard = false,
  }) : _brand = options.palette < 0 ? BrandKit.instance.signature : 0;

  final int _brand;

  final PosterTemplate template;
  final QrItem item;
  final PosterOptions options;

  /// شعار المستخدم (للقوالب اللي فيها مكان للشعار).
  final ui.Image? logo;

  /// صورة الشعار اللي بنص الرمز نفسه (من تصميم الرمز).
  final ui.Image? codeLogo;

  /// علامة "صُمّم برَمز" الصغيرة (للنسخة المجانية).
  final bool watermark;

  /// معاينة قالب برو للمجاني: علامة "رَمز برو" مكررة، والرمز ما بينقرا
  /// من لقطة شاشة.
  final bool guard;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    withScrambledQr(
        guard,
        () => paintPoster(canvas, size, template, item, options,
            logo: logo, codeLogo: codeLogo, watermark: watermark));
    if (guard) paintProTiles(canvas, size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PosterPainter old) =>
      old.template != template ||
      old.item != item ||
      old.options != options ||
      old.logo != logo ||
      old.codeLogo != codeLogo ||
      old.watermark != watermark ||
      old.guard != guard ||
      old._brand != _brand;
}

/// يصدّر البوستر كصورة PNG بالمقاس الكامل (A4 = 2480×3508، ستوري = 1080×1920،
/// مربع = 1080×1080) مضروب بـ [pixelRatio].
Future<Uint8List> renderPosterPng(
  PosterTemplate template,
  QrItem item,
  PosterOptions options, {
  double pixelRatio = 1,
  bool watermark = false,
}) async {
  final px = options.size.pixels;
  final w = math.max(1, (px.width * pixelRatio).round());
  final h = math.max(1, (px.height * pixelRatio).round());
  ui.Image? logo;
  ui.Image? codeLogo;
  if (template.supportsLogo && options.showLogo && options.logo != null) {
    try {
      logo = await LogoStore.instance.load(options.logo);
    } catch (_) {}
  }
  if (item.style.logoFile != null) {
    try {
      codeLogo = await LogoStore.instance.load(item.style.logoFile);
    } catch (_) {}
  }
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final size = Size(w.toDouble(), h.toDouble());
  canvas.clipRect(Offset.zero & size);
  paintPoster(canvas, size, template, item, options,
      logo: logo, codeLogo: codeLogo, watermark: watermark);
  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  try {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

/// يرسم البوستر على [canvas].
void paintPoster(
  Canvas canvas,
  Size size,
  PosterTemplate t,
  QrItem item,
  PosterOptions o, {
  ui.Image? logo,
  ui.Image? codeLogo,
  bool watermark = false,
}) {
  _paintScene(canvas, size, t, item, o, logo: logo, codeLogo: codeLogo);
  if (watermark) paintWatermark(canvas, size);
}

/// علامة صغيرة بالزاوية: "صُمّم برَمز".
void paintWatermark(Canvas canvas, Size size) {
  final w = size.width;
  final fs = math.max(9.0, w * (isEn ? 0.021 : 0.026));
  final tp = TextPainter(
    text: TextSpan(
      text: tr('صُمّم برَمز', 'Made with Ramz'),
      style: TextStyle(
        fontFamily: kHandFont,
        fontSize: fs,
        fontWeight: FontWeight.w700,
        color: Color(0xFFF3F5F0),
        height: 1.2,
      ),
    ),
    textDirection: TextDirection.rtl,
  )..layout();
  final logoS = fs * 1.05;
  final padH = fs * 0.6;
  final padV = fs * 0.35;
  final gap = fs * 0.4;
  final boxW = padH * 2 + logoS + gap + tp.width;
  final boxH = padV * 2 + math.max(logoS, tp.height);
  final m = w * 0.03;
  final r = Rect.fromLTWH(m, size.height - m - boxH, boxW, boxH);
  canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(boxH / 2)),
      Paint()..color = Color(0x99000000));
  // شعار رَمز الصغير: مربع ليموني فيه ٤ مربعات.
  final lr = Rect.fromLTWH(
      r.left + padH, r.top + (boxH - logoS) / 2, logoS, logoS);
  canvas.drawRRect(RRect.fromRectAndRadius(lr, Radius.circular(logoS * 0.3)),
      Paint()..color = Color(0xFFC8F23C));
  final pad = logoS * 0.22;
  final g = logoS * 0.083;
  final cell = (logoS - pad * 2 - g) / 2;
  final dark = Paint()..color = Color(0xFF0B0E12);
  for (var i = 0; i < 4; i++) {
    final cx = lr.left + pad + (i % 2) * (cell + g);
    final cy = lr.top + pad + (i ~/ 2) * (cell + g);
    final cr = RRect.fromRectAndRadius(
        Rect.fromLTWH(cx, cy, cell, cell), Radius.circular(logoS * 0.055));
    if (i == 3) {
      canvas.drawRRect(
          cr.deflate(logoS * 0.0275),
          Paint()
            ..color = Color(0xFF0B0E12)
            ..style = PaintingStyle.stroke
            ..strokeWidth = logoS * 0.055);
    } else {
      canvas.drawRRect(cr, dark);
    }
  }
  tp.paint(canvas,
      Offset(lr.right + gap, r.top + (boxH - tp.height) / 2));
}

void _paintScene(
  Canvas canvas,
  Size size,
  PosterTemplate t,
  QrItem item,
  PosterOptions o, {
  ui.Image? logo,
  ui.Image? codeLogo,
}) {
  final x = _Ctx(canvas, size, t, item, o, logo, codeLogo);
  x.background();
  switch (t.scene) {
    case PosterScene.teaserTop:
      _teaserTop(x);
    case PosterScene.teaserBottom:
      _teaserBottom(x);
    case PosterScene.teaserPeekSide:
      _teaserPeekSide(x);
    case PosterScene.teaserPeekBottom:
      _teaserPeekBottom(x);
    case PosterScene.teaserSide:
      _teaserSide(x);
    case PosterScene.stickerBelly:
      _sticker(x, sign: false);
    case PosterScene.stickerSign:
      _sticker(x, sign: true);
    case PosterScene.wallpaper:
      _wallpaper(x);
    case PosterScene.printCard:
      _printCard(x);
    case PosterScene.charPeace:
      _charPeace(x);
    case PosterScene.charBlob:
      _charBlob(x);
    case PosterScene.charSign:
      _charSign(x);
    case PosterScene.charWallet:
      _charWallet(x);
    case PosterScene.charBear:
      _charBear(x);
    case PosterScene.charCool:
      _charCool(x);
    case PosterScene.charShock:
      _charShock(x);
    case PosterScene.charGhost:
      _charGhost(x);
    case PosterScene.charRobot:
      _charRobot(x);
    case PosterScene.charPhone:
      _charPhone(x);
    case PosterScene.charDetective:
      _charDetective(x);
    case PosterScene.charChef:
      _charChef(x);
    case PosterScene.charGift:
      _charGift(x);
    case PosterScene.charDuo:
      _charDuo(x);
    case PosterScene.charWhisper:
      _charWhisper(x);
    case PosterScene.charSpace:
      _charSpace(x);
    case PosterScene.charHero:
      _charHero(x);
    case PosterScene.charFishing:
      _charFishing(x);
    case PosterScene.charBalloons:
      _charBalloons(x);
    case PosterScene.charSleepy:
      _charSleepy(x);
    case PosterScene.charTurtle:
      _charTurtle(x);
    case PosterScene.charHeart:
      _charHeart(x);
    case PosterScene.charPenguin:
      _charPenguin(x);
    case PosterScene.charCoffee:
      _charCoffee(x);
    case PosterScene.charPolaroid:
      _charPolaroid(x);
    case PosterScene.charEnvelope:
      _charEnvelope(x);
    case PosterScene.charTreasure:
      _charTreasure(x);
    case PosterScene.charRocket:
      _charRocket(x);
    case PosterScene.charTeacher:
      _charTeacher(x);
    case PosterScene.charCactus:
      _charCactus(x);
    case PosterScene.charDog:
      _charDog(x);
    case PosterScene.ideaScratch:
      _ideaScratch(x);
    case PosterScene.ideaCamera:
      _ideaCamera(x);
    case PosterScene.ideaEyeChart:
      _ideaEyeChart(x);
    case PosterScene.ideaMaze:
      _ideaMaze(x);
    case PosterScene.ideaMuseum:
      _ideaMuseum(x);
    case PosterScene.ideaClaw:
      _ideaClaw(x);
    case PosterScene.ideaPopup:
      _ideaPopup(x);
    case PosterScene.ideaHypno:
      _ideaHypno(x);
    case PosterScene.bizMenu:
      _bizMenu(x);
    case PosterScene.bizCard:
      _bizCard(x);
    case PosterScene.bizWifi:
      _bizWifi(x);
    case PosterScene.bizReview:
      _bizReview(x);
    case PosterScene.bizSocial:
      _bizSocial(x);
    case PosterScene.bizLinks:
      _bizLinks(x);
    case PosterScene.bizInvite:
      _bizInvite(x);
    case PosterScene.bizPay:
      _bizPay(x);
    case PosterScene.bizSale:
      _bizSale(x);
    case PosterScene.bizTicket:
      _bizTicket(x);
    case PosterScene.bizChips:
      _bizChips(x);
    case PosterScene.bizListing:
      _bizChips(x, band: true);
  }
}

// ======================= أدوات مشتركة =======================

class _Ctx {
  _Ctx(this.c, this.size, this.t, this.item, this.o, this.logo, this.codeLogo)
      : pal = t.paletteAt(o.palette),
        u = size.width / 100,
        rnd = math.Random(_seed(t.id));

  final Canvas c;
  final Size size;
  final PosterTemplate t;
  final QrItem item;
  final PosterOptions o;
  final ui.Image? logo;
  final ui.Image? codeLogo;
  final PosterPalette pal;
  final double u;
  final math.Random rnd;

  double get w => size.width;
  double get h => size.height;
  double get aspect => h / w;
  double get lw => u * 0.75;
  bool get mirror => t.mirror;

  static int _seed(String s) {
    var v = 7;
    for (final ch in s.codeUnits) {
      v = (v * 31 + ch) & 0x7fffffff;
    }
    return v;
  }

  /// يعكس الإحداثي الأفقي إذا القالب معكوس.
  double mx(double v) => mirror ? w - v : v;
  Rect mr(Rect r) =>
      mirror ? Rect.fromLTRB(w - r.right, r.top, w - r.left, r.bottom) : r;
  Offset mo(Offset p) => mirror ? Offset(w - p.dx, p.dy) : p;

  DoodleInk get ink => pal.doodleInk;

  /// لون نص واضح فوق لون المميز.
  Color get onAccent =>
      pal.accent.computeLuminance() > 0.45 ? const Color(0xFF15171A) : Colors.white;

  /// لون حد الرسومات العامة (السهم، النجوم...).
  Color get decoLine => pal.isDark ? pal.text : pal.ink;

  void background() {
    if (pal.transparent) return;
    final rect = Offset.zero & size;
    c.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(rect.topLeft, rect.bottomRight,
              [pal.bg, pal.bg2 ?? pal.bg]));
    switch (t.category) {
      case PosterCategory.characters:
        // خربشات خفيفة بالزوايا.
        final p = Paint()
          ..color = pal.text.withValues(alpha: .08)
          ..style = PaintingStyle.stroke
          ..strokeWidth = u * 0.5
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 10; i++) {
          final pos = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
          final r = u * (1 + rnd.nextDouble() * 1.5);
          if (i.isEven) {
            c.drawCircle(pos, r, p);
          } else {
            c.drawLine(pos - Offset(r, 0), pos + Offset(r, 0), p);
            c.drawLine(pos - Offset(0, r), pos + Offset(0, r), p);
          }
        }
      case PosterCategory.ideas:
      case PosterCategory.business:
      case PosterCategory.work:
      case PosterCategory.property:
      case PosterCategory.events:
      case PosterCategory.community:
        break;
      case PosterCategory.curiosity:
        // شبكة نقاط خفيفة.
        final p = Paint()..color = pal.text.withValues(alpha: .07);
        final step = 6 * u;
        for (var y = step / 2; y < h; y += step) {
          for (var xx = step / 2; xx < w; xx += step) {
            c.drawCircle(Offset(xx, y), u * 0.45, p);
          }
        }
      case PosterCategory.wallpaper:
        for (var i = 0; i < 26; i++) {
          final pos = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
          final r = u * (0.6 + rnd.nextDouble() * 1.4);
          final col = (i.isEven ? pal.accent2 : pal.text)
              .withValues(alpha: 0.18 + rnd.nextDouble() * 0.25);
          if (i % 3 == 0) {
            c.drawPath(sparklePath(pos, r * 1.6), Paint()..color = col);
          } else {
            c.drawCircle(pos, r * 0.45, Paint()..color = col);
          }
        }
      case PosterCategory.sticker:
        for (var i = 0; i < 16; i++) {
          final pos = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
          c.drawCircle(pos, u * (0.4 + rnd.nextDouble() * 0.8),
              Paint()..color = pal.accent.withValues(alpha: .16));
        }
      case PosterCategory.print:
        final inner = rect.deflate(3 * u);
        c.drawRRect(
            RRect.fromRectAndRadius(inner, Radius.circular(4 * u)),
            Paint()
              ..color = pal.text.withValues(alpha: .22)
              ..style = PaintingStyle.stroke
              ..strokeWidth = u * 0.35);
    }
  }

  /// يقيس نص ويصغّره حتى يدخل بالصندوق.
  TextPainter fit(
    String text, {
    required double maxW,
    required double maxH,
    required double maxSize,
    String family = kHandFont,
    FontWeight weight = FontWeight.w700,
    Color? color,
    int maxLines = 4,
    double height = 1.35,
    Paint? foreground,
  }) {
    var fs = maxSize;
    late TextPainter tp;
    for (var i = 0; i < 30; i++) {
      tp = _tp(text, fs, family, weight, color ?? pal.text, maxLines, height,
          foreground);
      tp.layout(maxWidth: maxW);
      if ((tp.height <= maxH && !tp.didExceedMaxLines) || fs < u * 1.2) break;
      fs *= 0.92;
    }
    return tp;
  }

  TextPainter _tp(String text, double fs, String family, FontWeight weight,
      Color color, int maxLines, double height, Paint? foreground) {
    return TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: family,
          fontSize: fs,
          fontWeight: weight,
          height: height,
          color: foreground == null ? color : null,
          foreground: foreground,
        ),
      ),
      textDirection: textDirFor(text),
      textAlign: TextAlign.center,
      maxLines: maxLines,
      ellipsis: '…',
      textWidthBasis: TextWidthBasis.longestLine,
    );
  }

  /// يرسم نص داخل [box] (بالنص) ويرجّع مكانه الفعلي.
  Rect text(
    String s,
    Rect box, {
    required double maxSize,
    String family = kHandFont,
    FontWeight weight = FontWeight.w700,
    Color? color,
    int maxLines = 4,
    double height = 1.35,
    Color? outline,
    double outlineWidth = 0,
    Alignment align = Alignment.center,
  }) {
    final str = s.trim();
    if (str.isEmpty) {
      return Rect.fromCenter(center: box.center, width: 0, height: 0);
    }
    final tp = fit(str,
        maxW: box.width,
        maxH: box.height,
        maxSize: maxSize,
        family: family,
        weight: weight,
        color: color,
        maxLines: maxLines,
        height: height);
    final dx = box.left + (box.width - tp.width) * (align.x + 1) / 2;
    final dy = box.top + (box.height - tp.height) * (align.y + 1) / 2;
    final pos = Offset(dx, dy);
    if (outline != null && outlineWidth > 0) {
      final fs = (tp.text!.style!.fontSize)!;
      final stroke = _tp(
          str,
          fs,
          family,
          weight,
          outline,
          maxLines,
          height,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = outlineWidth
            ..strokeJoin = StrokeJoin.round
            ..color = outline);
      stroke.layout(maxWidth: box.width);
      stroke.paint(c, pos);
    }
    tp.paint(c, pos);
    return pos & Size(tp.width, tp.height);
  }

  /// لوحة بيضاء فيها الرمز (مع منطقة هادئة حوله).
  void codePlate(
    Rect plate, {
    bool shadow = true,
    bool border = true,
    double radius = 0.1,
    bool dots = false,
    bool gradient = false,
  }) {
    final rr = RRect.fromRectAndRadius(plate, Radius.circular(plate.width * radius));
    if (shadow) {
      c.drawRRect(rr.shift(Offset(plate.width * 0.025, plate.width * 0.03)),
          Paint()..color = pal.isDark ? pal.accent : pal.ink);
    }
    c.drawRRect(rr, Paint()..color = Colors.white);
    if (border) {
      c.drawRRect(
          rr,
          Paint()
            ..color = pal.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = lw);
    }
    code(plate.deflate(plate.width * 0.01), dots: dots, gradient: gradient);
  }

  /// الرمز نفسه (أو الباركود) داخل مربع أبيض.
  void code(Rect plate, {bool dots = false, bool gradient = false}) {
    if (item.isLinear) {
      final bw = plate.width * 0.92;
      final r = Rect.fromCenter(center: plate.center, width: bw, height: bw / 1.7);
      c.save();
      c.translate(r.left, r.top);
      paintBarcode(c, r.size, item.format, item.data);
      c.restore();
      return;
    }
    var fg = pal.code;
    var fg2 = gradient ? pal.code2 : null;
    // الرمز لازم يضل غامق على أبيض حتى ينقرا.
    if (fg.computeLuminance() > 0.18) fg = const Color(0xFF111418);
    if (fg2 != null && fg2.computeLuminance() > 0.18) fg2 = fg;
    var style = item.style.copyWith(
      fg: fg,
      fg2: () => fg2,
      bg: Colors.white,
      eye: () => fg,
      frame: FrameStyle.none,
      frameColor: () => null,
    );
    if (dots) style = style.copyWith(shape: QrShape.dot, eyeShape: EyeShape.circle);
    final m = QrMatrix.forStyle(item.data, style);
    if (m == null) {
      text(tr('النص طويل جدًا', 'Text is too long'), plate.deflate(plate.width * 0.1),
          maxSize: plate.width * 0.08, color: const Color(0xFF111418));
      return;
    }
    final n = m.size;
    // منطقة هادئة ٣٫٥ وحدة من كل جهة.
    final side = plate.shortestSide * n / (n + 7);
    paintQrCode(c, Rect.fromCenter(center: plate.center, width: side, height: side),
        m, style,
        logoImage: codeLogo);
  }

  void arrow(Offset from, Offset to, {double bend = 1, ArrowStyle? style, Color? color}) {
    drawDoodleArrow(c, from, to, style ?? t.arrow, color ?? pal.accent, u * 0.95,
        bend: mirror ? -bend : bend);
  }

  void sparkles(List<Offset> at, double r) {
    for (final (i, p) in at.indexed) {
      drawStar(c, p, r * (i.isEven ? 1 : 0.7), pal.accent2, decoLine, lw * 0.7,
          sparkle: true);
    }
  }

  /// علامة استفهام بخط اليد.
  void question(Offset at, double size, {double angle = 0, Color? color}) {
    final q = hasArabic(o.caption) || o.caption.trim().isEmpty ? '؟' : '?';
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(angle);
    final tp = TextPainter(
      text: TextSpan(
          text: q,
          style: TextStyle(
              fontFamily: kHandFont,
              fontWeight: FontWeight.w700,
              fontSize: size,
              height: 1,
              color: color ?? pal.accent2)),
      textDirection: TextDirection.rtl,
    )..layout();
    tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
    c.restore();
  }

  /// خط تحت النص مرسوم باليد.
  void underline(Rect textRect) {
    if (textRect.isEmpty) return;
    final y = textRect.bottom + u * 0.6;
    final x0 = textRect.center.dx - textRect.width * 0.32;
    final x1 = textRect.center.dx + textRect.width * 0.32;
    c.drawPath(
        Path()
          ..moveTo(x0, y)
          ..quadraticBezierTo((x0 + x1) / 2, y + u * 1.8, x1, y - u * 0.3),
        Paint()
          ..color = pal.accent2
          ..style = PaintingStyle.stroke
          ..strokeWidth = u * 1.1
          ..strokeCap = StrokeCap.round);
  }

  void doodle(
    Rect box, {
    DoodlePose? pose,
    DoodleLayer layer = DoodleLayer.all,
    Offset? pointAt,
    List<Offset>? hands,
    bool belly = false,
    bool? flip,
    Color? silhouette,
    double grow = 0,
    double blur = 0,
  }) {
    drawDoodle(c, box, t.character,
        pose: pose ?? t.pose,
        ink: ink,
        hat: t.hat,
        layer: layer,
        pointAt: pointAt,
        hands: hands,
        holding: t.prop,
        belly: belly,
        mirror: flip ?? mirror,
        silhouette: silhouette,
        grow: grow,
        blur: blur);
  }

  void logoSlot(Rect r) {
    final img = logo;
    if (img == null) return;
    final center = r.center;
    final rad = r.shortestSide / 2;
    c.drawCircle(center + Offset(lw * 0.8, lw), rad, Paint()..color = pal.isDark ? pal.accent : pal.ink);
    c.drawCircle(center, rad, Paint()..color = Colors.white);
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: rad * 0.9)));
    paintImage(
      canvas: c,
      rect: Rect.fromCircle(center: center, radius: rad * 0.9),
      image: img,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.high,
    );
    c.restore();
    c.drawCircle(
        center,
        rad,
        Paint()
          ..color = pal.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = lw);
  }
}

// ======================= فضول =======================

double _capH(_Ctx x) => x.aspect > 1.6
    ? 44 * x.u
    : x.aspect > 1.2
        ? 30 * x.u
        : 25 * x.u;

Rect _caption(_Ctx x, Rect box) {
  final r = x.text(x.o.caption, box,
      maxSize: (x.aspect > 1.6 ? 11.5 : 9.5) * x.u,
      maxLines: 4,
      height: 1.45);
  return r;
}

/// نص فوق، رمز تحت، شخصية بالزاوية.
void _teaserTop(_Ctx x) {
  final u = x.u;
  final top = x.aspect > 1.6 ? 12 * u : 6 * u;
  final capBox = Rect.fromLTWH(7 * u, top, 86 * u, _capH(x));
  final tr = _caption(x, capBox);
  x.underline(tr);
  final top0 = math.max(tr.bottom, top + 6 * u) + 4 * u;
  final avail = x.h - top0;
  final s = math.min((x.aspect > 1.6 ? 56 : 50) * u, avail * 0.6);
  final cb = math.min(38 * u, avail * 0.5);
  // نحسب بدون عكس، وبعدين نعكس إذا لزم.
  final cx = math.min(math.max(60 * u, 3 * u + cb * 0.9 + s / 2 + 2 * u),
      96 * u - s / 2);
  final cy = math.min(top0 + avail * 0.44, x.h - 3 * u - s / 2);
  final plateU = Rect.fromCenter(center: Offset(cx, cy), width: s, height: s);
  final charU = Rect.fromLTWH(3 * u, x.h - cb - 2 * u, cb, cb);
  final trLeftU = x.mirror ? x.w - tr.right : tr.left;

  x.codePlate(x.mr(plateU));
  x.arrow(x.mo(Offset(math.max(trLeftU, 10 * u) + 2 * u, tr.bottom + 4 * u)),
      x.mo(Offset(plateU.left - 3 * u, plateU.top + s * 0.32)),
      bend: 1);
  x.sparkles([
    x.mo(Offset(plateU.right + 2 * u, plateU.top - 2 * u)),
    x.mo(Offset(plateU.right - 4 * u, plateU.top - 5 * u)),
  ], 2.4 * u);
  x.doodle(x.mr(charU));
  if (x.t.pose == DoodlePose.shrug || x.t.pose == DoodlePose.peace) {
    x.question(x.mo(Offset(charU.center.dx - cb * 0.12, charU.top + cb * 0.02)),
        cb * 0.22,
        angle: -0.2);
  }
}

/// رمز فوق، نص تحت.
void _teaserBottom(_Ctx x) {
  final u = x.u;
  final story = x.aspect > 1.6;
  final top = story ? 16 * u : 7 * u;
  final s = story ? 62 * u : math.min(52 * u, x.h * 0.40);
  final plate = x.mr(Rect.fromLTWH(46 * u - s / 2, top, s, s));
  final areaTop = plate.bottom + 6 * u;
  final areaH = x.h - 3 * u - areaTop;
  final cb = math.min(story ? 42 * u : 34 * u, areaH * 0.9);
  final capW = math.min(60 * u, 97 * u - cb - 7 * u);
  final capBox = x.mr(Rect.fromLTWH(5 * u, areaTop, capW, areaH));
  final tr = x.text(x.o.caption, capBox,
      maxSize: (story ? 11 : 8.8) * u, maxLines: 5, height: 1.45);
  final charBox = x.mr(Rect.fromLTWH(97 * u - cb, x.h - cb - 2.5 * u, cb, cb));

  x.codePlate(plate);
  final from = x.mirror
      ? Offset(tr.left - 1 * u, tr.top + 1 * u)
      : Offset(tr.right + 1 * u, tr.top + 1 * u);
  final to = x.mirror
      ? Offset(plate.left - 3 * u, plate.bottom - s * 0.22)
      : Offset(plate.right + 3 * u, plate.bottom - s * 0.22);
  x.arrow(from, to, bend: 0.8);
  x.sparkles([
    x.mo(Offset(8 * u, top + 4 * u)),
    x.mo(Offset(13 * u, top + 12 * u)),
  ], 2.6 * u);
  x.doodle(charBox, pointAt: plate.center);
  if (x.t.pose == DoodlePose.coverEyes) {
    x.question(Offset(charBox.center.dx + cb * 0.42 * (x.mirror ? 1 : -1), charBox.top + cb * 0.12),
        cb * 0.24,
        angle: 0.25);
  }
}

/// شخصية بتطل من ورا حافة الصورة اليمين.
void _teaserPeekSide(_Ctx x) {
  final u = x.u;
  final top = x.aspect > 1.6 ? 12 * u : 6 * u;
  final capBox = Rect.fromLTWH(7 * u, top, 86 * u, _capH(x));
  final tr = _caption(x, capBox);
  x.underline(tr);
  final top0 = math.max(tr.bottom, top + 6 * u) + 5 * u;
  final avail = x.h - top0;
  final s = math.min(50 * u, avail * 0.62);
  final plate = Rect.fromCenter(
      center: Offset(38 * u, top0 + avail * 0.45), width: s, height: s);
  x.codePlate(plate);
  x.arrow(Offset(tr.right - 6 * u, tr.bottom + 3.5 * u),
      Offset(plate.right + 2.5 * u, plate.top + s * 0.2),
      bend: -0.9);
  x.sparkles([
    Offset(plate.left - 1 * u, plate.bottom + 3 * u),
    Offset(plate.left + 5 * u, plate.bottom + 6 * u),
  ], 2.4 * u);

  // الشخصية واقفة ورا الحافة، بس نصها الأيسر باين وكفوفها على الحافة.
  final cb = math.min(44 * u, avail * 0.6);
  final cy = math.min(plate.center.dy + s * 0.35, x.h - cb * 0.5);
  final box = Rect.fromLTWH(x.w - 0.66 * cb, cy - cb / 2, cb, cb);
  x.doodle(box,
      hands: [
        Offset(x.w - 1.2 * u, box.top + cb * 0.5),
        Offset(x.w - 1.2 * u, box.top + cb * 0.7),
      ],
      flip: false);
  x.question(Offset(box.left + cb * 0.06, box.top + cb * 0.18), cb * 0.2, angle: -0.3);
}

/// شخصية كبيرة بتطل من تحت.
void _teaserPeekBottom(_Ctx x) {
  final u = x.u;
  final top = x.aspect > 1.6 ? 12 * u : 6 * u;
  final capBox = Rect.fromLTWH(7 * u, top, 86 * u, _capH(x));
  final tr = _caption(x, capBox);
  final cb = x.aspect > 1.6
      ? 62 * u
      : x.aspect > 1.2
          ? 52 * u
          : 44 * u;
  final headTop = x.h - 0.6 * cb;
  final top0 = math.max(tr.bottom, top + 6 * u) + 4 * u;
  final s = math.min((x.aspect > 1.6 ? 58 : 50) * u, (headTop - top0 - 3 * u) * 0.95);
  final plate = Rect.fromCenter(
      center: Offset(56 * u, top0 + (headTop - top0) / 2), width: s, height: s);
  x.codePlate(plate);
  x.arrow(Offset(math.max(tr.left, 10 * u) + 2 * u, tr.bottom + 3.5 * u),
      Offset(plate.left - 3 * u, plate.center.dy), bend: 1);
  x.sparkles([
    Offset(plate.right + 4 * u, plate.top + 2 * u),
    Offset(plate.right + 2 * u, plate.top + 9 * u),
  ], 2.4 * u);
  final box = Rect.fromLTWH(50 * u - cb / 2, x.h - 0.78 * cb, cb, cb);
  x.doodle(box);
  x.question(Offset(box.right - cb * 0.06, box.top + cb * 0.26), cb * 0.16, angle: 0.3);
}

/// رمز بجهة، ونص وشخصية بالجهة الثانية.
void _teaserSide(_Ctx x) {
  final u = x.u;
  final s = 52 * u;
  final cb = 34 * u;
  final colL = 59 * u;
  final colW = 38 * u;
  final plateU = Rect.fromLTWH(4 * u, x.h * 0.5 - s / 2 - 2 * u, s, s);
  final capU = Rect.fromLTWH(colL, 5 * u, colW, x.h - cb - 18 * u);
  final tr = x.text(x.o.caption, x.mr(capU),
      maxSize: 8.5 * u, maxLines: 6, height: 1.4);
  final charU = Rect.fromLTWH(colL + colW / 2 - cb / 2 + 2 * u, x.h - cb - 2 * u, cb, cb);
  final plate = x.mr(plateU);
  x.codePlate(plate);
  final trU = x.mr(tr);
  x.arrow(x.mo(Offset(trU.center.dx - 4 * u, tr.bottom + 3 * u)),
      x.mo(Offset(plateU.right + 3 * u, plateU.bottom - s * 0.3)),
      bend: -0.8);
  x.sparkles([
    x.mo(Offset(plateU.left + 3 * u, plateU.top - 4 * u)),
    x.mo(Offset(plateU.left + 10 * u, plateU.top - 6 * u)),
  ], 2.4 * u);
  x.doodle(x.mr(charU), pointAt: plate.center, flip: false);
}

// ======================= ملصقات =======================

void _sticker(_Ctx x, {required bool sign}) {
  final u = x.u;
  final grow = 2.6 * u;

  // نحسب مكان النص بالأول.
  late Rect charBox, plate, bubble;
  late TextPainter capTp;
  Offset tailTo;
  if (!sign) {
    charBox = x.mr(Rect.fromLTWH(11 * u, 19.5 * u, 78 * u, 78 * u));
    final belly = doodleBelly(charBox, x.t.character);
    final ps = math.min(belly.width, belly.height) * 0.92;
    plate = Rect.fromCenter(center: belly.center, width: ps, height: ps);
    capTp = x.fit(x.o.caption, maxW: 66 * u, maxH: 11 * u, maxSize: 8 * u, maxLines: 2, color: x.pal.ink, height: 1.3);
    bubble = Rect.fromCenter(
        center: Offset(50 * u, 3 * u + (capTp.height + 4.5 * u) / 2),
        width: capTp.width + 9 * u,
        height: capTp.height + 4.5 * u);
    tailTo = Offset(x.mx(56 * u), bubble.bottom + 4.5 * u);
  } else {
    final cardW = 50 * u;
    capTp = x.fit(x.o.caption, maxW: cardW - 8 * u, maxH: 9 * u, maxSize: 6.4 * u, maxLines: 2, color: x.pal.ink, height: 1.25);
    final capH = capTp.height + 3 * u;
    final ps = cardW - 8 * u;
    final card = Rect.fromLTWH(50 * u - cardW / 2, 1.5 * u + grow, cardW, capH + ps + 4.5 * u);
    bubble = card;
    plate = Rect.fromLTWH(card.left + 4 * u, card.top + capH + 0.5 * u, ps, ps);
    final cb = 44 * u;
    charBox = Rect.fromLTWH(50 * u - cb / 2, card.bottom - 0.2 * cb, cb, cb);
    tailTo = Offset.zero;
  }

  void group(Color? solid, double g, double blur) {
    if (!sign) {
      x.doodle(charBox, belly: true, silhouette: solid, grow: g, blur: blur);
      final rr = RRect.fromRectAndRadius(plate, Radius.circular(plate.width * 0.16));
      if (solid == null) {
        x.c.drawRRect(rr, Paint()..color = Colors.white);
        x.code(plate.deflate(plate.width * 0.02), dots: true, gradient: true);
        x.c.drawRRect(
            rr,
            Paint()
              ..color = x.pal.ink
              ..style = PaintingStyle.stroke
              ..strokeWidth = x.lw * 0.9);
      }
      _bubble(x, bubble, tailTo, solid, g, blur);
      if (solid == null) {
        capTp.paint(x.c, bubble.center - Offset(capTp.width / 2, capTp.height / 2));
      }
    } else {
      x.doodle(charBox, layer: DoodleLayer.body, silhouette: solid, grow: g, blur: blur);
      final rr = RRect.fromRectAndRadius(bubble, Radius.circular(4 * u));
      _shape(x, Path()..addRRect(rr), Colors.white, solid, g, blur);
      if (solid == null) {
        final capRect = Rect.fromLTWH(bubble.left, bubble.top + 1.5 * u, bubble.width, capTp.height);
        capTp.paint(x.c, Offset(capRect.center.dx - capTp.width / 2, capRect.top));
        x.code(plate, dots: false, gradient: true);
      }
      x.doodle(charBox,
          pose: DoodlePose.grip,
          layer: DoodleLayer.hands,
          hands: [
            Offset(bubble.left + 5 * u, bubble.bottom - 0.5 * u),
            Offset(bubble.right - 5 * u, bubble.bottom - 0.5 * u),
          ],
          silhouette: solid,
          grow: g,
          blur: blur);
    }
  }

  // ظل ناعم، ثم حد أبيض عريض، ثم الرسمة.
  x.c.save();
  x.c.translate(0, 1.4 * u);
  group(Colors.black.withValues(alpha: .22), grow, 1.4 * u);
  x.c.restore();
  group(Colors.white, grow, 0);
  group(null, 0, 0);
}

void _shape(_Ctx x, Path p, Color fill, Color? solid, double grow, double blur) {
  if (solid != null) {
    final paint = Paint()
      ..color = solid
      ..isAntiAlias = true;
    if (blur > 0) paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
    x.c.drawPath(p, paint);
    x.c.drawPath(
        p,
        Paint()
          ..color = solid
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = x.lw + grow * 2
          ..maskFilter = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null);
    return;
  }
  x.c.drawPath(p, Paint()..color = fill);
  x.c.drawPath(
      p,
      Paint()
        ..color = x.pal.ink
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = x.lw);
}

void _bubble(_Ctx x, Rect r, Offset tailTo, Color? solid, double grow, double blur) {
  final u = x.u;
  final rr = RRect.fromRectAndRadius(r, Radius.circular(r.height / 2));
  final bx = (tailTo.dx).clamp(r.left + r.height * 0.6, r.right - r.height * 0.6);
  final tail = Path()
    ..moveTo(bx - 3 * u, r.bottom - 1 * u)
    ..quadraticBezierTo(bx, r.bottom + 2 * u, tailTo.dx, tailTo.dy - 2 * u)
    ..quadraticBezierTo(bx + 1 * u, r.bottom + 1.5 * u, bx + 3 * u, r.bottom - 1 * u)
    ..close();
  final p = Path.combine(PathOperation.union, Path()..addRRect(rr), tail);
  _shape(x, p, Colors.white, solid, grow, blur);
}

// ======================= خلفيات =======================

void _wallpaper(_Ctx x) {
  final u = x.u;
  // أعلى الشاشة فاضي تقريبًا لساعة الجوال.
  final cardTop = 30 * u;
  const cardW = 70.0;
  final headerTp = x.fit(x.o.header,
      maxW: (cardW - 10) * u,
      maxH: 11 * u,
      maxSize: 10 * u,
      family: kDisplayFont,
      weight: FontWeight.w400,
      color: x.pal.code,
      maxLines: 1,
      height: 1.25);
  final hasHeader = x.o.header.trim().isNotEmpty;
  final headerH = hasHeader ? headerTp.height + 1 * u : 0.0;
  final ps = 54 * u;
  final cardR = Rect.fromLTWH(50 * u - cardW * u / 2, cardTop, cardW * u,
      4 * u + headerH + ps + 5 * u);
  final rr = RRect.fromRectAndRadius(cardR, Radius.circular(6 * u));
  x.c.drawRRect(rr.shift(Offset(1.6 * u, 2 * u)),
      Paint()..color = x.pal.isDark ? x.pal.accent : x.pal.ink);
  x.c.drawRRect(rr, Paint()..color = x.pal.card);
  x.c.drawRRect(
      rr,
      Paint()
        ..color = x.pal.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = x.lw);
  if (hasHeader) {
    headerTp.paint(x.c, Offset(50 * u - headerTp.width / 2, cardTop + 4 * u));
  }
  final plate = Rect.fromLTWH(50 * u - ps / 2, cardTop + 3.5 * u + headerH, ps, ps);
  x.code(plate);

  drawStar(x.c, Offset(cardR.right - 1 * u, cardR.top + 1 * u), 4 * u,
      x.pal.accent2, x.pal.ink, x.lw * 0.8);
  drawStar(x.c, Offset(cardR.left + 2 * u, cardR.bottom - 1 * u), 2.6 * u,
      x.pal.accent2, x.pal.ink, x.lw * 0.7,
      sparkle: true);

  final capBox = Rect.fromLTWH(7 * u, cardR.bottom + 5 * u, 86 * u, 16 * u);
  final tr = x.text(x.o.caption, capBox, maxSize: 8 * u, maxLines: 2, height: 1.4);
  x.underline(tr);
  final capBottom = math.max(tr.bottom, cardR.bottom + 8 * u) + 2.5 * u;

  final cb = math.min(56 * u, (x.h - capBottom) / 0.95);
  final box = Rect.fromLTWH(50 * u - cb / 2, x.h - 0.96 * cb, cb, cb);
  final target = Offset(plate.center.dx + 4 * u, cardR.bottom - 4 * u);
  x.doodle(box, pointAt: target);

  if (x.t.prop == DoodleProp.wallet) {
    // عثة طايرة من الجزدان الفاضي.
    final from = Offset(box.left + cb * 0.62, box.top + cb * 0.62);
    final moth = Offset(box.right + 2 * u, box.top + cb * 0.3);
    drawDoodleArrow(x.c, from, moth.translate(-2 * u, 4 * u), ArrowStyle.dotted,
        x.decoLine.withValues(alpha: .55), u * 0.6,
        bend: 1);
    drawProp(x.c, DoodleProp.moth,
        Rect.fromCenter(center: moth, width: 13 * u, height: 11 * u), x.ink,
        lineWidth: x.lw * 0.8);
    drawBurst(x.c, moth, 7.5 * u, x.decoLine.withValues(alpha: .6), u * 0.5,
        start: -2.4, sweep: 1.6);
  } else {
    x.sparkles([
      Offset(box.left - 2 * u, box.top + cb * 0.3),
      Offset(box.right + 2 * u, box.top + cb * 0.45),
    ], 2.6 * u);
  }
}

// ======================= للطباعة =======================

void _printCard(_Ctx x) {
  final u = x.u;
  var y = 7 * u;
  if (x.logo != null && x.o.showLogo && x.t.supportsLogo) {
    x.logoSlot(Rect.fromCenter(center: Offset(50 * u, y + 6.5 * u), width: 13 * u, height: 13 * u));
    y += 15.5 * u;
  }
  final hr = x.text(x.o.header, Rect.fromLTWH(8 * u, y, 84 * u, 15 * u),
      maxSize: 14 * u,
      family: kDisplayFont,
      weight: FontWeight.w400,
      maxLines: 1,
      height: 1.3);
  y = (x.o.header.trim().isEmpty ? y : hr.bottom) + 1 * u;
  if (x.o.shopName.trim().isNotEmpty) {
    final sr = x.text(x.o.shopName, Rect.fromLTWH(12 * u, y, 76 * u, 6.5 * u),
        maxSize: 4.4 * u,
        weight: FontWeight.w400,
        color: x.pal.text.withValues(alpha: .8),
        maxLines: 1,
        height: 1.3);
    y = sr.bottom + 1 * u;
  } else {
    y += 2 * u;
  }

  final footerTop = x.h - 16 * u;
  final starsY = x.h - 21 * u;
  final cardBottom = x.h - 26 * u;
  const cb = 34.0;
  final peek = 0.62 * cb * u;
  final avail = cardBottom - y - peek;
  final capH = 7 * u;
  final ps = math.min(54 * u, avail - capH - 8 * u);
  final cardH = ps + capH + 8 * u;
  final cardTop = y + peek + (avail - cardH) / 2;
  final card = Rect.fromLTWH(50 * u - (ps + 10 * u) / 2, cardTop, ps + 10 * u, cardH);
  final box = Rect.fromLTWH(50 * u - cb * u / 2, card.top - 0.7 * cb * u, cb * u, cb * u);

  x.doodle(box, layer: DoodleLayer.body, flip: false);
  final rr = RRect.fromRectAndRadius(card, Radius.circular(5 * u));
  x.c.drawRRect(rr.shift(Offset(1.2 * u, 1.5 * u)),
      Paint()..color = x.pal.isDark ? x.pal.accent : x.pal.ink);
  x.c.drawRRect(rr, Paint()..color = x.pal.card);
  x.c.drawRRect(
      rr,
      Paint()
        ..color = x.pal.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = x.lw);
  x.doodle(box, layer: DoodleLayer.hands, flip: false);
  final plate = Rect.fromLTWH(card.left + 5 * u, card.top + 4 * u, ps, ps);
  x.code(plate);
  x.text(x.o.caption, Rect.fromLTWH(card.left + 3 * u, plate.bottom + 0.5 * u, card.width - 6 * u, capH),
      maxSize: 3.6 * u, color: x.pal.code, maxLines: 1, height: 1.3);

  // غرض زينة على زاوية البطاقة.
  final prop = x.t.prop;
  if (prop != null && prop != DoodleProp.star && prop != DoodleProp.heart) {
    drawProp(x.c, prop,
        Rect.fromCenter(center: Offset(card.left - 1 * u, card.bottom - 4 * u), width: 13 * u, height: 13 * u),
        x.ink,
        lineWidth: x.lw * 0.9);
  } else if (prop == DoodleProp.star) {
    drawStar(x.c, Offset(card.right - 0.5 * u, card.top + 2 * u), 4.5 * u, x.pal.accent2, x.pal.ink, x.lw);
  }

  // صف نجوم أو قلوب.
  const n = 5;
  for (var i = 0; i < n; i++) {
    final cx = 50 * u + (i - (n - 1) / 2) * 7.5 * u;
    final r = (i == 2 ? 2.8 : 2.2) * u;
    if (prop == DoodleProp.heart) {
      drawHeart(x.c, Offset(cx, starsY), r * 2.4, i.isEven ? x.pal.accent : x.pal.accent2, x.pal.ink, x.lw * 0.6);
    } else {
      drawStar(x.c, Offset(cx, starsY), r, i.isEven ? x.pal.accent2 : x.pal.accent, x.pal.ink, x.lw * 0.6);
    }
  }
  final fr = x.text(x.o.footer, Rect.fromLTWH(10 * u, footerTop, 80 * u, 10 * u),
      maxSize: 7.5 * u, maxLines: 1, height: 1.35);
  if (!fr.isEmpty) {
    drawStar(x.c, Offset(fr.left - 4 * u, fr.center.dy), 1.8 * u, x.pal.accent2, x.pal.ink, x.lw * 0.5,
        sparkle: true);
    drawStar(x.c, Offset(fr.right + 4 * u, fr.center.dy), 1.8 * u, x.pal.accent2, x.pal.ink, x.lw * 0.5,
        sparkle: true);
  }
}
