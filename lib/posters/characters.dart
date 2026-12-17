part of 'poster_painter.dart';

// ======================= شخصيات كبيرة =======================
//
// شخصيات كرتونية كبيرة بخط أسود عريض (ستايل الميمز والستيكرات)،
// ماسكة رمز المستخدم أو لابسته أو بتأشر عليه. كل الرسومات أصلية من عندنا.

const _kBear = Color(0xFFC98D5A);
const _kBearLight = Color(0xFFF3D6B3);
const _kCat = Color(0xFFF4B46A);
const _kCatStripe = Color(0xFFD9883A);
const _kGlove = Color(0xFFFFD23F);
const _kWallet = Color(0xFF8A5A3B);
const _kBlush = Color(0xFFFF8FA3);
const _kTongue = Color(0xFFFF6F7D);
const _kSweat = Color(0xFF7FC8FF);

/// قلم الرسم: حد أسود عريض وتعبئة. لو [sil] موجود بيرسم ظل الشكل بس
/// (لحد الستيكر الأبيض أو الظل) ومكبّر بمقدار [grow].
class _Toon {
  _Toon(this.c, this.line, this.lw, {this.sil, this.grow = 0, this.blur = 0});
  final Canvas c;
  final Color line;
  final double lw;
  final Color? sil;
  final double grow;
  final double blur;

  bool get solid => sil != null;

  Paint _p(Color col, {double? w}) {
    final p = Paint()
      ..isAntiAlias = true
      ..color = sil ?? col
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (w != null) {
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = w;
    }
    if (blur > 0) p.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
    return p;
  }

  /// شكل معبّى بحد.
  void shape(Path p, Color fill, {double? w}) {
    c.drawPath(p, _p(fill));
    c.drawPath(p, _p(line, w: (w ?? lw) + grow * 2));
  }

  /// تعبئة بدون حد (تفاصيل داخلية).
  void fill(Path p, Color col) {
    if (solid) return;
    c.drawPath(p, _p(col));
  }

  /// خط تفاصيل (وجه، أصابع...).
  void stroke(Path p, {double? w, Color? col}) {
    if (solid) return;
    c.drawPath(p, _p(col ?? line, w: w ?? lw));
  }

  /// ذراع أو رجل: أنبوب معبّى بحد.
  void tube(Path p, double width, Color fill) {
    c.drawPath(p, _p(line, w: width + lw * 2 + grow * 2));
    if (!solid) c.drawPath(p, _p(fill, w: width));
  }

  void dot(Offset o, double r, [Color? col]) {
    if (solid) return;
    c.drawCircle(o, r, _p(col ?? line));
  }
}

/// تحويل من إحداثيات نسبية (0..1) داخل [r] لإحداثيات الكانفس.
class _Box {
  const _Box(this.r, {this.flip = false});
  final Rect r;
  final bool flip;
  Offset p(double x, double y) =>
      Offset(r.left + (flip ? 1 - x : x) * r.width, r.top + y * r.height);
  double sx(double v) => v * r.width;
  double sy(double v) => v * r.height;

  Path oval(double cx, double cy, double w, double h) => Path()
    ..addOval(Rect.fromCenter(center: p(cx, cy), width: sx(w), height: sy(h)));

  Path cubic(List<double> v) {
    final path = Path()..moveTo(p(v[0], v[1]).dx, p(v[0], v[1]).dy);
    for (var i = 2; i + 5 < v.length + 0; i += 6) {
      final a = p(v[i], v[i + 1]);
      final b = p(v[i + 2], v[i + 3]);
      final e = p(v[i + 4], v[i + 5]);
      path.cubicTo(a.dx, a.dy, b.dx, b.dy, e.dx, e.dy);
    }
    return path..close();
  }
}

Path _cap(Offset from, double angle, double len, double w) {
  final rr = RRect.fromRectAndRadius(
      Rect.fromLTRB(-w / 2, -w / 2, len, w / 2), Radius.circular(w / 2));
  final cs = math.cos(angle), sn = math.sin(angle);
  final m = Float64List.fromList(
      [cs, sn, 0, 0, -sn, cs, 0, 0, 0, 0, 1, 0, from.dx, from.dy, 0, 1]);
  return (Path()..addRRect(rr)).transform(m);
}

Path _armPath(Offset a, Offset b, {double bend = 0.15}) {
  final d = b - a;
  final n = Offset(-d.dy, d.dx) * bend;
  final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2) + n;
  return Path()
    ..moveTo(a.dx, a.dy)
    ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
}

Path _union(List<Path> ps) {
  var out = ps.first;
  for (final p in ps.skip(1)) {
    out = Path.combine(PathOperation.union, out, p);
  }
  return out;
}

/// كف مدوّر.
void _mitten(_Toon t, Offset at, double r, Color fill) {
  t.shape(Path()..addOval(Rect.fromCircle(center: at, radius: r)), fill);
}

/// كف بإشارة سلام (إصبعين).
void _peaceHand(_Toon t, Offset at, double r, Color fill, {double tilt = 0}) {
  final up = -math.pi / 2 + tilt;
  final f1 = _cap(at, up - 0.32, r * 2.3, r * 0.72);
  final f2 = _cap(at, up + 0.22, r * 2.4, r * 0.72);
  final palm = Path()..addOval(Rect.fromCircle(center: at, radius: r));
  t.shape(_union([f1, f2, palm]), fill);
  // أصابع مثنية.
  t.stroke(Path()
    ..moveTo(at.dx - r * 0.55, at.dy + r * 0.05)
    ..quadraticBezierTo(at.dx, at.dy + r * 0.35, at.dx + r * 0.5, at.dy + r * 0.05),
      w: t.lw * 0.8);
}

/// كف بإصبع بيأشر باتجاه [dir].
void _pointHand(_Toon t, Offset at, double r, Color fill, Offset dir) {
  final ang = math.atan2(dir.dy - at.dy, dir.dx - at.dx);
  final f = _cap(at, ang, r * 2.3, r * 0.72);
  final palm = Path()..addOval(Rect.fromCircle(center: at, radius: r));
  t.shape(_union([f, palm]), fill);
}

/// كف كرتوني (قفاز) بإبهام، يمسك شي.
void _glove(_Toon t, Offset at, double r, Color fill, {double angle = 0}) {
  final thumb = Offset(at.dx + math.cos(angle - 1.2) * r * 0.95,
      at.dy + math.sin(angle - 1.2) * r * 0.95);
  final body = _union([
    Path()..addOval(Rect.fromCircle(center: at, radius: r)),
    Path()..addOval(Rect.fromCircle(center: thumb, radius: r * 0.48)),
  ]);
  t.shape(body, fill);
  for (final k in [-0.35, 0.05, 0.45]) {
    final a = Offset(at.dx + math.cos(angle + k) * r * 0.25,
        at.dy + math.sin(angle + k) * r * 0.25);
    final b = Offset(at.dx + math.cos(angle + k) * r * 0.85,
        at.dy + math.sin(angle + k) * r * 0.85);
    t.stroke(Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy), w: t.lw * 0.7);
  }
}

// ---------------------- حبة الفول ----------------------

enum _Face { smirk, grin, shock, cool }

class _Bean {
  _Bean(this.b);
  final _Box b;
  Offset get shoulderL => b.p(0.19, 0.55);
  Offset get shoulderR => b.p(0.81, 0.55);
  double get armW => b.sx(0.075);
  double get handR => b.sx(0.085);
}

/// شخصية طويلة على شكل حبة فول (الصندوق عرضه ≈ ٠٫٦٢ من طوله).
_Bean _drawBean(_Toon t, Rect box, Color fill,
    {_Face face = _Face.smirk,
    bool cap = false,
    Color? capColor,
    bool chef = false,
    bool detective = false,
    bool mustache = false,
    bool flip = false}) {
  final b = _Box(box, flip: flip);
  // الرجلين.
  for (final s in [-1.0, 1.0]) {
    final x0 = 0.5 + s * 0.12;
    t.tube(_armPath(b.p(x0, 0.84), b.p(x0 + s * 0.02, 0.965), bend: 0),
        b.sx(0.08), fill);
    t.shape(b.oval(x0 + s * 0.05, 0.975, 0.2, 0.05), fill);
  }
  final body = b.cubic([
    0.50, 0.04,
    0.85, 0.04, 0.91, 0.27, 0.82, 0.39,
    0.76, 0.47, 0.77, 0.53, 0.86, 0.63,
    0.96, 0.76, 0.83, 0.90, 0.50, 0.90,
    0.17, 0.90, 0.04, 0.76, 0.14, 0.63,
    0.23, 0.53, 0.24, 0.47, 0.18, 0.39,
    0.09, 0.27, 0.15, 0.04, 0.50, 0.04,
  ]);
  t.shape(body, fill, w: t.lw * 1.15);
  if (t.solid) return _Bean(b);

  if (cap) {
    final cc = capColor ?? t.line;
    // طاقية مقلوبة لورا: القبة فوق الراس والحافة طالعة على الجنب.
    final brim = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromPoints(b.p(-0.06, 0.13), b.p(0.26, 0.19)),
          Radius.circular(b.sx(0.04))));
    t.shape(brim, cc);
    final dome = Path()
      ..moveTo(b.p(0.17, 0.19).dx, b.p(0.17, 0.19).dy)
      ..cubicTo(b.p(0.15, -0.04).dx, b.p(0.15, -0.04).dy, b.p(0.85, -0.04).dx,
          b.p(0.85, -0.04).dy, b.p(0.84, 0.19).dx, b.p(0.84, 0.19).dy)
      ..quadraticBezierTo(
          b.p(0.5, 0.13).dx, b.p(0.5, 0.13).dy, b.p(0.17, 0.19).dx, b.p(0.17, 0.19).dy)
      ..close();
    t.shape(dome, cc);
    t.stroke(Path()
      ..moveTo(b.p(0.5, 0.005).dx, b.p(0.5, 0.005).dy)
      ..lineTo(b.p(0.5, 0.14).dx, b.p(0.5, 0.14).dy),
        w: t.lw * 0.6, col: Colors.white.withValues(alpha: .55));
    t.dot(b.p(0.5, 0.01), b.sx(0.03), cc);
  }

  if (chef) _chefHat(t, b);
  if (detective) _detectiveHat(t, b);
  _beanFace(t, b, face);
  if (mustache) _mustache(t, b);
  return _Bean(b);
}

void _beanFace(_Toon t, _Box b, _Face face) {
  final ink = t.line;
  final ey = 0.235;
  switch (face) {
    case _Face.smirk:
      for (final x in [0.39, 0.61]) {
        t.fill(b.oval(x, ey, 0.075, 0.06), ink);
        t.dot(b.p(x + 0.012, ey - 0.012), b.sx(0.013), Colors.white);
      }
      t.stroke(Path()
        ..moveTo(b.p(0.42, 0.315).dx, b.p(0.42, 0.315).dy)
        ..quadraticBezierTo(b.p(0.53, 0.355).dx, b.p(0.53, 0.355).dy,
            b.p(0.62, 0.305).dx, b.p(0.62, 0.305).dy),
          w: t.lw);
      for (final x in [0.29, 0.71]) {
        t.fill(b.oval(x, 0.30, 0.11, 0.035), _kBlush.withValues(alpha: .55));
      }
    case _Face.grin:
      for (final x in [0.38, 0.62]) {
        t.stroke(Path()
          ..moveTo(b.p(x - 0.05, ey + 0.01).dx, b.p(x - 0.05, ey + 0.01).dy)
          ..quadraticBezierTo(b.p(x, ey - 0.035).dx, b.p(x, ey - 0.035).dy,
              b.p(x + 0.05, ey + 0.01).dx, b.p(x + 0.05, ey + 0.01).dy),
            w: t.lw * 1.1);
      }
      final m = Path()
        ..moveTo(b.p(0.37, 0.29).dx, b.p(0.37, 0.29).dy)
        ..quadraticBezierTo(b.p(0.5, 0.29).dx, b.p(0.5, 0.29).dy,
            b.p(0.63, 0.29).dx, b.p(0.63, 0.29).dy)
        ..quadraticBezierTo(b.p(0.62, 0.38).dx, b.p(0.62, 0.38).dy,
            b.p(0.5, 0.38).dx, b.p(0.5, 0.38).dy)
        ..quadraticBezierTo(b.p(0.38, 0.38).dx, b.p(0.38, 0.38).dy,
            b.p(0.37, 0.29).dx, b.p(0.37, 0.29).dy)
        ..close();
      t.fill(m, ink);
      t.fill(b.oval(0.5, 0.36, 0.13, 0.03), _kTongue);
      for (final x in [0.27, 0.73]) {
        t.fill(b.oval(x, 0.29, 0.11, 0.035), _kBlush.withValues(alpha: .6));
      }
    case _Face.shock:
      for (final x in [0.37, 0.63]) {
        t.shape(b.oval(x, ey, 0.17, 0.1), Colors.white, w: t.lw * 0.9);
        t.dot(b.p(x, ey + 0.005), b.sx(0.025));
        t.stroke(Path()
          ..moveTo(b.p(x - 0.07, ey - 0.085).dx, b.p(x - 0.07, ey - 0.085).dy)
          ..quadraticBezierTo(b.p(x, ey - 0.11).dx, b.p(x, ey - 0.11).dy,
              b.p(x + 0.07, ey - 0.085).dx, b.p(x + 0.07, ey - 0.085).dy),
            w: t.lw * 0.9);
      }
      t.fill(b.oval(0.5, 0.34, 0.13, 0.075), ink);
      t.fill(b.oval(0.5, 0.36, 0.08, 0.025), _kTongue);
      // نقاط عرق.
      for (final (dx, dy) in [(0.86, 0.16), (0.92, 0.25)]) {
        final at = b.p(dx, dy);
        final r = b.sx(0.035);
        final drop = Path()
          ..moveTo(at.dx, at.dy - r * 1.8)
          ..quadraticBezierTo(at.dx + r * 1.1, at.dy, at.dx, at.dy + r)
          ..quadraticBezierTo(at.dx - r * 1.1, at.dy, at.dx, at.dy - r * 1.8)
          ..close();
        t.fill(drop, _kSweat);
        t.stroke(drop, w: t.lw * 0.6);
      }
    case _Face.cool:
      for (final x in [0.385, 0.615]) {
        final g = Path()
          ..addRRect(RRect.fromRectAndRadius(
              Rect.fromCenter(center: b.p(x, ey), width: b.sx(0.2), height: b.sy(0.07)),
              Radius.circular(b.sx(0.05))));
        t.fill(g, ink);
        t.stroke(Path()
          ..moveTo(b.p(x - 0.06, ey - 0.005).dx, b.p(x - 0.06, ey - 0.005).dy)
          ..lineTo(b.p(x - 0.02, ey - 0.025).dx, b.p(x - 0.02, ey - 0.025).dy),
            w: t.lw * 0.7, col: Colors.white.withValues(alpha: .8));
      }
      t.stroke(Path()
        ..moveTo(b.p(0.2, ey - 0.02).dx, b.p(0.2, ey - 0.02).dy)
        ..lineTo(b.p(0.8, ey - 0.02).dx, b.p(0.8, ey - 0.02).dy),
          w: t.lw * 0.9);
      t.stroke(Path()
        ..moveTo(b.p(0.43, 0.32).dx, b.p(0.43, 0.32).dy)
        ..quadraticBezierTo(b.p(0.52, 0.345).dx, b.p(0.52, 0.345).dy,
            b.p(0.60, 0.31).dx, b.p(0.60, 0.31).dy),
          w: t.lw);
  }
}

// ---------------------- الكتلة (ستيكر) ----------------------

class _Blob {
  _Blob(this.b);
  final _Box b;
  Rect get belly => Rect.fromCenter(
      center: b.p(0.5, 0.635), width: b.sx(0.5), height: b.sx(0.5));
}

_Blob _drawBlob(_Toon t, Rect box, Color fill) {
  final b = _Box(box);
  for (final x in [0.33, 0.67]) {
    t.shape(b.oval(x, 0.965, 0.2, 0.07), fill);
  }
  final body = b.cubic([
    0.5, 0.02,
    0.86, 0.02, 0.98, 0.30, 0.96, 0.58,
    0.95, 0.86, 0.80, 0.96, 0.5, 0.96,
    0.20, 0.96, 0.05, 0.86, 0.04, 0.58,
    0.02, 0.30, 0.14, 0.02, 0.5, 0.02,
  ]);
  t.shape(body, fill, w: t.lw * 1.15);
  if (t.solid) return _Blob(b);
  final ink = t.line;
  for (final x in [0.39, 0.61]) {
    t.fill(b.oval(x, 0.19, 0.075, 0.1), ink);
    t.dot(b.p(x + 0.014, 0.165), b.sx(0.016), Colors.white);
    t.stroke(Path()
      ..moveTo(b.p(x - 0.05, 0.10).dx, b.p(x - 0.05, 0.10).dy)
      ..quadraticBezierTo(b.p(x, 0.075).dx, b.p(x, 0.075).dy,
          b.p(x + 0.05, 0.095).dx, b.p(x + 0.05, 0.095).dy),
        w: t.lw * 0.9);
  }
  final m = Path()
    ..moveTo(b.p(0.43, 0.27).dx, b.p(0.43, 0.27).dy)
    ..quadraticBezierTo(b.p(0.5, 0.265).dx, b.p(0.5, 0.265).dy,
        b.p(0.57, 0.27).dx, b.p(0.57, 0.27).dy)
    ..quadraticBezierTo(b.p(0.56, 0.33).dx, b.p(0.56, 0.33).dy,
        b.p(0.5, 0.33).dx, b.p(0.5, 0.33).dy)
    ..quadraticBezierTo(b.p(0.44, 0.33).dx, b.p(0.44, 0.33).dy,
        b.p(0.43, 0.27).dx, b.p(0.43, 0.27).dy)
    ..close();
  t.fill(m, ink);
  t.fill(b.oval(0.5, 0.315, 0.07, 0.022), _kTongue);
  for (final x in [0.25, 0.75]) {
    t.fill(b.oval(x, 0.27, 0.1, 0.04), _kBlush.withValues(alpha: .6));
  }
  return _Blob(b);
}

