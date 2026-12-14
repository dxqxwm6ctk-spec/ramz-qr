import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

import '../data/qr_item.dart';

/// مصفوفة الرمز الجاهزة للرسم.
class QrMatrix {
  final int size;
  final List<List<bool>> dark;
  QrMatrix(this.size, this.dark);

  /// يرجّع null إذا كان النص طويلًا جدًا.
  static QrMatrix? tryCreate(String data) {
    try {
      final code = QrCode.fromData(
        data: data,
        errorCorrectLevel: QrErrorCorrectLevel.M,
      );
      final img = QrImage(code);
      final n = img.moduleCount;
      return QrMatrix(
        n,
        List.generate(n, (r) => List.generate(n, (c) => img.isDark(r, c))),
      );
    } catch (_) {
      return null;
    }
  }
}

/// يرسم الرمز بالشكل واللون المختار.
/// مربعات الزوايا الثلاثة تُرسم دائمًا كاملة حتى يبقى الرمز سهل القراءة.
class QrPainter extends CustomPainter {
  final QrMatrix matrix;
  final Color color;
  final QrShape shape;

  QrPainter({required this.matrix, required this.color, required this.shape});

  @override
  void paint(Canvas canvas, Size size) {
    final n = matrix.size;
    final m = size.shortestSide / n;
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true;

    bool inFinder(int r, int c) =>
        (r < 7 && c < 7) || (r < 7 && c >= n - 7) || (r >= n - 7 && c < 7);

    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (inFinder(r, c) || !matrix.dark[r][c]) continue;
        final rect = Rect.fromLTWH(c * m, r * m, m, m);
        switch (shape) {
          case QrShape.square:
            // تكبير بسيط لمنع الخطوط الرفيعة بين المربعات.
            canvas.drawRect(rect.inflate(0.25), paint);
          case QrShape.round:
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                  rect.deflate(m * 0.04), Radius.circular(m * 0.3)),
              paint,
            );
          case QrShape.dot:
            canvas.drawCircle(rect.center, m * 0.5, paint);
        }
      }
    }

    final outerR = switch (shape) {
      QrShape.square => 0.0,
      QrShape.round => m * 1.6,
      QrShape.dot => m * 1.6,
    };
    final innerR = switch (shape) {
      QrShape.square => 0.0,
      QrShape.round => m * 0.8,
      QrShape.dot => m * 0.8,
    };
    for (final o in [
      Offset.zero,
      Offset((n - 7) * m, 0),
      Offset(0, (n - 7) * m)
    ]) {
      final outer = RRect.fromRectAndRadius(
        Rect.fromLTWH(o.dx, o.dy, 7 * m, 7 * m),
        Radius.circular(outerR),
      );
      final hole = RRect.fromRectAndRadius(
        Rect.fromLTWH(o.dx + m, o.dy + m, 5 * m, 5 * m),
        Radius.circular(outerR * 0.6),
      );
      canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRRect(outer)
          ..addRRect(hole),
        paint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(o.dx + 2 * m, o.dy + 2 * m, 3 * m, 3 * m),
          Radius.circular(innerR),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(QrPainter old) =>
      old.matrix != matrix || old.color != color || old.shape != shape;
}

/// عرض رمز QR داخل مساحة مربعة.
class QrView extends StatelessWidget {
  final String data;
  final Color color;
  final QrShape shape;
  final String? semanticLabel;

  const QrView({
    super.key,
    required this.data,
    required this.color,
    required this.shape,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final matrix = QrMatrix.tryCreate(data);
    if (matrix == null) {
      return Center(
        child: Text(
          'النص طويل جدًا',
          textAlign: TextAlign.center,
          style: TextStyle(color: color, fontSize: 12),
        ),
      );
    }
    return Semantics(
      label: semanticLabel ?? 'رمز QR',
      image: true,
      child: AspectRatio(
        aspectRatio: 1,
        child: CustomPaint(
          painter: QrPainter(matrix: matrix, color: color, shape: shape),
        ),
      ),
    );
  }
}

/// يحوّل الرمز إلى صورة PNG (للحفظ والمشاركة والطباعة).
Future<Uint8List?> renderQrPng(QrItem item, {double size = 1024}) async {
  final matrix = QrMatrix.tryCreate(item.data);
  if (matrix == null) return null;
  final pal = item.palette;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final pad = size * 0.09;
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size, size),
      Radius.circular(size * 0.08),
    ),
    Paint()..color = pal.bg,
  );
  canvas.save();
  canvas.translate(pad, pad);
  QrPainter(matrix: matrix, color: pal.fg, shape: item.shape)
      .paint(canvas, Size.square(size - pad * 2));
  canvas.restore();
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.round(), size.round());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return bytes?.buffer.asUint8List();
}
