import 'dart:math' as math;

import 'package:flutter/material.dart';

/// شخصيات رَمز المرسومة بالكود (كلها أصلية، بخط رفيع أسود وعيون نقط).
enum Doodle { blob, cat, owl, bunny, robot, frog, bear, cloud, ghost }

/// وضعية الشخصية.
enum DoodlePose {
  /// إيدين مرتاحين لتحت.
  happy,

  /// علامة السلام بإيد مرفوعة.
  peace,

  /// يأشّر على نقطة ([pointAt]).
  point,

  /// يغطي عيونه (وعين وحدة بتبصبص).
  coverEyes,

  /// يهز كتافه "مش عارف".
  shrug,

  /// بيطل من ورا حافة: بس الكفوف على الحافة.
  peek,

  /// ماسك شي بإيديه عند نقاط معيّنة ([hands]).
  grip,

  /// ماسك غرض قدامه ([holding]).
  hold,
}

enum DoodleHat { none, cap, party, beanie }

enum DoodleProp {
  wallet,
  moth,
  megaphone,
  heart,
  phone,
  gift,
  magnifier,
  coffee,
  star,
  sparkle,
  wifi,
}

enum ArrowStyle { loop, zigzag, swoosh, dotted, squiggle }

/// أي جزء نرسم (حتى نقدر نحط بطاقة بين الجسم والكفوف).
enum DoodleLayer { all, body, hands }

/// ألوان الرسمة.
@immutable
class DoodleInk {
  final Color line;
  final Color fill;
  final Color cheek;
  final Color accent;
  final Color accent2;
  const DoodleInk({
    this.line = const Color(0xFF15171A),
    this.fill = Colors.white,
    this.cheek = const Color(0xFFFF9DB5),
    this.accent = const Color(0xFFFF6B4A),
    this.accent2 = const Color(0xFFFFC53D),
  });

  DoodleInk withFill(Color f) => DoodleInk(
      line: line, fill: f, cheek: cheek, accent: accent, accent2: accent2);
}

/// القلم: كل الأشكال تمر من هون حتى نقدر نرسم نفس الرسمة كظل أو كحد ملصق أبيض.
class _Pen {
  _Pen(this.c, this.ink, this.lw, {this.solid, this.grow = 0, this.blur = 0});
  final Canvas c;
  final DoodleInk ink;

  /// سماكة الخط بوحدات الرسم المحلية.
  final double lw;

  /// إذا محدد: كل شي ينرسم بهذا اللون (للظل وحد الملصق).
  final Color? solid;
  final double grow;
  final double blur;

  bool get silhouette => solid != null;

  Paint _solidPaint(PaintingStyle s, [double w = 0]) {
    final p = Paint()
      ..isAntiAlias = true
      ..color = solid!
      ..style = s
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    if (blur > 0) p.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
    return p;
  }

  Paint _stroke(Color color, double w) => Paint()
    ..isAntiAlias = true
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  /// شكل مليان بحد أسود.
  void shape(Path p, [Color? fill, double? width]) {
    final w = width ?? lw;
    if (silhouette) {
      c.drawPath(p, _solidPaint(PaintingStyle.fill));
      c.drawPath(p, _solidPaint(PaintingStyle.stroke, w + grow * 2));
      return;
    }
    c.drawPath(p, Paint()
      ..isAntiAlias = true
      ..color = fill ?? ink.fill);
    c.drawPath(p, _stroke(ink.line, w));
  }

  /// تعبئة بدون حد (خدود، تفاصيل).
  void paint(Path p, Color color) {
    if (silhouette) return;
    c.drawPath(p, Paint()
      ..isAntiAlias = true
      ..color = color);
  }

  /// خط.
  void line(Path p, {double? width, Color? color}) {
    final w = width ?? lw;
    if (silhouette) {
      c.drawPath(p, _solidPaint(PaintingStyle.stroke, w + grow * 2));
      return;
    }
    c.drawPath(p, _stroke(color ?? ink.line, w));
  }

  /// أنبوب (ذيل، يد عريضة): لون من جوا وحد من برا.
  void tube(Path p, double width, [Color? fill]) {
    if (silhouette) {
      c.drawPath(p, _solidPaint(PaintingStyle.stroke, width + lw * 2 + grow * 2));
      return;
    }
    c.drawPath(p, _stroke(ink.line, width + lw * 2));
    c.drawPath(p, _stroke(fill ?? ink.fill, width));
  }

  void dot(Offset o, double r, [Color? color]) {
    if (silhouette) return;
    c.drawCircle(o, r, Paint()
      ..isAntiAlias = true
      ..color = color ?? ink.line);
  }
}

Path _oval(double cx, double cy, double w, double h) =>
    Path()..addOval(Rect.fromCenter(center: Offset(cx, cy), width: w, height: h));

Path _circle(double cx, double cy, double r) =>
    Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));

Path _rotated(Path p, Offset c, double radians) {
  final m = Matrix4.identity()
    ..translateByDouble(c.dx, c.dy, 0, 1)
    ..rotateZ(radians)
    ..translateByDouble(-c.dx, -c.dy, 0, 1);
  return p.transform(m.storage);
}

Path _union(List<Path> paths) {
  var out = paths.first;
  for (final p in paths.skip(1)) {
    out = Path.combine(PathOperation.union, out, p);
  }
  return out;
}

Path _blobBody(double top, double side, double bottom) => Path()
  ..moveTo(50, top)
  ..cubicTo(50 + (50 - side) * 0.62, top - 0.5, 100 - side - 1, top + 13,
      100 - side, top + (bottom - top) * 0.45)
  ..cubicTo(101 - side, top + (bottom - top) * 0.8, 95 - side, bottom,
      50, bottom)
  ..cubicTo(side + 5, bottom, side - 1, top + (bottom - top) * 0.8, side,
      top + (bottom - top) * 0.45)
  ..cubicTo(side + 1, top + 13, 50 - (50 - side) * 0.62, top + 0.5, 50, top)
  ..close();

/// مواصفات شخصية (بإحداثيات ١٠٠×١٠٠).
class _Spec {
  _Spec({
    required this.body,
    required this.fill,
    required this.face,
    required this.eyeGap,
    required this.armL,
    required this.armR,
    required this.belly,
    required this.hatTop,
    required this.hatWidth,
    this.back,
    this.front,
    this.customFace,
  });
  final Path body;
  final Color fill;
  final Offset face;
  final double eyeGap;
  final Offset armL, armR;
  final Rect belly;
  final double hatTop, hatWidth;
  final void Function(_Pen p)? back;
  final void Function(_Pen p)? front;

  /// وجه خاص (بومة، روبوت، ضفدع). يرجع true إذا رسمه.
  final void Function(_Pen p, _Face f)? customFace;
}

