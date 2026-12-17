part of 'poster_painter.dart';

// ======================= احترافي (برو) =======================
//
// قوالب نظيفة للمحلات والمشاريع: منيو، كرت شخصي، واي فاي، تقييم، تابعنا،
// روابطي، دعوة، دفع، للبيع، تذكرة. بدون شخصيات، بخطوط أنيقة وتباعد مرتب.
// الرمز دايمًا غامق على بطاقة فاتحة وبمنطقة هادئة حتى ينقرا.

const kSerifFont = 'Amiri';
const kSansFont = 'Readex';

/// نص بخط [family] داخل [box] بدون تصغير زيادة عن اللازم.
Rect _bt(
  _Ctx x,
  String s,
  Rect box, {
  required double size,
  String family = kSansFont,
  FontWeight weight = FontWeight.w400,
  Color? color,
  int lines = 1,
  double height = 1.3,
  Alignment align = Alignment.center,
}) =>
    x.text(_isolateLtr(s), box,
        maxSize: size,
        family: family,
        weight: weight,
        color: color,
        maxLines: lines,
        height: height,
        align: align);

/// سطر كله أرقام أو لاتيني (رقم هاتف، إيميل) بيضل مقروء صح جوّا نص عربي.
String _isolateLtr(String s) => s
    .split('\n')
    .map((l) => l.trim().isNotEmpty && !hasArabic(l) ? '\u2066$l\u2069' : l)
    .join('\n');

/// بطاقة بظل ناعم.
void _softCard(_Ctx x, Rect r, {double radius = 4, Color? color, double lift = 1}) {
  final u = x.u;
  final rr = RRect.fromRectAndRadius(r, Radius.circular(radius * u));
  x.c.drawRRect(
      rr.shift(Offset(0, 1.2 * u * lift)),
      Paint()
        ..color = Colors.black.withValues(alpha: x.pal.isDark ? .35 : .14)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2.6 * u * lift));
  x.c.drawRRect(rr, Paint()..color = color ?? x.pal.card);
}

/// بطاقة فيها الرمز بهامش أبيض.
Rect _codeCard(_Ctx x, Rect r, {double radius = 4, bool accentEdge = false}) {
  _softCard(x, r, radius: radius);
  if (accentEdge) {
    x.c.drawRRect(
        RRect.fromRectAndRadius(r.deflate(1.2 * x.u), Radius.circular((radius - 1) * x.u)),
        Paint()
          ..color = x.pal.accent.withValues(alpha: .55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = x.u * 0.35);
  }
  final plate = r.deflate(r.width * 0.07);
  x.code(plate);
  return plate;
}

/// خط رفيع بنصه معيّن صغير.
void _rule(_Ctx x, double cx, double y, double half, {Color? color}) {
  final u = x.u;
  final col = color ?? x.pal.accent;
  final p = Paint()
    ..color = col
    ..strokeWidth = u * 0.3;
  x.c.drawLine(Offset(cx - half, y), Offset(cx - 2 * u, y), p);
  x.c.drawLine(Offset(cx + 2 * u, y), Offset(cx + half, y), p);
  final d = Path()
    ..moveTo(cx, y - 1.1 * u)
    ..lineTo(cx + 1.1 * u, y)
    ..lineTo(cx, y + 1.1 * u)
    ..lineTo(cx - 1.1 * u, y)
    ..close();
  x.c.drawPath(d, Paint()..color = col);
}

/// زخرفة الزوايا الأربع (خطين رفيعين).
void _corners(_Ctx x, double inset, {double len = 9}) {
  final u = x.u;
  final p = Paint()
    ..color = x.pal.accent.withValues(alpha: .8)
    ..style = PaintingStyle.stroke
    ..strokeWidth = u * 0.35
    ..strokeCap = StrokeCap.round;
  final l = len * u, i = inset * u, g = 1.4 * u;
  for (final (sx, sy) in [(1.0, 1.0), (-1.0, 1.0), (1.0, -1.0), (-1.0, -1.0)]) {
    final ox = sx > 0 ? i : x.w - i;
    final oy = sy > 0 ? i : x.h - i;
    for (final k in [0.0, g]) {
      x.c.drawPath(
          Path()
            ..moveTo(ox + sx * k, oy + sy * (l - k))
            ..lineTo(ox + sx * k, oy + sy * k)
            ..lineTo(ox + sx * (l - k), oy + sy * k),
          p);
    }
  }
}

/// إطار مزدوج رفيع حول الصفحة.
void _doubleFrame(_Ctx x, double inset) {
  final u = x.u;
  final p = Paint()
    ..color = x.pal.accent.withValues(alpha: .75)
    ..style = PaintingStyle.stroke
    ..strokeWidth = u * 0.3;
  final r1 = (Offset.zero & x.size).deflate(inset * u);
  x.c.drawRect(r1, p);
  x.c.drawRect(r1.deflate(1.3 * u), p..strokeWidth = u * 0.18);
}

/// نجمة خماسية نظيفة.
Path _starPath(Offset c, double r) {
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final rr = i.isEven ? r : r * 0.45;
    final a = -math.pi / 2 + i * math.pi / 5;
    final pt = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
    i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
  }
  return p..close();
}

/// أيقونة واي فاي (أقواس ونقطة).
void _wifiGlyph(_Ctx x, Offset c, double r, Color col) {
  final p = Paint()
    ..color = col
    ..style = PaintingStyle.stroke
    ..strokeWidth = r * 0.16
    ..strokeCap = StrokeCap.round;
  for (final k in [1.0, 0.68, 0.36]) {
    x.c.drawArc(Rect.fromCircle(center: c, radius: r * k), -math.pi * 0.78,
        math.pi * 0.56, false, p);
  }
  x.c.drawCircle(c - Offset(0, -r * 0.02), r * 0.1, Paint()..color = col);
}

