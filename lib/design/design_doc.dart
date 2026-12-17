import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/qr_item.dart';
import '../l10n.dart';
import '../posters/poster_painter.dart';
import '../posters/poster_templates.dart';
import '../widgets/qr_view.dart';

/// تصميم من الصفر: لوحة فاضية فيها طبقات (رمز، نص، أشكال، ملصقات، صور).
///
/// الأحجام نسبة من الضلع الأقصر للوحة، والموضع نسبة من عرضها وارتفاعها،
/// عشان نفس التصميم يطلع مضبوط على الشاشة وبدقة التصدير الكاملة.

enum LayerKind { qr, text, shape, sticker, image }

enum ShapeKind { rect, round, circle, pill, line, triangle, star, heart }

enum BgKind { color, gradient, photo }

/// خطوط النص بالمحرر.
const kDesignFonts = ['Readex', 'Amiri', 'Marhey', 'Lalezar'];

String designFontLabel(String f) => switch (f) {
      'Amiri' => tr('أميري', 'Amiri'),
      'Marhey' => tr('مرحي', 'Marhey'),
      'Lalezar' => tr('لاله‌زار', 'Lalezar'),
      _ => tr('ريدكس', 'Readex'),
    };

/// الملصقات (أيقونات ثابتة عشان تنضغط مع التطبيق).
const kStickerIcons = <IconData>[
  Icons.star_rounded,
  Icons.favorite_rounded,
  Icons.auto_awesome_rounded,
  Icons.bolt_rounded,
  Icons.local_fire_department_rounded,
  Icons.celebration_rounded,
  Icons.card_giftcard_rounded,
  Icons.local_offer_rounded,
  Icons.percent_rounded,
  Icons.verified_rounded,
  Icons.check_circle_rounded,
  Icons.arrow_downward_rounded,
  Icons.arrow_forward_rounded,
  Icons.touch_app_rounded,
  Icons.qr_code_scanner_rounded,
  Icons.photo_camera_rounded,
  Icons.wifi_rounded,
  Icons.restaurant_rounded,
  Icons.local_cafe_rounded,
  Icons.shopping_bag_rounded,
  Icons.storefront_rounded,
  Icons.home_rounded,
  Icons.directions_car_rounded,
  Icons.work_rounded,
  Icons.school_rounded,
  Icons.event_rounded,
  Icons.schedule_rounded,
  Icons.location_on_rounded,
  Icons.phone_rounded,
  Icons.mail_rounded,
  Icons.music_note_rounded,
  Icons.pets_rounded,
  Icons.cake_rounded,
  Icons.volunteer_activism_rounded,
  Icons.emoji_emotions_rounded,
  Icons.thumb_up_rounded,
];

/// ألوان سريعة.
const kDesignSwatches = <Color>[
  Color(0xFFFFFFFF),
  Color(0xFF111418),
  Color(0xFFC6F432),
  Color(0xFFFFD54A),
  Color(0xFFFF6B4A),
  Color(0xFFFF5C8A),
  Color(0xFFB57BFF),
  Color(0xFF4A8BFF),
  Color(0xFF2EC4B6),
  Color(0xFF3FAE6A),
  Color(0xFFF5EBDD),
  Color(0xFF8A6A4F),
];

/// أزواج تدرّج جاهزة للخلفية.
const kDesignGradients = <(Color, Color)>[
  (Color(0xFF15171A), Color(0xFF2B3A12)),
  (Color(0xFF1B1446), Color(0xFF6A2C91)),
  (Color(0xFF0E3B43), Color(0xFF2EC4B6)),
  (Color(0xFFFF6B4A), Color(0xFFFFC14A)),
  (Color(0xFFFF5C8A), Color(0xFFB57BFF)),
  (Color(0xFFF5EBDD), Color(0xFFE9D2B5)),
  (Color(0xFFE8F4FF), Color(0xFFB9D7FF)),
  (Color(0xFF0B2A1C), Color(0xFF3FAE6A)),
];

class DesignLayer {
  DesignLayer({
    required this.id,
    required this.kind,
    this.x = 0.5,
    this.y = 0.5,
    this.w = 0.4,
    this.h = 0.4,
    this.rot = 0,
    this.opacity = 1,
    this.text = '',
    this.font = 'Readex',
    this.color = 0xFFFFFFFF,
    this.size = 0.08,
    this.align = 1,
    this.bold = true,
    this.shape = ShapeKind.round,
    this.outline = false,
    this.icon = 0,
    this.image,
    this.radius = 0.08,
    this.itemId = '',
    this.plate = true,
  });