enum _Face { smile, closed, shrug, wow }

_Spec _spec(Doodle d, DoodleInk ink, {bool belly = false}) {
  switch (d) {
    case Doodle.blob:
      return _Spec(
        body: _blobBody(20, 14, 93),
        fill: ink.fill,
        face: Offset(50, belly ? 36 : 45),
        eyeGap: 16,
        armL: const Offset(16, 62),
        armR: const Offset(84, 62),
        belly: const Rect.fromLTWH(27, 47, 46, 42),
        hatTop: 20,
        hatWidth: 44,
        back: (p) {
          p.shape(_oval(37, 93, 14, 8));
          p.shape(_oval(63, 93, 14, 8));
        },
      );
    case Doodle.cat:
      const fill = Color(0xFFFFD7A6);
      final body = Path()
        ..moveTo(50, 28)
        ..cubicTo(72, 28, 84, 38, 84, 58)
        ..cubicTo(84, 81, 75, 93, 50, 93)
        ..cubicTo(25, 93, 16, 81, 16, 58)
        ..cubicTo(16, 38, 28, 28, 50, 28)
        ..close();
      final earL = Path()
        ..moveTo(18, 48)
        ..quadraticBezierTo(19, 26, 24, 12)
        ..quadraticBezierTo(36, 20, 46, 31)
        ..close();
      final earR = Path()
        ..moveTo(82, 48)
        ..quadraticBezierTo(81, 26, 76, 12)
        ..quadraticBezierTo(64, 20, 54, 31)
        ..close();
      return _Spec(
        body: _union([body, earL, earR]),
        fill: fill,
        face: Offset(50, belly ? 46 : 54),
        eyeGap: 20,
        armL: const Offset(17, 68),
        armR: const Offset(83, 68),
        belly: const Rect.fromLTWH(28, 56, 44, 34),
        hatTop: 27,
        hatWidth: 40,
        back: (p) {
          p.tube(
              Path()
                ..moveTo(76, 86)
                ..cubicTo(97, 88, 99, 64, 89, 56),
              6,
              fill);
        },
        front: (p) {
          p.paint(
              Path()
                ..moveTo(25, 34)
                ..lineTo(26, 21)
                ..lineTo(35, 29)
                ..close(),
              ink.cheek);
          p.paint(
              Path()
                ..moveTo(75, 34)
                ..lineTo(74, 21)
                ..lineTo(65, 29)
                ..close(),
              ink.cheek);
          // شوارب.
          final f = belly ? 46.0 : 54.0;
          for (final s in [-1.0, 1.0]) {
            p.line(
                Path()
                  ..moveTo(50 + s * 17, f + 5)
                  ..lineTo(50 + s * 28, f + 3),
                width: p.lw * 0.7);
            p.line(
                Path()
                  ..moveTo(50 + s * 17, f + 8.5)
                  ..lineTo(50 + s * 27, f + 10),
                width: p.lw * 0.7);
          }
        },
      );
    case Doodle.owl:
      const fill = Color(0xFFC9A27E);
      final body = Path()
        ..moveTo(50, 20)
        ..cubicTo(74, 20, 86, 40, 85, 60)
        ..cubicTo(84, 82, 70, 94, 50, 94)
        ..cubicTo(30, 94, 16, 82, 15, 60)
        ..cubicTo(14, 40, 26, 20, 50, 20)
        ..close();
      final tL = Path()
        ..moveTo(19, 38)
        ..lineTo(18, 13)
        ..lineTo(38, 25)
        ..close();
      final tR = Path()
        ..moveTo(81, 38)
        ..lineTo(82, 13)
        ..lineTo(62, 25)
        ..close();
      return _Spec(
        body: _union([body, tL, tR]),
        fill: fill,
        face: const Offset(50, 42),
        eyeGap: 24,
        armL: const Offset(16, 60),
        armR: const Offset(84, 60),
        belly: const Rect.fromLTWH(30, 58, 40, 32),
        hatTop: 20,
        hatWidth: 40,
        back: (p) {
          const o = Color(0xFFFFA62B);
          p.shape(_oval(40, 94, 10, 6), o);
          p.shape(_oval(60, 94, 10, 6), o);
        },
        front: (p) {
          p.shape(_oval(50, 74, 38, 34), const Color(0xFFF3E3CF), p.lw * 0.8);
          for (final (x, y) in [(42.0, 68.0), (58.0, 68.0), (50.0, 76.0)]) {
            p.line(
                Path()
                  ..moveTo(x - 3.5, y)
                  ..quadraticBezierTo(x, y + 3.5, x + 3.5, y),
                width: p.lw * 0.7);
          }
        },
        customFace: (p, f) {
          for (final s in [-1.0, 1.0]) {
            p.shape(_circle(50 + s * 12, 42, 10.5), Colors.white);
          }
          if (f == _Face.closed) {
            for (final s in [-1.0, 1.0]) {
              p.line(Path()
                ..moveTo(50 + s * 12 - 4.5, 43)
                ..quadraticBezierTo(50 + s * 12, 46.5, 50 + s * 12 + 4.5, 43));
            }
          } else {
            for (final s in [-1.0, 1.0]) {
              p.dot(Offset(50 + s * 11, 43), 4.2);
              p.dot(Offset(50 + s * 11 + 1.4, 41.4), 1.2, Colors.white);
            }
          }
          p.shape(
              Path()
                ..moveTo(45.5, 51)
                ..lineTo(54.5, 51)
                ..lineTo(50, 58)
                ..close(),
              const Color(0xFFFFA62B),
              p.lw * 0.8);
        },
      );
    case Doodle.bunny:
      final body = Path()
        ..moveTo(50, 36)
        ..cubicTo(72, 36, 84, 50, 84, 67)
        ..cubicTo(84, 86, 70, 94, 50, 94)
        ..cubicTo(30, 94, 16, 86, 16, 67)
        ..cubicTo(16, 50, 28, 36, 50, 36)
        ..close();
      final earL = _rotated(_oval(37, 22, 13, 36), const Offset(37, 38), -0.2);
      final earR = _rotated(_oval(63, 22, 13, 36), const Offset(63, 38), 0.2);
      return _Spec(
        body: _union([body, earL, earR]),
        fill: ink.fill,
        face: Offset(50, belly ? 54 : 60),
        eyeGap: 17,
        armL: const Offset(18, 72),
        armR: const Offset(82, 72),
        belly: const Rect.fromLTWH(30, 62, 40, 28),
        hatTop: 34,
        hatWidth: 38,
        front: (p) {
          p.paint(
              _rotated(_oval(37, 22, 5.5, 24), const Offset(37, 38), -0.2),
              ink.cheek);
          p.paint(
              _rotated(_oval(63, 22, 5.5, 24), const Offset(63, 38), 0.2),
              ink.cheek);
        },
      );
    case Doodle.robot:
      const fill = Color(0xFFDCE4EC);
      return _Spec(
        body: Path()
          ..addRRect(RRect.fromLTRBR(20, 28, 80, 92, const Radius.circular(15))),
        fill: fill,
        face: const Offset(50, 51),
        eyeGap: 18,
        armL: const Offset(21, 70),
        armR: const Offset(79, 70),
        belly: const Rect.fromLTWH(26, 40, 48, 46),
        hatTop: 28,
        hatWidth: 46,
        back: (p) {
          p.line(Path()
            ..moveTo(50, 28)
            ..lineTo(50, 16));
          p.shape(_circle(50, 13, 4.2), ink.accent);
          p.shape(
              Path()
                ..addRRect(
                    RRect.fromLTRBR(13, 48, 21, 64, const Radius.circular(3))),
              fill);
          p.shape(
              Path()
                ..addRRect(
                    RRect.fromLTRBR(79, 48, 87, 64, const Radius.circular(3))),
              fill);
        },
        front: (p) {
          for (final (x, c) in [
            (41.0, ink.accent),
            (50.0, ink.accent2),
            (59.0, ink.cheek)
          ]) {
            p.shape(_circle(x, 79, 2.8), c, p.lw * 0.7);
          }
        },
        customFace: (p, f) {
          p.shape(
              Path()
                ..addRRect(
                    RRect.fromLTRBR(28, 38, 72, 65, const Radius.circular(9))),
              const Color(0xFF1E2630));
          const glow = Color(0xFFC8F23C);
          if (f == _Face.closed) {
            for (final s in [-1.0, 1.0]) {
              p.line(
                  Path()
                    ..moveTo(50 + s * 9 - 3.5, 50)
                    ..lineTo(50 + s * 9 + 3.5, 50),
                  color: glow);
            }
          } else if (f == _Face.smile) {
            for (final s in [-1.0, 1.0]) {
              p.line(
                  Path()
                    ..moveTo(50 + s * 9 - 4, 51.5)
                    ..quadraticBezierTo(50 + s * 9, 45.5, 50 + s * 9 + 4, 51.5),
                  color: glow);
            }
          } else {
            for (final s in [-1.0, 1.0]) {
              p.dot(Offset(50 + s * 9, 49.5), 3.4, glow);
            }
          }
          p.line(
              Path()
                ..moveTo(45, 57)
                ..quadraticBezierTo(50, f == _Face.shrug ? 57 : 61, 55, 57),
              color: glow);
        },
      );
    case Doodle.frog:
      const fill = Color(0xFFA6E07E);
      final body = Path()
        ..moveTo(50, 38)
        ..cubicTo(76, 38, 88, 53, 88, 69)
        ..cubicTo(88, 87, 72, 94, 50, 94)
        ..cubicTo(28, 94, 12, 87, 12, 69)
        ..cubicTo(12, 53, 24, 38, 50, 38)
        ..close();
      return _Spec(
        body: _union([body, _circle(32, 36, 11), _circle(68, 36, 11)]),
        fill: fill,
        face: const Offset(50, 52),
        eyeGap: 36,
        armL: const Offset(14, 72),
        armR: const Offset(86, 72),
        belly: const Rect.fromLTWH(29, 58, 42, 32),
        hatTop: 26,
        hatWidth: 40,
        customFace: (p, f) {
          for (final s in [-1.0, 1.0]) {
            p.shape(_circle(50 + s * 18, 35, 6.8), Colors.white, p.lw * 0.8);
            if (f == _Face.closed) {
              p.line(Path()
                ..moveTo(50 + s * 18 - 3.5, 35.5)
                ..quadraticBezierTo(50 + s * 18, 38.5, 50 + s * 18 + 3.5, 35.5));
            } else {
              p.dot(Offset(50 + s * 18, 35.5), 3);
              p.dot(Offset(50 + s * 18 + 1, 34.2), 0.9, Colors.white);
            }
          }
          for (final s in [-1.0, 1.0]) {
            p.paint(_oval(50 + s * 22, 61, 9, 5), ink.cheek.withValues(alpha: .8));
          }
          if (f == _Face.shrug) {
            p.line(Path()
              ..moveTo(40, 60)
              ..quadraticBezierTo(45, 57, 50, 60)
              ..quadraticBezierTo(55, 63, 60, 60));
          } else {
            p.line(Path()
              ..moveTo(35, 56)
              ..quadraticBezierTo(50, 68, 65, 56));
          }
        },
      );
    case Doodle.bear:
      const fill = Color(0xFFD9A77A);
      final body = Path()
        ..moveTo(50, 25)
        ..cubicTo(73, 25, 85, 40, 85, 60)
        ..cubicTo(85, 82, 72, 93, 50, 93)
        ..cubicTo(28, 93, 15, 82, 15, 60)
        ..cubicTo(15, 40, 27, 25, 50, 25)
        ..close();
      return _Spec(
        body: _union([body, _circle(25, 29, 9.5), _circle(75, 29, 9.5)]),
        fill: fill,
        face: Offset(50, belly ? 41 : 47),
        eyeGap: 21,
        armL: const Offset(16, 68),
        armR: const Offset(84, 68),
        belly: const Rect.fromLTWH(28, 56, 44, 33),
        hatTop: 25,
        hatWidth: 42,
        front: (p) {
          p.paint(_circle(25, 29, 4.6), const Color(0xFFB9825A));
          p.paint(_circle(75, 29, 4.6), const Color(0xFFB9825A));
        },
        customFace: (p, f) {
          final y = belly ? 41.0 : 47.0;
          _simpleEyes(p, Offset(50, y - 2), 21, f);
          p.shape(_oval(50, y + 8, 17, 12), const Color(0xFFF6E6D3), p.lw * 0.8);
          p.shape(_oval(50, y + 5.2, 6, 4), ink.line, p.lw * 0.5);
          p.line(Path()
            ..moveTo(46, y + 9.5)
            ..quadraticBezierTo(48, y + 11.5, 50, y + 9)
            ..quadraticBezierTo(52, y + 11.5, 54, y + 9.5),
              width: p.lw * 0.8);
          for (final s in [-1.0, 1.0]) {
            p.paint(_oval(50 + s * 15.5, y + 7, 7, 4.5),
                ink.cheek.withValues(alpha: .75));
          }
        },
      );
    case Doodle.cloud:
      final body = _union([
        _circle(33, 54, 16),
        _circle(52, 43, 20),
        _circle(70, 55, 15),
        Path()..addRRect(RRect.fromLTRBR(15, 55, 85, 88, const Radius.circular(16))),
      ]);
      return _Spec(
        body: body,
        fill: ink.fill,
        face: const Offset(50, 62),
        eyeGap: 17,
        armL: const Offset(16, 74),
        armR: const Offset(84, 74),
        belly: const Rect.fromLTWH(28, 56, 44, 30),
        hatTop: 24,
        hatWidth: 36,
      );
    case Doodle.ghost:
      final body = Path()
        ..moveTo(18, 56)
        ..cubicTo(18, 31, 32, 18, 50, 18)
        ..cubicTo(68, 18, 82, 31, 82, 56)
        ..lineTo(82, 87);
      const xs = [82.0, 66.0, 50.0, 34.0, 18.0];
      for (var i = 0; i < xs.length - 1; i++) {
        body.quadraticBezierTo((xs[i] + xs[i + 1]) / 2, 98, xs[i + 1], 87);
      }
      body.close();
      return _Spec(
        body: body,
        fill: ink.fill,
        face: Offset(50, belly ? 35 : 44),
        eyeGap: 17,
        armL: const Offset(19, 62),
        armR: const Offset(81, 62),
        belly: const Rect.fromLTWH(27, 46, 46, 38),
        hatTop: 18,
        hatWidth: 40,
      );
  }
}