/// الشعار (إذا المستخدم حطّه) بدائرة، ويرجّع الارتفاع اللي أخذه.
double _bizLogo(_Ctx x, Offset center, double d) {
  if (x.logo == null || !x.o.showLogo || !x.t.supportsLogo) return 0;
  x.logoSlot(Rect.fromCenter(center: center, width: d, height: d));
  return d;
}

/// منصات التواصل اللي بنعرضها حسب نوع الرمز.
(List<SocialNet>, String) _socialOf(_Ctx x) {
  final it = x.item;
  if (it.type == QrType.links) {
    final l = LinkEntry.decode(it.fields['links']);
    if (l.isNotEmpty) {
      return ([for (final e in l) e.net], (it.fields['main'] ?? it.title).trim());
    }
  }
  if (it.type == QrType.social) {
    final n = SocialNet.byId(it.fields['network'] ?? '');
    return ([n], n.handleFor(it.fields['main'] ?? it.display));
  }
  final host = Uri.tryParse(it.data.trim())?.host ?? '';
  final n = SocialNet.byHost(host);
  if (n != null) {
    final seg = Uri.parse(it.data.trim()).pathSegments.where((s) => s.isNotEmpty);
    return ([n], seg.isEmpty ? '' : n.handleFor(seg.last));
  }
  return (
    [for (final id in ['instagram', 'tiktok', 'snapchat', 'facebook']) SocialNet.byId(id)],
    ''
  );
}

// ---------------- ١) منيو / طاولة ----------------

void _bizMenu(_Ctx x) {
  final u = x.u;
  _corners(x, 5);
  var y = 9 * u;
  final lg = _bizLogo(x, Offset(50 * u, y + 6 * u), 12 * u);
  if (lg > 0) y += lg + 2.5 * u;
  final shop = x.o.shopName.trim();
  if (shop.isNotEmpty) {
    final r = _bt(x, shop, Rect.fromLTWH(10 * u, y, 80 * u, 11 * u),
        size: 9.5 * u, family: kSerifFont, weight: FontWeight.w700, height: 1.25);
    y = r.bottom + 2 * u;
  }
  _rule(x, 50 * u, y + 1 * u, 18 * u);
  y += 4 * u;
  final hr = _bt(x, x.o.header, Rect.fromLTWH(10 * u, y, 80 * u, 12 * u),
      size: 11 * u, family: kSerifFont, weight: FontWeight.w700, color: x.pal.accent, height: 1.2);
  y = (x.o.header.trim().isEmpty ? y : hr.bottom) + 4 * u;

  final footerH = x.o.footer.trim().isEmpty ? 0.0 : 9 * u;
  final capH = 7 * u;
  final bottom = x.h - 9 * u - footerH;
  final side = math.min(58 * u, bottom - y - capH - 4 * u);
  final card = Rect.fromCenter(
      center: Offset(50 * u, y + side / 2 + (bottom - y - capH - 4 * u - side) / 2),
      width: side,
      height: side);
  _codeCard(x, card, radius: 3.5, accentEdge: true);
  _bt(x, x.o.caption, Rect.fromLTWH(10 * u, card.bottom + 2.5 * u, 80 * u, capH),
      size: 4.2 * u, color: x.pal.text.withValues(alpha: .85));
  if (footerH > 0) {
    _bt(x, x.o.footer, Rect.fromLTWH(10 * u, x.h - 8 * u - footerH, 80 * u, footerH),
        size: 5 * u, family: kSerifFont, color: x.pal.text.withValues(alpha: .75));
  }
}

// ---------------- ٢) كرت شخصي ----------------

void _bizCard(_Ctx x) {
  final u = x.u;
  final rtl = hasArabic('${x.o.shopName}${x.o.header}${x.o.footer}');
  // شريط لون جانبي.
  final bar = rtl ? Rect.fromLTWH(x.w - 2.2 * u, 0, 2.2 * u, x.h) : Rect.fromLTWH(0, 0, 2.2 * u, x.h);
  x.c.drawRect(bar, Paint()..color = x.pal.accent);
  final codeSide = x.h - 14 * u;
  final codeR = rtl
      ? Rect.fromLTWH(7 * u, 7 * u, codeSide, codeSide)
      : Rect.fromLTWH(x.w - 7 * u - codeSide, 7 * u, codeSide, codeSide);
  _codeCard(x, codeR, radius: 3);
  final tl = rtl ? codeR.right + 6 * u : 8 * u;
  final tr_ = rtl ? x.w - 8 * u : codeR.left - 6 * u;
  final tw = tr_ - tl;
  final al = rtl ? Alignment.centerRight : Alignment.centerLeft;
  var y = 9 * u;
  final lg = x.logo != null && x.o.showLogo && x.t.supportsLogo;
  if (lg) {
    final d = 10 * u;
    x.logoSlot(Rect.fromLTWH(rtl ? tr_ - d : tl, y, d, d));
    y += d + 2.5 * u;
  }
  final nr = _bt(x, x.o.shopName, Rect.fromLTWH(tl, y, tw, 9 * u),
      size: 7.5 * u, weight: FontWeight.w700, align: al, height: 1.2);
  y = (x.o.shopName.trim().isEmpty ? y : nr.bottom) + 1 * u;
  final hr = _bt(x, x.o.header, Rect.fromLTWH(tl, y, tw, 6 * u),
      size: 4.2 * u, weight: FontWeight.w500, color: x.pal.accent, align: al);
  y = (x.o.header.trim().isEmpty ? y : hr.bottom) + 3 * u;
  x.c.drawLine(Offset(rtl ? tr_ - 12 * u : tl, y), Offset(rtl ? tr_ : tl + 12 * u, y),
      Paint()
        ..color = x.pal.text.withValues(alpha: .3)
        ..strokeWidth = u * 0.25);
  y += 3 * u;
  _bt(x, x.o.footer, Rect.fromLTWH(tl, y, tw, x.h - y - 6 * u),
      size: 3.6 * u, color: x.pal.text.withValues(alpha: .8), lines: 4, height: 1.55, align: Alignment(al.x, -1));
  // نص صغير تحت الرمز.
  _bt(x, x.o.caption, Rect.fromLTWH(codeR.left, codeR.bottom + 0.8 * u, codeR.width, 5 * u),
      size: 2.6 * u, color: x.pal.text.withValues(alpha: .6));
}