// ---------------------- القطة ----------------------

class _Cat {
  _Cat(this.b);
  final _Box b;
  Offset get shoulderL => b.p(0.27, 0.70);
  Offset get shoulderR => b.p(0.73, 0.70);
}

/// قطة كرتونية زعلانة (الصندوق عرضه ≈ ٠٫٨٧ من طوله).
_Cat _drawCat(_Toon t, Rect box) {
  final b = _Box(box);
  // الجسم.
  final body = b.cubic([
    0.5, 0.50,
    0.78, 0.50, 0.86, 0.80, 0.84, 1.0,
    0.84, 1.05, 0.16, 1.05, 0.16, 1.0,
    0.14, 0.80, 0.22, 0.50, 0.5, 0.50,
  ]);
  t.shape(body, _kCat, w: t.lw * 1.15);
  if (!t.solid) {
    t.fill(b.oval(0.5, 0.86, 0.36, 0.28), const Color(0xFFFFE2BC));
  }
  // الأدنين.
  for (final s in [-1.0, 1.0]) {
    final ear = Path()
      ..moveTo(b.p(0.5 + s * 0.13, 0.12).dx, b.p(0.5 + s * 0.13, 0.12).dy)
      ..quadraticBezierTo(b.p(0.5 + s * 0.33, -0.06).dx, b.p(0.5 + s * 0.33, -0.06).dy,
          b.p(0.5 + s * 0.38, -0.02).dx, b.p(0.5 + s * 0.38, -0.02).dy)
      ..quadraticBezierTo(b.p(0.5 + s * 0.44, 0.10).dx, b.p(0.5 + s * 0.44, 0.10).dy,
          b.p(0.5 + s * 0.40, 0.24).dx, b.p(0.5 + s * 0.40, 0.24).dy)
      ..close();
    t.shape(ear, _kCat);
    final inner = Path()
      ..moveTo(b.p(0.5 + s * 0.19, 0.12).dx, b.p(0.5 + s * 0.19, 0.12).dy)
      ..quadraticBezierTo(b.p(0.5 + s * 0.32, 0.0).dx, b.p(0.5 + s * 0.32, 0.0).dy,
          b.p(0.5 + s * 0.36, 0.03).dx, b.p(0.5 + s * 0.36, 0.03).dy)
      ..quadraticBezierTo(b.p(0.5 + s * 0.38, 0.12).dx, b.p(0.5 + s * 0.38, 0.12).dy,
          b.p(0.5 + s * 0.36, 0.18).dx, b.p(0.5 + s * 0.36, 0.18).dy)
      ..close();
    t.fill(inner, _kBlush);
  }
  // الراس.
  final head = b.cubic([
    0.5, 0.08,
    0.86, 0.08, 0.96, 0.26, 0.94, 0.40,
    0.92, 0.56, 0.74, 0.62, 0.5, 0.62,
    0.26, 0.62, 0.08, 0.56, 0.06, 0.40,
    0.04, 0.26, 0.14, 0.08, 0.5, 0.08,
  ]);
  t.shape(head, _kCat, w: t.lw * 1.15);
  if (t.solid) return _Cat(b);
  // خطوط القطة.
  for (final dx in [-0.08, 0.0, 0.08]) {
    t.stroke(Path()
      ..moveTo(b.p(0.5 + dx, 0.10).dx, b.p(0.5 + dx, 0.10).dy)
      ..lineTo(b.p(0.5 + dx * 0.8, 0.17).dx, b.p(0.5 + dx * 0.8, 0.17).dy),
        w: t.lw * 1.2, col: _kCatStripe);
  }
  for (final s in [-1.0, 1.0]) {
    t.stroke(Path()
      ..moveTo(b.p(0.5 + s * 0.43, 0.30).dx, b.p(0.5 + s * 0.43, 0.30).dy)
      ..lineTo(b.p(0.5 + s * 0.35, 0.31).dx, b.p(0.5 + s * 0.35, 0.31).dy),
        w: t.lw * 1.2, col: _kCatStripe);
  }
  // عيون كبيرة زعلانة.
  for (final s in [-1.0, 1.0]) {
    final c0 = b.p(0.5 + s * 0.17, 0.35);
    final r = b.sx(0.1);
    t.shape(Path()..addOval(Rect.fromCircle(center: c0, radius: r)), Colors.white,
        w: t.lw * 0.9);
    t.dot(c0 + Offset(0, r * 0.15), r * 0.72);
    t.dot(c0 + Offset(-r * 0.25, -r * 0.15), r * 0.26, Colors.white);
    t.dot(c0 + Offset(r * 0.25, r * 0.35), r * 0.12, Colors.white);
    // حواجب زعلانة.
    t.stroke(Path()
      ..moveTo(b.p(0.5 + s * 0.08, 0.22).dx, b.p(0.5 + s * 0.08, 0.22).dy)
      ..lineTo(b.p(0.5 + s * 0.24, 0.245).dx, b.p(0.5 + s * 0.24, 0.245).dy),
        w: t.lw);
  }
  // دمعة.
  final tear = b.p(0.70, 0.475);
  final tr0 = b.sx(0.03);
  final drop = Path()
    ..moveTo(tear.dx, tear.dy - tr0 * 1.8)
    ..quadraticBezierTo(tear.dx + tr0 * 1.1, tear.dy, tear.dx, tear.dy + tr0)
    ..quadraticBezierTo(tear.dx - tr0 * 1.1, tear.dy, tear.dx, tear.dy - tr0 * 1.8)
    ..close();
  t.fill(drop, _kSweat);
  t.stroke(drop, w: t.lw * 0.6);
  // الخشم والتم.
  final n = Path()
    ..moveTo(b.p(0.47, 0.45).dx, b.p(0.47, 0.45).dy)
    ..lineTo(b.p(0.53, 0.45).dx, b.p(0.53, 0.45).dy)
    ..lineTo(b.p(0.5, 0.48).dx, b.p(0.5, 0.48).dy)
    ..close();
  t.fill(n, _kBlush);
  t.stroke(n, w: t.lw * 0.7);
  t.stroke(Path()
    ..moveTo(b.p(0.44, 0.53).dx, b.p(0.44, 0.53).dy)
    ..quadraticBezierTo(b.p(0.5, 0.49).dx, b.p(0.5, 0.49).dy,
        b.p(0.56, 0.53).dx, b.p(0.56, 0.53).dy),
      w: t.lw);
  // الشوارب.
  for (final s in [-1.0, 1.0]) {
    for (final k in [-0.02, 0.02]) {
      t.stroke(Path()
        ..moveTo(b.p(0.5 + s * 0.2, 0.48 + k).dx, b.p(0.5 + s * 0.2, 0.48 + k).dy)
        ..lineTo(b.p(0.5 + s * 0.40, 0.46 + k * 2.5).dx,
            b.p(0.5 + s * 0.40, 0.46 + k * 2.5).dy),
          w: t.lw * 0.6);
    }
  }
  return _Cat(b);
}

/// جزدان مفتوح وفاضي.
void _drawWallet(_Toon t, Offset at, double w, {double angle = -0.15}) {
  t.c.save();
  t.c.translate(at.dx, at.dy);
  t.c.rotate(angle);
  final h = w * 0.62;
  final back = Path()
    ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(-w / 2, -h * 0.95, w, h), Radius.circular(w * 0.08)));
  t.shape(back, const Color(0xFF6B4329));
  t.fill(
      Path()
        ..addRRect(RRect.fromRectAndRadius(
            Rect.fromLTWH(-w * 0.42, -h * 0.85, w * 0.84, h * 0.5),
            Radius.circular(w * 0.05))),
      const Color(0xFF2A1A10));
  final front = Path()
    ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(-w / 2, -h * 0.35, w, h * 0.8), Radius.circular(w * 0.08)));
  t.shape(front, _kWallet);
  t.stroke(
      Path()
        ..addRRect(RRect.fromRectAndRadius(
            Rect.fromLTWH(-w * 0.42, -h * 0.25, w * 0.84, h * 0.6),
            Radius.circular(w * 0.05))),
      w: t.lw * 0.5,
      col: const Color(0xFFE7C49A));
  t.c.restore();
}

/// فراشة صغيرة طايرة من الجزدان الفاضي.
void _drawMoth(_Toon t, Offset at, double r) {
  for (final s in [-1.0, 1.0]) {
    final wing = Path()
      ..addOval(Rect.fromCenter(
          center: at + Offset(s * r * 0.7, -r * 0.2), width: r * 1.4, height: r));
    t.shape(wing, const Color(0xFFE9E1CF), w: t.lw * 0.7);
  }
  t.shape(
      Path()
        ..addOval(Rect.fromCenter(center: at, width: r * 0.45, height: r * 1.2)),
      const Color(0xFF8C7B66),
      w: t.lw * 0.7);
  for (final s in [-1.0, 1.0]) {
    t.stroke(Path()
      ..moveTo(at.dx + s * r * 0.08, at.dy - r * 0.5)
      ..quadraticBezierTo(at.dx + s * r * 0.3, at.dy - r * 1.1, at.dx + s * r * 0.5,
          at.dy - r * 1.0),
        w: t.lw * 0.5);
  }
}

// ---------------------- الدب ----------------------

/// راس دب (الصندوق عرضه ≈ ١٫٢٥ من طوله)، الجزء التحتاني بيختفي ورا البطاقة.
void _drawBearHead(_Toon t, Rect box) {
  final b = _Box(box);
  for (final x in [0.16, 0.84]) {
    t.shape(b.oval(x, 0.2, 0.3, 0.37), _kBear);
    t.fill(b.oval(x, 0.21, 0.16, 0.2), _kBearLight);
  }
  t.shape(b.oval(0.5, 0.62, 0.9, 1.05), _kBear, w: t.lw * 1.15);
  if (t.solid) return;
  t.fill(b.oval(0.5, 0.72, 0.36, 0.32), _kBearLight);
  t.stroke(b.oval(0.5, 0.72, 0.36, 0.32), w: t.lw * 0.8);
  t.fill(b.oval(0.5, 0.64, 0.13, 0.09), t.line);
  t.dot(b.p(0.48, 0.625), b.sx(0.014), Colors.white);
  for (final x in [0.34, 0.66]) {
    t.dot(b.p(x, 0.5), b.sx(0.035));
    t.dot(b.p(x + 0.012, 0.485), b.sx(0.011), Colors.white);
    t.fill(b.oval(x - (x < 0.5 ? 0.06 : -0.06), 0.62, 0.1, 0.06),
        _kBlush.withValues(alpha: .55));
  }
}

/// كف دب ماسك حافة البطاقة.
void _bearPaw(_Toon t, Offset at, double r) {
  final p = Path()
    ..addOval(Rect.fromCenter(center: at, width: r * 2.3, height: r * 1.7));
  t.shape(p, _kBear);
  for (final k in [-0.45, 0.0, 0.45]) {
    t.stroke(Path()
      ..moveTo(at.dx + k * r, at.dy + r * 0.2)
      ..lineTo(at.dx + k * r * 1.15, at.dy + r * 0.8), w: t.lw * 0.8);
  }
}

// ======================= المشاهد =======================

_Toon _toon(_Ctx x, {Color? sil, double grow = 0, double blur = 0}) =>
    _Toon(x.c, x.pal.ink, x.u * 0.95, sil: sil, grow: grow, blur: blur);

/// ظل خفيف تحت الشخصية.
void _floorShadow(_Ctx x, Offset at, double w) {
  x.c.drawOval(Rect.fromCenter(center: at, width: w, height: w * 0.12),
      Paint()..color = x.pal.ink.withValues(alpha: x.pal.isDark ? .35 : .12));
}

/// ١) حبة فول بطاقية بتعمل سلام، والرمز فوق باليمين مع سهم.
void _charPeace(_Ctx x) {
  final u = x.u;
  final story = x.aspect > 1.6;
  final s = story ? 52 * u : x.aspect > 1.2 ? 46 * u : 41 * u;
  final plate = Rect.fromLTWH(95 * u - s, story ? 14 * u : 5 * u, s, s);
  final bh = math.min(x.h * 0.62, story ? 84 * u : 66 * u);
  final bw = bh * 0.62;
  final box = Rect.fromLTWH(7 * u, x.h - bh - 1 * u, bw, bh);
  final capL = box.right + bw * 0.22 + 2 * u;
  final capBox = Rect.fromLTRB(capL, plate.bottom + 15 * u, 97 * u, x.h - 5 * u);
  final tr = x.text(x.o.caption, capBox,
      maxSize: (story ? 9 : 7.4) * u,
      maxLines: 5,
      height: 1.4,
      align: Alignment.topCenter);
  _floorShadow(x, Offset(box.center.dx, box.bottom - 0.5 * u), bw * 0.9);
  x.codePlate(plate, radius: 0.08);
  x.arrow(Offset(tr.center.dx + tr.width * 0.15, tr.top - 1.5 * u),
      Offset(plate.center.dx - s * 0.05, plate.bottom + 2.5 * u),
      style: ArrowStyle.loop, bend: 1, color: x.decoLine);
  x.sparkles([
    Offset(plate.left - 3 * u, plate.top + 3 * u),
    Offset(plate.left - 7 * u, plate.top + 9 * u),
  ], 2.6 * u);

  final t = _toon(x);
  final bean = _drawBean(t, box, x.pal.charFill, cap: true, capColor: x.pal.ink);
  // يد بتعمل سلام جنب الراس.
  final hand = Offset(box.right + bw * 0.06, box.top + bh * 0.24);
  t.tube(_armPath(bean.shoulderR, hand, bend: 0.12), bean.armW, x.pal.charFill);
  _peaceHand(t, hand, bean.handR, x.pal.charFill, tilt: 0.15);
  // اليد الثانية على الخصر.
  final hand2 = Offset(box.left + bw * 0.02, box.top + bh * 0.66);
  t.tube(_armPath(bean.shoulderL, hand2, bend: -0.5), bean.armW, x.pal.charFill);
  _mitten(t, hand2, bean.handR * 0.9, x.pal.charFill);
  x.question(Offset(box.left + bw * 0.1, box.top - 3 * u), 9 * u, angle: -0.25);
}

/// ٢) ستيكر: كتلة بيضاء كبيرة والرمز على بطنها، بتأشر عليه.
void _charBlob(_Ctx x) {
  final u = x.u;
  final story = x.aspect > 1.6;
  final capBox = Rect.fromLTWH(6 * u, story ? 12 * u : 3 * u, 88 * u,
      story ? 26 * u : x.aspect > 1.2 ? 18 * u : 14 * u);
  final top0 = capBox.bottom + (story ? 8 * u : 4 * u);
  final bw = math.min(76 * u, (x.h - top0 - 3 * u) / 1.02);
  final box = Rect.fromLTWH(50 * u - bw / 2, top0, bw, bw);
  final b = _Box(box);
  final plate = _Blob(b).belly;
  final handR = b.sx(0.07);
  final pointHand = b.p(0.05, 0.47);
  final waveHand = b.p(0.98, 0.13);

  void group(_Toon t) {
    _drawBlob(t, box, x.pal.charFill);
    t.tube(_armPath(b.p(0.1, 0.66), pointHand, bend: -0.25), b.sx(0.06),
        x.pal.charFill);
    _pointHand(t, pointHand, handR, x.pal.charFill, plate.topLeft + Offset(0, plate.height * 0.3));
    t.tube(_armPath(b.p(0.9, 0.5), waveHand, bend: 0.2), b.sx(0.06), x.pal.charFill);
    _mitten(t, waveHand, handR, x.pal.charFill);
    if (t.solid) {
      t.c.drawRRect(
          RRect.fromRectAndRadius(plate.inflate(t.grow), Radius.circular(plate.width * 0.12)),
          Paint()..color = t.sil!);
    }
  }

  final grow = 2.2 * u;
  x.c.save();
  x.c.translate(0, 1.2 * u);
  group(_toon(x, sil: Colors.black.withValues(alpha: .2), grow: grow, blur: 1.2 * u));
  x.c.restore();
  group(_toon(x, sil: Colors.white, grow: grow));
  group(_toon(x));
  // الرمز على البطن.
  final rr = RRect.fromRectAndRadius(plate, Radius.circular(plate.width * 0.12));
  x.c.drawRRect(rr, Paint()..color = Colors.white);
  x.code(plate.deflate(plate.width * 0.02));
  x.c.drawRRect(
      rr,
      Paint()
        ..color = x.pal.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = x.u * 0.8);
  // خطوط حركة حوالين اليد اللي بتلوّح.
  final mp = Paint()
    ..color = x.decoLine
    ..style = PaintingStyle.stroke
    ..strokeWidth = u * 0.7
    ..strokeCap = StrokeCap.round;
  for (final k in [0.0, 1.0]) {
    final c0 = waveHand + Offset(handR * (1.6 + k * 0.8), -handR * (0.4 + k * 0.5));
    x.c.drawArc(Rect.fromCircle(center: c0, radius: handR * (0.6 + k * 0.4)), -1.2, 1.4,
        false, mp);
  }
  x.text(x.o.caption, capBox,
      family: kDisplayFont,
      weight: FontWeight.w400,
      maxSize: (story ? 15 : 11.5) * u,
      maxLines: 2,
      height: 1.25,
      color: x.pal.text,
      outline: x.pal.transparent ? Colors.white : null,
      outlineWidth: x.pal.transparent ? 2.2 * u : 0);
}