void _simpleEyes(_Pen p, Offset c, double gap, _Face f) {
  for (final s in [-1.0, 1.0]) {
    final e = Offset(c.dx + s * gap / 2, c.dy);
    if (f == _Face.closed) {
      p.line(Path()
        ..moveTo(e.dx - 3, e.dy)
        ..quadraticBezierTo(e.dx, e.dy + 3, e.dx + 3, e.dy));
    } else {
      final r = f == _Face.wow ? 3.4 : 2.9;
      p.dot(e, r);
      p.dot(e + Offset(r * 0.38, -r * 0.4), r * 0.33, Colors.white);
    }
    if (f == _Face.shrug) {
      p.line(
          Path()
            ..moveTo(e.dx - 3.5, e.dy - 6.5 + s * 0.0)
            ..lineTo(e.dx + 3.5, e.dy - 7.5 - s * 1.2),
          width: p.lw * 0.8);
    }
  }
}

void _defaultFace(_Pen p, _Spec s, _Face f, DoodleInk ink) {
  final c = s.face;
  _simpleEyes(p, c, s.eyeGap, f);
  for (final k in [-1.0, 1.0]) {
    p.paint(_oval(c.dx + k * (s.eyeGap / 2 + 5), c.dy + 6.5, 7.5, 4.5),
        ink.cheek.withValues(alpha: .75));
  }
  switch (f) {
    case _Face.wow:
      p.shape(_oval(c.dx, c.dy + 8, 4.5, 5.5), ink.line, p.lw * 0.6);
    case _Face.shrug:
      p.line(Path()
        ..moveTo(c.dx - 4.5, c.dy + 7.5)
        ..quadraticBezierTo(c.dx - 2, c.dy + 5.5, c.dx, c.dy + 7.5)
        ..quadraticBezierTo(c.dx + 2, c.dy + 9.5, c.dx + 4.5, c.dy + 7.5));
    case _Face.smile || _Face.closed:
      p.line(Path()
        ..moveTo(c.dx - 4.5, c.dy + 6)
        ..quadraticBezierTo(c.dx, c.dy + 11, c.dx + 4.5, c.dy + 6));
  }
}