// ---------------- ٣) واي فاي ----------------

/// مقاس مربع: الرمز بجنب والنص بجنب، عشان الرمز يضل كبير.
/// بيرجع مستطيل عمود النص.
Rect _squareSplit(_Ctx x, {double radius = 4, bool accentRing = false}) {
  final u = x.u;
  final rtl = hasArabic('${x.o.header}${x.o.caption}${x.o.shopName}');
  final side = 50 * u;
  final codeLeft = rtl ? 6 * u : x.w - 6 * u - side;
  final card = Rect.fromLTWH(codeLeft, (x.h - side) / 2, side, side);
  if (accentRing) {
    x.c.drawRRect(RRect.fromRectAndRadius(card.inflate(1.4 * u), Radius.circular((radius + 1.2) * u)),
        Paint()..color = x.pal.accent);
  }
  _codeCard(x, card, radius: radius);
  final textLeft = rtl ? card.right + 4 * u : 6 * u;
  return Rect.fromLTWH(textLeft, 8 * u, 34 * u, x.h - 16 * u);
}

/// يرسم أسطر عمود النص بالترتيب ويوسّطها عموديًا.
void _column(_Ctx x, Rect box, List<(String, double, FontWeight, Color, int)> rows,
    {double gap = 2.5}) {
  final u = x.u;
  final live = rows.where((r) => r.$1.trim().isNotEmpty).toList();
  final hs = [for (final r in live) r.$2 * 1.35 * r.$5];
  final total = hs.fold<double>(0, (a, b) => a + b) + gap * u * (live.length - 1);
  var y = box.top + math.max(0, (box.height - total) / 2);
  for (final (i, r) in live.indexed) {
    _bt(x, r.$1, Rect.fromLTWH(box.left, y, box.width, hs[i]),
        size: r.$2, weight: r.$3, color: r.$4, lines: r.$5, height: 1.25);
    y += hs[i] + gap * u;
  }
}

void _bizWifi(_Ctx x) {
  final u = x.u;
  if (x.aspect < 1.2) {
    final col = _squareSplit(x);
    _wifiGlyph(x, Offset(col.center.dx, 22 * u), 9 * u, x.pal.accent);
    _column(x, Rect.fromLTRB(col.left, 26 * u, col.right, col.bottom), [
      (x.o.header, 7.5 * u, FontWeight.w700, x.pal.text, 2),
      (x.o.shopName, 4.4 * u, FontWeight.w600, x.pal.accent, 1),
      (x.o.caption, 3.6 * u, FontWeight.w400, x.pal.text.withValues(alpha: .85), 3),
      (x.o.footer, 3 * u, FontWeight.w400, x.pal.text.withValues(alpha: .6), 1),
    ]);
    return;
  }
  final story = x.aspect > 1.6;
  var y = (story ? 16 : 8) * u;
  _wifiGlyph(x, Offset(50 * u, y + 13 * u), 12 * u, x.pal.accent);
  y += 17 * u;
  final hr = _bt(x, x.o.header, Rect.fromLTWH(8 * u, y, 84 * u, 12 * u),
      size: 10 * u, weight: FontWeight.w700, height: 1.2);
  y = (x.o.header.trim().isEmpty ? y : hr.bottom) + 2 * u;
  final name = x.o.shopName.trim();
  if (name.isNotEmpty) {
    final tp = x.fit(name,
        maxW: 70 * u, maxH: 7 * u, maxSize: 4.6 * u, family: kSansFont, weight: FontWeight.w500, maxLines: 1);
    final pill = Rect.fromCenter(
        center: Offset(50 * u, y + 4.5 * u), width: tp.width + 10 * u, height: 8.5 * u);
    x.c.drawRRect(RRect.fromRectAndRadius(pill, Radius.circular(4.25 * u)),
        Paint()..color = x.pal.accent.withValues(alpha: .16));
    tp.paint(x.c, pill.center - Offset(tp.width / 2, tp.height / 2));
    y = pill.bottom + 4 * u;
  } else {
    y += 2 * u;
  }
  final capH = 12 * u;
  final footerH = x.o.footer.trim().isEmpty ? 0.0 : 7 * u;
  final bottom = x.h - (story ? 14 : 7) * u - footerH;
  final side = math.min(56 * u, bottom - y - capH - 3 * u);
  final card = Rect.fromLTWH(50 * u - side / 2, y, side, side);
  _codeCard(x, card, radius: 4);
  _bt(x, x.o.caption, Rect.fromLTWH(10 * u, card.bottom + 3 * u, 80 * u, capH),
      size: 4.3 * u, color: x.pal.text.withValues(alpha: .85), lines: 2, height: 1.45);
  if (footerH > 0) {
    _bt(x, x.o.footer, Rect.fromLTWH(10 * u, bottom + 1 * u, 80 * u, footerH),
        size: 3.4 * u, color: x.pal.text.withValues(alpha: .6));
  }
}