/// ٣) حبة فول رافعة الرمز فوق راسها زي اليافطة.
void _charSign(_Ctx x) {
  final u = x.u;
  final story = x.aspect > 1.6;
  final capBox = Rect.fromLTWH(6 * u, story ? 10 * u : 3.5 * u, 88 * u,
      story ? 26 * u : x.aspect > 1.2 ? 17 * u : 13 * u);
  final tr = x.text(x.o.caption, capBox,
      maxSize: (story ? 10 : 7.6) * u, maxLines: 3, height: 1.35);
  x.underline(tr);
  final top0 = math.max(tr.bottom, capBox.top + 4 * u) + 5 * u;
  final avail = x.h - top0 - 1 * u;
  final s = math.min(story ? 54 * u : 44 * u, avail * 0.5);
  final plate = Rect.fromCenter(
      center: Offset(50 * u, top0 + s / 2), width: s, height: s);
  final bh = math.min(avail - s + s * 0.2, story ? 80 * u : 66 * u);
  final bw = bh * 0.62;
  final box = Rect.fromLTWH(50 * u - bw / 2, x.h - bh - 1 * u, bw, bh);
  _floorShadow(x, Offset(box.center.dx, box.bottom - 0.5 * u), bw * 0.95);
  final t = _toon(x);
  final bean = _drawBean(t, box, x.pal.charFill, face: _Face.grin);
  final hl = Offset(plate.left + s * 0.14, plate.bottom - s * 0.04);
  final hr = Offset(plate.right - s * 0.14, plate.bottom - s * 0.04);
  t.tube(_armPath(bean.shoulderL, hl, bend: -0.2), bean.armW, x.pal.charFill);
  t.tube(_armPath(bean.shoulderR, hr, bend: 0.2), bean.armW, x.pal.charFill);
  x.codePlate(plate, radius: 0.08);
  _mitten(t, hl, bean.handR, x.pal.charFill);
  _mitten(t, hr, bean.handR, x.pal.charFill);
  x.sparkles([
    Offset(plate.right + 4 * u, plate.top + 2 * u),
    Offset(plate.left - 4 * u, plate.top + 8 * u),
    Offset(plate.right + 6 * u, plate.top + 10 * u),
  ], 2.6 * u);
}

/// ٤) قطة زعلانة، بيد جزدان فاضي وبالثانية الرمز.
void _charWallet(_Ctx x) {
  final u = x.u;
  final story = x.aspect > 1.6;
  final capBox = Rect.fromLTWH(6 * u, story ? 10 * u : 3.5 * u, 88 * u,
      story ? 26 * u : x.aspect > 1.2 ? 17 * u : 14 * u);
  final tr = x.text(x.o.caption, capBox,
      maxSize: (story ? 10 : 7.6) * u, maxLines: 3, height: 1.35);
  final top0 = math.max(tr.bottom, capBox.top + 4 * u) + 4 * u;
  final ch = math.min(x.h - top0 - 1 * u, story ? 96 * u : 74 * u);
  final cw = ch * 0.87;
  final box = Rect.fromLTWH(42 * u - cw / 2, x.h - ch * 0.98, cw, ch);
  final b = _Box(box);
  final s = math.min(40 * u, story ? 44 * u : (x.h - top0) * 0.46);
  final plate = Rect.fromLTWH(
      96 * u - s, math.max(top0 + 1 * u, box.top + ch * 0.22), s, s);
  final t = _toon(x);
  final cat = _drawCat(t, box);
  // الإيد اللي ماسكة الرمز.
  final hr = Offset(plate.left + s * 0.06, plate.bottom - s * 0.18);
  t.tube(_armPath(cat.shoulderR, hr, bend: 0.25), b.sx(0.09), _kCat);
  x.codePlate(plate, radius: 0.08);
  _glove(t, hr, b.sx(0.075), _kGlove, angle: 0.4);
  // الإيد اللي ماسكة الجزدان.
  final hl = b.p(0.10, 0.84);
  t.tube(_armPath(cat.shoulderL, hl, bend: -0.2), b.sx(0.09), _kCat);
  _drawWallet(t, hl + Offset(-b.sx(0.02), -b.sx(0.06)), b.sx(0.3));
  _glove(t, hl, b.sx(0.075), _kGlove, angle: -2.6);
  // فراشة طايرة من الجزدان مع خط منقّط.
  final moth = b.p(-0.04, 0.58);
  final dp = Paint()
    ..color = x.decoLine
    ..strokeWidth = u * 0.6
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < 5; i++) {
    final k = i / 5;
    x.c.drawCircle(
        Offset(moth.dx + math.sin(k * 6) * b.sx(0.04), moth.dy + b.sy(0.04 + k * 0.16)),
        u * 0.35,
        dp);
  }
  _drawMoth(t, moth, b.sx(0.06));
}

/// ٥) دب بيطل من ورا بطاقة الدفع وكفوفه على حافتها.
void _charBear(_Ctx x) {
  final u = x.u;
  final tall = x.aspect > 1.2;
  final headW = tall ? 46 * u : 38 * u;
  final headH = headW * 0.8;
  final cardTop = (tall ? 8 * u : 3 * u) + headH * 0.62;
  final footH = tall ? 13 * u : 10 * u;
  final card = Rect.fromLTRB(12 * u, cardTop, 88 * u, x.h - footH - 3 * u);
  final head = Rect.fromLTWH(50 * u - headW / 2, cardTop - headH * 0.62, headW, headH);
  final t = _toon(x);
  _drawBearHead(t, head);
  final rr = RRect.fromRectAndRadius(card, Radius.circular(5 * u));
  x.c.drawRRect(rr.shift(Offset(1 * u, 1.4 * u)), Paint()..color = x.pal.ink);
  x.c.drawRRect(rr, Paint()..color = x.pal.card);
  x.c.drawRRect(
      rr,
      Paint()
        ..color = x.pal.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = u * 0.95);
  final pawR = 5 * u;
  _bearPaw(t, Offset(head.left + headW * 0.08, cardTop + 0.6 * u), pawR);
  _bearPaw(t, Offset(head.right - headW * 0.08, cardTop + 0.6 * u), pawR);
  // العنوان داخل البطاقة.
  final inner = card.deflate(6 * u);
  final titleBox = Rect.fromLTWH(inner.left, cardTop + 7 * u, inner.width, tall ? 15 * u : 11 * u);
  final tt = x.text(x.o.caption, titleBox,
      family: kDisplayFont,
      weight: FontWeight.w400,
      maxSize: (tall ? 12 : 9) * u,
      maxLines: 2,
      height: 1.2,
      color: x.pal.ink);
  var below = tt.bottom + 3 * u;
  final shop = x.o.shopName.trim();
  final shopH = shop.isEmpty ? 0.0 : 6 * u;
  final s = math.min(inner.width * 0.86, card.bottom - 5 * u - below - shopH);
  final plate = Rect.fromLTWH(50 * u - s / 2, below, s, s);
  x.code(plate);
  if (shop.isNotEmpty) {
    x.text(shop, Rect.fromLTWH(inner.left, plate.bottom + 1 * u, inner.width, shopH),
        maxSize: 4.5 * u, maxLines: 1, color: x.pal.ink);
  }
  // نجوم.
  for (final (dx, dy, r) in [
    (6.5, 0.36, 2.4),
    (93.5, 0.30, 2.0),
    (8.0, 0.70, 1.8),
    (92.0, 0.62, 2.6),
  ]) {
    drawStar(x.c, Offset(dx * u, x.h * dy), r * u, x.pal.accent2, x.decoLine, x.lw * 0.7);
  }
  final ft = x.text(x.o.footer, Rect.fromLTWH(10 * u, card.bottom + 2 * u, 80 * u, footH),
      family: kDisplayFont,
      weight: FontWeight.w400,
      maxSize: (tall ? 9 : 7) * u,
      maxLines: 1,
      color: x.pal.text);
  x.underline(ft);
}

/// ٦) حبة فول بنظارة شمسية متكية على الرمز.
void _charCool(_Ctx x) {
  final u = x.u;
  final story = x.aspect > 1.6;
  final capBox = Rect.fromLTWH(6 * u, story ? 10 * u : 3.5 * u, 88 * u,
      story ? 28 * u : x.aspect > 1.2 ? 20 * u : 16 * u);
  final tr = x.text(x.o.caption, capBox,
      maxSize: (story ? 10 : 7.8) * u, maxLines: 3, height: 1.35);
  x.underline(tr);
  final floor = x.h - 4 * u;
  final s = story ? 50 * u : x.aspect > 1.2 ? 46 * u : 40 * u;
  final plate = Rect.fromLTWH(94 * u - s, floor - s, s, s);
  final bh = math.min(floor - math.max(tr.bottom, capBox.top) - 6 * u, story ? 96 * u : 74 * u);
  final bw = bh * 0.62;
  final box = Rect.fromLTWH(plate.left - bw * 0.88, floor - bh * 0.98, bw, bh);
  _floorShadow(x, Offset(50 * u, floor), 86 * u);
  x.codePlate(plate, radius: 0.08);
  final t = _toon(x);
  final bean = _drawBean(t, box, x.pal.charFill, face: _Face.cool, flip: true);
  // كوع على البطاقة.
  final elbow = Offset(plate.left + s * 0.18, plate.top - bean.handR * 0.2);
  t.tube(_armPath(bean.shoulderL, elbow, bend: 0.35), bean.armW, x.pal.charFill);
  _mitten(t, elbow, bean.handR * 0.95, x.pal.charFill);
  // الإيد الثانية بالجيبة (لورا).
  final h2 = Offset(box.left + bw * 0.12, box.top + bh * 0.68);
  t.tube(_armPath(bean.shoulderR, h2, bend: 0.4), bean.armW, x.pal.charFill);
  _mitten(t, h2, bean.handR * 0.85, x.pal.charFill);
  x.sparkles([
    Offset(plate.right - 2 * u, plate.top - 4 * u),
    Offset(plate.right - 9 * u, plate.top - 7 * u),
  ], 2.4 * u);
}

/// ٧) حبة فول مصدومة بتأشر على الرمز: "لا تمسحه!".
void _charShock(_Ctx x) {
  final u = x.u;
  final story = x.aspect > 1.6;
  final capBox = Rect.fromLTWH(5 * u, story ? 10 * u : 3 * u, 90 * u,
      story ? 24 * u : x.aspect > 1.2 ? 17 * u : 14 * u);
  final tr = x.text(x.o.caption, capBox,
      family: kDisplayFont,
      weight: FontWeight.w400,
      maxSize: (story ? 15 : 11.5) * u,
      maxLines: 2,
      height: 1.2,
      color: x.pal.accent == x.pal.ink ? x.pal.text : x.pal.accent);
  final top0 = math.max(tr.bottom, capBox.top + 4 * u) + 5 * u;
  final s = story ? 50 * u : x.aspect > 1.2 ? 46 * u : 40 * u;
  final plate = Rect.fromLTWH(5 * u, top0 + (story ? 6 * u : 0), s, s);
  final bh = math.min(x.h - top0 - 2 * u, story ? 100 * u : 78 * u);
  final bw = bh * 0.62;
  final box = Rect.fromLTWH(97 * u - bw, x.h - bh - 1 * u, bw, bh);
  _floorShadow(x, Offset(box.center.dx, box.bottom - 0.5 * u), bw * 0.95);
  x.codePlate(plate, radius: 0.08);
  final t = _toon(x);
  final bean = _drawBean(t, box, x.pal.charFill, face: _Face.shock);
  // إيد على الخد.
  final cheek = Offset(box.right - bw * 0.04, box.top + bh * 0.3);
  t.tube(_armPath(bean.shoulderR, cheek, bend: 0.3), bean.armW, x.pal.charFill);
  _mitten(t, cheek, bean.handR, x.pal.charFill);
  // إيد بتأشر على الرمز.
  final hand = Offset(box.left - bw * 0.12, box.top + bh * 0.46);
  t.tube(_armPath(bean.shoulderL, hand, bend: -0.1), bean.armW, x.pal.charFill);
  _pointHand(t, hand, bean.handR, x.pal.charFill, plate.centerRight);
  // خطوط صدمة.
  final sp = Paint()
    ..color = x.decoLine
    ..strokeWidth = u * 0.8
    ..strokeCap = StrokeCap.round;
  final c0 = box.topCenter + Offset(0, bh * 0.04);
  for (final a in [-2.4, -1.9, -1.25, -0.7]) {
    final d = Offset(math.cos(a), math.sin(a));
    x.c.drawLine(c0 + d * bw * 0.42, c0 + d * bw * 0.58, sp);
  }
  x.question(Offset(plate.right + 4 * u, plate.top - 1 * u), 9 * u, angle: 0.2,
      color: x.pal.accent2);
}

// ======================= الدفعة الثانية =======================

const _kHatBrown = Color(0xFF8A6A4A);
const _kRobot = Color(0xFFCFD8E3);
const _kRobotDark = Color(0xFF8E9BAE);
const _kWood = Color(0xFFB07A4A);

void _chefHat(_Toon t, _Box b) {
  final puff = _union([
    Path()..addOval(Rect.fromCircle(center: b.p(0.30, -0.035), radius: b.sx(0.15))),
    Path()..addOval(Rect.fromCircle(center: b.p(0.5, -0.09), radius: b.sx(0.18))),
    Path()..addOval(Rect.fromCircle(center: b.p(0.70, -0.035), radius: b.sx(0.15))),
    Path()
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromPoints(b.p(0.22, -0.01), b.p(0.78, 0.12)), Radius.circular(b.sx(0.03)))),
  ]);
  t.shape(puff, Colors.white);
  t.stroke(Path()
    ..moveTo(b.p(0.23, 0.065).dx, b.p(0.23, 0.065).dy)
    ..lineTo(b.p(0.77, 0.065).dx, b.p(0.77, 0.065).dy), w: t.lw * 0.8);
}

void _detectiveHat(_Toon t, _Box b) {
  final crown = Path()
    ..moveTo(b.p(0.20, 0.12).dx, b.p(0.20, 0.12).dy)
    ..cubicTo(b.p(0.18, -0.02).dx, b.p(0.18, -0.02).dy, b.p(0.30, -0.07).dx,
        b.p(0.30, -0.07).dy, b.p(0.5, -0.04).dx, b.p(0.5, -0.04).dy)
    ..cubicTo(b.p(0.70, -0.07).dx, b.p(0.70, -0.07).dy, b.p(0.82, -0.02).dx,
        b.p(0.82, -0.02).dy, b.p(0.80, 0.12).dx, b.p(0.80, 0.12).dy)
    ..close();
  t.shape(b.oval(0.5, 0.125, 1.05, 0.075), _kHatBrown);
  t.shape(crown, _kHatBrown);
  t.fill(
      Path()
        ..addRect(Rect.fromPoints(b.p(0.205, 0.07), b.p(0.795, 0.11))),
      const Color(0xFF3B2A1C));
  t.stroke(Path()
    ..moveTo(b.p(0.5, -0.035).dx, b.p(0.5, -0.035).dy)
    ..quadraticBezierTo(b.p(0.5, 0.01).dx, b.p(0.5, 0.01).dy, b.p(0.47, 0.05).dx,
        b.p(0.47, 0.05).dy), w: t.lw * 0.7);
}

void _mustache(_Toon t, _Box b) {
  for (final s in [-1.0, 1.0]) {
    final m = Path()
      ..moveTo(b.p(0.5, 0.27).dx, b.p(0.5, 0.27).dy)
      ..cubicTo(b.p(0.5 + s * 0.08, 0.245).dx, b.p(0.5 + s * 0.08, 0.245).dy,
          b.p(0.5 + s * 0.18, 0.26).dx, b.p(0.5 + s * 0.18, 0.26).dy,
          b.p(0.5 + s * 0.2, 0.235).dx, b.p(0.5 + s * 0.2, 0.235).dy)
      ..cubicTo(b.p(0.5 + s * 0.21, 0.285).dx, b.p(0.5 + s * 0.21, 0.285).dy,
          b.p(0.5 + s * 0.08, 0.30).dx, b.p(0.5 + s * 0.08, 0.30).dy,
          b.p(0.5, 0.285).dx, b.p(0.5, 0.285).dy)
      ..close();
    t.fill(m, t.line);
  }
}

/// نقاط عرق (تعب أو توتر).
void _sweat(_Toon t, Offset at, double r) {
  for (final (dx, dy, k) in [(0.0, 0.0, 1.0), (r * 1.8, r * 2.2, 0.75)]) {
    final o = at + Offset(dx, dy);
    final rr = r * k;
    final drop = Path()
      ..moveTo(o.dx, o.dy - rr * 1.8)
      ..quadraticBezierTo(o.dx + rr * 1.1, o.dy, o.dx, o.dy + rr)
      ..quadraticBezierTo(o.dx - rr * 1.1, o.dy, o.dx, o.dy - rr * 1.8)
      ..close();
    t.fill(drop, _kSweat);
    t.stroke(drop, w: t.lw * 0.6);
  }
}

/// قصاصات احتفال ملونة.
void _confetti(_Ctx x, Rect area, int n) {
  final cols = [x.pal.accent, x.pal.accent2, const Color(0xFF4CC9F0), const Color(0xFF7BD389)];
  final rnd = math.Random(42);
  for (var i = 0; i < n; i++) {
    final p = Offset(area.left + rnd.nextDouble() * area.width,
        area.top + rnd.nextDouble() * area.height);
    final col = cols[i % cols.length];
    x.c.save();
    x.c.translate(p.dx, p.dy);
    x.c.rotate(rnd.nextDouble() * math.pi);
    if (i % 3 == 0) {
      x.c.drawCircle(Offset.zero, x.u * 0.7, Paint()..color = col);
    } else {
      x.c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: x.u * 2.2, height: x.u * 0.9),
              Radius.circular(x.u * 0.3)),
          Paint()..color = col);
    }
    x.c.restore();
  }
}

