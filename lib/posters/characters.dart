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

  _beanFace(t, b, face);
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
