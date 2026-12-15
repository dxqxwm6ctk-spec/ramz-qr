import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../l10n.dart';
import '../theme.dart';
import '../widgets/qr_view.dart';
import 'attendance_store.dart';
import 'qr_style.dart';
import 'sheet_pdf.dart' show stationOf;
import 'treasure_hunt.dart';

/// رمز أسود على أبيض بمربعات حادة: الأوضح للطباعة والمسح من شاشة ثانية.
const plainQrStyle = QrStyle(
  fg: Color(0xFF000000),
  bg: Color(0xFFFFFFFF),
  shape: QrShape.square,
  eyeShape: EyeShape.square,
);

TextStyle _font(double size, Color color, {FontWeight w = FontWeight.w400}) {
  try {
    return GoogleFonts.readexPro(
        fontSize: size, color: color, fontWeight: w, height: 1.3);
  } catch (_) {
    return TextStyle(fontSize: size, color: color, fontWeight: w, height: 1.3);
  }
}

/// يرسم نص بالنص (أفقيًا) ويرجّع ارتفاعه.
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

Future<void> _fonts() async {
  try {
    await GoogleFonts.pendingFonts([
      GoogleFonts.readexPro(),
      GoogleFonts.readexPro(fontWeight: FontWeight.w700),
    ]);
  } catch (_) {}
}

Future<Uint8List?> _toPng(ui.PictureRecorder rec, Size size) async {
  final pic = rec.endRecording();
  final img = await pic.toImage(size.width.round(), size.height.round());
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  pic.dispose();
  return data?.buffer.asUint8List();
}

void _qr(Canvas c, String data, Rect r) {
  final m = QrMatrix.tryCreate(data);
  if (m == null) return;
  c.drawRect(r.inflate(r.width * 0.06), Paint()..color = Colors.white);
  paintQrCode(c, r, m, plainQrStyle);
}

/// صورة تذكرة لضيف واحد (للمشاركة بواتساب مثلًا).
Future<Uint8List?> renderTicketPng(AttendanceEvent e, Guest g) async {
  await _fonts();
  const size = Size(1080, 1500);
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFF4F6EF));
  final card = RRect.fromRectAndRadius(
      Rect.fromLTWH(60, 60, size.width - 120, size.height - 120),
      const Radius.circular(56));
  c.drawRRect(card, Paint()..color = Colors.white);

  // الشريط الليموني فوق.
  c.save();
  c.clipRRect(card);
  c.drawRect(Rect.fromLTWH(60, 60, size.width - 120, 330),
      Paint()..color = AppColors.lime);
  c.restore();
  var y = 110.0;
  y += _centered(c, tr('تذكرة دخول', 'Admission ticket'),
      _font(34, AppColors.onLime.withValues(alpha: .7), w: FontWeight.w600),
      y, size.width);
  y += 10;
  y += _centered(c, e.name, _font(58, AppColors.onLime, w: FontWeight.w700), y,
      size.width,
      maxW: 860);
  _centered(
      c,
      arDigits('${e.date.day}/${e.date.month}/${e.date.year}'),
      _font(32, AppColors.onLime.withValues(alpha: .7)),
      330,
      size.width);

  _qr(c, e.ticketData(g), Rect.fromLTWH((size.width - 620) / 2, 450, 620, 620));
  var ny = 1130.0;
  ny += _centered(c, g.name, _font(64, const Color(0xFF0B0E12), w: FontWeight.w700),
      ny, size.width,
      maxW: 880);
  _centered(c, g.ticketId,
      _font(30, const Color(0xFF858D97)).copyWith(letterSpacing: 8), ny + 16,
      size.width);
  return _toPng(rec, size);
}

/// صورة بطاقة محطة لعبة الكنز.
Future<Uint8List?> renderHuntCardPng(TreasureHunt h, int n) async {
  await _fonts();
  const size = Size(1080, 1440);
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRect(Offset.zero & size, Paint()..color = AppColors.lime);
  final card = RRect.fromRectAndRadius(
      Rect.fromLTWH(60, 60, size.width - 120, size.height - 120),
      const Radius.circular(64));
  c.drawRRect(card, Paint()..color = Colors.white);

  var y = 120.0;
  if (h.title.trim().isNotEmpty) {
    y += _centered(c, h.title, _font(40, const Color(0xFF5C6570)), y,
        size.width,
        maxLines: 1);
    y += 20;
  }
  // دائرة الرقم.
  const r = 120.0;
  c.drawCircle(Offset(size.width / 2, y + r), r,
      Paint()..color = AppColors.lime);
  final numTp = TextPainter(
    text: TextSpan(
        text: arDigits(n),
        style: const TextStyle(
            fontFamily: 'Lalezar',
            fontSize: 150,
            height: 1.1,
            color: Color(0xFF0B0E12))),
    textDirection: TextDirection.ltr,
  )..layout();
  numTp.paint(c,
      Offset((size.width - numTp.width) / 2, y + r - numTp.height / 2));
  numTp.dispose();
  y += r * 2 + 30;
  y += _centered(
      c,
      stationOf(n, h.total),
      const TextStyle(
          fontFamily: 'Lalezar', fontSize: 64, color: Color(0xFF0B0E12)),
      y,
      size.width);
  y += 30;
  _qr(c, h.codeFor(n), Rect.fromLTWH((size.width - 560) / 2, y, 560, 560));
  y += 600;
  _centered(
      c,
      n == h.total
          ? tr('آخر محطة! امسح الرمز بتطبيق رَمز وشوف الكنز',
              'Last station! Scan with Ramz to see the treasure')
          : tr('امسح الرمز بتطبيق رَمز ليظهرلك اللغز الجاي',
              'Scan with Ramz to reveal the next riddle'),
      _font(36, const Color(0xFF2A313B)),
      y,
      size.width,
      maxW: 820);
  return _toPng(rec, size);
}
