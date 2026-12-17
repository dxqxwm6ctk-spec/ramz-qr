import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:barcode/barcode.dart';
import 'package:flutter/painting.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../l10n.dart';
import '../theme.dart' show arDigits;
import 'attendance_store.dart';
import 'treasure_hunt.dart';

/// نوع الخط بالـ PDF.
enum PdfFont { regular, bold, display }

/// نص مرسوم كصورة جاهز للـ PDF.
class PdfLabel {
  final pw.ImageProvider? image;
  final double width, height;
  const PdfLabel(this.image, this.width, this.height);

  /// ودجت جديدة كل مرة (ودجتات pdf ما بتنعاد استعمالها بأكثر من مكان).
  pw.Widget widget() => image == null
      ? pw.SizedBox(width: width, height: height)
      : pw.Image(image!, width: width, height: height);
}

/// يرسم النصوص بمحرّك فلاتر (نفس خط التطبيق Readex Pro وتشكيل عربي صحيح
/// من اليمين لليسار) ويحطها بالـ PDF كصور عالية الدقة.
///
/// ليش مش نص PDF عادي؟ مكتبة pdf بتحوّل العربي لـ"أشكال العرض"
/// (Presentation Forms) وخطوطنا ما فيها هالأشكال، فكان النص بيطلع غلط.
class PdfTextKit {
  PdfTextKit({this.scale = 4});

  /// بكسل لكل نقطة (٤ ≈ ٢٩٠ نقطة بالإنش، ممتاز للطباعة).
  final double scale;
  final _cache = <String, PdfLabel>{};
  bool _fontsReady = false;

  TextStyle _style(PdfFont font, double size, Color color, double spacing) {
    final base = switch (font) {
      PdfFont.regular => _gf(FontWeight.w400),
      PdfFont.bold => _gf(FontWeight.w700),
      PdfFont.display => const TextStyle(fontFamily: 'Lalezar'),
    };
    return base.copyWith(
      fontSize: size * scale,
      color: color,
      height: font == PdfFont.display ? 1.15 : 1.35,
      letterSpacing: spacing * scale,
    );
  }

  static TextStyle _gf(FontWeight w) {
    try {
      return GoogleFonts.readexPro(fontWeight: w);
    } catch (_) {
      return TextStyle(fontWeight: w);
    }
  }

  Future<void> _ensureFonts() async {
    if (_fontsReady) return;
    _fontsReady = true;
    try {
      await GoogleFonts.pendingFonts([
        _gf(FontWeight.w400),
        _gf(FontWeight.w700),
      ]);
    } catch (_) {
      // بدون الخط: فلاتر بيستعمل خط الجهاز.
    }
  }

  /// يجهّز نص ويرجّع صورته ومقاسه بالنقاط.
  Future<PdfLabel> render(
    String text, {
    double size = 10,
    PdfFont font = PdfFont.regular,
    Color color = const Color(0xFF000000),
    double maxWidth = 200,
    int maxLines = 2,
    TextAlign align = TextAlign.center,
    double letterSpacing = 0,
  }) async {
    final t = text.trim();
    if (t.isEmpty) return const PdfLabel(null, 0, 0);
    final key = [
      t, size, font.index, color.toARGB32(), maxWidth, maxLines,
      align.index, letterSpacing
    ].join('\u0001');
    final hit = _cache[key];
    if (hit != null) return hit;
    await _ensureFonts();

    final arabic = _arabic(t);
    final tp = TextPainter(
      text: TextSpan(text: t, style: _style(font, size, color, letterSpacing)),
      textAlign: align,
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      maxLines: maxLines,
      ellipsis: '…',
      textWidthBasis: TextWidthBasis.longestLine,
    )..layout(maxWidth: maxWidth * scale);
    final w = tp.width.ceil().clamp(1, 8000);
    final h = tp.height.ceil().clamp(1, 8000);
    final rec = ui.PictureRecorder();
    tp.paint(Canvas(rec), Offset.zero);
    tp.dispose();
    final pic = rec.endRecording();
    final img = await pic.toImage(w, h);
    final data = await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    img.dispose();
    pic.dispose();
    final label = data == null
        ? PdfLabel(null, w / scale, h / scale)
        : PdfLabel(
            pw.RawImage(
                bytes: data.buffer.asUint8List(), width: w, height: h),
            w / scale,
            h / scale);
    return _cache[key] = label;
  }
}