  final String id;
  final LayerKind kind;

  /// المركز: x نسبة من العرض، y نسبة من الارتفاع.
  double x, y;

  /// العرض نسبة من الضلع الأقصر للوحة. h (للأشكال والصور) نسبة منه كمان.
  double w, h;

  /// الدوران بالراديان.
  double rot;
  double opacity;

  // النص
  String text;
  String font;
  int color;

  /// حجم الخط نسبة من الضلع الأقصر للوحة.
  double size;

  /// ٠ بداية، ١ وسط، ٢ نهاية.
  int align;
  bool bold;

  // الأشكال
  ShapeKind shape;
  bool outline;

  // الملصقات
  int icon;

  // الصور: اسم الملف بمخزن الصور.
  String? image;

  /// تدوير الزوايا (للصور ولوحة الرمز) نسبة من العرض.
  double radius;

  // الرمز
  String itemId;

  /// لوحة بيضاء ورا الرمز (عشان ينقرا فوق أي خلفية).
  bool plate;

  Map<String, dynamic> toJson() => {
        'id': id,
        'k': kind.name,
        'x': x,
        'y': y,
        'w': w,
        'h': h,
        'r': rot,
        'o': opacity,
        if (kind == LayerKind.text) ...{
          't': text,
          'f': font,
          's': size,
          'a': align,
          'b': bold,
        },
        'c': color,
        if (kind == LayerKind.shape) ...{'sh': shape.name, 'ol': outline},
        if (kind == LayerKind.sticker) 'i': icon,
        if (image != null) 'img': image,
        'rad': radius,
        if (kind == LayerKind.qr) ...{'item': itemId, 'pl': plate},
      };

  static DesignLayer fromJson(Map<String, dynamic> j) {
    double d(String k, double def) => (j[k] as num?)?.toDouble() ?? def;
    return DesignLayer(
      id: j['id'] as String? ?? newLayerId(),
      kind: LayerKind.values.asNameMap()[j['k']] ?? LayerKind.text,
      x: d('x', .5),
      y: d('y', .5),
      w: d('w', .4),
      h: d('h', .4),
      rot: d('r', 0),
      opacity: d('o', 1),
      text: j['t'] as String? ?? '',
      font: j['f'] as String? ?? 'Readex',
      color: (j['c'] as num?)?.toInt() ?? 0xFFFFFFFF,
      size: d('s', .08),
      align: (j['a'] as num?)?.toInt() ?? 1,
      bold: j['b'] as bool? ?? true,
      shape: ShapeKind.values.asNameMap()[j['sh']] ?? ShapeKind.round,
      outline: j['ol'] as bool? ?? false,
      icon: ((j['i'] as num?)?.toInt() ?? 0).clamp(0, kStickerIcons.length - 1),
      image: j['img'] as String?,
      radius: d('rad', .08),
      itemId: j['item'] as String? ?? '',
      plate: j['pl'] as bool? ?? true,
    );
  }

  DesignLayer copy({String? id}) =>
      DesignLayer.fromJson({...toJson(), 'id': id ?? this.id});
}

int _seq = 0;
String newLayerId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${(_seq++).toRadixString(36)}';

class DesignDoc {
  DesignDoc({
    this.size = PosterSize.story,
    this.bg = BgKind.gradient,
    this.c1 = 0xFF15171A,
    this.c2 = 0xFF2B3A12,
    this.angle = 0.6,
    this.photo,
    this.dim = 0.25,
    List<DesignLayer>? layers,
  }) : layers = layers ?? [];

  PosterSize size;
  BgKind bg;
  int c1, c2;

  /// زاوية التدرّج (٠ = من فوق لتحت).
  double angle;
  String? photo;

  /// تغميق خفيف فوق صورة الخلفية.
  double dim;

  /// من تحت لفوق (الأخيرة هي الأعلى).
  final List<DesignLayer> layers;

  Map<String, dynamic> toJson() => {
        'v': 1,
        'size': size.name,
        'bg': bg.name,
        'c1': c1,
        'c2': c2,
        'ang': angle,
        if (photo != null) 'photo': photo,
        'dim': dim,
        'layers': [for (final l in layers) l.toJson()],
      };