/// الرمز بلوحة بدون ظل وحد (لما يكون داخل شي ثاني).
void _innerCode(_Ctx x, Rect r, {double radius = 0.06}) {
  final rr = RRect.fromRectAndRadius(r, Radius.circular(r.width * radius));
  x.c.drawRRect(rr, Paint()..color = Colors.white);
  x.code(r.deflate(r.width * 0.02));
  x.c.drawRRect(
      rr,
      Paint()
        ..color = x.pal.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = x.u * 0.7);
}

Rect _topCaption(_Ctx x, {double story = 10, double other = 8, int lines = 3}) {
  final u = x.u;
  final st = x.aspect > 1.6;
  final capBox = Rect.fromLTWH(6 * u, st ? 10 * u : 3.5 * u, 88 * u,
      st ? 26 * u : x.aspect > 1.2 ? 17 * u : 13 * u);
  final tr = x.text(x.o.caption, capBox,
      maxSize: (st ? story : other) * u, maxLines: lines, height: 1.35);
  x.underline(tr);
  return Rect.fromLTRB(capBox.left, capBox.top, capBox.right,
      math.max(tr.bottom, capBox.top + 4 * u) + 2 * u);
}

/// ٨) شبح بيطل من ورا الرمز: "بوو!".
void _charGhost(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final avail = x.h - cap.bottom - 4 * u;
  final s = math.min(story ? 66 * u : 58 * u, avail * 0.66);
  final gw = s * 0.78;
  final gh = gw * 0.9;
  final plateTop = x.h - 4 * u - s - (story ? 10 * u : 0);
  final plate = Rect.fromLTWH(50 * u - s / 2, plateTop, s, s);
  final g = Rect.fromLTWH(50 * u - gw / 2, plateTop - gh * 0.62, gw, gh);
  final b = _Box(g);
  final t = _toon(x);
  final body = Path()
    ..moveTo(b.p(0, 1).dx, b.p(0, 1).dy)
    ..lineTo(b.p(0, 0.55).dx, b.p(0, 0.55).dy)
    ..cubicTo(b.p(0, 0.18).dx, b.p(0, 0.18).dy, b.p(0.2, 0).dx, b.p(0.2, 0).dy,
        b.p(0.5, 0).dx, b.p(0.5, 0).dy)
    ..cubicTo(b.p(0.8, 0).dx, b.p(0.8, 0).dy, b.p(1, 0.18).dx, b.p(1, 0.18).dy,
        b.p(1, 0.55).dx, b.p(1, 0.55).dy)
    ..lineTo(b.p(1, 1).dx, b.p(1, 1).dy)
    ..close();
  t.shape(body, x.pal.charFill, w: t.lw * 1.15);
  for (final xx in [0.36, 0.64]) {
    t.fill(b.oval(xx, 0.36, 0.13, 0.2), x.pal.ink);
    t.dot(b.p(xx + 0.02, 0.31), b.sx(0.022), Colors.white);
  }
  t.fill(b.oval(0.5, 0.55, 0.09, 0.1), x.pal.ink);
  for (final xx in [0.22, 0.78]) {
    t.fill(b.oval(xx, 0.5, 0.12, 0.05), _kBlush.withValues(alpha: .55));
  }
  x.codePlate(plate, radius: 0.08);
  final hr = s * 0.07;
  _mitten(t, Offset(g.left + gw * 0.06, plate.top + hr * 0.2), hr, x.pal.charFill);
  _mitten(t, Offset(g.right - gw * 0.06, plate.top + hr * 0.2), hr, x.pal.charFill);
  // "بوو" صغيرة طايرة.
  final bubble = Offset(g.right + 6 * u, g.top + 2 * u);
  x.text(hasArabic(x.o.caption) || x.o.caption.trim().isEmpty ? 'بوو!' : 'BOO!',
      Rect.fromCenter(center: bubble, width: 20 * u, height: 9 * u),
      family: kDisplayFont,
      weight: FontWeight.w400,
      maxSize: 7 * u,
      maxLines: 1,
      color: x.pal.accent == x.pal.ink ? x.pal.text : x.pal.accent);
  x.sparkles([Offset(g.left - 5 * u, g.top + 4 * u), Offset(g.left - 2 * u, g.top - 2 * u)],
      2.4 * u);
}

/// ٩) روبوت شاشته هي الرمز.
void _charRobot(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final avail = x.h - cap.bottom - 3 * u;
  final rh = math.min(avail, story ? 120 * u : 100 * u);
  final rw = math.min(rh * 0.74, 70 * u);
  final box = Rect.fromLTWH(50 * u - rw / 2, x.h - rh - 1.5 * u, rw, rh);
  final b = _Box(box);
  final t = _toon(x);
  _floorShadow(x, Offset(box.center.dx, box.bottom - 0.5 * u), rw * 0.8);
  // الرجلين.
  for (final xx in [0.38, 0.62]) {
    t.tube(_armPath(b.p(xx, 0.86), b.p(xx, 0.97), bend: 0), b.sx(0.08), _kRobotDark);
    t.shape(
        Path()
          ..addRRect(RRect.fromRectAndRadius(
              Rect.fromCenter(center: b.p(xx, 0.975), width: b.sx(0.18), height: b.sy(0.04)),
              Radius.circular(b.sx(0.03)))),
        _kRobotDark);
  }
  // الجسم.
  final bodyR = Rect.fromPoints(b.p(0.22, 0.70), b.p(0.78, 0.88));
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(bodyR, Radius.circular(b.sx(0.06)))),
      _kRobot);
  for (final (i, col) in [x.pal.accent, x.pal.accent2, const Color(0xFF4CC9F0)].indexed) {
    t.dot(b.p(0.38 + i * 0.12, 0.79), b.sx(0.035), col);
    t.stroke(Path()..addOval(Rect.fromCircle(center: b.p(0.38 + i * 0.12, 0.79), radius: b.sx(0.035))),
        w: t.lw * 0.6);
  }
  // الذراعين بتلوّح.
  final hl = b.p(0.02, 0.58);
  final hr = b.p(0.98, 0.58);
  t.tube(_armPath(b.p(0.24, 0.76), hl, bend: -0.3), b.sx(0.06), _kRobotDark);
  t.tube(_armPath(b.p(0.76, 0.76), hr, bend: 0.3), b.sx(0.06), _kRobotDark);
  // الهوائي.
  t.tube(_armPath(b.p(0.5, 0.06), b.p(0.5, -0.02), bend: 0), b.sx(0.025), _kRobotDark);
  t.shape(Path()..addOval(Rect.fromCircle(center: b.p(0.5, -0.03), radius: b.sx(0.045))),
      x.pal.accent);
  // الراس = شاشة.
  final head = Rect.fromPoints(b.p(0.0, 0.05), b.p(1.0, 0.70));
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(head, Radius.circular(b.sx(0.1)))),
      _kRobot, w: t.lw * 1.15);
  for (final xx in [-0.03, 1.03]) {
    t.shape(b.oval(xx, 0.36, 0.07, 0.1), _kRobotDark);
  }
  // عيون صغيرة فوق الشاشة.
  for (final xx in [0.42, 0.58]) {
    t.dot(b.p(xx, 0.095), b.sx(0.022), x.pal.ink);
  }
  final sw = head.width * 0.84;
  final screen = Rect.fromCenter(
      center: Offset(head.center.dx, head.top + head.height * 0.56), width: sw, height: sw);
  _innerCode(x, screen);
  for (final h in [hl, hr]) {
    _mitten(t, h, b.sx(0.065), _kRobotDark);
  }
}

/// ١٠) حبة فول بتصوّر الرمز بالجوال (شعاع مسح).
void _charPhone(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final s = story ? 48 * u : x.aspect > 1.2 ? 44 * u : 38 * u;
  final plate = Rect.fromLTWH(95 * u - s, cap.bottom + (story ? 6 * u : 2 * u), s, s);
  final bh = math.min(x.h * 0.6, story ? 86 * u : 64 * u);
  final bw = bh * 0.62;
  final box = Rect.fromLTWH(5 * u, x.h - bh - 1 * u, bw, bh);
  _floorShadow(x, Offset(box.center.dx, box.bottom - 0.5 * u), bw * 0.9);
  x.codePlate(plate, radius: 0.08);
  final t = _toon(x);
  final bean = _drawBean(t, box, x.pal.charFill, face: _Face.grin);
  final hand = Offset(box.right + bw * 0.12, box.top + bh * 0.3);
  t.tube(_armPath(bean.shoulderR, hand, bend: 0.15), bean.armW, x.pal.charFill);
  // الجوال.
  final ang = math.atan2(plate.center.dy - hand.dy, plate.center.dx - hand.dx);
  final pw = bw * 0.26, ph = bw * 0.46;
  final lens = hand + Offset(math.cos(ang), math.sin(ang)) * ph * 0.42;
  // شعاع المسح.
  final beam = Path()
    ..moveTo(lens.dx, lens.dy)
    ..lineTo(plate.left + s * 0.06, plate.bottom + s * 0.02)
    ..lineTo(plate.right - s * 0.06, plate.bottom + s * 0.02)
    ..close();
  x.c.drawPath(beam, Paint()..color = x.pal.accent.withValues(alpha: .18));
  final dash = Paint()
    ..color = x.pal.accent
    ..strokeWidth = u * 0.6
    ..strokeCap = StrokeCap.round;
  for (final end in [
    Offset(plate.left + s * 0.06, plate.bottom + s * 0.02),
    Offset(plate.right - s * 0.06, plate.bottom + s * 0.02)
  ]) {
    final d = end - lens;
    for (var k = 0.0; k < 1; k += 0.1) {
      x.c.drawLine(lens + d * k, lens + d * (k + 0.05), dash);
    }
  }
  x.c.save();
  x.c.translate(hand.dx, hand.dy);
  x.c.rotate(ang + math.pi / 2);
  final pr = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, -ph * 0.1), width: pw, height: ph), Radius.circular(pw * 0.2));
  t.shape(Path()..addRRect(pr), const Color(0xFF2B2F36));
  t.dot(Offset(-pw * 0.18, -ph * 0.25), pw * 0.12, const Color(0xFF6E7A8A));
  x.c.restore();
  _mitten(t, hand, bean.handR, x.pal.charFill);
  final hand2 = Offset(box.left + bw * 0.02, box.top + bh * 0.66);
  t.tube(_armPath(bean.shoulderL, hand2, bend: -0.5), bean.armW, x.pal.charFill);
  _mitten(t, hand2, bean.handR * 0.9, x.pal.charFill);
}

/// ١١) محقق بعدسة مكبرة: "شو مخبّى هون؟".
void _charDetective(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final s = story ? 50 * u : x.aspect > 1.2 ? 46 * u : 40 * u;
  final plate = Rect.fromLTWH(95 * u - s, cap.bottom + (story ? 6 * u : 2 * u), s, s);
  final bh = math.min(x.h * 0.58, story ? 84 * u : 62 * u);
  final bw = bh * 0.62;
  final box = Rect.fromLTWH(6 * u, x.h - bh - 1 * u, bw, bh);
  _floorShadow(x, Offset(box.center.dx, box.bottom - 0.5 * u), bw * 0.9);
  x.codePlate(plate, radius: 0.08);
  final t = _toon(x);
  final bean = _drawBean(t, box, x.pal.charFill, detective: true);
  // العدسة جنب الرمز (مش فوقه).
  final lr = math.min(s * 0.2, 9 * u);
  final lensC = Offset(plate.left - lr * 1.1, plate.bottom - lr * 0.2);
  final hand = Offset(lensC.dx - lr * 1.6, lensC.dy + lr * 1.6);
  t.tube(_armPath(bean.shoulderR, hand, bend: 0.2), bean.armW, x.pal.charFill);
  t.tube(_armPath(hand, lensC + Offset(-lr * 0.7, lr * 0.7), bend: 0), lr * 0.3, _kWood);
  x.c.drawCircle(lensC, lr, Paint()..color = const Color(0xFFBFE6FF).withValues(alpha: .7));
  x.c.drawArc(Rect.fromCircle(center: lensC, radius: lr * 0.65), -2.6, 1.1, false,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = lr * 0.14
        ..strokeCap = StrokeCap.round);
  x.c.drawCircle(
      lensC,
      lr,
      Paint()
        ..color = x.pal.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = lr * 0.28);
  _mitten(t, hand, bean.handR, x.pal.charFill);
  final hand2 = Offset(box.left + bw * 0.02, box.top + bh * 0.66);
  t.tube(_armPath(bean.shoulderL, hand2, bend: -0.5), bean.armW, x.pal.charFill);
  _mitten(t, hand2, bean.handR * 0.9, x.pal.charFill);
  x.question(Offset(plate.right - 3 * u, plate.bottom + 7 * u), 9 * u, angle: 0.2);
}

/// ١٢) شيف ماسك لوح المنيو.
void _charChef(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final bw0 = story ? 54 * u : x.aspect > 1.2 ? 50 * u : 44 * u;
  final headerH = bw0 * 0.2;
  final board = Rect.fromLTWH(95 * u - bw0, cap.bottom + (story ? 8 * u : 3 * u), bw0,
      bw0 + headerH);
  final bh = math.min(x.h * 0.56, story ? 82 * u : 60 * u);
  final bw = bh * 0.62;
  final box = Rect.fromLTWH(5 * u, x.h - bh - 1 * u, bw, bh);
  _floorShadow(x, Offset(50 * u, box.bottom - 0.5 * u), 86 * u);
  // اللوح الخشبي.
  final rr = RRect.fromRectAndRadius(board, Radius.circular(3 * u));
  x.c.drawRRect(rr.shift(Offset(0.8 * u, 1.2 * u)), Paint()..color = x.pal.ink);
  x.c.drawRRect(rr, Paint()..color = _kWood);
  x.c.drawRRect(
      rr,
      Paint()
        ..color = x.pal.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = u * 0.9);
  final inner = board.deflate(bw0 * 0.06);
  x.text(x.o.header.isEmpty ? '' : x.o.header,
      Rect.fromLTWH(inner.left, inner.top, inner.width, headerH * 0.9),
      family: kDisplayFont,
      weight: FontWeight.w400,
      maxSize: headerH * 0.75,
      maxLines: 1,
      color: Colors.white,
      outline: x.pal.ink,
      outlineWidth: u * 0.8);
  final ps = inner.width;
  final plate = Rect.fromLTWH(inner.left, inner.bottom - ps, ps, ps);
  _innerCode(x, plate);
  final t = _toon(x);
  final bean = _drawBean(t, box, x.pal.charFill, face: _Face.grin, chef: true, mustache: true);
  final hand = Offset(board.left + 1 * u, math.min(board.bottom - 6 * u, box.top + bh * 0.55));
  t.tube(_armPath(bean.shoulderR, hand, bend: 0.2), bean.armW, x.pal.charFill);
  _mitten(t, hand, bean.handR, x.pal.charFill);
  final hand2 = Offset(box.left + bw * 0.05, box.top + bh * 0.4);
  t.tube(_armPath(bean.shoulderL, hand2, bend: -0.3), bean.armW, x.pal.charFill);
  _mitten(t, hand2, bean.handR * 0.9, x.pal.charFill);
  x.sparkles([Offset(hand2.dx + 1 * u, hand2.dy - 6 * u)], 2.4 * u);
}

/// ١٣) علبة هدية عليها الرمز وشخصية مبسوطة.
void _charGift(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final gw = story ? 58 * u : x.aspect > 1.2 ? 54 * u : 48 * u;
  final floor = x.h - 4 * u;
  final boxR = Rect.fromLTWH(95 * u - gw, floor - gw * 0.96, gw, gw * 0.96);
  final lid = Rect.fromLTWH(boxR.left - gw * 0.05, boxR.top - gw * 0.16, gw * 1.1, gw * 0.18);
  _floorShadow(x, Offset(50 * u, floor), 90 * u);
  _confetti(x, Rect.fromLTRB(4 * u, cap.bottom, 96 * u, lid.top - 2 * u), 26);
  final t = _toon(x);
  final giftCol = x.pal.accent == x.pal.ink ? const Color(0xFFFF6B4A) : x.pal.accent;
  final bowCol = x.pal.accent2;
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(boxR, Radius.circular(1.5 * u))), giftCol);
  // الفيونكة.
  final top = Offset(lid.center.dx, lid.top + 0.5 * u);
  for (final s in [-1.0, 1.0]) {
    final loop = Path()
      ..moveTo(top.dx, top.dy)
      ..cubicTo(top.dx + s * gw * 0.32, top.dy - gw * 0.30, top.dx + s * gw * 0.38,
          top.dy + gw * 0.02, top.dx, top.dy)
      ..close();
    t.shape(loop, bowCol);
  }
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(lid, Radius.circular(1.5 * u))), giftCol);
  t.fill(Path()..addRect(Rect.fromCenter(center: lid.center, width: gw * 0.14, height: lid.height)),
      bowCol);
  t.stroke(Path()..addRRect(RRect.fromRectAndRadius(lid, Radius.circular(1.5 * u))));
  t.shape(_b0(top, gw * 0.06), bowCol);
  final ps = gw * 0.74;
  _innerCode(x, Rect.fromCenter(center: boxR.center + Offset(0, gw * 0.02), width: ps, height: ps));
  // الشخصية بتنط من الفرحة.
  final bh = math.min(boxR.top - cap.bottom, story ? 80 * u : 62 * u) * 0.95;
  final bw = bh * 0.62;
  final bx = Rect.fromLTWH(math.max(3 * u, boxR.left - bw - 4 * u), floor - bh - 3 * u, bw, bh);
  final bean = _drawBean(t, bx, x.pal.charFill, face: _Face.grin);
  final h1 = Offset(bx.left - bw * 0.06, bx.top + bh * 0.05);
  final h2 = Offset(bx.right + bw * 0.06, bx.top + bh * 0.05);
  t.tube(_armPath(bean.shoulderL, h1, bend: -0.15), bean.armW, x.pal.charFill);
  t.tube(_armPath(bean.shoulderR, h2, bend: 0.15), bean.armW, x.pal.charFill);
  _mitten(t, h1, bean.handR, x.pal.charFill);
  _mitten(t, h2, bean.handR, x.pal.charFill);
}