void _catFace(_Pen p, _Spec s, _Face f, DoodleInk ink) {
  final c = s.face;
  _simpleEyes(p, c, s.eyeGap, f);
  p.shape(
      Path()
        ..moveTo(c.dx - 2.2, c.dy + 3.6)
        ..lineTo(c.dx + 2.2, c.dy + 3.6)
        ..lineTo(c.dx, c.dy + 5.8)
        ..close(),
      ink.cheek,
      p.lw * 0.6);
  if (f == _Face.wow) {
    p.shape(_oval(c.dx, c.dy + 9.5, 4, 5), ink.line, p.lw * 0.6);
  } else {
    p.line(
        Path()
          ..moveTo(c.dx - 5, c.dy + 7)
          ..quadraticBezierTo(c.dx - 2.5, c.dy + 10, c.dx, c.dy + 6.5)
          ..quadraticBezierTo(c.dx + 2.5, c.dy + 10, c.dx + 5, c.dy + 7),
        width: p.lw * 0.85);
  }
  for (final k in [-1.0, 1.0]) {
    p.paint(_oval(c.dx + k * (s.eyeGap / 2 + 3), c.dy + 7, 7, 4),
        ink.cheek.withValues(alpha: .7));
  }
}

void _hat(_Pen p, DoodleHat hat, _Spec s, DoodleInk ink) {
  final top = s.hatTop;
  final w = s.hatWidth;
  switch (hat) {
    case DoodleHat.none:
      return;
    case DoodleHat.cap:
      final dome = Path()
        ..moveTo(50 - w / 2, top + 6)
        ..cubicTo(50 - w / 2, top - 14, 50 + w / 2, top - 14, 50 + w / 2, top + 6)
        ..close();
      final brim = Path()
        ..moveTo(50 + w / 2 - 4, top + 6)
        ..quadraticBezierTo(50 + w / 2 + 14, top + 2, 50 + w / 2 + 20, top + 8)
        ..quadraticBezierTo(50 + w / 2 + 8, top + 11, 50 + w / 2 - 4, top + 9)
        ..close();
      p.shape(brim, ink.accent);
      p.shape(dome, ink.accent);
      p.line(Path()
        ..moveTo(50, top - 9)
        ..quadraticBezierTo(46, top - 2, 47, top + 6),
          width: p.lw * 0.7);
      p.shape(_circle(50, top - 9.5, 2.2), ink.accent2, p.lw * 0.6);
    case DoodleHat.party:
      final cone = Path()
        ..moveTo(50 - w * 0.28, top + 3)
        ..lineTo(50, top - 24)
        ..lineTo(50 + w * 0.28, top + 3)
        ..close();
      p.shape(_rotated(cone, Offset(50, top), 0.12), ink.accent);
      p.line(_rotated(
          Path()
            ..moveTo(50 - w * 0.18, top - 6)
            ..lineTo(50 + w * 0.16, top - 9),
          Offset(50, top),
          0.12),
          color: ink.accent2, width: p.lw * 1.3);
      p.shape(_rotated(_circle(50, top - 25, 3.6), Offset(50, top), 0.12),
          ink.accent2);
    case DoodleHat.beanie:
      final dome = Path()
        ..moveTo(50 - w / 2, top + 7)
        ..cubicTo(50 - w / 2, top - 16, 50 + w / 2, top - 16, 50 + w / 2, top + 7)
        ..close();
      p.shape(dome, ink.accent);
      p.shape(
          Path()
            ..addRRect(RRect.fromLTRBR(50 - w / 2 - 2, top + 1, 50 + w / 2 + 2,
                top + 9, const Radius.circular(4))),
          ink.accent2);
      p.shape(_circle(50, top - 11, 4), ink.accent2);
  }
}