// ---------------- ٤) تقييم ----------------

void _bizReview(_Ctx x) {
  final u = x.u;
  final story = x.aspect > 1.6;
  var y = (story ? 14 : 8) * u;
  final lg = _bizLogo(x, Offset(50 * u, y + 6 * u), 12 * u);
  if (lg > 0) y += lg + 3 * u;
  final hr = _bt(x, x.o.header, Rect.fromLTWH(8 * u, y, 84 * u, 13 * u),
      size: 10.5 * u, weight: FontWeight.w700, height: 1.2);
  y = (x.o.header.trim().isEmpty ? y : hr.bottom) + 3 * u;
  for (var i = 0; i < 5; i++) {
    x.c.drawPath(_starPath(Offset(50 * u + (i - 2) * 9 * u, y + 3.5 * u), 3.6 * u),
        Paint()..color = x.pal.accent);
  }
  y += 11 * u;
  final capR = _bt(x, x.o.caption, Rect.fromLTWH(10 * u, y, 80 * u, 11 * u),
      size: 4.5 * u, color: x.pal.text.withValues(alpha: .85), lines: 2, height: 1.4);
  y = capR.bottom + 4 * u;
  final shopH = x.o.shopName.trim().isEmpty ? 0.0 : 8 * u;
  final footerH = x.o.footer.trim().isEmpty ? 0.0 : 7 * u;
  final bottom = x.h - (story ? 14 : 7) * u - footerH - shopH;
  final side = math.min(54 * u, bottom - y - 3 * u);
  final card = Rect.fromLTWH(50 * u - side / 2, y, side, side);
  _codeCard(x, card, radius: 4);
  var by = card.bottom + 3 * u;
  if (shopH > 0) {
    _bt(x, x.o.shopName, Rect.fromLTWH(10 * u, by, 80 * u, shopH),
        size: 5 * u, weight: FontWeight.w600);
    by += shopH;
  }
  if (footerH > 0) {
    _bt(x, x.o.footer, Rect.fromLTWH(10 * u, by, 80 * u, footerH),
        size: 3.6 * u, color: x.pal.text.withValues(alpha: .6));
  }
}

// ---------------- ٥) تابعنا ----------------

void _bizSocial(_Ctx x) {
  final u = x.u;
  final (nets, handle0) = _socialOf(x);
  final handle = x.o.shopName.trim().isNotEmpty ? x.o.shopName.trim() : handle0;
  final hasHeader = x.o.header.trim().isNotEmpty;
  final shown = nets.take(6).toList();
  final bs = 9.5 * u, gap = 3 * u, capH = 9 * u;
  // نحسب طول المحتوى أول، وبعدين نوسّطه عموديًا بأي مقاس.
  final fixed = (hasHeader ? 17 * u : 0) +
      bs + 3 * u +
      (handle.isNotEmpty ? 12 * u : 2 * u) +
      3 * u + capH;
  final side = math.min(72 * u, x.h - 14 * u - fixed);
  var y = math.max(5 * u, (x.h - fixed - side) / 2);
  if (hasHeader) {
    final hr = _bt(x, x.o.header, Rect.fromLTWH(8 * u, y, 84 * u, 14 * u),
        size: 12 * u, weight: FontWeight.w700, height: 1.15);
    y = math.max(hr.bottom, y + 14 * u) + 3 * u;
  }
  final total = shown.length * bs + (shown.length - 1) * gap;
  for (final (i, n) in shown.indexed) {
    paintSocialBadge(x.c, Rect.fromLTWH(50 * u - total / 2 + i * (bs + gap), y, bs, bs), n);
  }
  y += bs + 3 * u;
  if (handle.isNotEmpty) {
    _bt(x, handle, Rect.fromLTWH(8 * u, y, 84 * u, 8 * u),
        size: 5.5 * u, weight: FontWeight.w600, color: x.pal.accent);
    y += 12 * u;
  } else {
    y += 2 * u;
  }
  final card = Rect.fromLTWH(50 * u - side / 2, y, side, side);
  _codeCard(x, card, radius: 5);
  _bt(x, x.o.caption, Rect.fromLTWH(10 * u, card.bottom + 3 * u, 80 * u, capH),
      size: 4.3 * u, color: x.pal.text.withValues(alpha: .85), lines: 2);
}