Path _b0(Offset c, double r) => Path()..addOval(Rect.fromCircle(center: c, radius: r));

/// ١٤) اثنين شايلين الرمز وتعبانين.
void _charDuo(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final s = story ? 54 * u : x.aspect > 1.2 ? 46 * u : 40 * u;
  final bh = math.min(x.h - cap.bottom - 4 * u, story ? 76 * u : 56 * u);
  final bw = bh * 0.62;
  final floor = x.h - 1 * u;
  final left = Rect.fromLTWH(3 * u, floor - bh, bw, bh);
  final right = Rect.fromLTWH(97 * u - bw, floor - bh, bw, bh);
  final plate = Rect.fromCenter(
      center: Offset(50 * u, floor - bh * 0.52 - s * 0.2), width: s, height: s);
  _floorShadow(x, Offset(50 * u, floor - 0.5 * u), 92 * u);
  final t = _toon(x);
  final a = _drawBean(t, left, x.pal.charFill, face: _Face.grin);
  final c = _drawBean(t, right, x.pal.charFill, face: _Face.smirk, flip: true);
  _sweat(t, Offset(right.right - bw * 0.02, right.top + bh * 0.12), bw * 0.035);
  final hl = Offset(plate.left + 1 * u, plate.bottom - s * 0.25);
  final hr = Offset(plate.right - 1 * u, plate.bottom - s * 0.25);
  t.tube(_armPath(a.shoulderR, hl, bend: 0.2), a.armW, x.pal.charFill);
  t.tube(_armPath(c.shoulderL, hr, bend: -0.2), c.armW, x.pal.charFill);
  x.codePlate(plate, radius: 0.08);
  _mitten(t, hl, a.handR, x.pal.charFill);
  _mitten(t, hr, c.handR, x.pal.charFill);
  // الإيدين الثانيات تحت الرمز.
  final hl2 = Offset(plate.left + s * 0.1, plate.bottom + 1.8 * u);
  final hr2 = Offset(plate.right - s * 0.1, plate.bottom + 1.8 * u);
  t.tube(_armPath(a.shoulderL, hl2, bend: 0.5), a.armW, x.pal.charFill);
  t.tube(_armPath(c.shoulderR, hr2, bend: -0.5), c.armW, x.pal.charFill);
  _mitten(t, hl2, a.handR * 0.9, x.pal.charFill);
  _mitten(t, hr2, c.handR * 0.9, x.pal.charFill);
}

/// ١٥) بيوشوش سر، والرمز داخل فقاعة كلام.
void _charWhisper(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final bub = story ? 60 * u : x.aspect > 1.2 ? 52 * u : 44 * u;
  final bubble = Rect.fromLTWH(95 * u - bub, cap.bottom + (story ? 6 * u : 2 * u), bub, bub);
  final bh = math.min(x.h * 0.6, story ? 86 * u : 64 * u);
  final bw = bh * 0.62;
  final box = Rect.fromLTWH(4 * u, x.h - bh - 1 * u, bw, bh);
  _floorShadow(x, Offset(box.center.dx, box.bottom - 0.5 * u), bw * 0.9);
  final t = _toon(x);
  final bean = _drawBean(t, box, x.pal.charFill, face: _Face.smirk);
  final mouth = Offset(box.left + bw * 0.62, box.top + bh * 0.31);
  // فقاعة بذيل لعند التم.
  final rr = RRect.fromRectAndRadius(bubble, Radius.circular(bub * 0.14));
  final tail = Path()
    ..moveTo(bubble.left + bub * 0.12, bubble.bottom - bub * 0.2)
    ..quadraticBezierTo(bubble.left - 2 * u, bubble.bottom + 2 * u, mouth.dx + 4 * u, mouth.dy - 1 * u)
    ..quadraticBezierTo(bubble.left + bub * 0.1, bubble.bottom + 1 * u, bubble.left + bub * 0.3,
        bubble.bottom - 0.2 * u)
    ..close();
  final shapeP = _union([Path()..addRRect(rr), tail]);
  x.c.drawPath(shapeP.shift(Offset(0.8 * u, 1.2 * u)), Paint()..color = x.pal.ink);
  t.shape(shapeP, Colors.white);
  x.code(bubble.deflate(bub * 0.06));
  // إيد جنب التم.
  final hand = Offset(box.left + bw * 0.86, box.top + bh * 0.32);
  t.tube(_armPath(bean.shoulderR, hand, bend: 0.3), bean.armW, x.pal.charFill);
  _mitten(t, hand, bean.handR, x.pal.charFill);
  final hand2 = Offset(box.left + bw * 0.02, box.top + bh * 0.66);
  t.tube(_armPath(bean.shoulderL, hand2, bend: -0.5), bean.armW, x.pal.charFill);
  _mitten(t, hand2, bean.handR * 0.9, x.pal.charFill);
  x.text(hasArabic(x.o.caption) || x.o.caption.trim().isEmpty ? 'ش ش ش…' : 'Shhh…', Rect.fromLTWH(box.left, box.top - 9 * u, bw, 7 * u),
      maxSize: 4.5 * u, maxLines: 1, color: x.pal.text.withValues(alpha: .7));
}

// ======================= الدفعة الثالثة =======================

const _kTurtle = Color(0xFF7BC67E);
const _kTurtleDark = Color(0xFF4E9A56);
const _kHeart = Color(0xFFFF7A9C);
const _kOrange = Color(0xFFFFA62B);
const _kMoon = Color(0xFFDCE0E8);
const _kWater = Color(0xFF8FD3F4);

Path _heartShape(Rect r) {
  final w = r.width, h = r.height;
  Offset p(double x, double y) => Offset(r.left + x * w, r.top + y * h);
  return Path()
    ..moveTo(p(0.5, 0.25).dx, p(0.5, 0.25).dy)
    ..cubicTo(p(0.5, 0.05).dx, p(0.5, 0.05).dy, p(0.25, -0.02).dx, p(0.25, -0.02).dy,
        p(0.1, 0.12).dx, p(0.1, 0.12).dy)
    ..cubicTo(p(-0.08, 0.3).dx, p(-0.08, 0.3).dy, p(0.05, 0.6).dx, p(0.05, 0.6).dy,
        p(0.5, 1.0).dx, p(0.5, 1.0).dy)
    ..cubicTo(p(0.95, 0.6).dx, p(0.95, 0.6).dy, p(1.08, 0.3).dx, p(1.08, 0.3).dy,
        p(0.9, 0.12).dx, p(0.9, 0.12).dy)
    ..cubicTo(p(0.75, -0.02).dx, p(0.75, -0.02).dy, p(0.5, 0.05).dx, p(0.5, 0.05).dy,
        p(0.5, 0.25).dx, p(0.5, 0.25).dy)
    ..close();
}

/// وجه بسيط (عيون نقط وابتسامة وخدود) حوالين [c] بعرض [w].
void _cuteFace(_Toon t, Offset c, double w, {bool sleepy = false}) {
  for (final s in [-1.0, 1.0]) {
    final e = c + Offset(s * w * 0.22, 0);
    if (sleepy) {
      t.stroke(Path()
        ..moveTo(e.dx - w * 0.08, e.dy)
        ..quadraticBezierTo(e.dx, e.dy + w * 0.07, e.dx + w * 0.08, e.dy), w: t.lw);
    } else {
      t.dot(e, w * 0.055);
      t.dot(e + Offset(w * 0.018, -w * 0.02), w * 0.018, Colors.white);
    }
    t.fill(
        Path()
          ..addOval(Rect.fromCenter(
              center: e + Offset(s * w * 0.08, w * 0.1), width: w * 0.16, height: w * 0.07)),
        _kBlush.withValues(alpha: .6));
  }
  t.stroke(Path()
    ..moveTo(c.dx - w * 0.07, c.dy + w * 0.08)
    ..quadraticBezierTo(c.dx, c.dy + w * 0.15, c.dx + w * 0.07, c.dy + w * 0.08), w: t.lw);
}

/// ١٦) رائد فضاء على القمر، والرمز هو العلم.
void _charSpace(_Ctx x) {
  final u = x.u;
  final story = x.aspect > 1.6;
  final rnd = math.Random(7);
  for (var i = 0; i < 40; i++) {
    x.c.drawCircle(Offset(rnd.nextDouble() * x.w, rnd.nextDouble() * x.h * 0.8),
        u * (0.2 + rnd.nextDouble() * 0.45), Paint()..color = x.pal.text.withValues(alpha: .35));
  }
  final cap = _topCaption(x);
  final g = x.h - (story ? 30 * u : 18 * u);
  // سطح القمر.
  final moon = Path()
    ..moveTo(-2 * u, g + 4 * u)
    ..quadraticBezierTo(50 * u, g - 6 * u, x.w + 2 * u, g + 4 * u)
    ..lineTo(x.w + 2 * u, x.h + 2 * u)
    ..lineTo(-2 * u, x.h + 2 * u)
    ..close();
  final t = _toon(x);
  t.shape(moon, _kMoon);
  for (final (cx, cy, w) in [(20.0, 8.0, 12.0), (64.0, 10.0, 16.0), (86.0, 6.0, 8.0)]) {
    t.shape(
        Path()
          ..addOval(Rect.fromCenter(center: Offset(cx * u, g + cy * u), width: w * u, height: w * u * 0.35)),
        const Color(0xFFC4C9D4),
        w: t.lw * 0.6);
  }
  final poleX = 50 * u;
  final s = math.min(story ? 46 * u : 40 * u, (g - cap.bottom) * 0.62);
  final flagTop = cap.bottom + (story ? 8 * u : 3 * u);
  t.tube(_armPath(Offset(poleX, g - 1 * u), Offset(poleX, flagTop - 2 * u), bend: 0), u * 0.9,
      const Color(0xFFB8BEC9));
  t.shape(Path()..addOval(Rect.fromCircle(center: Offset(poleX, flagTop - 2.5 * u), radius: 1.4 * u)),
      x.pal.accent2);
  // العلم = الرمز، مع موجة خفيفة.
  final plate = Rect.fromLTWH(poleX + 0.8 * u, flagTop, s, s);
  x.codePlate(plate, radius: 0.04);
  // رائد الفضاء.
  final bh = math.min(g - flagTop, story ? 70 * u : 56 * u);
  final bw = bh * 0.62;
  final box = Rect.fromLTWH(poleX - bw - 3 * u, g + 2 * u - bh, bw, bh);
  final bean = _drawBean(t, box, x.pal.charFill, face: _Face.grin);
  final hand = Offset(poleX, box.top + bh * 0.45);
  t.tube(_armPath(bean.shoulderR, hand, bend: 0.1), bean.armW, x.pal.charFill);
  _mitten(t, hand, bean.handR, x.pal.charFill);
  final hand2 = Offset(box.left - bw * 0.05, box.top + bh * 0.12);
  t.tube(_armPath(bean.shoulderL, hand2, bend: -0.2), bean.armW, x.pal.charFill);
  _mitten(t, hand2, bean.handR, x.pal.charFill);
  // الخوذة.
  final hc = Offset(box.center.dx, box.top + bh * 0.2);
  final hr = bw * 0.56;
  x.c.drawCircle(hc, hr, Paint()..color = const Color(0xFFBFE6FF).withValues(alpha: .35));
  x.c.drawArc(Rect.fromCircle(center: hc, radius: hr * 0.78), -2.7, 1.0, false,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = hr * 0.1
        ..strokeCap = StrokeCap.round);
  x.c.drawCircle(
      hc,
      hr,
      Paint()
        ..color = x.pal.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = t.lw);
  x.sparkles([Offset(plate.right - 3 * u, plate.bottom + 6 * u), Offset(12 * u, cap.bottom + 8 * u)],
      2.4 * u);
}

/// ١٧) بطل خارق برداء وقناع رافع الرمز.
void _charHero(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final s = story ? 48 * u : x.aspect > 1.2 ? 42 * u : 36 * u;
  final plate = Rect.fromLTWH(94 * u - s, cap.bottom + (story ? 6 * u : 2 * u), s, s);
  final bh = math.min(x.h * 0.6, story ? 86 * u : 64 * u);
  final bw = bh * 0.62;
  final box = Rect.fromLTWH(14 * u, x.h - bh - 1 * u, bw, bh);
  final b = _Box(box);
  final t = _toon(x);
  _floorShadow(x, Offset(box.center.dx, box.bottom - 0.5 * u), bw * 1.2);
  final capeCol = x.pal.accent == x.pal.ink ? const Color(0xFFE63946) : x.pal.accent;
  // الرداء طاير لورا.
  final cape = Path()
    ..moveTo(b.p(0.22, 0.42).dx, b.p(0.22, 0.42).dy)
    ..quadraticBezierTo(b.p(-0.3, 0.6).dx, b.p(-0.3, 0.6).dy, b.p(-0.35, 0.95).dx, b.p(-0.35, 0.95).dy)
    ..quadraticBezierTo(b.p(-0.1, 0.86).dx, b.p(-0.1, 0.86).dy, b.p(0.1, 0.92).dx, b.p(0.1, 0.92).dy)
    ..quadraticBezierTo(b.p(0.35, 0.7).dx, b.p(0.35, 0.7).dy, b.p(0.78, 0.42).dx, b.p(0.78, 0.42).dy)
    ..close();
  t.shape(cape, capeCol);
  final bean = _drawBean(t, box, x.pal.charFill, face: _Face.grin);
  // القناع.
  final mask = Path()
    ..addRRect(RRect.fromRectAndRadius(
        Rect.fromPoints(b.p(0.2, 0.19), b.p(0.8, 0.28)), Radius.circular(b.sx(0.08))));
  t.shape(mask, capeCol, w: t.lw * 0.8);
  for (final xx in [0.38, 0.62]) {
    t.shape(b.oval(xx, 0.235, 0.12, 0.05), Colors.white, w: t.lw * 0.6);
    t.dot(b.p(xx, 0.236), b.sx(0.018));
  }
  // شعار نجمة على الصدر.
  t.shape(b.oval(0.5, 0.62, 0.26, 0.17), x.pal.accent2, w: t.lw * 0.8);
  if (!t.solid) {
    drawStar(x.c, b.p(0.5, 0.62), b.sx(0.075), Colors.white, x.pal.ink, t.lw * 0.6);
  }
  final hand = Offset(plate.left + s * 0.15, plate.bottom - s * 0.02);
  t.tube(_armPath(bean.shoulderR, hand, bend: 0.1), bean.armW, x.pal.charFill);
  x.codePlate(plate, radius: 0.08);
  _mitten(t, hand, bean.handR, x.pal.charFill);
  final hand2 = Offset(box.left + bw * 0.04, box.top + bh * 0.62);
  t.tube(_armPath(bean.shoulderL, hand2, bend: -0.5), bean.armW, x.pal.charFill);
  _mitten(t, hand2, bean.handR * 0.9, x.pal.charFill);
  // خطوط قوة حوالين الرمز.
  final sp = Paint()
    ..color = x.decoLine
    ..strokeWidth = u * 0.8
    ..strokeCap = StrokeCap.round;
  for (final a in [-2.6, -2.0, -1.4, -0.6, 0.0]) {
    final d = Offset(math.cos(a), math.sin(a));
    x.c.drawLine(plate.center + d * s * 0.66, plate.center + d * s * 0.8, sp);
  }
}