void _mitten(_Pen p, Offset at, double r, Color fill, {bool grip = false}) {
  p.shape(_circle(at.dx, at.dy, r), fill);
  if (grip) {
    for (final k in [-1.0, 0.0, 1.0]) {
      p.line(
          Path()
            ..moveTo(at.dx + k * r * 0.45, at.dy + r * 0.15)
            ..lineTo(at.dx + k * r * 0.45, at.dy + r * 0.75),
          width: p.lw * 0.6);
    }
  }
}

Path _capsule(Offset from, Offset dir, double len, double w) {
  final end = from + dir * len;
  final rr = RRect.fromRectAndRadius(
      Rect.fromCenter(
          center: Offset((from.dx + end.dx) / 2, (from.dy + end.dy) / 2),
          width: len + w,
          height: w),
      Radius.circular(w / 2));
  return _rotated(Path()..addRRect(rr), Offset((from.dx + end.dx) / 2, (from.dy + end.dy) / 2),
      math.atan2(dir.dy, dir.dx));
}

Path _arm(Offset a, Offset b, {double bend = 0.18}) {
  final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
  final d = b - a;
  final n = Offset(-d.dy, d.dx) * bend;
  return Path()
    ..moveTo(a.dx, a.dy)
    ..quadraticBezierTo(mid.dx + n.dx, mid.dy + n.dy, b.dx, b.dy);
}

/// يرسم شخصية داخل [box] (يفضّل مربع).
///
/// [pointAt] و [hands] بإحداثيات الكانفس. [silhouette] يرسمها كلها بلون واحد
/// مع تكبير [grow] بكسل (للظل وحد الملصق الأبيض).
void drawDoodle(
  Canvas canvas,
  Rect box,
  Doodle kind, {
  DoodlePose pose = DoodlePose.happy,
  DoodleInk ink = const DoodleInk(),
  DoodleHat hat = DoodleHat.none,
  DoodleLayer layer = DoodleLayer.all,
  Offset? pointAt,
  List<Offset>? hands,
  DoodleProp? holding,
  bool belly = false,
  bool mirror = false,
  Color? silhouette,
  double grow = 0,
  double blur = 0,
}) {
  final scale = box.width / 100;
  canvas.save();
  canvas.translate(box.left, box.top);
  canvas.scale(scale);
  if (mirror) {
    canvas.translate(100, 0);
    canvas.scale(-1, 1);
  }
  Offset local(Offset g) {
    var o = (g - box.topLeft) / scale;
    if (mirror) o = Offset(100 - o.dx, o.dy);
    return o;
  }

  final pen = _Pen(canvas, ink, 2.6,
      solid: silhouette, grow: grow / scale, blur: blur / scale);
  final s = _spec(kind, ink, belly: belly);
  final face = switch (pose) {
    DoodlePose.coverEyes => _Face.closed,
    DoodlePose.shrug => _Face.shrug,
    DoodlePose.peek => _Face.wow,
    _ => _Face.smile,
  };

  final drawBody = layer != DoodleLayer.hands;
  final drawHands = layer != DoodleLayer.body;

  if (drawBody) {
    s.back?.call(pen);
    pen.shape(s.body, s.fill);
    s.front?.call(pen);
    if (s.customFace != null) {
      s.customFace!(pen, face);
    } else if (kind == Doodle.cat) {
      _catFace(pen, s, face, ink);
    } else {
      _defaultFace(pen, s, face, ink);
    }
    _hat(pen, hat, s, ink);
    if (pose == DoodlePose.shrug) {
      // علامات استفهام صغيرة؟ نتركها للرسام. هون بس خطوط حركة.
      for (final k in [-1.0, 1.0]) {
        pen.line(
            Path()
              ..moveTo(50 + k * 34, 30)
              ..lineTo(50 + k * 40, 25),
            width: pen.lw * 0.7);
        pen.line(
            Path()
              ..moveTo(50 + k * 37, 36)
              ..lineTo(50 + k * 44, 34),
            width: pen.lw * 0.7);
      }
    }
  }

  if (drawHands) {
    final f = s.fill;
    const hr = 4.4;
    switch (pose) {
      case DoodlePose.happy:
        final l = s.armL + const Offset(-8, 14);
        final r = s.armR + const Offset(8, 14);
        pen.line(_arm(s.armL, l));
        pen.line(_arm(s.armR, r, bend: -0.18));
        _mitten(pen, l, hr, f);
        _mitten(pen, r, hr, f);
      case DoodlePose.peace:
        final l = s.armL + const Offset(-9, 13);
        final r = Offset(math.min(s.armR.dx + 11, 95), s.armR.dy - 32);
        pen.line(_arm(s.armL, l));
        pen.line(_arm(s.armR, r, bend: 0.22));
        _mitten(pen, l, hr, f);
        for (final a in [-1.95, -1.25]) {
          pen.shape(_capsule(r, Offset(math.cos(a), math.sin(a)), 8.5, 3.6), f,
              pen.lw * 0.85);
        }
        _mitten(pen, r, hr, f);
      case DoodlePose.point:
        final target = pointAt != null ? local(pointAt) : const Offset(120, 40);
        final useRight = target.dx >= 50;
        final sh = useRight ? s.armR : s.armL;
        var dir = target - sh;
        dir = dir / math.max(dir.distance, 0.001);
        final hand = sh + dir * 19;
        final other = useRight ? s.armL : s.armR;
        final otherHand = other + Offset(useRight ? -8 : 8, 14);
        pen.line(_arm(other, otherHand, bend: useRight ? 0.18 : -0.18));
        _mitten(pen, otherHand, hr, f);
        pen.line(_arm(sh, hand, bend: useRight ? 0.12 : -0.12));
        if (holding != null) {
          _propInHand(pen, holding, hand, dir, ink);
        } else {
          pen.shape(_capsule(hand, dir, 9, 3.6), f, pen.lw * 0.85);
        }
        _mitten(pen, hand, hr, f);
      case DoodlePose.coverEyes:
        final c = s.face;
        final l = Offset(c.dx - s.eyeGap / 2 - 1.5, c.dy + 1.5);
        final r = Offset(c.dx + s.eyeGap / 2 + 1.5, c.dy + 6.5);
        if (layer == DoodleLayer.all && silhouette == null) {
          // العين اليمين بتبصبص من فوق الإيد.
          pen.dot(Offset(c.dx + s.eyeGap / 2, c.dy - 1), 2.9);
          pen.dot(Offset(c.dx + s.eyeGap / 2 + 1.1, c.dy - 2.1), 1, Colors.white);
        }
        pen.tube(_arm(s.armL, l + const Offset(-3, 5), bend: -0.3), 4.5, f);
        pen.tube(_arm(s.armR, r + const Offset(3, 5), bend: 0.3), 4.5, f);
        for (final (h, a) in [(l, -0.25), (r, 0.25)]) {
          pen.shape(_rotated(_oval(h.dx, h.dy, 15, 11), h, a), f);
          for (final k in [-1.0, 0.0, 1.0]) {
            final fx = h.dx + k * 3.6;
            pen.line(
                _rotated(
                    Path()
                      ..moveTo(fx, h.dy - 5.2)
                      ..lineTo(fx, h.dy - 1.5),
                    h,
                    a),
                width: pen.lw * 0.6);
          }
        }
      case DoodlePose.shrug:
        final l = s.armL + const Offset(-15, -5);
        final r = s.armR + const Offset(15, -5);
        pen.line(Path()
          ..moveTo(s.armL.dx, s.armL.dy)
          ..quadraticBezierTo(s.armL.dx - 13, s.armL.dy + 12, l.dx, l.dy));
        pen.line(Path()
          ..moveTo(s.armR.dx, s.armR.dy)
          ..quadraticBezierTo(s.armR.dx + 13, s.armR.dy + 12, r.dx, r.dy));
        _mitten(pen, l, hr, f);
        _mitten(pen, r, hr, f);
      case DoodlePose.peek:
        final hs = hands?.map(local).toList() ??
            const [Offset(30, 70), Offset(70, 70)];
        for (final h in hs) {
          _mitten(pen, h, 5.2, f, grip: true);
        }
      case DoodlePose.grip:
        final hs = hands?.map(local).toList() ??
            [s.armL + const Offset(-6, -14), s.armR + const Offset(6, -14)];
        for (final (i, h) in hs.indexed) {
          final sh = (h.dx < 50) ? s.armL : s.armR;
          pen.line(_arm(sh, h, bend: i.isEven ? -0.2 : 0.2));
          _mitten(pen, h, hr, f);
        }
      case DoodlePose.hold:
        const pr = Rect.fromLTWH(29, 56, 42, 36);
        if (holding != null) {
          // نحن أصلًا بإحداثيات الشخصية، فالسماكة بنفس الوحدات.
          drawProp(canvas, holding, pr, ink,
              lineWidth: pen.lw,
              silhouette: silhouette,
              grow: pen.grow,
              blur: pen.blur);
        }
        final l = Offset(pr.left + 1, pr.center.dy + 2);
        final r = Offset(pr.right - 1, pr.center.dy + 2);
        pen.line(_arm(s.armL, l, bend: -0.3));
        pen.line(_arm(s.armR, r, bend: 0.3));
        _mitten(pen, l, hr, f);
        _mitten(pen, r, hr, f);
    }
  }
  canvas.restore();
}