void _bizLinks(_Ctx x) {
  final u = x.u;
  final it = x.item;
  final links = it.type == QrType.links ? LinkEntry.decode(it.fields['links']) : <LinkEntry>[];
  var y = 8 * u;
  final lg = _bizLogo(x, Offset(50 * u, y + 7 * u), 14 * u);
  if (lg > 0) y += lg + 2.5 * u;
  final name = x.o.shopName.trim().isNotEmpty
      ? x.o.shopName.trim()
      : (it.fields['main'] ?? it.title).trim();
  final nr = _bt(x, name, Rect.fromLTWH(8 * u, y, 84 * u, 10 * u),
      size: 8 * u, weight: FontWeight.w700, height: 1.2);
  y = (name.isEmpty ? y : nr.bottom) + 1 * u;
  final hr = _bt(x, x.o.header, Rect.fromLTWH(10 * u, y, 80 * u, 6 * u),
      size: 4 * u, color: x.pal.text.withValues(alpha: .7));
  y = (x.o.header.trim().isEmpty ? y : hr.bottom) + 4 * u;

  final capH = 6 * u;
  if (links.isEmpty) {
    final side = math.min(60 * u, x.h - y - capH - 10 * u);
    final card = Rect.fromLTWH(50 * u - side / 2, y, side, side);
    _codeCard(x, card, radius: 5);
    _bt(x, x.o.caption, Rect.fromLTWH(10 * u, card.bottom + 2.5 * u, 80 * u, capH),
        size: 4 * u, color: x.pal.text.withValues(alpha: .8));
    return;
  }
  // رمز رئيسي (كل الروابط) وتحته صف لكل رابط برمزه الصغير.
  final rowH = 15 * u, rowGap = 2.4 * u;
  final mainSide = x.aspect > 1.6 ? 40 * u : (x.aspect > 1.15 ? 30 * u : 24 * u);
  final card = Rect.fromLTWH(50 * u - mainSide / 2, y, mainSide, mainSide);
  _codeCard(x, card, radius: 4);
  _bt(x, x.o.caption, Rect.fromLTWH(10 * u, card.bottom + 1.8 * u, 80 * u, capH),
      size: 3.6 * u, color: x.pal.text.withValues(alpha: .8));
  y = card.bottom + capH + 4 * u;
  final fit = math.max(0, ((x.h - 6 * u - y + rowGap) / (rowH + rowGap)).floor());
  final rtl = !isEnUi;
  for (final l in links.take(fit)) {
    final r = Rect.fromLTWH(8 * u, y, 84 * u, rowH);
    _softCard(x, r, radius: 3.5, lift: 0.5);
    final bs = 8 * u;
    final mini = rowH - 3 * u;
    final miniR = rtl
        ? Rect.fromLTWH(r.left + 1.5 * u, r.top + 1.5 * u, mini, mini)
        : Rect.fromLTWH(r.right - 1.5 * u - mini, r.top + 1.5 * u, mini, mini);
    final badgeR = rtl
        ? Rect.fromLTWH(r.right - 3 * u - bs, r.center.dy - bs / 2, bs, bs)
        : Rect.fromLTWH(r.left + 3 * u, r.center.dy - bs / 2, bs, bs);
    paintSocialBadge(x.c, badgeR, l.net);
    final m = QrMatrix.tryCreate(l.url);
    if (m != null) {
      final side = mini * m.size / (m.size + 4);
      paintQrCode(
          x.c,
          Rect.fromCenter(center: miniR.center, width: side, height: side),
          m,
          const QrStyle(
              fg: Color(0xFF111418),
              bg: Colors.white,
              shape: QrShape.square,
              eyeShape: EyeShape.rounded));
    }
    final tl = rtl ? miniR.right + 3 * u : badgeR.right + 3 * u;
    final tr_ = rtl ? badgeR.left - 3 * u : miniR.left - 3 * u;
    final ink = x.pal.card.computeLuminance() > 0.4 ? const Color(0xFF15171A) : Colors.white;
    _bt(x, l.net.id == 'website' || l.net.id == 'email' ? l.handle : l.net.name,
        Rect.fromLTWH(tl, r.top + 2.2 * u, tr_ - tl, 5.2 * u),
        size: 3.6 * u, weight: FontWeight.w600, color: ink, align: Alignment(rtl ? 1 : -1, 0));
    if (l.net.id != 'website' && l.net.id != 'email') {
      _bt(x, l.handle, Rect.fromLTWH(tl, r.top + 7.6 * u, tr_ - tl, 5 * u),
          size: 3.2 * u, color: ink.withValues(alpha: .65), align: Alignment(rtl ? 1 : -1, 0));
    }
    y += rowH + rowGap;
  }
}

// ---------------- ٧) دعوة ----------------

void _bizInvite(_Ctx x) {
  final u = x.u;
  _doubleFrame(x, 4.5);
  _corners(x, 8.5, len: 7);
  final story = x.aspect > 1.6;
  var y = (story ? 18 : 13) * u;
  final hr = _bt(x, x.o.header, Rect.fromLTWH(14 * u, y, 72 * u, 8 * u),
      size: 4.6 * u, color: x.pal.accent, weight: FontWeight.w500);
  y = (x.o.header.trim().isEmpty ? y : hr.bottom) + 3 * u;
  final nr = _bt(x, x.o.shopName, Rect.fromLTWH(12 * u, y, 76 * u, (story ? 30 : 22) * u),
      size: 12 * u, family: kSerifFont, weight: FontWeight.w700, lines: 2, height: 1.35);
  y = (x.o.shopName.trim().isEmpty ? y : nr.bottom) + 2 * u;
  _rule(x, 50 * u, y + 1 * u, 16 * u);
  y += 5 * u;
  final fr = _bt(x, x.o.footer, Rect.fromLTWH(14 * u, y, 72 * u, 12 * u),
      size: 4.6 * u, color: x.pal.text.withValues(alpha: .85), lines: 3, height: 1.5);
  y = (x.o.footer.trim().isEmpty ? y : fr.bottom) + 4 * u;
  final capH = 6 * u;
  final bottom = x.h - (story ? 16 : 11) * u;
  final side = math.min(40 * u, bottom - y - capH - 2 * u);
  final card = Rect.fromLTWH(50 * u - side / 2, y + (bottom - y - capH - 2 * u - side) / 2, side, side);
  _codeCard(x, card, radius: 3);
  _bt(x, x.o.caption, Rect.fromLTWH(12 * u, card.bottom + 2 * u, 76 * u, capH),
      size: 3.6 * u, color: x.pal.text.withValues(alpha: .8));
}

// ---------------- ٨) دفع ----------------