/// ١٨) صياد طلّع الرمز بالصنارة.
void _charFishing(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final water = x.h - (story ? 22 * u : 14 * u);
  final t = _toon(x);
  // المي.
  final wp = Path()..moveTo(-2 * u, water);
  for (var xx = -2.0; xx < 104; xx += 8) {
    wp.quadraticBezierTo((xx + 2) * u, water - 2 * u, (xx + 4) * u, water);
    wp.quadraticBezierTo((xx + 6) * u, water + 2 * u, (xx + 8) * u, water);
  }
  wp
    ..lineTo(x.w + 2 * u, x.h + 2 * u)
    ..lineTo(-2 * u, x.h + 2 * u)
    ..close();
  t.shape(wp, _kWater);
  // الرصيف الخشبي.
  final dock = Rect.fromLTWH(-2 * u, water - 3 * u, 44 * u, 5 * u);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(dock, Radius.circular(1 * u))), _kWood);
  for (final xx in [10.0, 30.0]) {
    t.tube(_armPath(Offset(xx * u, dock.bottom), Offset(xx * u, x.h + 2 * u), bend: 0), 2 * u, _kWood);
  }
  final bh = math.min(water - cap.bottom - 6 * u, story ? 76 * u : 54 * u);
  final bw = bh * 0.62;
  final box = Rect.fromLTWH(6 * u, dock.top - bh + 1 * u, bw, bh);
  final bean = _drawBean(t, box, x.pal.charFill, face: _Face.grin);
  // الصنارة.
  final hand = Offset(box.right + bw * 0.02, box.top + bh * 0.5);
  final tip = Offset(54 * u, cap.bottom + 2 * u);
  final s = math.min(story ? 40 * u : 37 * u, (water - tip.dy) * 0.62);
  final plate = Rect.fromLTWH(96 * u - s, tip.dy + 10 * u, s, s);
  x.c.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..quadraticBezierTo(plate.center.dx - 4 * u, tip.dy + 2 * u, plate.center.dx, plate.top),
      Paint()
        ..color = x.pal.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = u * 0.4);
  // الصنّارة (الخطاف) فوق البطاقة.
  x.c.drawArc(Rect.fromCircle(center: Offset(plate.center.dx, plate.top - 1.2 * u), radius: 1.2 * u),
      0, math.pi, false,
      Paint()
        ..color = x.pal.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = u * 0.5);
  t.tube(_armPath(hand - Offset(bw * 0.1, -bw * 0.05), tip, bend: 0.06), u * 0.9, _kHatBrown);
  t.tube(_armPath(bean.shoulderR, hand, bend: 0.2), bean.armW, x.pal.charFill);
  _mitten(t, hand, bean.handR, x.pal.charFill);
  x.c.save();
  x.c.translate(plate.center.dx, plate.top);
  x.c.rotate(-0.06);
  x.codePlate(Rect.fromLTWH(-s / 2, 0, s, s), radius: 0.08);
  x.c.restore();
  // قطرات مي نازلة من الرمز.
  for (final (dx, dy) in [(0.15, 1.08), (0.5, 1.12), (0.8, 1.06)]) {
    final at = Offset(plate.left + s * dx, plate.top + s * dy);
    final r = u * 1.0;
    final drop = Path()
      ..moveTo(at.dx, at.dy - r * 1.8)
      ..quadraticBezierTo(at.dx + r * 1.1, at.dy, at.dx, at.dy + r)
      ..quadraticBezierTo(at.dx - r * 1.1, at.dy, at.dx, at.dy - r * 1.8)
      ..close();
    t.fill(drop, _kWater);
    t.stroke(drop, w: t.lw * 0.6);
  }
  final hand2 = Offset(box.left + bw * 0.02, box.top + bh * 0.66);
  t.tube(_armPath(bean.shoulderL, hand2, bend: -0.5), bean.armW, x.pal.charFill);
  _mitten(t, hand2, bean.handR * 0.9, x.pal.charFill);
}

/// ١٩) الرمز طاير ببالونات وحدا ماسكه بخيط.
void _charBalloons(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final s = story ? 46 * u : x.aspect > 1.2 ? 40 * u : 34 * u;
  final br = story ? 8 * u : 6.5 * u;
  final plate = Rect.fromLTWH(92 * u - s, cap.bottom + br * 2.6 + 2 * u, s, s);
  final t = _toon(x);
  final cols = [x.pal.accent == x.pal.ink ? const Color(0xFFFF6B4A) : x.pal.accent,
    x.pal.accent2, const Color(0xFF4CC9F0)];
  final balloons = [
    Offset(plate.left + s * 0.1, plate.top - br * 2.1),
    Offset(plate.center.dx, plate.top - br * 2.6),
    Offset(plate.right - s * 0.1, plate.top - br * 2.0),
  ];
  final str = Paint()
    ..color = x.pal.ink
    ..strokeWidth = u * 0.35
    ..style = PaintingStyle.stroke;
  for (final (i, bc) in balloons.indexed) {
    final anchor = Offset(plate.left + s * (0.2 + i * 0.3), plate.top);
    x.c.drawPath(
        Path()
          ..moveTo(bc.dx, bc.dy + br * 1.2)
          ..quadraticBezierTo(bc.dx + 1.5 * u, (bc.dy + anchor.dy) / 2, anchor.dx, anchor.dy),
        str);
  }
  for (final (i, bc) in balloons.indexed) {
    t.shape(Path()..addOval(Rect.fromCenter(center: bc, width: br * 1.8, height: br * 2.3)), cols[i]);
    t.dot(bc + Offset(-br * 0.35, -br * 0.45), br * 0.18, Colors.white.withValues(alpha: .8));
    final knot = Path()
      ..moveTo(bc.dx, bc.dy + br * 1.1)
      ..lineTo(bc.dx - br * 0.18, bc.dy + br * 1.35)
      ..lineTo(bc.dx + br * 0.18, bc.dy + br * 1.35)
      ..close();
    t.shape(knot, cols[i], w: t.lw * 0.6);
  }
  x.c.save();
  x.c.translate(plate.center.dx, plate.center.dy);
  x.c.rotate(0.05);
  x.codePlate(Rect.fromCenter(center: Offset.zero, width: s, height: s), radius: 0.08);
  x.c.restore();
  final bh = math.min(x.h - plate.bottom + s * 0.3, story ? 80 * u : 60 * u);
  final bw = bh * 0.62;
  final box = Rect.fromLTWH(6 * u, x.h - bh - 1 * u, bw, bh);
  _floorShadow(x, Offset(box.center.dx, box.bottom - 0.5 * u), bw * 0.9);
  final bean = _drawBean(t, box, x.pal.charFill, face: _Face.shock);
  final hand = Offset(box.right + bw * 0.08, box.top + bh * 0.15);
  x.c.drawPath(
      Path()
        ..moveTo(hand.dx, hand.dy)
        ..quadraticBezierTo((hand.dx + plate.left) / 2, plate.bottom + 10 * u,
            plate.left + s * 0.15, plate.bottom),
      str);
  t.tube(_armPath(bean.shoulderR, hand, bend: 0.1), bean.armW, x.pal.charFill);
  _mitten(t, hand, bean.handR, x.pal.charFill);
  final hand2 = Offset(box.left - bw * 0.05, box.top + bh * 0.3);
  t.tube(_armPath(bean.shoulderL, hand2, bend: -0.2), bean.armW, x.pal.charFill);
  _mitten(t, hand2, bean.handR, x.pal.charFill);
}

/// ٢٠) قطة نايمة فوق الرمز.
void _charSleepy(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final avail = x.h - cap.bottom - 4 * u;
  final s = math.min(story ? 62 * u : 54 * u, avail * 0.66);
  final plate = Rect.fromLTWH(50 * u - s / 2, x.h - 4 * u - s - (story ? 10 * u : 0), s, s);
  x.codePlate(plate, radius: 0.08);
  final t = _toon(x);
  final cw = s * 0.9;
  final ch = cw * 0.42;
  final body = Rect.fromLTWH(plate.center.dx - cw / 2, plate.top - ch * 0.92, cw, ch);
  // الذيل نازل على جنب البطاقة.
  final tail = Path()
    ..moveTo(body.right - cw * 0.08, body.bottom - ch * 0.3)
    ..cubicTo(body.right + cw * 0.12, body.bottom - ch * 0.2, body.right + cw * 0.12,
        body.bottom + ch * 0.6, body.right + cw * 0.02, body.bottom + ch * 0.9);
  t.tube(tail, cw * 0.06, _kCat);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(body, Radius.circular(ch * 0.5))), _kCat,
      w: t.lw * 1.1);
  for (final k in [0.45, 0.6, 0.75]) {
    t.stroke(Path()
      ..moveTo(body.left + cw * k, body.top + ch * 0.05)
      ..lineTo(body.left + cw * (k - 0.02), body.top + ch * 0.35), w: t.lw * 1.2, col: _kCatStripe);
  }
  // الراس.
  final hc = Offset(body.left + cw * 0.2, body.top + ch * 0.15);
  final hr = ch * 0.62;
  for (final s0 in [-1.0, 1.0]) {
    final ear = Path()
      ..moveTo(hc.dx + s0 * hr * 0.35, hc.dy - hr * 0.75)
      ..lineTo(hc.dx + s0 * hr * 0.85, hc.dy - hr * 1.25)
      ..lineTo(hc.dx + s0 * hr * 0.9, hc.dy - hr * 0.4)
      ..close();
    t.shape(ear, _kCat);
  }
  t.shape(Path()..addOval(Rect.fromCenter(center: hc, width: hr * 2.1, height: hr * 1.8)), _kCat,
      w: t.lw * 1.1);
  _cuteFace(t, hc + Offset(0, hr * 0.05), hr * 1.6, sleepy: true);
  // كفوف متدلية على الحافة.
  for (final k in [0.4, 0.62]) {
    t.shape(
        Path()
          ..addOval(Rect.fromCenter(
              center: Offset(body.left + cw * k, plate.top + 0.6 * u), width: cw * 0.12, height: cw * 0.08)),
        _kCat);
  }
  // Zzz
  for (final (i, sz) in [6.0, 4.5, 3.4].indexed) {
    x.text('Z', Rect.fromCenter(
            center: Offset(hc.dx - hr * 1.2 - i * 3 * u, hc.dy - hr * 1.4 - i * 4.5 * u),
            width: sz * u * 1.4, height: sz * u * 1.4),
        family: kDisplayFont, weight: FontWeight.w400, maxSize: sz * u, maxLines: 1, color: x.decoLine);
  }
}

/// ٢١) سلحفاة شايلة الرمز على ظهرها.
void _charTurtle(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final floor = x.h - (story ? 12 * u : 5 * u);
  final s = math.min(story ? 58 * u : 50 * u, (floor - cap.bottom) * 0.62);
  final plate = Rect.fromLTWH(46 * u - s / 2, floor - s - s * 0.32, s, s);
  _floorShadow(x, Offset(50 * u, floor), 84 * u);
  final t = _toon(x);
  // الإجرين.
  for (final k in [0.12, 0.38, 0.62, 0.88]) {
    final top = Offset(plate.left + s * k, plate.bottom + s * 0.08);
    t.tube(_armPath(top, Offset(top.dx + s * 0.02, floor - s * 0.03), bend: 0), s * 0.11, _kTurtle);
    t.shape(Path()..addOval(Rect.fromCenter(center: Offset(top.dx + s * 0.03, floor - s * 0.02),
        width: s * 0.17, height: s * 0.07)), _kTurtle);
  }
  // الذيل.
  t.shape(Path()
    ..moveTo(plate.left + s * 0.02, plate.bottom + s * 0.05)
    ..lineTo(plate.left - s * 0.1, plate.bottom + s * 0.12)
    ..lineTo(plate.left + s * 0.04, plate.bottom + s * 0.15)
    ..close(), _kTurtle);
  // الراس.
  final neck = Offset(plate.right - s * 0.04, plate.bottom - s * 0.02);
  final head = Offset(plate.right + s * 0.2, plate.bottom - s * 0.2);
  t.tube(_armPath(neck, head, bend: 0.1), s * 0.14, _kTurtle);
  t.shape(Path()..addOval(Rect.fromCenter(center: head, width: s * 0.32, height: s * 0.27)), _kTurtle,
      w: t.lw * 1.1);
  t.dot(head + Offset(s * 0.04, -s * 0.03), s * 0.025);
  t.dot(head + Offset(s * 0.05, -s * 0.04), s * 0.009, Colors.white);
  t.stroke(Path()
    ..moveTo(head.dx + s * 0.02, head.dy + s * 0.05)
    ..quadraticBezierTo(head.dx + s * 0.08, head.dy + s * 0.08, head.dx + s * 0.13, head.dy + s * 0.03),
      w: t.lw);
  t.fill(Path()..addOval(Rect.fromCenter(center: head + Offset(s * 0.0, s * 0.04),
      width: s * 0.06, height: s * 0.035)), _kBlush.withValues(alpha: .6));
  // الصدفة تحت البطاقة.
  final shell = RRect.fromRectAndRadius(
      Rect.fromLTWH(plate.left - s * 0.05, plate.top + s * 0.06, s * 1.1, s * 1.04),
      Radius.circular(s * 0.16));
  t.shape(Path()..addRRect(shell), _kTurtleDark);
  x.codePlate(plate, radius: 0.08, shadow: false);
  // غبرة ورا.
  for (final (dx, dy, r) in [(-0.18, 1.2, 0.05), (-0.26, 1.24, 0.035)]) {
    t.shape(Path()..addOval(Rect.fromCircle(center: Offset(plate.left + s * dx, plate.top + s * dy),
        radius: s * r)), Colors.white, w: t.lw * 0.6);
  }
}

/// ٢٢) قلب بيحضن الرمز.
void _charHeart(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final avail = x.h - cap.bottom - 3 * u;
  final hw = math.min(story ? 92 * u : 84 * u, avail * 1.05);
  final heart = Rect.fromLTWH(50 * u - hw / 2, x.h - 3 * u - hw * 0.95, hw, hw * 0.95);
  final t = _toon(x);
  final p = _heartShape(heart);
  t.shape(p, _kHeart, w: t.lw * 1.15);
  final face = Offset(heart.center.dx, heart.top + heart.height * 0.3);
  _cuteFace(t, face, hw * 0.36);
  final s = hw * 0.42;
  final plate = Rect.fromLTWH(heart.center.dx - s / 2, heart.top + heart.height * 0.44, s, s);
  x.codePlate(plate, radius: 0.08);
  // إيدين حاضنين البطاقة من الجنبين.
  for (final sd in [-1.0, 1.0]) {
    final sh = Offset(heart.center.dx + sd * hw * 0.38, heart.top + heart.height * 0.42);
    final hand = Offset(heart.center.dx + sd * s * 0.5, plate.center.dy + s * 0.05);
    t.tube(_armPath(sh, hand, bend: sd * 0.2), hw * 0.05, _kHeart);
    _mitten(t, hand, hw * 0.045, _kHeart);
  }
  for (final (dx, dy, r) in [(0.08, 0.12, 3.0), (0.92, 0.18, 2.4), (0.04, 0.55, 2.0)]) {
    drawHeart(x.c, Offset(heart.left + hw * dx, heart.top + hw * dy), r * u, _kHeart, x.pal.ink, x.lw * 0.6);
  }
}

/// ٢٣) بطريق بالثلج جنب الرمز.
void _charPenguin(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final rnd = math.Random(3);
  for (var i = 0; i < 30; i++) {
    final p = Offset(rnd.nextDouble() * x.w, cap.bottom + rnd.nextDouble() * (x.h - cap.bottom));
    final r = u * (0.4 + rnd.nextDouble() * 0.6);
    x.c.drawCircle(p, r, Paint()..color = Colors.white);
    x.c.drawCircle(p, r, Paint()
      ..color = x.pal.ink.withValues(alpha: .25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * 0.2);
  }
  final g = x.h - (story ? 16 * u : 9 * u);
  final t = _toon(x);
  final snow = Path()
    ..moveTo(-2 * u, g)
    ..quadraticBezierTo(25 * u, g - 4 * u, 50 * u, g)
    ..quadraticBezierTo(75 * u, g + 3 * u, x.w + 2 * u, g - 2 * u)
    ..lineTo(x.w + 2 * u, x.h + 2 * u)
    ..lineTo(-2 * u, x.h + 2 * u)
    ..close();
  t.shape(snow, Colors.white);
  final s = story ? 48 * u : x.aspect > 1.2 ? 44 * u : 38 * u;
  final plate = Rect.fromLTWH(94 * u - s, g - s - 1 * u, s, s);
  x.codePlate(plate, radius: 0.08);
  // البطريق.
  final ph = math.min(g - cap.bottom - 4 * u, story ? 76 * u : 58 * u);
  final pw = ph * 0.7;
  final box = Rect.fromLTWH(plate.left - pw - 2 * u, g - ph + 1 * u, pw, ph);
  final b = _Box(box);
  for (final xx in [0.36, 0.64]) {
    t.shape(b.oval(xx, 0.97, 0.24, 0.07), _kOrange);
  }
  final body = b.cubic([
    0.5, 0.02,
    0.84, 0.02, 0.92, 0.4, 0.92, 0.62,
    0.92, 0.86, 0.76, 0.97, 0.5, 0.97,
    0.24, 0.97, 0.08, 0.86, 0.08, 0.62,
    0.08, 0.4, 0.16, 0.02, 0.5, 0.02,
  ]);
  t.shape(body, const Color(0xFF2B2F36), w: t.lw * 1.15);
  t.fill(b.oval(0.5, 0.62, 0.62, 0.66), Colors.white);
  t.fill(b.oval(0.5, 0.25, 0.6, 0.3), Colors.white);
  for (final xx in [0.38, 0.62]) {
    t.dot(b.p(xx, 0.23), b.sx(0.04));
    t.dot(b.p(xx + 0.012, 0.215), b.sx(0.013), Colors.white);
  }
  t.shape(b.cubic([
    0.44, 0.29,
    0.46, 0.27, 0.54, 0.27, 0.56, 0.29,
    0.55, 0.32, 0.51, 0.35, 0.5, 0.35,
    0.49, 0.35, 0.45, 0.32, 0.44, 0.29,
  ]), _kOrange, w: t.lw * 0.8);
  for (final xx in [0.27, 0.73]) {
    t.fill(b.oval(xx, 0.31, 0.1, 0.035), _kBlush.withValues(alpha: .6));
  }
  // الشال.
  final scarfCol = x.pal.accent == x.pal.ink ? const Color(0xFFE63946) : x.pal.accent;
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(
      Rect.fromPoints(b.p(0.14, 0.38), b.p(0.86, 0.45)), Radius.circular(b.sx(0.04)))), scarfCol);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(
      Rect.fromPoints(b.p(0.62, 0.41), b.p(0.74, 0.62)), Radius.circular(b.sx(0.03)))), scarfCol);
  // جناح بيلوّح وجناح على الرمز.
  final w1 = Path()
    ..moveTo(b.p(0.12, 0.5).dx, b.p(0.12, 0.5).dy)
    ..quadraticBezierTo(b.p(-0.15, 0.3).dx, b.p(-0.15, 0.3).dy, b.p(-0.12, 0.18).dx, b.p(-0.12, 0.18).dy)
    ..quadraticBezierTo(b.p(0.05, 0.3).dx, b.p(0.05, 0.3).dy, b.p(0.16, 0.62).dx, b.p(0.16, 0.62).dy)
    ..close();
  t.shape(w1, const Color(0xFF2B2F36));
  final w2 = Path()
    ..moveTo(b.p(0.88, 0.5).dx, b.p(0.88, 0.5).dy)
    ..quadraticBezierTo(b.p(1.05, 0.55).dx, b.p(1.05, 0.55).dy, plate.left + 0.5 * u, b.p(0, 0.66).dy)
    ..quadraticBezierTo(b.p(1.0, 0.7).dx, b.p(1.0, 0.7).dy, b.p(0.86, 0.66).dx, b.p(0.86, 0.66).dy)
    ..close();
  t.shape(w2, const Color(0xFF2B2F36));
}