bool _arabic(String s) => RegExp(r'[؀-ۿ]').hasMatch(s);

final _qr = Barcode.qrCode(errorCorrectLevel: BarcodeQRCorrectionLevel.medium);

/// هل النص بيتسع برمز QR؟ (النصوص الطويلة جدًا ما بتتسع.)
bool qrFits(String data) {
  if (data.isEmpty) return false;
  try {
    _qr.make(data, width: 100, height: 100).length;
    return true;
  } catch (_) {
    return false;
  }
}

/// الرمز نفسه كرسم متّجه (حاد بأي حجم طباعة).
pw.Widget _qrBox(String data, double size) => qrFits(data)
    ? pw.BarcodeWidget(
        barcode: _qr,
        data: data,
        width: size,
        height: size,
        drawText: false,
      )
    : pw.Container(
        width: size,
        height: size,
        decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400)),
      );

const _margin = 24.0;
const _footerH = 18.0;
const _grey = Color(0xFF8A8F96);
const _ink = Color(0xFF0B0E12);
const _limePdf = PdfColor.fromInt(0xFFC8F23C);
const _inkPdf = PdfColor.fromInt(0xFF0B0E12);

List<List<T>> _chunks<T>(List<T> list, int size) => [
      for (var i = 0; i < list.length; i += size)
        list.sublist(i, i + size > list.length ? list.length : i + size),
    ];

/// تذييل الصفحة: "صنع بتطبيق رَمز" + العنوان + رقم الصفحة.
Future<List<pw.Widget Function()>> _footers(
    PdfTextKit kit, String title, int pages) async {
  final brand = await kit.render(tr('صنع بتطبيق رَمز', 'Made with Ramz'),
      size: 7.5, color: _grey, maxLines: 1, maxWidth: 160);
  final name = await kit.render(title,
      size: 7.5, color: _grey, maxLines: 1, maxWidth: 240);
  final out = <pw.Widget Function()>[];
  for (var p = 1; p <= pages; p++) {
    final pageNo = await kit.render(
        tr('صفحة ${arDigits(p)} من ${arDigits(pages)}', 'Page $p of $pages'),
        size: 7.5,
        color: _grey,
        maxLines: 1,
        maxWidth: 120);
    out.add(() => pw.SizedBox(
          height: _footerH,
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: isEn
                ? [
                    brand.widget(),
                    pw.Spacer(),
                    name.widget(),
                    pw.SizedBox(width: 10),
                    pageNo.widget(),
                  ]
                : [
                    pageNo.widget(),
                    pw.SizedBox(width: 10),
                    name.widget(),
                    pw.Spacer(),
                    brand.widget(),
                  ],
          ),
        ));
  }
  return out;
}

/// ترتيب أعمدة الصف حسب اللغة (بالعربي أول عنصر على اليمين).
List<pw.Widget> _rowOrder(List<pw.Widget> cells) =>
    isEn ? cells : cells.reversed.toList();

// ───────────────────────── ورقة الرموز الكثيرة ─────────────────────────

/// تقسيمة الصفحة: أعمدة × صفوف.
enum SheetGrid {
  g2x3(2, 3),
  g3x4(3, 4),
  g4x5(4, 5),
  // ستيكرات: الرمز جنب الرقم/الاسم بدل ما يكون فوقه.
  s3x7(3, 7),
  s4x10(4, 10),
  s5x13(5, 13);

  final int cols, rows;
  const SheetGrid(this.cols, this.rows);
  int get perPage => cols * rows;
  String get label => '${arDigits(cols)}×${arDigits(rows)}';

  /// خانات عريضة وقصيرة (ورق ستيكرات).
  bool get sticker => rows > cols * 1.6;

  static const List<SheetGrid> sheets = [g2x3, g3x4, g4x5];
  static const List<SheetGrid> stickers = [s3x7, s4x10, s5x13];
}

/// رمز واحد بالورقة.
class SheetCode {
  final String data;
  final String label;

  /// رقم الصف (للترقيم بزاوية الخانة).
  final int number;
  const SheetCode(this.data, {this.label = '', this.number = 0});
}

