import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../l10n.dart';
import '../theme.dart' show arDigits;
import '../widgets/qr_view.dart';
import 'brand_kit.dart';
import 'card_image.dart' show plainQrStyle;
import 'loyalty_store.dart';

/// مقاس صورة البطاقة (طولية، مناسبة لواتساب وشاشة الجوال).
const kLoyaltyCardSize = Size(1080, 1500);

const _lime = Color(0xFFC8F23C);
const _ink = Color(0xFF0B0E12);

TextStyle _font(double size, Color color, {FontWeight w = FontWeight.w400}) {
  try {
    return GoogleFonts.readexPro(
        fontSize: size, color: color, fontWeight: w, height: 1.3);
  } catch (_) {
    return TextStyle(fontSize: size, color: color, fontWeight: w, height: 1.3);
  }
}

double _centered(Canvas c, String s, TextStyle style, double top, double width,
    {double maxW = 900, int maxLines = 2}) {
  if (s.trim().isEmpty) return 0;
  final tp = TextPainter(
    text: TextSpan(text: s.trim(), style: style),
    textAlign: TextAlign.center,
    textDirection: textDirFor(s),
    maxLines: maxLines,
    ellipsis: '…',
  )..layout(maxWidth: maxW);
  tp.paint(c, Offset((width - tp.width) / 2, top));
  final h = tp.height;
  tp.dispose();
  return h;
}

void _icon(Canvas c, IconData icon, Offset center, double size, Color color) {
  final tp = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size,
          color: color,
          height: 1),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  tp.dispose();
}

/// سطر الهدية: "كل ٦ أختام = قهوة مجانًا".
String loyaltyRewardLine(LoyaltyProgram p) {
  final r = p.reward.trim().isEmpty ? tr('هدية', 'a reward') : p.reward.trim();
  return tr('كل ${arDigits('${p.goal}')} أختام = $r',
      'Every ${p.goal} stamps = $r');
}