  static DesignDoc fromJson(Map<String, dynamic> j) => DesignDoc(
        size: PosterSize.values.asNameMap()[j['size']] ?? PosterSize.story,
        bg: BgKind.values.asNameMap()[j['bg']] ?? BgKind.gradient,
        c1: (j['c1'] as num?)?.toInt() ?? 0xFF15171A,
        c2: (j['c2'] as num?)?.toInt() ?? 0xFF2B3A12,
        angle: (j['ang'] as num?)?.toDouble() ?? 0.6,
        photo: j['photo'] as String?,
        dim: (j['dim'] as num?)?.toDouble() ?? 0.25,
        layers: [
          for (final l in (j['layers'] as List? ?? const []))
            if (l is Map) DesignLayer.fromJson(l.cast<String, dynamic>()),
        ],
      );

  String encode() => jsonEncode(toJson());

  static DesignDoc? decode(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      return fromJson((jsonDecode(s) as Map).cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  DesignDoc copy() => fromJson(toJson());

  /// بداية التصميم: الرمز بالنص وعنوان فوقه وسطر تحته.
  static DesignDoc starter(QrItem? item) {
    final ar = !isEn;
    return DesignDoc(
      layers: [
        DesignLayer(
          id: newLayerId(),
          kind: LayerKind.text,
          y: 0.2,
          w: 0.84,
          text: ar ? 'امسح الرمز' : 'Scan the code',
          font: 'Readex',
          size: 0.11,
          color: 0xFFC6F432,
        ),
        if (item != null)
          DesignLayer(
            id: newLayerId(),
            kind: LayerKind.qr,
            y: 0.5,
            w: 0.56,
            h: 0.56,
            itemId: item.id,
            radius: 0.06,
          ),
        DesignLayer(
          id: newLayerId(),
          kind: LayerKind.text,
          y: 0.78,
          w: 0.8,
          text: ar ? 'اكتب هون اللي بدك ياه' : 'Write anything here',
          font: 'Readex',
          size: 0.05,
          bold: false,
          color: 0xFFF3F5F0,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- الرسم

TextPainter layoutDesignText(DesignLayer l, double canvasW) {
  final t = l.text.isEmpty ? ' ' : l.text;
  final dir = textDirFor(t);
  final align = switch (l.align) {
    0 => TextAlign.start,
    2 => TextAlign.end,
    _ => TextAlign.center,
  };
  return TextPainter(
    text: TextSpan(
      text: t,
      style: TextStyle(
        fontFamily: l.font,
        fontSize: math.max(1, l.size * canvasW),
        fontWeight: l.bold ? FontWeight.w700 : FontWeight.w400,
        color: Color(l.color),
        height: l.font == 'Amiri' ? 1.5 : 1.3,
      ),
    ),
    textAlign: align,
    textDirection: dir,
  )..layout(minWidth: l.w * canvasW, maxWidth: l.w * canvasW);
}

/// حجم الطبقة بالبكسل على لوحة بحجم [canvas].
Size layerSize(DesignLayer l, Size canvas, {QrItem? item}) {
  final cw = canvas.shortestSide;
  return switch (l.kind) {
    LayerKind.text => Size(l.w * cw, layoutDesignText(l, cw).height),
    LayerKind.qr => item != null && item.isLinear
        ? Size(l.w * cw, l.w * cw * 0.62)
        : Size(l.w * cw, l.w * cw),
    LayerKind.sticker => Size(l.w * cw, l.w * cw),
    LayerKind.shape => l.shape == ShapeKind.line
        ? Size(l.w * cw, math.max(l.h * cw, 2))
        : Size(l.w * cw, l.h * cw),
    LayerKind.image => Size(l.w * cw, l.h * cw),
  };
}

Offset layerCenter(DesignLayer l, Size canvas) =>
    Offset(l.x * canvas.width, l.y * canvas.height);

/// هل النقطة [p] داخل الطبقة (مع هامش لمس [slop]).
bool hitLayer(DesignLayer l, Offset p, Size canvas,
    {QrItem? item, double slop = 8}) {
  final s = layerSize(l, canvas, item: item);
  final c = layerCenter(l, canvas);
  final d = p - c;
  final cs = math.cos(-l.rot), sn = math.sin(-l.rot);
  final lx = d.dx * cs - d.dy * sn;
  final ly = d.dx * sn + d.dy * cs;
  final hx = s.width / 2 + slop, hy = math.max(s.height / 2, 14) + slop;
  return lx.abs() <= hx && ly.abs() <= hy;
}

void paintDesignBackground(Canvas c, Size size, DesignDoc d) {
  final r = Offset.zero & size;
  switch (d.bg) {
    case BgKind.color:
      c.drawRect(r, Paint()..color = Color(d.c1));
    case BgKind.gradient:
      final a = d.angle * math.pi;
      final dx = math.sin(a) * 0.5, dy = math.cos(a) * 0.5;
      c.drawRect(
          r,
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(size.width * (0.5 - dx), size.height * (0.5 - dy)),
              Offset(size.width * (0.5 + dx), size.height * (0.5 + dy)),
              [Color(d.c1), Color(d.c2)],
            ));
    case BgKind.photo:
      c.drawRect(r, Paint()..color = Color(d.c1));
      final img = LogoStore.instance.image(d.photo);
      if (img != null) {
        paintImage(
            canvas: c,
            rect: r,
            image: img,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium);
      }
      if (d.dim > 0.01) {
        c.drawRect(r, Paint()..color = Colors.black.withValues(alpha: d.dim));
      }
  }
}

Path _star(Rect r, {int points = 5, double inner = 0.45}) {
  final p = Path();
  final c = r.center;
  final ro = r.shortestSide / 2, ri = ro * inner;
  for (var i = 0; i < points * 2; i++) {
    final a = -math.pi / 2 + i * math.pi / points;
    final rr = i.isEven ? ro : ri;
    final pt = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
    i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
  }
  return p..close();
}

Path _heart(Rect r) {
  final w = r.width, h = r.height, x = r.left, y = r.top;
  return Path()
    ..moveTo(x + w / 2, y + h * 0.95)
    ..cubicTo(x - w * 0.15, y + h * 0.5, x + w * 0.05, y - h * 0.05,
        x + w / 2, y + h * 0.25)
    ..cubicTo(x + w * 0.95, y - h * 0.05, x + w * 1.15, y + h * 0.5,
        x + w / 2, y + h * 0.95)
    ..close();
}

void _paintShape(Canvas c, Rect r, DesignLayer l, double cw) {
  final paint = Paint()
    ..color = Color(l.color).withValues(alpha: l.opacity)
    ..isAntiAlias = true;
  if (l.outline) {
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, cw * 0.008);
    r = r.deflate(paint.strokeWidth / 2);
  }
  switch (l.shape) {
    case ShapeKind.rect:
      c.drawRect(r, paint);
    case ShapeKind.round:
      c.drawRRect(
          RRect.fromRectAndRadius(r, Radius.circular(r.shortestSide * 0.18)),
          paint);
    case ShapeKind.pill:
      c.drawRRect(
          RRect.fromRectAndRadius(r, Radius.circular(r.shortestSide / 2)),
          paint);
    case ShapeKind.circle:
      c.drawOval(r, paint);
    case ShapeKind.line:
      c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: r.center,
                  width: r.width,
                  height: math.max(2, r.height)),
              Radius.circular(r.height / 2)),
          paint..style = PaintingStyle.fill);
    case ShapeKind.triangle:
      c.drawPath(
          Path()
            ..moveTo(r.center.dx, r.top)
            ..lineTo(r.right, r.bottom)
            ..lineTo(r.left, r.bottom)
            ..close(),
          paint);
    case ShapeKind.star:
      c.drawPath(_star(r), paint);
    case ShapeKind.heart:
      c.drawPath(_heart(r), paint);
  }
}

void _paintQr(Canvas c, Rect r, DesignLayer l, QrItem? item, double cw,
    {ui.Image? logo}) {
  if (item == null) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: .25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = cw * 0.006;
    c.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.08)), p);
    return;
  }
  final style = item.style.copyWith(
    frame: FrameStyle.none,
    frameColor: () => null,
  );
  if (l.plate) {
    c.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(r.width * l.radius)),
        Paint()..color = item.isLinear ? Colors.white : style.bg);
  }
  if (item.isLinear) {
    final bw = r.width * 0.88;
    final br = Rect.fromCenter(center: r.center, width: bw, height: bw / 1.75);
    c.save();
    c.translate(br.left, br.top);
    paintBarcode(c, br.size, item.format, item.data);
    c.restore();
    return;
  }
  final m = QrMatrix.forStyle(item.data, style);
  if (m == null) return;
  final n = m.size;
  final side = l.plate ? r.width * n / (n + 6) : r.width;
  paintQrCode(c, Rect.fromCenter(center: r.center, width: side, height: side),
      m, style,
      logoImage: logo ?? LogoStore.instance.image(style.logoFile));
}