void _bizPay(_Ctx x) {
  final u = x.u;
  if (x.aspect < 1.2) {
    final col = _squareSplit(x, radius: 4.6, accentRing: true);
    final lg = _bizLogo(x, Offset(col.center.dx, 20 * u), 10 * u);
    _column(x, Rect.fromLTRB(col.left, lg > 0 ? 27 * u : col.top, col.right, col.bottom), [
      (x.o.shopName, 4.6 * u, FontWeight.w600, x.pal.text.withValues(alpha: .85), 1),
      (x.o.header, 8 * u, FontWeight.w700, x.pal.text, 2),
      (x.o.caption, 3.6 * u, FontWeight.w400, x.pal.text.withValues(alpha: .85), 3),
      (x.o.footer, 3 * u, FontWeight.w400, x.pal.text.withValues(alpha: .6), 1),
    ]);
    return;
  }
  var y = 8 * u;
  final lg = _bizLogo(x, Offset(50 * u, y + 6 * u), 12 * u);
  if (lg > 0) y += lg + 2.5 * u;
  final sr = _bt(x, x.o.shopName, Rect.fromLTWH(10 * u, y, 80 * u, 8 * u),
      size: 5.5 * u, weight: FontWeight.w600, color: x.pal.text.withValues(alpha: .85));
  y = (x.o.shopName.trim().isEmpty ? y : sr.bottom) + 1 * u;
  final hr = _bt(x, x.o.header, Rect.fromLTWH(8 * u, y, 84 * u, 13 * u),
      size: 11 * u, weight: FontWeight.w700, height: 1.2);
  y = (x.o.header.trim().isEmpty ? y : hr.bottom) + 4 * u;
  final capH = 11 * u;
  final footerH = x.o.footer.trim().isEmpty ? 0.0 : 7 * u;
  final bottom = x.h - 8 * u - footerH;
  final side = math.min(60 * u, bottom - y - capH - 3 * u);
  final outer = Rect.fromLTWH(50 * u - side / 2, y, side, side);
  // حد بلون المميز حول البطاقة.
  x.c.drawRRect(RRect.fromRectAndRadius(outer.inflate(1.6 * u), Radius.circular(6 * u)),
      Paint()..color = x.pal.accent);
  _codeCard(x, outer, radius: 4.6);
  _bt(x, x.o.caption, Rect.fromLTWH(10 * u, outer.bottom + 4 * u, 80 * u, capH),
      size: 4.2 * u, color: x.pal.text.withValues(alpha: .85), lines: 2, height: 1.45);
  if (footerH > 0) {
    _bt(x, x.o.footer, Rect.fromLTWH(10 * u, bottom + 1 * u, 80 * u, footerH),
        size: 3.6 * u, color: x.pal.text.withValues(alpha: .6));
  }
}

// ---------------- ٩) للبيع / للإيجار ----------------

void _bizSale(_Ctx x) {
  final u = x.u;
  if (x.aspect < 1.2) {
    final band = Rect.fromLTWH(0, 0, x.w, 20 * u);
    x.c.drawRect(band, Paint()..color = x.pal.accent);
    final on = x.pal.accent.computeLuminance() > 0.45 ? const Color(0xFF15171A) : Colors.white;
    _bt(x, x.o.header, band.deflate(2.5 * u), size: 12 * u, weight: FontWeight.w700, color: on, height: 1.1);
    x.c.save();
    x.c.translate(0, 9 * u);
    final col = _squareSplit(x, radius: 3);
    x.c.restore();
    _column(x, Rect.fromLTRB(col.left, 26 * u, col.right, x.h - 6 * u), [
      (x.o.shopName, 5.5 * u, FontWeight.w600, x.pal.text, 2),
      (x.o.caption, 3.8 * u, FontWeight.w400, x.pal.text.withValues(alpha: .85), 3),
      (x.o.footer, 4.6 * u, FontWeight.w700, x.pal.accent, 1),
    ], gap: 4);
    return;
  }
  final band = Rect.fromLTWH(0, 0, x.w, 26 * u);
  x.c.drawRect(band, Paint()..color = x.pal.accent);
  final onAccent = x.pal.accent.computeLuminance() > 0.45 ? const Color(0xFF15171A) : Colors.white;
  _bt(x, x.o.header, band.deflate(3 * u),
      size: 15 * u, weight: FontWeight.w700, color: onAccent, height: 1.1);
  var y = band.bottom + 5 * u;
  final sr = _bt(x, x.o.shopName, Rect.fromLTWH(8 * u, y, 84 * u, 14 * u),
      size: 6 * u, weight: FontWeight.w600, lines: 2, height: 1.3);
  y = (x.o.shopName.trim().isEmpty ? y : sr.bottom) + 4 * u;
  final capH = 7 * u;
  final footerH = x.o.footer.trim().isEmpty ? 0.0 : 11 * u;
  final bottom = x.h - 7 * u - footerH;
  final side = math.min(54 * u, bottom - y - capH - 3 * u);
  final card = Rect.fromLTWH(50 * u - side / 2, y, side, side);
  _codeCard(x, card, radius: 3);
  _bt(x, x.o.caption, Rect.fromLTWH(10 * u, card.bottom + 2.5 * u, 80 * u, capH),
      size: 4.4 * u, color: x.pal.text.withValues(alpha: .85));
  if (footerH > 0) {
    final fr = Rect.fromLTWH(14 * u, x.h - 6 * u - footerH, 72 * u, footerH);
    x.c.drawRRect(RRect.fromRectAndRadius(fr, Radius.circular(footerH / 2)),
        Paint()..color = x.pal.text);
    _bt(x, x.o.footer, fr.deflate(2 * u),
        size: 6 * u, weight: FontWeight.w700, color: x.pal.bg);
  }
}