/// المستطيل اللي على بطن الشخصية (بإحداثيات الكانفس).
Rect doodleBelly(Rect box, Doodle kind) {
  final b = _spec(kind, const DoodleInk(), belly: true).belly;
  final s = box.width / 100;
  return Rect.fromLTWH(box.left + b.left * s, box.top + b.top * s,
      b.width * s, b.height * s);
}

void _propInHand(_Pen pen, DoodleProp prop, Offset hand, Offset dir, DoodleInk ink) {
  if (prop == DoodleProp.magnifier) {
    final c = hand + dir * 15;
    pen.tube(
        Path()
          ..moveTo(hand.dx, hand.dy)
          ..lineTo(c.dx - dir.dx * 8, c.dy - dir.dy * 8),
        3.2,
        const Color(0xFF8A5A3B));
    pen.shape(_circle(c.dx, c.dy, 9), const Color(0xFFDDF3FF));
    pen.line(
        Path()
          ..addArc(Rect.fromCircle(center: c, radius: 5.5), -2.6, 1.1),
        color: Colors.white,
        width: pen.lw * 0.9);
    return;
  }
  final r = Rect.fromCircle(center: hand + dir * 8, radius: 11);
  _drawPropLocal(pen, prop, r, ink);
}

/// يرسم غرض داخل [r] بإحداثيات الكانفس. [lineWidth] بالبكسل.
void drawProp(
  Canvas canvas,
  DoodleProp prop,
  Rect r,
  DoodleInk ink, {
  double? lineWidth,
  Color? silhouette,
  double grow = 0,
  double blur = 0,
}) {
  final scale = r.width / 100;
  canvas.save();
  canvas.translate(r.left, r.top);
  canvas.scale(scale);
  final lw = (lineWidth ?? r.width * 0.03) / scale;
  final pen = _Pen(canvas, ink, lw,
      solid: silhouette, grow: grow / scale, blur: blur / scale);
  _drawPropLocal(pen, prop, Rect.fromLTWH(0, 0, 100, r.height / scale), ink);
  canvas.restore();
}