// ---------------------- الدفعة الرابعة ----------------------

const _kGold = Color(0xFFFFC94A);
const _kKraft = Color(0xFFF7D9A6);
const _kKraftDark = Color(0xFFE2B677);
const _kBoard = Color(0xFF2F5D4E);
const _kPot = Color(0xFFD9774B);
const _kCoffee = Color(0xFF6B4226);

/// لون مميّز للأشياء (إذا اللون الأساسي غامق زي الحبر بنستعمل برتقالي).
Color _pop(_Ctx x) => x.pal.accent.computeLuminance() < 0.06 ? _kOrange : x.pal.accent;

Path _line(Offset a, Offset b) => Path()
  ..moveTo(a.dx, a.dy)
  ..lineTo(b.dx, b.dy);

/// ٢٤) كاسة قهوة بوجه، والرمز ملصق عليها.
void _charCoffee(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final floor = x.h - (story ? 12 * u : 5 * u);
  final avail = floor - cap.bottom - (story ? 26 * u : 20 * u);
  final ch = math.min(avail, story ? 96 * u : 80 * u);
  final cw = math.min(ch * 0.8, 62 * u);
  final cx = 48 * u;
  final top = floor - ch;
  final t = _toon(x);
  // الصحن.
  t.shape(Path()..addOval(Rect.fromCenter(center: Offset(cx, floor), width: cw * 1.5, height: cw * 0.2)),
      Colors.white);
  // الإيد (المقبض) يمين.
  final handle = Path()
    ..addOval(Rect.fromLTWH(cx + cw * 0.36, top + ch * 0.22, cw * 0.34, ch * 0.38));
  t.stroke(handle, w: cw * 0.09 + t.lw * 2);
  t.stroke(handle, w: cw * 0.09, col: Colors.white);
  // الجسم.
  final cup = _pop(x);
  final body = Path()
    ..moveTo(cx - cw / 2, top)
    ..lineTo(cx + cw / 2, top)
    ..lineTo(cx + cw * 0.4, floor - ch * 0.06)
    ..quadraticBezierTo(cx + cw * 0.38, floor - ch * 0.01, cx + cw * 0.3, floor - ch * 0.01)
    ..lineTo(cx - cw * 0.3, floor - ch * 0.01)
    ..quadraticBezierTo(cx - cw * 0.38, floor - ch * 0.01, cx - cw * 0.4, floor - ch * 0.06)
    ..close();
  t.shape(body, cup, w: t.lw * 1.15);
  // الحافة والقهوة.
  final rim = Rect.fromCenter(center: Offset(cx, top), width: cw * 1.04, height: cw * 0.2);
  t.shape(Path()..addOval(rim), Colors.white);
  t.fill(Path()..addOval(rim.deflate(cw * 0.05)), _kCoffee);
  // البخار.
  for (final k in [-0.22, 0.0, 0.22]) {
    final sx = cx + cw * k;
    final p = Path()
      ..moveTo(sx, top - cw * 0.13)
      ..cubicTo(sx - 3 * u, top - cw * 0.2, sx + 3 * u, top - cw * 0.25, sx, top - cw * 0.34);
    t.stroke(p, w: t.lw * 1.1, col: x.pal.text.withValues(alpha: .45));
  }
  // الوجه.
  _cuteFace(t, Offset(cx, top + ch * 0.17), cw * 0.62);
  // الملصق = الرمز.
  final s = math.min(cw * 0.64, ch * 0.64);
  final plate = Rect.fromLTWH(cx - s / 2, top + ch * 0.29, s, s);
  x.codePlate(plate, radius: 0.06, shadow: false);
  // إيد بتلوّح.
  final sh = Offset(cx - cw * 0.47, top + ch * 0.3);
  final hand = Offset(cx - cw * 0.66, top + ch * 0.06);
  t.tube(_armPath(sh, hand, bend: -0.25), cw * 0.07, cup);
  _mitten(t, hand, cw * 0.075, cup);
  x.sparkles([Offset(cx + cw * 0.62, top - 2 * u), Offset(cx - cw * 0.8, floor - 10 * u)], 2.4 * u);
}

/// ٢٥) صورة بولارويد للذكرى، الرمز هو الصورة.
void _charPolaroid(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final floor = x.h - (story ? 10 * u : 4 * u);
  final t = _toon(x);
  // الحبة يسار تحت.
  final bh = math.min(story ? 60 * u : 54 * u, (floor - cap.bottom) * 0.7);
  final bw = bh * 0.62;
  final box = Rect.fromLTWH(4 * u, floor - bh, bw, bh);
  _floorShadow(x, Offset(box.center.dx, box.bottom - 0.5 * u), bw * 0.9);
  final bean = _drawBean(t, box, x.pal.charFill, face: _Face.grin);
  // الصورة.
  final pw = math.min(story ? 56 * u : 58 * u, (floor - cap.bottom - 6 * u) / 1.22);
  final ph = pw * 1.22;
  final pc = Offset(math.min(96 * u - pw / 2, box.right + pw / 2 + 1 * u),
      story ? cap.bottom + (floor - cap.bottom) * 0.42 : (cap.bottom + floor) / 2 - 2 * u);
  const ang = 0.07;
  // إيد ماسكة طرف الصورة.
  final grip = Offset(pc.dx - pw * 0.5 + pw * 0.04, pc.dy + ph * 0.38);
  t.tube(_armPath(bean.shoulderR, grip, bend: 0.1), bean.armW, x.pal.charFill);
  final up = Offset(box.left + bw * 0.02, box.top - bh * 0.02);
  t.tube(_armPath(bean.shoulderL, up, bend: -0.2), bean.armW, x.pal.charFill);
  _peaceHand(t, up, bean.handR, x.pal.charFill, tilt: -0.2);
  x.c.save();
  x.c.translate(pc.dx, pc.dy);
  x.c.rotate(ang);
  final frame = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: pw, height: ph), Radius.circular(pw * 0.025));
  x.c.drawRRect(frame.shift(Offset(pw * 0.03, pw * 0.035)), Paint()..color = x.pal.ink);
  x.c.drawRRect(frame, Paint()..color = Colors.white);
  x.c.drawRRect(frame, Paint()
    ..color = x.pal.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = x.lw);
  final photo = Rect.fromLTWH(-pw / 2 + pw * 0.07, -ph / 2 + pw * 0.07, pw * 0.86, pw * 0.86);
  x.c.drawRect(photo, Paint()
    ..color = x.pal.ink.withValues(alpha: .25)
    ..style = PaintingStyle.stroke
    ..strokeWidth = x.lw * 0.5);
  x.code(photo);
  final ar = hasArabic(x.o.caption) || x.o.caption.trim().isEmpty;
  x.text(ar ? 'ذكرى حلوة' : 'good times',
      Rect.fromLTWH(-pw / 2 + pw * 0.08, photo.bottom + pw * 0.025, pw * 0.84, ph / 2 - photo.bottom - pw * 0.03),
      maxSize: pw * 0.09, maxLines: 1, color: x.pal.ink, family: kHandFont);
  // شريط لاصق فوق.
  x.c.drawRect(
      Rect.fromCenter(center: Offset(0, -ph / 2), width: pw * 0.3, height: pw * 0.08),
      Paint()..color = _pop(x).withValues(alpha: .7));
  x.c.restore();
  _mitten(t, grip, bean.handR, x.pal.charFill);
  x.sparkles([Offset(pc.dx + pw * 0.48, pc.dy - ph * 0.5), Offset(box.right + 2 * u, box.top - 4 * u)],
      2.6 * u);
}

/// ٢٦) مكتوب طالع من ظرف، والرمز على الورقة.
void _charEnvelope(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final floor = x.h - (story ? 12 * u : 4 * u);
  final ew = story ? 86 * u : 80 * u;
  final eh = ew * 0.56;
  final cx = 50 * u;
  final e = Rect.fromLTWH(cx - ew / 2, floor - eh, ew, eh);
  final pocketY = e.top + eh * 0.25;
  final s = math.min(story ? 58 * u : 48 * u, pocketY - cap.bottom - 10 * u);
  final lw = s / 0.8;
  final m = (lw - s) / 2;
  final letter = Rect.fromLTRB(cx - lw / 2, pocketY - 1.5 * u - s - m, cx + lw / 2, e.top + eh * 0.85);
  final t = _toon(x);
  _floorShadow(x, Offset(cx, floor), ew * 1.05);
  // الغطا المفتوح ورا.
  t.shape(Path()
    ..moveTo(e.left, e.top)
    ..lineTo(cx, e.top - eh * 0.5)
    ..lineTo(e.right, e.top)
    ..close(), _kKraftDark);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(e, Radius.circular(ew * 0.03))), _kKraftDark);
  // الورقة.
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(letter, Radius.circular(lw * 0.03))), Colors.white);
  final plate = Rect.fromLTWH(cx - s / 2, letter.top + m, s, s);
  x.code(plate);
  // أسطر تحت الرمز.
  for (var i = 0; i < 2; i++) {
    final y = plate.bottom + 2 * u + i * 2.5 * u;
    if (y > pocketY) break;
    t.stroke(_line(Offset(letter.left + m, y), Offset(letter.right - m - i * 8 * u, y)),
        w: t.lw * 0.6, col: x.pal.ink.withValues(alpha: .3));
  }
  // جيبة الظرف قدام.
  final pocket = Path()
    ..moveTo(e.left, pocketY)
    ..lineTo(cx, e.top + eh * 0.62)
    ..lineTo(e.right, pocketY)
    ..lineTo(e.right, e.bottom - ew * 0.03)
    ..quadraticBezierTo(e.right, e.bottom, e.right - ew * 0.03, e.bottom)
    ..lineTo(e.left + ew * 0.03, e.bottom)
    ..quadraticBezierTo(e.left, e.bottom, e.left, e.bottom - ew * 0.03)
    ..close();
  t.shape(pocket, _kKraft, w: t.lw * 1.1);
  _cuteFace(t, Offset(cx, e.top + eh * 0.76), ew * 0.32);
  // إيدين ماسكين الورقة من الجنب.
  for (final sd in [-1.0, 1.0]) {
    final sh = Offset(cx + sd * ew * 0.47, e.top + eh * 0.45);
    final hand = Offset(cx + sd * (lw / 2 + 0.3 * u), plate.center.dy + s * 0.15);
    t.tube(_armPath(sh, hand, bend: sd * 0.25), ew * 0.045, _kKraft);
    _mitten(t, hand, ew * 0.04, _kKraft);
  }
  // قلوب طايرة.
  for (final (dx, dy, r) in [(-0.46, -0.2, 2.6), (0.47, -0.32, 2.0), (0.4, -0.05, 1.6)]) {
    drawHeart(x.c, Offset(cx + ew * dx, e.top + eh * dy), r * u, _kHeart, x.pal.ink, x.lw * 0.6);
  }
}

/// ٢٧) صندوق كنز مبسوط، والرمز طالع منه بلمعة.
void _charTreasure(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final floor = x.h - (story ? 14 * u : 5 * u);
  final cw = story ? 84 * u : 78 * u;
  final ch = cw * 0.44;
  final cx = 50 * u;
  final body = Rect.fromLTWH(cx - cw / 2, floor - ch, cw, ch);
  final s = math.min(story ? 58 * u : 48 * u, body.top - cap.bottom - 6 * u);
  final plate = Rect.fromLTWH(cx - s / 2, body.top - s - 1.2 * u, s, s);
  final t = _toon(x);
  _floorShadow(x, Offset(cx, floor), cw * 1.15);
  // الغطا المفتوح ورا.
  final lid = Rect.fromLTWH(body.left - cw * 0.02, body.top - ch * 0.62, cw * 1.04, ch * 0.7);
  t.shape(Path()..addRRect(RRect.fromRectAndCorners(lid,
      topLeft: Radius.circular(cw * 0.22), topRight: Radius.circular(cw * 0.22),
      bottomLeft: Radius.circular(cw * 0.02), bottomRight: Radius.circular(cw * 0.02))), _kWallet);
  for (final k in [0.14, 0.86]) {
    t.shape(Path()..addRect(Rect.fromLTWH(lid.left + lid.width * k - cw * 0.03, lid.top + ch * 0.06,
        cw * 0.06, lid.height - ch * 0.06)), _kGold, w: t.lw * 0.7);
  }
  // لمعة.
  final glow = plate.center;
  for (var i = 0; i < 14; i++) {
    final a = i * math.pi / 7 + 0.1;
    final r = s * 0.95;
    final ray = Path()
      ..moveTo(glow.dx, glow.dy)
      ..lineTo(glow.dx + math.cos(a - 0.09) * r, glow.dy + math.sin(a - 0.09) * r)
      ..lineTo(glow.dx + math.cos(a + 0.09) * r, glow.dy + math.sin(a + 0.09) * r)
      ..close();
    x.c.drawPath(ray, Paint()..color = _kGold.withValues(alpha: .4));
  }
  x.codePlate(plate, radius: 0.06);
  // الجسم.
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(body, Radius.circular(cw * 0.04))), _kWood,
      w: t.lw * 1.15);
  for (final k in [0.14, 0.86]) {
    t.shape(Path()..addRect(Rect.fromLTWH(body.left + cw * k - cw * 0.03, body.top, cw * 0.06, ch)),
        _kGold, w: t.lw * 0.7);
  }
  t.shape(Path()..addRect(Rect.fromLTWH(body.left, body.top, cw, ch * 0.14)), _kGold, w: t.lw * 0.7);
  // القفل.
  final lock = Rect.fromCenter(center: Offset(cx, body.top + ch * 0.2), width: cw * 0.1, height: ch * 0.24);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(lock, Radius.circular(cw * 0.02))), _kGold);
  t.dot(lock.center + Offset(0, ch * 0.02), cw * 0.012);
  // الوجه.
  final fy = body.top + ch * 0.55;
  for (final sd in [-1.0, 1.0]) {
    final ec = Offset(cx + sd * cw * 0.17, fy);
    t.dot(ec, cw * 0.028);
    t.dot(ec + Offset(cw * 0.008, -cw * 0.01), cw * 0.009, Colors.white);
    t.fill(Path()..addOval(Rect.fromCenter(center: ec + Offset(sd * cw * 0.05, cw * 0.05),
        width: cw * 0.07, height: cw * 0.03)), _kBlush.withValues(alpha: .6));
  }
  final mouth = Path()
    ..moveTo(cx - cw * 0.1, fy + ch * 0.06)
    ..quadraticBezierTo(cx, fy + ch * 0.32, cx + cw * 0.1, fy + ch * 0.06)
    ..close();
  t.shape(mouth, x.pal.ink, w: t.lw * 0.8);
  t.fill(Path()..addOval(Rect.fromCenter(center: Offset(cx, fy + ch * 0.2), width: cw * 0.08, height: ch * 0.08)),
      _kTongue);
  // عملات.
  final coins = [
    (body.left - cw * 0.04, floor - 1.6 * u, 3.4),
    (body.left + cw * 0.06, floor - 0.8 * u, 2.8),
    (body.right + cw * 0.03, floor - 1.4 * u, 3.0),
    (body.left + cw * 0.1, body.top - 1.8 * u, 2.6),
    (body.right - cw * 0.1, body.top - 1.8 * u, 2.6),
    (body.right - cw * 0.2, body.top - 1.2 * u, 2.2),
  ];
  for (final (px, py, r) in coins) {
    final o = Offset(px, py);
    t.shape(Path()..addOval(Rect.fromCenter(center: o, width: r * 2 * u, height: r * 1.7 * u)), _kGold,
        w: t.lw * 0.7);
    t.stroke(Path()..addOval(Rect.fromCenter(center: o, width: r * 1.1 * u, height: r * 0.9 * u)),
        w: t.lw * 0.4, col: _kWallet.withValues(alpha: .6));
  }
  x.sparkles([plate.topLeft + Offset(-3 * u, -1 * u), plate.topRight + Offset(3 * u, 4 * u)], 2.6 * u);
}