/// ورقة A4 فيها شبكة رموز QR مع الاسم والرقم.
Future<Uint8List> buildQrSheetPdf(
  List<SheetCode> codes, {
  SheetGrid grid = SheetGrid.g3x4,
  bool showLabel = true,
  bool showNumber = false,
  bool cutLines = true,
  String title = '',
  PdfTextKit? kit,
}) async {
  final k = kit ?? PdfTextKit();
  final doc = pw.Document(title: title.isEmpty ? 'Ramz' : title, author: 'Ramz');
  final pages = _chunks(codes, grid.perPage);
  final format = PdfPageFormat.a4;
  final cellW = (format.width - _margin * 2) / grid.cols;
  final cellH = (format.height - _margin * 2 - _footerH) / grid.rows;
  final labelSize = switch (grid) {
    SheetGrid.g2x3 => 13.0,
    SheetGrid.g3x4 => 10.0,
    SheetGrid.g4x5 => 8.0,
    SheetGrid.s3x7 => 9.0,
    SheetGrid.s4x10 => 7.0,
    SheetGrid.s5x13 => 6.0,
  };
  final sticker = grid.sticker;
  final labelBox = labelSize * 1.35 * 2 + 2;
  final pad = sticker ? cellH * 0.1 : cellW * 0.09;
  final qrSize = sticker
      ? [cellH - pad * 2, cellW * 0.48].reduce((a, b) => a < b ? a : b)
      : [cellW - pad * 2, cellH - pad * 2 - (showLabel ? labelBox + 6 : 0)]
          .reduce((a, b) => a < b ? a : b);
  // عرض النص جنب الرمز بالستيكر.
  final textW = cellW - qrSize - pad * 3;

  // نجهّز كل النصوص أولًا (الرسم غير متزامن).
  final labels = <PdfLabel>[];
  final numbers = <PdfLabel>[];
  for (final c in codes) {
    labels.add(showLabel && c.label.isNotEmpty
        ? await k.render(c.label,
            size: labelSize,
            font: sticker ? PdfFont.regular : PdfFont.bold,
            color: sticker ? const Color(0xFF4A4F57) : const Color(0xFF000000),
            maxWidth: sticker ? textW : cellW - pad,
            align: sticker
                ? (isEn ? TextAlign.left : TextAlign.right)
                : TextAlign.center)
        : const PdfLabel(null, 0, 0));
    numbers.add(showNumber && c.number > 0
        ? sticker
            ? await k.render(arDigits('${c.number}'),
                size: labelSize * 1.7,
                font: PdfFont.bold,
                maxLines: 1,
                maxWidth: textW,
                align: isEn ? TextAlign.left : TextAlign.right)
            : await k.render(arDigits('#${c.number}'),
                size: labelSize * 0.8, color: _grey, maxLines: 1, maxWidth: 60)
        : const PdfLabel(null, 0, 0));
  }
  final footers = await _footers(k, title, pages.length);

  pw.Widget stickerCell(int i) {
    final code = codes[i];
    final text = pw.SizedBox(
      width: textW,
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        crossAxisAlignment:
            isEn ? pw.CrossAxisAlignment.start : pw.CrossAxisAlignment.end,
        children: [
          if (numbers[i].image != null) numbers[i].widget(),
          if (numbers[i].image != null && labels[i].image != null)
            pw.SizedBox(height: 2),
          if (labels[i].image != null) labels[i].widget(),
        ],
      ),
    );
    return pw.Container(
      width: cellW,
      height: cellH,
      padding: pw.EdgeInsets.all(pad),
      decoration: cutLines
          ? pw.BoxDecoration(
              border: pw.Border.all(
                  color: PdfColors.grey300,
                  width: 0.5,
                  style: pw.BorderStyle.dashed))
          : null,
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: _rowOrder([
          _qrBox(code.data, qrSize),
          pw.SizedBox(width: pad),
          text,
        ]),
      ),
    );
  }

  pw.Widget cell(int i) {
    if (sticker) return stickerCell(i);
    final code = codes[i];
    return pw.Container(
      width: cellW,
      height: cellH,
      decoration: cutLines
          ? pw.BoxDecoration(
              border: pw.Border.all(
                  color: PdfColors.grey300,
                  width: 0.5,
                  style: pw.BorderStyle.dashed))
          : null,
      child: pw.Stack(children: [
        pw.Center(
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              _qrBox(code.data, qrSize),
              if (showLabel) ...[
                pw.SizedBox(height: 6),
                pw.SizedBox(
                  width: cellW - pad,
                  height: labelBox,
                  child: pw.Align(
                      alignment: pw.Alignment.topCenter,
                      child: labels[i].widget()),
                ),
              ],
            ],
          ),
        ),
        if (numbers[i].image != null)
          pw.Positioned(
            top: 4,
            left: isEn ? 6 : null,
            right: isEn ? null : 6,
            child: numbers[i].widget(),
          ),
      ]),
    );
  }

  var offset = 0;
  for (var p = 0; p < pages.length; p++) {
    final start = offset;
    final count = pages[p].length;
    offset += count;
    doc.addPage(pw.Page(
      pageFormat: format,
      margin: const pw.EdgeInsets.all(_margin),
      build: (_) => pw.Column(children: [
        for (var r = 0; r < grid.rows; r++)
          pw.Row(
            children: _rowOrder([
              for (var c = 0; c < grid.cols; c++)
                r * grid.cols + c < count
                    ? cell(start + r * grid.cols + c)
                    : pw.SizedBox(width: cellW, height: cellH),
            ]),
          ),
        pw.Spacer(),
        footers[p](),
      ]),
    ));
  }
  return doc.save();
}