// ---------------- ١٠) تذكرة ----------------

void _bizTicket(_Ctx x) {
  final u = x.u;
  final story = x.aspect > 1.6;
  final top = (story ? 14 : 7) * u, bot = x.h - (story ? 14 : 7) * u;
  final ticket = Rect.fromLTRB(9 * u, top, 91 * u, bot);
  final stubY = ticket.top + ticket.height * (story ? 0.52 : 0.46);
  // شكل التذكرة مع نصف دائرتين عند خط القص.
  final path = Path()
    ..addRRect(RRect.fromRectAndRadius(ticket, Radius.circular(5 * u)));
  final notch = Path()
    ..addOval(Rect.fromCircle(center: Offset(ticket.left, stubY), radius: 4 * u))
    ..addOval(Rect.fromCircle(center: Offset(ticket.right, stubY), radius: 4 * u));
  final shape = Path.combine(PathOperation.difference, path, notch);
  x.c.drawPath(
      shape.shift(Offset(0, 1.2 * u)),
      Paint()
        ..color = Colors.black.withValues(alpha: x.pal.isDark ? .35 : .14)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2.6 * u));
  x.c.drawPath(shape, Paint()..color = x.pal.card);
  // خط القص.
  final dash = Paint()
    ..color = const Color(0xFF15171A).withValues(alpha: .25)
    ..strokeWidth = u * 0.35;
  for (var dx = ticket.left + 6 * u; dx < ticket.right - 6 * u; dx += 3 * u) {
    x.c.drawLine(Offset(dx, stubY), Offset(dx + 1.6 * u, stubY), dash);
  }
  // رأس ملوّن.
  final head = Rect.fromLTWH(ticket.left, ticket.top, ticket.width, 12 * u);
  x.c.save();
  x.c.clipPath(shape);
  x.c.drawRect(head, Paint()..color = x.pal.accent);
  x.c.restore();
  final onAccent = x.pal.accent.computeLuminance() > 0.45 ? const Color(0xFF15171A) : Colors.white;
  _bt(x, x.o.header, head.deflate(2.5 * u),
      size: 5 * u, weight: FontWeight.w700, color: onAccent);
  const ink = Color(0xFF15171A);
  var y = head.bottom + 4 * u;
  final nr = _bt(x, x.o.shopName, Rect.fromLTWH(ticket.left + 6 * u, y, ticket.width - 12 * u, 16 * u),
      size: 8 * u, weight: FontWeight.w700, color: ink, lines: 2, height: 1.2);
  y = (x.o.shopName.trim().isEmpty ? y : nr.bottom) + 3 * u;
  _bt(x, x.o.footer, Rect.fromLTRB(ticket.left + 6 * u, y, ticket.right - 6 * u, stubY - 3 * u),
      size: 4.2 * u, color: ink.withValues(alpha: .7), lines: 4, height: 1.55);
  final capH = 6 * u;
  final side = math.min(ticket.width - 30 * u, ticket.bottom - stubY - capH - 9 * u);
  final codeR = Rect.fromLTWH(50 * u - side / 2, stubY + 4.5 * u, side, side);
  x.code(codeR);
  _bt(x, x.o.caption, Rect.fromLTWH(ticket.left + 6 * u, codeR.bottom + 1 * u, ticket.width - 12 * u, capH),
      size: 3.4 * u, color: ink.withValues(alpha: .7));
}

/// لغة الواجهة (للترتيب يمين/يسار).
bool get isEnUi => isEn;

// ---------------- ١١) بطاقات تفاصيل (وظيفة، سيرة، موعد، صف...) ----------------

/// أسطر "السطر الأخير" كبطاقات صغيرة: كل سطر بطاقة.
List<String> _chipItems(_Ctx x) => x.o.footer
    .split(RegExp(r'\n|•'))
    .map((s) => s.trim())
    .where((s) => s.isNotEmpty)
    .take(8)
    .toList();

/// يرتّب البطاقات بأسطر بالنص، ويرجّع آخر نقطة تحتها.
double _chipWrap(_Ctx x, List<String> items, double top,
    {required double left,
    required double width,
    double size = 4,
    bool filled = false}) {
  final u = x.u;
  if (items.isEmpty) return top;
  final padH = size * 0.9, padV = size * 0.45, gap = size * 0.55;
  final ps = [
    for (final s in items)
      x.fit(_isolateLtr(s),
          maxW: width - padH * 2,
          maxH: size * 2,
          maxSize: size,
          family: kSansFont,
          weight: FontWeight.w600,
          color: filled ? x.onAccent : x.pal.text,
          maxLines: 1,
          height: 1.25)
  ];
  final rtl = hasArabic(items.join());
  // تقسيم لأسطر.
  final rows = <List<int>>[[]];
  var rowW = 0.0;
  for (final (i, p) in ps.indexed) {
    final cw = p.width + padH * 2;
    if (rows.last.isNotEmpty && rowW + gap + cw > width) {
      rows.add([]);
      rowW = 0;
    }
    rowW += (rows.last.isEmpty ? 0 : gap) + cw;
    rows.last.add(i);
  }
  var y = top;
  final chipH = size * 1.25 + padV * 2;
  for (final row in rows) {
    final ws = [for (final i in row) ps[i].width + padH * 2];
    final total = ws.fold<double>(0, (a, b) => a + b) + gap * (row.length - 1);
    var cx = left + (width - total) / 2;
    final order = rtl ? row.reversed.toList() : row;
    final wOrder = rtl ? ws.reversed.toList() : ws;
    for (final (k, i) in order.indexed) {
      final r = Rect.fromLTWH(cx, y, wOrder[k], chipH);
      final rr = RRect.fromRectAndRadius(r, Radius.circular(chipH / 2));
      if (filled) {
        x.c.drawRRect(rr, Paint()..color = x.pal.accent);
      } else {
        x.c.drawRRect(
            rr,
            Paint()
              ..color = x.pal.text.withValues(alpha: x.pal.isDark ? .1 : .07));
        x.c.drawRRect(
            rr,
            Paint()
              ..color = x.pal.text.withValues(alpha: .22)
              ..style = PaintingStyle.stroke
              ..strokeWidth = u * 0.25);
      }
      final p = ps[i];
      p.paint(
          x.c, Offset(r.center.dx - p.width / 2, r.center.dy - p.height / 2));
      cx += wOrder[k] + gap;
    }
    y += chipH + gap;
  }
  return y - gap;
}