/// ٢٨) صاروخ طالع، والرمز على جسمه.
void _charRocket(_Ctx x) {
  final u = x.u;
  final story = x.aspect > 1.6;
  final rnd = math.Random(11);
  for (var i = 0; i < 28; i++) {
    final p = Offset(rnd.nextDouble() * x.w, rnd.nextDouble() * x.h * 0.85);
    drawStar(x.c, p, u * (0.6 + rnd.nextDouble() * 0.9), x.pal.accent2.withValues(alpha: .7),
        Colors.transparent, 0, sparkle: true);
  }
  double top;
  double cx;
  if (story) {
    top = _topCaption(x).bottom + 6 * u;
    cx = 50 * u;
  } else {
    final tr = x.text(x.o.caption, Rect.fromLTWH(5 * u, 5 * u, 34 * u, x.h * 0.55),
        maxSize: 7.5 * u, maxLines: 6, height: 1.35);
    x.underline(tr);
    top = 7 * u;
    cx = 62 * u;
  }
  final bottom = x.h - 2 * u;
  final rw = math.min(story ? 52 * u : 44 * u, (bottom - top) / 2.3);
  final s = rw * 0.8;
  final noseH = rw * 0.66;
  final bodyTop = top + noseH;
  final bodyBot = bodyTop + rw;
  final t = _toon(x);
  final pop = _pop(x);
  // النار.
  final fl = Path()
    ..moveTo(cx - rw * 0.3, bodyBot)
    ..quadraticBezierTo(cx - rw * 0.25, bodyBot + rw * 0.3, cx, bodyBot + rw * 0.55)
    ..quadraticBezierTo(cx + rw * 0.25, bodyBot + rw * 0.3, cx + rw * 0.3, bodyBot)
    ..close();
  t.shape(fl, _kOrange);
  t.fill(Path()
    ..moveTo(cx - rw * 0.15, bodyBot)
    ..quadraticBezierTo(cx - rw * 0.12, bodyBot + rw * 0.18, cx, bodyBot + rw * 0.32)
    ..quadraticBezierTo(cx + rw * 0.12, bodyBot + rw * 0.18, cx + rw * 0.15, bodyBot)
    ..close(), _kGlove);
  // الجنحان.
  for (final sd in [-1.0, 1.0]) {
    final fin = Path()
      ..moveTo(cx + sd * rw * 0.45, bodyBot - rw * 0.5)
      ..quadraticBezierTo(cx + sd * rw * 0.85, bodyBot - rw * 0.25, cx + sd * rw * 0.85, bodyBot + rw * 0.18)
      ..lineTo(cx + sd * rw * 0.45, bodyBot)
      ..close();
    t.shape(fin, pop);
  }
  // الجسم.
  final body = Path()
    ..moveTo(cx - rw / 2, bodyTop)
    ..lineTo(cx + rw / 2, bodyTop)
    ..lineTo(cx + rw * 0.46, bodyBot)
    ..lineTo(cx - rw * 0.46, bodyBot)
    ..close();
  t.shape(body, _kRobot, w: t.lw * 1.15);
  // الراس المدبب.
  final nose = Path()
    ..moveTo(cx - rw / 2, bodyTop)
    ..cubicTo(cx - rw * 0.5, bodyTop - noseH * 0.55, cx - rw * 0.2, bodyTop - noseH * 0.9, cx, top)
    ..cubicTo(cx + rw * 0.2, bodyTop - noseH * 0.9, cx + rw * 0.5, bodyTop - noseH * 0.55, cx + rw / 2, bodyTop)
    ..close();
  t.shape(nose, pop, w: t.lw * 1.15);
  // الشباك والوجه.
  final pc = Offset(cx, bodyTop - noseH * 0.36);
  final pr = rw * 0.2;
  t.shape(Path()..addOval(Rect.fromCircle(center: pc, radius: pr)), _kRobotDark);
  t.shape(Path()..addOval(Rect.fromCircle(center: pc, radius: pr * 0.78)), x.pal.charFill);
  _cuteFace(t, pc + Offset(0, -pr * 0.12), pr * 1.4);
  final plate = Rect.fromLTWH(cx - s / 2, bodyTop + (rw - s) / 2, s, s);
  x.codePlate(plate, radius: 0.05, shadow: false);
  // دخان.
  for (final (dx, dy, r) in [(-0.45, 0.42, 0.16), (0.42, 0.46, 0.14), (-0.2, 0.6, 0.11), (0.22, 0.62, 0.12)]) {
    final o = Offset(cx + rw * dx, bodyBot + rw * dy);
    if (o.dy + rw * r > x.h + 2 * u) continue;
    t.shape(Path()..addOval(Rect.fromCircle(center: o, radius: rw * r)), Colors.white, w: t.lw * 0.7);
  }
}

/// ٢٩) أستاذ بطاقية تخرّج بيأشر على الرمز عاللوح.
void _charTeacher(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final floor = x.h - (story ? 10 * u : 3 * u);
  final t = _toon(x);
  // اللوح.
  final bTop = cap.bottom + 3 * u;
  final bBot = story ? floor - 36 * u : floor - 16 * u;
  final board = Rect.fromLTRB(26 * u, bTop, 96 * u, bBot);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(board.inflate(1.6 * u), Radius.circular(1.6 * u))), _kWood);
  t.shape(Path()..addRect(board), _kBoard, w: t.lw * 0.7);
  final s = math.min(board.height * 0.78, board.width * 0.64);
  final plate = Rect.fromLTWH(board.right - s - 4 * u, board.center.dy - s / 2, s, s);
  x.codePlate(plate, radius: 0.03, shadow: false);
  // دبوس.
  t.shape(Path()..addOval(Rect.fromCircle(center: Offset(plate.center.dx, plate.top + 0.2 * u), radius: 1.3 * u)),
      const Color(0xFFE63946), w: t.lw * 0.6);
  // خربشات طبشورة.
  final chalk = Colors.white.withValues(alpha: .85);
  final ar = hasArabic(x.o.caption) || x.o.caption.trim().isEmpty;
  final left = Rect.fromLTRB(board.left + 2 * u, board.top + 2 * u, plate.left - 2 * u, board.bottom - 2 * u);
  x.text(ar ? 'أ ب ت' : 'A B C', Rect.fromLTWH(left.left, left.top, left.width, 9 * u),
      maxSize: 5.5 * u, maxLines: 1, color: chalk, family: kHandFont);
  drawStar(x.c, Offset(left.center.dx, left.top + 14 * u), 2.4 * u, Colors.transparent, chalk, x.lw * 0.7);
  // سهم طبشورة للرمز.
  x.arrow(Offset(left.center.dx, left.top + 19 * u), Offset(plate.left - 1 * u, plate.center.dy - 6 * u),
      color: chalk, bend: 0.6);
  // الأستاذ.
  final bh = math.min(story ? 72 * u : 56 * u, (floor - board.top) * 0.85);
  final bw = bh * 0.62;
  final box = Rect.fromLTWH(3 * u, floor - bh, bw, bh);
  _floorShadow(x, Offset(box.center.dx, box.bottom - 0.5 * u), bw * 0.9);
  final bean = _drawBean(t, box, x.pal.charFill, face: _Face.grin);
  final b = bean.b;
  // طاقية التخرج.
  t.shape(Path()..addRect(Rect.fromPoints(b.p(0.27, -0.02), b.p(0.73, 0.085))), const Color(0xFF2B2F36));
  final mortar = Path()
    ..moveTo(b.p(0.5, -0.12).dx, b.p(0.5, -0.12).dy)
    ..lineTo(b.p(1.02, -0.03).dx, b.p(1.02, -0.03).dy)
    ..lineTo(b.p(0.5, 0.06).dx, b.p(0.5, 0.06).dy)
    ..lineTo(b.p(-0.02, -0.03).dx, b.p(-0.02, -0.03).dy)
    ..close();
  t.shape(mortar, const Color(0xFF2B2F36));
  t.stroke(Path()
    ..moveTo(b.p(0.5, -0.03).dx, b.p(0.5, -0.03).dy)
    ..lineTo(b.p(0.96, -0.01).dx, b.p(0.96, -0.01).dy)
    ..lineTo(b.p(0.97, 0.12).dx, b.p(0.97, 0.12).dy), w: t.lw * 0.8, col: _kGold);
  t.dot(b.p(0.97, 0.13), b.sx(0.035), _kGold);
  // العصاية.
  final hand = Offset(box.right + bw * 0.12, box.top + bh * 0.42);
  final tip = Offset(plate.left - 0.6 * u, plate.center.dy + s * 0.12);
  t.tube(_line(hand, tip), u * 0.9, _kWood);
  t.tube(_armPath(bean.shoulderR, hand, bend: 0.15), bean.armW, x.pal.charFill);
  _mitten(t, hand, bean.handR, x.pal.charFill);
  final hand2 = Offset(box.left + bw * 0.16, box.top + bh * 0.72);
  t.tube(_armPath(bean.shoulderL, hand2, bend: -0.1), bean.armW, x.pal.charFill);
  _mitten(t, hand2, bean.handR, x.pal.charFill);
}

/// ٣٠) صبّارة بوجه جنب يافطة الرمز.
void _charCactus(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final floor = x.h - (story ? 12 * u : 4 * u);
  final t = _toon(x);
  _floorShadow(x, Offset(50 * u, floor), 90 * u);
  // اليافطة.
  final s = math.min(story ? 50 * u : 42 * u, (floor - cap.bottom) * 0.5);
  final plate = Rect.fromLTWH(96 * u - s, cap.bottom + (story ? 10 * u : 4 * u), s, s);
  t.tube(_line(Offset(plate.center.dx, plate.bottom), Offset(plate.center.dx, floor)), u * 1.6, _kWood);
  for (final k in [-1.0, 0.0, 1.0]) {
    t.stroke(_line(Offset(plate.center.dx + k * 1.6 * u, floor), Offset(plate.center.dx + k * 2.6 * u, floor - 3 * u)),
        w: t.lw * 0.8, col: _kTurtleDark);
  }
  x.codePlate(plate, radius: 0.06);
  // الأصيص.
  final cx = story ? 32 * u : 30 * u;
  final pw = story ? 34 * u : 30 * u;
  final potH = pw * 0.62;
  final potTop = floor - potH;
  // الصبّارة.
  final cTop = math.max(cap.bottom + 8 * u, potTop - (story ? 78 * u : 56 * u));
  final cw = pw * 0.62;
  final body = RRect.fromRectAndRadius(
      Rect.fromLTRB(cx - cw / 2, cTop, cx + cw / 2, potTop + 2 * u), Radius.circular(cw / 2));
  // الإيدين.
  final ah = potTop - cTop;
  final armW = cw * 0.42;
  final la = Path()
    ..moveTo(cx - cw * 0.3, cTop + ah * 0.6)
    ..lineTo(cx - cw * 0.95, cTop + ah * 0.6)
    ..lineTo(cx - cw * 0.95, cTop + ah * 0.32);
  t.tube(la, armW, _kTurtle);
  final ra = Path()
    ..moveTo(cx + cw * 0.3, cTop + ah * 0.48)
    ..lineTo(cx + cw * 0.95, cTop + ah * 0.48)
    ..lineTo(cx + cw * 0.95, cTop + ah * 0.26);
  t.tube(ra, armW, _kTurtle);
  t.shape(Path()..addRRect(body), _kTurtle, w: t.lw * 1.15);
  // خطوط وشوك.
  for (final k in [-0.22, 0.22]) {
    t.stroke(_line(Offset(cx + cw * k, cTop + cw * 0.5), Offset(cx + cw * k, potTop)),
        w: t.lw * 0.6, col: _kTurtleDark);
  }
  final rnd = math.Random(5);
  for (var i = 0; i < 9; i++) {
    final p = Offset(cx + (rnd.nextDouble() - 0.5) * cw * 0.8, cTop + cw * 0.9 + rnd.nextDouble() * (ah - cw));
    t.stroke(_line(p, p + Offset(-0.8 * u, -0.8 * u)), w: t.lw * 0.5);
    t.stroke(_line(p, p + Offset(0.8 * u, -0.8 * u)), w: t.lw * 0.5);
  }
  _cuteFace(t, Offset(cx, cTop + cw * 0.62), cw * 0.95);
  // وردة.
  final fc = Offset(cx + cw * 0.15, cTop + 0.6 * u);
  for (var i = 0; i < 5; i++) {
    final a = i * 2 * math.pi / 5;
    t.shape(Path()..addOval(Rect.fromCircle(center: fc + Offset(math.cos(a), math.sin(a)) * 1.8 * u, radius: 1.5 * u)),
        _kHeart, w: t.lw * 0.6);
  }
  t.shape(Path()..addOval(Rect.fromCircle(center: fc, radius: 1.2 * u)), _kGold, w: t.lw * 0.6);
  // الأصيص قدام.
  final pot = Path()
    ..moveTo(cx - pw / 2, potTop)
    ..lineTo(cx + pw / 2, potTop)
    ..lineTo(cx + pw * 0.38, floor)
    ..lineTo(cx - pw * 0.38, floor)
    ..close();
  t.shape(pot, _kPot, w: t.lw * 1.1);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(
      Rect.fromLTRB(cx - pw * 0.56, potTop - potH * 0.08, cx + pw * 0.56, potTop + potH * 0.2),
      Radius.circular(pw * 0.04))), _kPot, w: t.lw * 1.1);
  drawHeart(x.c, Offset(cx, potTop + potH * 0.58), 2.6 * u, Colors.white, x.pal.ink, x.lw * 0.6);
  // سهم من الصبارة لليافطة.
  x.arrow(Offset(cx + cw * 1.2, cTop + ah * 0.1), Offset(plate.left - 2 * u, plate.center.dy), bend: -0.8);
}

/// ٣١) كلب قاعد جايب الرمز.
void _charDog(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final floor = x.h - (story ? 12 * u : 4 * u);
  final avail = floor - cap.bottom - 4 * u;
  final s = math.min(story ? 58 * u : 50 * u, avail * 0.56);
  final cx = 50 * u;
  final plate = Rect.fromLTWH(cx - s / 2, floor - s - 1 * u, s, s);
  final t = _toon(x);
  const fur = Color(0xFFF2E2C9);
  const spot = Color(0xFFB98552);
  _floorShadow(x, Offset(cx, floor), s * 1.8);
  // الذيل.
  final tail = Path()
    ..moveTo(cx + s * 0.5, floor - s * 0.35)
    ..quadraticBezierTo(cx + s * 0.95, floor - s * 0.4, cx + s * 0.9, floor - s * 0.85);
  t.tube(tail, s * 0.1, fur);
  for (final k in [0.0, 1.0]) {
    t.stroke(Path()
      ..addArc(Rect.fromCircle(center: Offset(cx + s * 0.9, floor - s * 0.85), radius: s * (0.16 + k * 0.08)),
          -1.2, 1.0), w: t.lw * 0.7, col: x.pal.text.withValues(alpha: .45));
  }
  // الجسم.
  final body = Rect.fromCenter(center: Offset(cx, plate.top + s * 0.25), width: s * 1.15, height: s * 1.0);
  t.shape(Path()..addOval(body), fur, w: t.lw * 1.15);
  // الإجرين الورا.
  for (final sd in [-1.0, 1.0]) {
    t.shape(Path()..addOval(Rect.fromCenter(center: Offset(cx + sd * s * 0.52, floor - s * 0.06),
        width: s * 0.34, height: s * 0.16)), fur);
  }
  x.codePlate(plate, radius: 0.07);
  // الكفوف على طرف الرمز.
  for (final sd in [-1.0, 1.0]) {
    final paw = Offset(cx + sd * s * 0.28, plate.top + s * 0.005);
    t.shape(Path()..addOval(Rect.fromCenter(center: paw, width: s * 0.2, height: s * 0.11)), fur);
    for (final k in [-0.04, 0.0, 0.04]) {
      t.stroke(_line(paw + Offset(s * k, -s * 0.005), paw + Offset(s * k, s * 0.035)), w: t.lw * 0.5);
    }
  }
  // الراس.
  final hc = Offset(cx, plate.top - s * 0.34);
  final hw = s * 0.82;
  final hh = s * 0.64;
  for (final sd in [-1.0, 1.0]) {
    final ear = Path()
      ..moveTo(hc.dx + sd * hw * 0.3, hc.dy - hh * 0.42)
      ..quadraticBezierTo(hc.dx + sd * hw * 0.78, hc.dy - hh * 0.5, hc.dx + sd * hw * 0.66, hc.dy + hh * 0.3)
      ..quadraticBezierTo(hc.dx + sd * hw * 0.52, hc.dy + hh * 0.36, hc.dx + sd * hw * 0.4, hc.dy - hh * 0.05)
      ..close();
    t.shape(ear, spot);
  }
  final head = Path()..addOval(Rect.fromCenter(center: hc, width: hw, height: hh));
  t.shape(head, fur, w: t.lw * 1.15);
  t.fill(Path()..addOval(Rect.fromCenter(center: hc + Offset(-hw * 0.2, -hh * 0.1), width: hw * 0.26, height: hh * 0.3)),
      spot.withValues(alpha: .55));
  // البوز.
  final mz = hc + Offset(0, hh * 0.2);
  t.shape(Path()..addOval(Rect.fromCenter(center: mz, width: hw * 0.42, height: hh * 0.34)), Colors.white,
      w: t.lw * 0.8);
  // اللسان.
  final tg = Path()
    ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(mz.dx - hw * 0.05, mz.dy + hh * 0.05, hw * 0.1, hh * 0.22), Radius.circular(hw * 0.05)));
  t.shape(tg, _kTongue, w: t.lw * 0.7);
  t.shape(Path()..addOval(Rect.fromCenter(center: mz + Offset(0, -hh * 0.06), width: hw * 0.13, height: hh * 0.09)),
      x.pal.ink, w: t.lw * 0.5);
  t.stroke(Path()
    ..moveTo(mz.dx - hw * 0.1, mz.dy + hh * 0.04)
    ..quadraticBezierTo(mz.dx, mz.dy + hh * 0.12, mz.dx + hw * 0.1, mz.dy + hh * 0.04), w: t.lw * 0.8);
  for (final sd in [-1.0, 1.0]) {
    final e = hc + Offset(sd * hw * 0.2, -hh * 0.12);
    t.dot(e, hw * 0.045);
    t.dot(e + Offset(hw * 0.015, -hw * 0.015), hw * 0.015, Colors.white);
    t.fill(Path()..addOval(Rect.fromCenter(center: e + Offset(sd * hw * 0.08, hh * 0.2),
        width: hw * 0.12, height: hh * 0.06)), _kBlush.withValues(alpha: .6));
  }
  // طوق.
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(
      Rect.fromCenter(center: hc + Offset(0, hh * 0.5), width: hw * 0.6, height: hh * 0.12),
      Radius.circular(hh * 0.06))), _pop(x), w: t.lw * 0.8);
  x.sparkles([Offset(cx - s * 0.75, plate.top - s * 0.55), Offset(cx + s * 0.75, plate.top - s * 0.6)], 2.4 * u);
}