// ───────────────────────── تذاكر الحضور ─────────────────────────

/// تذاكر A4: ٨ بالصفحة (٢×٤)، على كل وحدة اسم الضيف ورمزه.
Future<Uint8List> buildTicketsPdf(
  AttendanceEvent event,
  List<Guest> guests, {
  PdfTextKit? kit,
}) async {
  final k = kit ?? PdfTextKit();
  const cols = 2, rows = 4;
  final doc = pw.Document(title: event.name, author: 'Ramz');
  final format = PdfPageFormat.a4;
  final cellW = (format.width - _margin * 2) / cols;
  final cellH = (format.height - _margin * 2 - _footerH) / rows;
  final qrSize = cellH * 0.62;
  final textW = cellW - 12 - 20 - qrSize - 10;
  final date =
      arDigits('${event.date.day}/${event.date.month}/${event.date.year}');
  final pages = _chunks(guests, cols * rows);

  final badge = await k.render(tr('تذكرة دخول', 'Admission ticket'),
      size: 8, font: PdfFont.bold, color: _ink, maxLines: 1, maxWidth: textW);
  final eventName = await k.render(event.name,
      size: 9, color: const Color(0xFF4A4F57), maxWidth: textW);
  final dateL = await k.render(date,
      size: 8, color: _grey, maxLines: 1, maxWidth: textW);
  final names = <PdfLabel>[
    for (final g in guests)
      await k.render(g.name, size: 14, font: PdfFont.bold, maxLines: 3,
          maxWidth: textW),
  ];
  final footers = await _footers(k, event.name, pages.length);

  pw.Widget ticket(int i) {
    final g = guests[i];
    final info = pw.SizedBox(
      width: textW,
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: pw.BoxDecoration(
                color: _limePdf, borderRadius: pw.BorderRadius.circular(6)),
            child: badge.widget(),
          ),
          pw.SizedBox(height: 8),
          eventName.widget(),
          pw.SizedBox(height: 8),
          names[i].widget(),
          pw.SizedBox(height: 8),
          dateL.widget(),
          pw.SizedBox(height: 2),
          // معرّف التذكرة حروف لاتينية: نص PDF عادي.
          pw.Text(g.ticketId,
              style: pw.TextStyle(
                  fontSize: 8, color: PdfColors.grey500, letterSpacing: 1.5)),
        ],
      ),
    );
    return pw.Container(
      width: cellW,
      height: cellH,
      padding: const pw.EdgeInsets.all(6),
      child: pw.Container(
        decoration: pw.BoxDecoration(
          border: pw.Border.all(
              color: PdfColors.grey400, width: 0.7, style: pw.BorderStyle.dashed),
          borderRadius: pw.BorderRadius.circular(10),
        ),
        padding: const pw.EdgeInsets.all(10),
        child: pw.Row(
          children: _rowOrder([
            _qrBox(event.ticketData(g), qrSize),
            pw.SizedBox(width: 10),
            info,
          ]),
        ),
      ),
    );
  }

  var offset = 0;
  for (var p = 0; p < pages.length; p++) {
    final start = offset;
    final count = pages[p].length;
    offset += count;
    doc.addPage(pw.Page(
      pageFormat: format,
      margin: const pw.EdgeInsets.all(_margin),
      build: (_) => pw.Column(children: [
        for (var r = 0; r < rows; r++)
          pw.Row(
            children: _rowOrder([
              for (var c = 0; c < cols; c++)
                r * cols + c < count
                    ? ticket(start + r * cols + c)
                    : pw.SizedBox(width: cellW, height: cellH),
            ]),
          ),
        pw.Spacer(),
        footers[p](),
      ]),
    ));
  }
  return doc.save();
}