/// شريط علوي بلون المميز فيه العنوان (للبيع، مفقود، نوظّف...).
double _accentBand(_Ctx x, double height, {double size = 13}) {
  final u = x.u;
  final band = Rect.fromLTWH(0, 0, x.w, height * u);
  x.c.drawRect(band, Paint()..color = x.pal.accent);
  _bt(x, x.o.header, band.deflate(3 * u),
      size: size * u, weight: FontWeight.w700, color: x.onAccent, height: 1.1);
  return band.bottom;
}

void _bizChips(_Ctx x, {bool band = false}) {
  final u = x.u;
  final chips = _chipItems(x);
  if (x.aspect < 1.2) {
    // مربع: الرمز بجنب والتفاصيل بجنب.
    var top = 8 * u;
    if (band) {
      top = _accentBand(x, 18, size: 10) + 3 * u;
      x.c.save();
      x.c.translate(0, 8 * u);
    }
    final col = _squareSplit(x, radius: 3.5, accentRing: !band);
    if (band) x.c.restore();
    var y = math.max(top, col.top);
    final rows = <(String, double, FontWeight, Color, int)>[
      if (!band) (x.o.header, 4.4 * u, FontWeight.w600, x.pal.accent, 1),
      (x.o.shopName, 6.4 * u, FontWeight.w700, x.pal.text, 2),
    ];
    final hs = [
      for (final r in rows)
        if (r.$1.trim().isNotEmpty) r.$2 * 1.35 * r.$5
    ];
    final textH = hs.fold<double>(0, (a, b) => a + b) +
        2 * u * math.max(0, hs.length - 1);
    final chipsH = chips.isEmpty ? 0.0 : chips.length * 7.2 * u;
    final capH = x.o.caption.trim().isEmpty ? 0.0 : 12 * u;
    final total = textH + (chipsH > 0 ? chipsH + 3 * u : 0) + capH;
    y += math.max(0, (x.h - 6 * u - y - total) / 2);
    _column(x, Rect.fromLTWH(col.left, y, col.width, textH), rows, gap: 2);
    y += textH + 3 * u;
    for (final c in chips) {
      final b =
          _chipWrap(x, [c], y, left: col.left, width: col.width, size: 3.3 * u);
      y = b + 1.6 * u;
    }
    _bt(x, x.o.caption, Rect.fromLTWH(col.left, y + 1 * u, col.width, capH),
        size: 3.4 * u,
        color: x.pal.text.withValues(alpha: .8),
        lines: 3,
        height: 1.4);
    return;
  }
  final story = x.aspect > 1.6;
  var y = (story ? 12 : 8) * u;
  if (band) {
    y = _accentBand(x, story ? 30 : 24, size: 14) + 5 * u;
  } else {
    _corners(x, 5);
  }
  final lg = _bizLogo(x, Offset(50 * u, y + 6 * u), 12 * u);
  if (lg > 0) y += lg + 2.5 * u;
  if (!band) {
    final hr = _bt(x, x.o.header, Rect.fromLTWH(10 * u, y, 80 * u, 7 * u),
        size: 5 * u, weight: FontWeight.w600, color: x.pal.accent);
    y = (x.o.header.trim().isEmpty ? y : hr.bottom) + 1.5 * u;
  }
  final nr = _bt(x, x.o.shopName, Rect.fromLTWH(8 * u, y, 84 * u, 20 * u),
      size: (band ? 7.5 : 9.5) * u,
      weight: FontWeight.w700,
      lines: 2,
      height: 1.2);
  y = (x.o.shopName.trim().isEmpty ? y : nr.bottom) + 4 * u;
  if (chips.isNotEmpty) {
    y = _chipWrap(x, chips, y, left: 8 * u, width: 84 * u, size: 4 * u) + 5 * u;
  }
  final capH = 10 * u;
  final bottom = x.h - (story ? 12 : 7) * u;
  final side = math.min((story ? 66 : 54) * u, bottom - y - capH - 2 * u);
  final card = Rect.fromLTWH(
      50 * u - side / 2,
      y + math.max(0, (bottom - y - capH - 2 * u - side) / (story ? 2 : 3)),
      side,
      side);
  if (!band) {
    x.c.drawRRect(
        RRect.fromRectAndRadius(card.inflate(1.4 * u), Radius.circular(5 * u)),
        Paint()..color = x.pal.accent);
  }
  _codeCard(x, card, radius: 3.6);
  _bt(x, x.o.caption, Rect.fromLTWH(10 * u, card.bottom + 3 * u, 80 * u, capH),
      size: 4.3 * u,
      color: x.pal.text.withValues(alpha: .85),
      lines: 2,
      height: 1.4);
}
