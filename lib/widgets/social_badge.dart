import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/qr_content.dart';

/// يرسم شارة المنصة (دائرة بلونها وأيقونتها) داخل [rect].
/// [rounded]: مربع بزوايا بدل الدائرة.
void paintSocialBadge(Canvas canvas, Rect rect, SocialNet net,
    {bool rounded = false}) {
  final paint = Paint()..isAntiAlias = true;
  if (net.color2 != null) {
    paint.shader = ui.Gradient.linear(
        rect.bottomLeft, rect.topRight, [net.color, net.color2!]);
  } else {
    paint.color = net.color;
  }
  final s = rect.shortestSide;
  if (rounded) {
    canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(s * 0.26)), paint);
  } else {
    canvas.drawCircle(rect.center, s / 2, paint);
  }
  final icon = net.icon;
  final TextPainter tp;
  if (icon != null) {
    tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: s * 0.58,
          color: net.ink,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  } else {
    final g = net.glyph ?? net.name.characters.first;
    tp = TextPainter(
      text: TextSpan(
        text: g,
        style: TextStyle(
          fontSize: s * (g.length > 1 ? 0.44 : 0.52),
          fontWeight: FontWeight.w800,
          color: net.ink,
          height: 1,
          letterSpacing: -s * 0.01,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }
  tp.paint(canvas, rect.center - Offset(tp.width / 2, tp.height / 2));
}

/// شارة المنصة كودجت.
class SocialBadge extends StatelessWidget {
  final SocialNet net;
  final double size;
  final bool rounded;
  const SocialBadge(this.net, {super.key, this.size = 28, this.rounded = false});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _BadgePainter(net, rounded)),
      );
}

class _BadgePainter extends CustomPainter {
  final SocialNet net;
  final bool rounded;
  _BadgePainter(this.net, this.rounded);

  @override
  void paint(Canvas canvas, Size size) =>
      paintSocialBadge(canvas, Offset.zero & size, net, rounded: rounded);

  @override
  bool shouldRepaint(_BadgePainter old) =>
      old.net.id != net.id || old.rounded != rounded;
}