// ───────────────────────── بطاقات لعبة الكنز ─────────────────────────

/// "المحطة ٣ من ٨"
String stationOf(int n, int total) =>
    tr('المحطة ${arDigits(n)} من ${arDigits(total)}', 'Station $n of $total');

/// بطاقات المحطات: [perPage] = ١ أو ٢ أو ٤ بالصفحة.
Future<Uint8List> buildHuntCardsPdf(
  TreasureHunt hunt, {
  int perPage = 2,
  PdfTextKit? kit,
}) async {
  final k = kit ?? PdfTextKit();
  final doc = pw.Document(title: hunt.title, author: 'Ramz');
  final format = PdfPageFormat.a4;
  final cols = perPage == 4 ? 2 : 1;
  final rows = perPage == 1 ? 1 : 2;
  final cellW = (format.width - _margin * 2) / cols;
  final cellH = (format.height - _margin * 2 - _footerH) / rows;
  final s = perPage == 1 ? 1.0 : (perPage == 2 ? 0.62 : 0.46);
  final inner = cellW - (8 * s + 2) * 2 - 32 * s;
  final qrSize = [cellW * 0.5, cellH * 0.36].reduce((a, b) => a < b ? a : b);
  final pages = _chunks(List.generate(hunt.total, (i) => i + 1), perPage);

  final title = await k.render(hunt.title,
      size: 16 * s + 3, color: const Color(0xFF4A4F57), maxLines: 1,
      maxWidth: inner);
  final bigNums = <PdfLabel>[];
  final stationLabels = <PdfLabel>[];
  for (var n = 1; n <= hunt.total; n++) {
    bigNums.add(await k.render(arDigits(n),
        size: 74 * s, font: PdfFont.display, color: _ink, maxLines: 1,
        maxWidth: 140 * s));
    stationLabels.add(await k.render(stationOf(n, hunt.total),
        size: 26 * s + 3, font: PdfFont.display, maxLines: 1, maxWidth: inner));
  }
  final scanNext = await k.render(
      tr('امسح الرمز بتطبيق رَمز ليظهرلك اللغز الجاي',
          'Scan with Ramz to reveal the next riddle'),
      size: 13 * s + 2, color: const Color(0xFF30353C), maxWidth: inner);
  final scanLast = await k.render(
      tr('آخر محطة! امسح الرمز بتطبيق رَمز وشوف الكنز',
          'Last station! Scan with Ramz to see the treasure'),
      size: 13 * s + 2, color: const Color(0xFF30353C), maxWidth: inner);
  final footers = await _footers(k, hunt.title, pages.length);

  pw.Widget card(int n) => pw.Container(
        width: cellW,
        height: cellH,
        padding: pw.EdgeInsets.all(8 * s + 2),
        child: pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _inkPdf, width: 2 * s + 0.5),
            borderRadius: pw.BorderRadius.circular(22 * s),
          ),
          padding: pw.EdgeInsets.all(16 * s),
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
            children: [
              if (title.image != null) title.widget(),
              pw.Container(
                width: 120 * s,
                height: 120 * s,
                alignment: pw.Alignment.center,
                decoration: const pw.BoxDecoration(
                    color: _limePdf, shape: pw.BoxShape.circle),
                child: bigNums[n - 1].widget(),
              ),
              stationLabels[n - 1].widget(),
              _qrBox(hunt.codeFor(n), qrSize),
              (n == hunt.total ? scanLast : scanNext).widget(),
            ],
          ),
        ),
      );

  for (var p = 0; p < pages.length; p++) {
    final chunk = pages[p];
    doc.addPage(pw.Page(
      pageFormat: format,
      margin: const pw.EdgeInsets.all(_margin),
      build: (_) => pw.Column(children: [
        for (var r = 0; r < rows; r++)
          pw.Row(
            children: _rowOrder([
              for (var c = 0; c < cols; c++)
                r * cols + c < chunk.length
                    ? card(chunk[r * cols + c])
                    : pw.SizedBox(width: cellW, height: cellH),
            ]),
          ),
        pw.Spacer(),
        footers[p](),
      ]),
    ));
  }
  return doc.save();
}