/// الغرض داخل [r] بإحداثيات القلم الحالية.
void _drawPropLocal(_Pen p, DoodleProp prop, Rect r, DoodleInk ink) {
  final c = p.c;
  c.save();
  c.translate(r.left, r.top);
  final k = r.width / 100;
  c.scale(k);
  final pen = _Pen(c, ink, p.lw / k, solid: p.solid, grow: p.grow / k, blur: p.blur / k);
  final h = r.height / k;
  switch (prop) {
    case DoodleProp.wallet:
      final y0 = h / 2 - 28;
      // الجزدان مفتوح وفاضي.
      pen.shape(
          Path()
            ..addRRect(RRect.fromLTRBR(6, y0 + 14, 94, y0 + 62, const Radius.circular(8))),
          const Color(0xFF8A5A3B));
      pen.shape(
          Path()
            ..addRRect(RRect.fromLTRBR(14, y0 + 20, 86, y0 + 40, const Radius.circular(5))),
          const Color(0xFF3A2416));
      pen.shape(
          Path()
            ..moveTo(6, y0 + 22)
            ..lineTo(94, y0 + 22)
            ..lineTo(94, y0 + 44)
            ..quadraticBezierTo(50, y0 + 56, 6, y0 + 44)
            ..close(),
          const Color(0xFFA9714A));
      pen.shape(_circle(80, y0 + 40, 4.5), ink.accent2, pen.lw * 0.7);
      // خياطة.
      pen.line(
          Path()
            ..moveTo(14, y0 + 55)
            ..lineTo(86, y0 + 55),
          width: pen.lw * 0.5,
          color: const Color(0xFFE8C39E));
    case DoodleProp.moth:
      final cy = h / 2;
      final wing = Path()
        ..moveTo(50, cy)
        ..quadraticBezierTo(14, cy - 44, 8, cy - 8)
        ..quadraticBezierTo(14, cy + 18, 50, cy + 4)
        ..close();
      pen.shape(wing, const Color(0xFFD9D4CC));
      pen.shape(
          Path()
            ..moveTo(50, cy)
            ..quadraticBezierTo(86, cy - 44, 92, cy - 8)
            ..quadraticBezierTo(86, cy + 18, 50, cy + 4)
            ..close(),
          const Color(0xFFD9D4CC));
      pen.paint(_circle(30, cy - 10, 5), const Color(0xFFB5ADA1));
      pen.paint(_circle(70, cy - 10, 5), const Color(0xFFB5ADA1));
      pen.shape(_oval(50, cy + 4, 12, 30), const Color(0xFF9E958A));
      pen.line(Path()
        ..moveTo(47, cy - 10)
        ..quadraticBezierTo(42, cy - 24, 36, cy - 26));
      pen.line(Path()
        ..moveTo(53, cy - 10)
        ..quadraticBezierTo(58, cy - 24, 64, cy - 26));
    case DoodleProp.megaphone:
      final cy = h / 2;
      pen.shape(
          Path()
            ..moveTo(18, cy - 10)
            ..lineTo(78, cy - 32)
            ..lineTo(78, cy + 32)
            ..lineTo(18, cy + 10)
            ..close(),
          ink.accent);
      pen.shape(_oval(78, cy, 14, 64), ink.accent2);
      pen.shape(
          Path()..addRRect(RRect.fromLTRBR(6, cy - 11, 20, cy + 11, const Radius.circular(4))),
          ink.fill);
      pen.shape(
          Path()..addRRect(RRect.fromLTRBR(32, cy + 6, 42, cy + 28, const Radius.circular(3))),
          ink.fill);
      for (final (a, l) in [(-0.5, 10.0), (0.0, 12.0), (0.5, 10.0)]) {
        pen.line(Path()
          ..moveTo(90 + math.cos(a) * 4, cy + math.sin(a) * 18)
          ..lineTo(90 + math.cos(a) * (4 + l), cy + math.sin(a) * (18 + l * 1.5)));
      }
    case DoodleProp.heart:
      final cy = h / 2;
      pen.shape(_heartPath(Offset(50, cy), 80), ink.accent);
      pen.line(
          Path()
            ..addArc(Rect.fromCircle(center: Offset(32, cy - 14), radius: 9), 3.4, 1.2),
          color: Colors.white,
          width: pen.lw * 1.1);
    case DoodleProp.phone:
      final cy = h / 2;
      pen.shape(
          Path()..addRRect(RRect.fromLTRBR(26, cy - 44, 74, cy + 44, const Radius.circular(10))),
          const Color(0xFF2A2F36));
      pen.shape(
          Path()..addRRect(RRect.fromLTRBR(31, cy - 36, 69, cy + 34, const Radius.circular(5))),
          const Color(0xFFEFFBC9),
          pen.lw * 0.6);
      // شكل رمز صغير على الشاشة.
      for (final (x, y) in [(35.0, cy - 30), (53.0, cy - 30), (35.0, cy - 12)]) {
        pen.paint(Path()..addRect(Rect.fromLTWH(x, y, 12, 12)), const Color(0xFF15171A));
        pen.paint(Path()..addRect(Rect.fromLTWH(x + 3, y + 3, 6, 6)), const Color(0xFFEFFBC9));
      }
      for (final (x, y) in [(55.0, cy - 12), (61.0, cy - 6), (53.0, cy - 4)]) {
        pen.paint(Path()..addRect(Rect.fromLTWH(x, y, 4, 4)), const Color(0xFF15171A));
      }
      pen.dot(Offset(50, cy + 39.5), 2, const Color(0xFF6B737D));
    case DoodleProp.gift:
      final y0 = h / 2 - 34;
      pen.shape(
          Path()..addRRect(RRect.fromLTRBR(12, y0 + 30, 88, y0 + 78, const Radius.circular(5))),
          ink.accent);
      pen.shape(
          Path()..addRRect(RRect.fromLTRBR(6, y0 + 18, 94, y0 + 32, const Radius.circular(5))),
          ink.accent);
      pen.shape(Path()..addRect(Rect.fromLTRB(44, y0 + 18, 56, y0 + 78)), ink.accent2,
          pen.lw * 0.8);
      pen.shape(
          Path()
            ..moveTo(50, y0 + 18)
            ..cubicTo(36, y0 - 6, 22, y0 + 8, 50, y0 + 18)
            ..close(),
          ink.accent2);
      pen.shape(
          Path()
            ..moveTo(50, y0 + 18)
            ..cubicTo(64, y0 - 6, 78, y0 + 8, 50, y0 + 18)
            ..close(),
          ink.accent2);
    case DoodleProp.magnifier:
      final cy = h / 2;
      pen.tube(
          Path()
            ..moveTo(78, cy + 34)
            ..lineTo(58, cy + 12),
          10,
          const Color(0xFF8A5A3B));
      pen.shape(_circle(40, cy - 8, 30), const Color(0xFFDDF3FF));
      pen.line(Path()..addArc(Rect.fromCircle(center: Offset(40, cy - 8), radius: 20), 3.5, 1.1),
          color: Colors.white, width: pen.lw * 1.5);
    case DoodleProp.coffee:
      final y0 = h / 2 - 34;
      pen.line(
          Path()
            ..addArc(Rect.fromLTRB(66, y0 + 36, 92, y0 + 62), -1.5, 3.0),
          width: pen.lw * 2.2);
      pen.shape(
          Path()
            ..moveTo(14, y0 + 30)
            ..lineTo(76, y0 + 30)
            ..lineTo(70, y0 + 78)
            ..quadraticBezierTo(45, y0 + 84, 20, y0 + 78)
            ..close(),
          ink.fill);
      pen.paint(Path()..addRect(Rect.fromLTRB(18, y0 + 44, 73, y0 + 56)), ink.accent);
      for (final x in [32.0, 46.0, 60.0]) {
        pen.line(Path()
          ..moveTo(x, y0 + 24)
          ..quadraticBezierTo(x - 6, y0 + 16, x, y0 + 10)
          ..quadraticBezierTo(x + 6, y0 + 4, x, y0 - 2));
      }
    case DoodleProp.star:
      pen.shape(starPath(Offset(50, h / 2), 46, 20), ink.accent2);
    case DoodleProp.sparkle:
      pen.shape(sparklePath(Offset(50, h / 2), 48), ink.accent2);
    case DoodleProp.wifi:
      final cy = h / 2 + 26;
      for (final rr in [16.0, 34.0, 52.0]) {
        pen.line(
            Path()..addArc(Rect.fromCircle(center: Offset(50, cy), radius: rr), -2.36, 1.57),
            width: pen.lw * 3.2,
            color: ink.accent);
      }
      pen.dot(Offset(50, cy), 7, ink.accent);
  }
  c.restore();
}