void paintDesignLayer(Canvas c, Size canvas, DesignLayer l,
    {QrItem? item, ui.Image? codeLogo}) {
  final cw = canvas.shortestSide;
  final s = layerSize(l, canvas, item: item);
  final ctr = layerCenter(l, canvas);
  final r = Rect.fromCenter(center: Offset.zero, width: s.width, height: s.height);
  c.save();
  c.translate(ctr.dx, ctr.dy);
  if (l.rot != 0) c.rotate(l.rot);
  final fade = l.kind != LayerKind.shape && l.opacity < 0.999;
  if (fade) {
    c.saveLayer(r.inflate(cw * 0.02),
        Paint()..color = Colors.white.withValues(alpha: l.opacity));
  }
  switch (l.kind) {
    case LayerKind.text:
      final tp = layoutDesignText(l, cw);
      tp.paint(c, r.topLeft);
    case LayerKind.shape:
      _paintShape(c, r, l, cw);
    case LayerKind.sticker:
      final ic = kStickerIcons[l.icon.clamp(0, kStickerIcons.length - 1)];
      final tp = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(ic.codePoint),
          style: TextStyle(
            fontFamily: ic.fontFamily,
            package: ic.fontPackage,
            fontSize: s.width,
            height: 1,
            color: Color(l.color),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
    case LayerKind.image:
      final img = LogoStore.instance.image(l.image);
      final rr = RRect.fromRectAndRadius(r, Radius.circular(r.width * l.radius));
      if (img == null) {
        c.drawRRect(rr, Paint()..color = Colors.white.withValues(alpha: .12));
      } else {
        c.save();
        c.clipRRect(rr);
        paintImage(
            canvas: c,
            rect: r,
            image: img,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium);
        c.restore();
      }
    case LayerKind.qr:
      _paintQr(c, r, l, item, cw, logo: codeLogo);
  }
  if (fade) c.restore();
  c.restore();
}

typedef ItemLookup = QrItem? Function(String id);

void paintDesign(Canvas c, Size size, DesignDoc d, ItemLookup items,
    {bool watermark = false,
    bool guard = false,
    Map<String, ui.Image>? codeLogos}) {
  c.save();
  c.clipRect(Offset.zero & size);
  paintDesignBackground(c, size, d);
  withScrambledQr(guard, () {
    for (final l in d.layers) {
      final item = l.kind == LayerKind.qr ? items(l.itemId) : null;
      paintDesignLayer(c, size, l,
          item: item,
          codeLogo: item == null ? null : codeLogos?[item.style.logoFile ?? '']);
    }
  });
  if (guard) paintProTiles(c, size);
  if (watermark) paintWatermark(c, size);
  c.restore();
}

/// يصدّر التصميم بدقة المقاس الكاملة.
Future<Uint8List> renderDesignPng(DesignDoc d, ItemLookup items,
    {bool watermark = false}) async {
  final px = d.size.pixels;
  final w = px.width.round(), h = px.height.round();
  // نحمّل كل الصور قبل الرسم.
  await LogoStore.instance.load(d.photo);
  final logos = <String, ui.Image>{};
  for (final l in d.layers) {
    if (l.kind == LayerKind.image) await LogoStore.instance.load(l.image);
    if (l.kind == LayerKind.qr) {
      final f = items(l.itemId)?.style.logoFile;
      if (f != null) {
        final img = await LogoStore.instance.load(f);
        if (img != null) logos[f] = img;
      }
    }
  }
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  paintDesign(canvas, Size(w.toDouble(), h.toDouble()), d, items,
      watermark: watermark, codeLogos: logos);
  final img = await rec.endRecording().toImage(w, h);
  try {
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  } finally {
    img.dispose();
  }
}

class DesignPainter extends CustomPainter {
  DesignPainter(this.doc, this.items,
      {this.watermark = false, this.guard = false, this.version = 0})
      : super(repaint: LogoStore.instance);
  final DesignDoc doc;
  final ItemLookup items;
  final bool watermark;

  /// معاينة للمجاني: علامة "رَمز برو" مكررة والرمز ما بينقرا من لقطة شاشة.
  final bool guard;
  final int version;

  @override
  void paint(Canvas canvas, Size size) =>
      paintDesign(canvas, size, doc, items, watermark: watermark, guard: guard);

  @override
  bool shouldRepaint(DesignPainter old) =>
      old.version != version ||
      old.watermark != watermark ||
      old.guard != guard ||
      old.doc != doc;
}