/// يرسم بطاقة الزبون بمقاس [kLoyaltyCardSize] (بنكبّرها أو نصغّرها حسب [size]).
void paintLoyaltyCard(
    Canvas canvas, Size size, LoyaltyProgram p, LoyaltyCustomer cu) {
  final k = size.width / kLoyaltyCardSize.width;
  canvas.save();
  canvas.scale(k);
  const s = kLoyaltyCardSize;
  final brand = BrandKit.instance;
  final band = brand.active ? brand.primary : _ink;
  final onBand = band.computeLuminance() > .5 ? _ink : Colors.white;

  canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFF4F6EF));
  final card = RRect.fromRectAndRadius(
      Rect.fromLTWH(50, 50, s.width - 100, s.height - 100),
      const Radius.circular(56));
  canvas.drawRRect(card, Paint()..color = Colors.white);
  canvas.save();
  canvas.clipRRect(card);
  canvas.drawRect(Rect.fromLTWH(50, 50, s.width - 100, 330), Paint()..color = band);
  canvas.restore();

  var y = 100.0;
  y += _centered(canvas, tr('بطاقة ولاء', 'Loyalty card'),
      _font(32, onBand.withValues(alpha: .7), w: FontWeight.w600), y, s.width);
  y += 6;
  y += _centered(canvas, p.shopName.isEmpty ? tr('محلك', 'Your shop') : p.shopName,
      _font(64, onBand, w: FontWeight.w700), y, s.width,
      maxW: 880, maxLines: 1);
  y += 10;
  _centered(canvas, loyaltyRewardLine(p), _font(34, _lime, w: FontWeight.w600), y,
      s.width,
      maxW: 880, maxLines: 1);

  // الأختام.
  final goal = p.goal;
  final perRow = goal <= 5 ? goal : (goal <= 10 ? 5 : (goal <= 12 ? 6 : 7));
  final rows = (goal / perRow).ceil();
  final areaTop = 420.0, areaH = 420.0;
  final cell = math.min(140.0, math.min(860 / perRow, areaH / rows));
  final r = cell * 0.4;
  final gridW = cell * perRow;
  final gridH = cell * rows;
  final ox = (s.width - gridW) / 2;
  final oy = areaTop + (areaH - gridH) / 2;
  for (var i = 0; i < goal; i++) {
    final row = i ~/ perRow, col = i % perRow;
    // بالعربي الأختام بتنعبّى من اليمين.
    final cx = isEn ? col : perRow - 1 - col;
    final center = Offset(ox + cell * cx + cell / 2, oy + cell * row + cell / 2);
    final filled = i < cu.stamps;
    final last = i == goal - 1;
    if (filled) {
      canvas.drawCircle(center, r, Paint()..color = _lime);
      _icon(canvas, last ? Icons.card_giftcard_rounded : Icons.check_rounded,
          center, r * 1.15, _ink);
    } else {
      canvas.drawCircle(
          center,
          r,
          Paint()
            ..color = const Color(0xFFD5D9DF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5);
      if (last) {
        _icon(canvas, Icons.card_giftcard_rounded, center, r * 1.05,
            const Color(0xFFB4BAC2));
      }
    }
  }
  final ready = cu.stamps >= goal;
  _centered(
      canvas,
      ready
          ? tr('الهدية جاهزة!', 'Your reward is ready!')
          : tr('${arDigits('${cu.stamps}')} من ${arDigits('$goal')}',
              '${cu.stamps} of $goal'),
      _font(36, ready ? const Color(0xFF2E7D32) : const Color(0xFF6B727C),
          w: FontWeight.w600),
      areaTop + areaH + 6,
      s.width);

  // الرمز.
  const qrSize = 360.0;
  final qrRect = Rect.fromLTWH((s.width - qrSize) / 2, 940, qrSize, qrSize);
  canvas.drawRRect(
      RRect.fromRectAndRadius(qrRect.inflate(22), const Radius.circular(24)),
      Paint()..color = Colors.white);
  canvas.drawRRect(
      RRect.fromRectAndRadius(qrRect.inflate(22), const Radius.circular(24)),
      Paint()
        ..color = const Color(0xFFE3E6EA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3);
  final m = QrMatrix.tryCreate(loyaltyCardData(p, cu));
  if (m != null) {
    canvas.save();
    canvas.clipRect(qrRect);
    paintQrCode(canvas, qrRect, m, plainQrStyle);
    canvas.restore();
  }
  _centered(canvas, cu.name, _font(44, _ink, w: FontWeight.w700), 1330, s.width,
      maxW: 860, maxLines: 1);
  canvas.restore();
}

/// صورة PNG للبطاقة (للمشاركة مع الزبون).
Future<Uint8List?> renderLoyaltyCardPng(LoyaltyProgram p, LoyaltyCustomer c) async {
  try {
    await GoogleFonts.pendingFonts([
      GoogleFonts.readexPro(),
      GoogleFonts.readexPro(fontWeight: FontWeight.w600),
      GoogleFonts.readexPro(fontWeight: FontWeight.w700),
    ]);
  } catch (_) {}
  final rec = ui.PictureRecorder();
  paintLoyaltyCard(Canvas(rec), kLoyaltyCardSize, p, c);
  final pic = rec.endRecording();
  final img = await pic.toImage(
      kLoyaltyCardSize.width.round(), kLoyaltyCardSize.height.round());
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  pic.dispose();
  return data?.buffer.asUint8List();
}

/// البطاقة كودجت.
class LoyaltyCardView extends StatelessWidget {
  const LoyaltyCardView(
      {super.key, required this.program, required this.customer});
  final LoyaltyProgram program;
  final LoyaltyCustomer customer;

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: kLoyaltyCardSize.width / kLoyaltyCardSize.height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: CustomPaint(
            painter: _CardPainter(program, customer, customer.stamps),
          ),
        ),
      );
}

class _CardPainter extends CustomPainter {
  _CardPainter(this.p, this.c, this.stamps);
  final LoyaltyProgram p;
  final LoyaltyCustomer c;
  final int stamps;
  @override
  void paint(Canvas canvas, Size size) => paintLoyaltyCard(canvas, size, p, c);
  @override
  bool shouldRepaint(_CardPainter o) => true;
}