/// قلب.
Path _heartPath(Offset c, double size) {
  final s = size / 100;
  return Path()
    ..moveTo(c.dx, c.dy + 38 * s)
    ..cubicTo(c.dx - 60 * s, c.dy - 2 * s, c.dx - 36 * s, c.dy - 52 * s,
        c.dx, c.dy - 22 * s)
    ..cubicTo(c.dx + 36 * s, c.dy - 52 * s, c.dx + 60 * s, c.dy - 2 * s,
        c.dx, c.dy + 38 * s)
    ..close();
}

Path heartPath(Offset c, double size) => _heartPath(c, size);

/// نجمة خماسية.
Path starPath(Offset c, double r, double inner) {
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5;
    final rr = i.isEven ? r : inner;
    final o = Offset(c.dx + math.cos(a) * rr, c.dy + math.sin(a) * rr);
    if (i == 0) {
      p.moveTo(o.dx, o.dy);
    } else {
      p.lineTo(o.dx, o.dy);
    }
  }
  return p..close();
}

/// لمعة رباعية بأطراف منحنية.
Path sparklePath(Offset c, double r) {
  final k = r * 0.18;
  return Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx + k, c.dy - k, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx + k, c.dy + k, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx - k, c.dy + k, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx - k, c.dy - k, c.dx, c.dy - r)
    ..close();
}

/// نجمة أو لمعة جاهزة بحد أسود (بالبكسل).
void drawStar(Canvas c, Offset at, double r, Color fill, Color line, double lw,
    {bool sparkle = false}) {
  final p = sparkle ? sparklePath(at, r) : starPath(at, r, r * 0.46);
  c.drawPath(p, Paint()..color = fill);
  c.drawPath(
      p,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = lw
        ..strokeJoin = StrokeJoin.round);
}

void drawHeart(Canvas c, Offset at, double size, Color fill, Color line, double lw) {
  final p = _heartPath(at, size);
  c.drawPath(p, Paint()..color = fill);
  c.drawPath(
      p,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = lw
        ..strokeJoin = StrokeJoin.round);
}

// ---------------- الأسهم المرسومة باليد ----------------

/// سهم مرسوم باليد من [from] إلى [to]. [bend] موجب أو سالب لاتجاه الانحناء.
void drawDoodleArrow(
  Canvas c,
  Offset from,
  Offset to,
  ArrowStyle style,
  Color color,
  double width, {
  double bend = 1,
}) {
  final d = to - from;
  final len = d.distance;
  if (len < 1) return;
  final u = d / len;
  final n = Offset(-u.dy, u.dx) * bend;
  final paint = Paint()
    ..isAntiAlias = true
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Offset at(double along, double side) => from + u * along + n * side;

  final path = Path();
  late Offset tangent;
  switch (style) {
    case ArrowStyle.swoosh || ArrowStyle.dotted:
      final c1 = at(len * 0.25, len * 0.38);
      final c2 = at(len * 0.7, len * 0.32);
      path
        ..moveTo(from.dx, from.dy)
        ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, to.dx, to.dy);
      tangent = to - c2;
    case ArrowStyle.loop:
      // منحنى فيه لفّة بالنص (سيكلويد ممدود).
      final r = len * 0.23;
      const steps = 120;
      Offset pt(double t) => at(
          len * t + r * math.sin(2 * math.pi * t),
          r * (1 - math.cos(2 * math.pi * t)) +
              len * 0.14 * math.sin(math.pi * t));
      final p0 = pt(0);
      path.moveTo(p0.dx, p0.dy);
      for (var i = 1; i <= steps; i++) {
        final p = pt(i / steps);
        path.lineTo(p.dx, p.dy);
      }
      tangent = pt(1) - pt(0.97);
    case ArrowStyle.zigzag:
      const zz = 5;
      final amp = math.min(len * 0.07, width * 6);
      path.moveTo(from.dx, from.dy);
      for (var i = 1; i <= zz; i++) {
        final t = i / (zz + 1.4);
        final p = at(len * t, (i.isOdd ? amp : -amp) + len * 0.08 * math.sin(math.pi * t));
        path.lineTo(p.dx, p.dy);
      }
      path.lineTo(to.dx, to.dy);
      final last = at(len * zz / (zz + 1.4), 0);
      tangent = to - last;
    case ArrowStyle.squiggle:
      const steps = 80;
      final amp = math.min(len * 0.05, width * 4);
      Offset pt(double t) => at(
          len * t,
          math.sin(t * math.pi * 5) * amp * (1 - t) +
              len * 0.2 * math.sin(math.pi * t));
      path.moveTo(from.dx, from.dy);
      for (var i = 1; i <= steps; i++) {
        final p = pt(i / steps);
        path.lineTo(p.dx, p.dy);
      }
      tangent = pt(1) - pt(0.96);
  }

  if (style == ArrowStyle.dotted) {
    final dot = Paint()
      ..isAntiAlias = true
      ..color = color;
    for (final m in path.computeMetrics()) {
      final step = width * 2.6;
      for (var dd = 0.0; dd < m.length - width * 3; dd += step) {
        final pos = m.getTangentForOffset(dd)?.position;
        if (pos != null) c.drawCircle(pos, width * 0.62, dot);
      }
    }
  } else {
    c.drawPath(path, paint);
  }

  // رأس السهم.
  final tl = tangent.distance;
  if (tl < 0.001) return;
  final tu = tangent / tl;
  final head = width * 5.2;
  for (final a in [0.55, -0.55]) {
    final ca = math.cos(a), sa = math.sin(a);
    final back = Offset(-(tu.dx * ca - tu.dy * sa), -(tu.dx * sa + tu.dy * ca));
    final p2 = to + back * head;
    c.drawPath(
        Path()
          ..moveTo(to.dx, to.dy)
          ..quadraticBezierTo(
              to.dx + back.dx * head * 0.5 + back.dy * head * 0.06,
              to.dy + back.dy * head * 0.5 - back.dx * head * 0.06,
              p2.dx,
              p2.dy),
        paint);
  }
}

/// خطوط صغيرة "بتلمع" حول نقطة (مثل رسومات اليد).
void drawBurst(Canvas c, Offset center, double r, Color color, double width,
    {double start = -2.4, double sweep = 1.6, int count = 3}) {
  final p = Paint()
    ..isAntiAlias = true
    ..color = color
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;
  for (var i = 0; i < count; i++) {
    final a = start + sweep * (count == 1 ? 0 : i / (count - 1));
    c.drawLine(center + Offset(math.cos(a), math.sin(a)) * r,
        center + Offset(math.cos(a), math.sin(a)) * r * 1.45, p);
  }
}
