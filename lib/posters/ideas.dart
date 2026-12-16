part of 'poster_painter.dart';

// ======================= أفكار مجنونة =======================
//
// أفكار من برا الصندوق: الرمز داخل لعبة أو خدعة أو مزحة على فكرة المسح نفسها.
// الرمز دايمًا مكشوف كامل وبمنطقة هادئة حتى ينقرا.

bool _ar(_Ctx x) => hasArabic(x.o.caption) || x.o.caption.trim().isEmpty;

const _kSilver = Color(0xFFC3C9D2);
const _kSilverDark = Color(0xFF9AA3B0);
const _kFrameGold = Color(0xFFE2B33C);
const _kFrameGoldDark = Color(0xFFB98A1E);
const _kVelvet = Color(0xFFC8324B);

/// ١) بطاقة اخدش واربح، والرمز هو الجائزة اللي انكشفت.
void _ideaScratch(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final floor = x.h - (story ? 14 * u : 4 * u);
  final t = _toon(x);
  final card = Rect.fromLTRB(6 * u, cap.bottom + 3 * u, 94 * u, floor);
  final pop = _pop(x);
  // البطاقة.
  final cr = RRect.fromRectAndRadius(card, Radius.circular(4 * u));
  x.c.drawRRect(cr.shift(Offset(1.2 * u, 1.5 * u)), Paint()..color = x.pal.ink);
  t.shape(Path()..addRRect(cr), pop, w: t.lw * 1.1);
  final inner = card.deflate(4 * u);
  final ar = _ar(x);
  final head = x.text(ar ? 'اخدش واربح' : 'SCRATCH & WIN',
      Rect.fromLTWH(inner.left, inner.top - 1 * u, inner.width, 8 * u),
      family: kDisplayFont, weight: FontWeight.w400, maxSize: 6.5 * u, maxLines: 1, color: Colors.white);
  final area = Rect.fromLTRB(inner.left, head.bottom + 1.5 * u, inner.right, inner.bottom);
  // الطبقة الفضية.
  final ar2 = RRect.fromRectAndRadius(area, Radius.circular(2.5 * u));
  t.shape(Path()..addRRect(ar2), _kSilver, w: t.lw * 0.8);
  final rnd = math.Random(9);
  for (var i = 0; i < 26; i++) {
    final p = Offset(area.left + rnd.nextDouble() * area.width, area.top + rnd.nextDouble() * area.height);
    x.c.drawCircle(p, u * (0.2 + rnd.nextDouble() * 0.4), Paint()..color = _kSilverDark);
  }
  // الجزء المخدوش (حواف مسننة) والرمز فيه.
  final s = math.min(area.width * 0.7, area.height * 0.78);
  final plate = Rect.fromCenter(center: Offset(area.center.dx, area.center.dy - area.height * 0.02),
      width: s, height: s);
  final hole = plate.inflate(2.6 * u);
  final jag = Path();
  var first = true;
  void add(Offset p) {
    if (first) {
      jag.moveTo(p.dx, p.dy);
      first = false;
    } else {
      jag.lineTo(p.dx, p.dy);
    }
  }

  const n = 14;
  for (var i = 0; i < n; i++) {
    add(Offset(hole.left + hole.width * i / n, hole.top + (i.isEven ? 0 : -1.4 * u)));
  }
  for (var i = 0; i < n; i++) {
    add(Offset(hole.right + (i.isEven ? 0 : 1.4 * u), hole.top + hole.height * i / n));
  }
  for (var i = 0; i < n; i++) {
    add(Offset(hole.right - hole.width * i / n, hole.bottom + (i.isEven ? 0 : 1.4 * u)));
  }
  for (var i = 0; i < n; i++) {
    add(Offset(hole.left + (i.isEven ? 0 : -1.4 * u), hole.bottom - hole.height * i / n));
  }
  jag.close();
  t.shape(jag, Colors.white, w: t.lw * 0.7);
  x.code(plate);
  // نتف فضية طايرة وخطوط خدش.
  for (final (dx, dy, r) in [(1.08, 0.2, 1.0), (1.12, 0.32, 0.7), (-0.1, 0.85, 0.9), (1.1, 0.9, 0.6)]) {
    final p = Offset(plate.left + s * dx, plate.top + s * dy);
    t.shape(Path()..addOval(Rect.fromCenter(center: p, width: r * 2.4 * u, height: r * 1.5 * u)), _kSilver,
        w: t.lw * 0.5);
  }
  // العملة.
  final coin = Offset(plate.right + 1 * u, plate.bottom + 1 * u);
  final cw = math.min(16 * u, area.width * 0.2);
  x.c.save();
  x.c.translate(coin.dx, coin.dy);
  x.c.rotate(-0.5);
  final co = Rect.fromCenter(center: Offset.zero, width: cw, height: cw * 0.95);
  t.shape(Path()..addOval(co.shift(Offset(0, cw * 0.1))), _kWallet);
  t.shape(Path()..addOval(co), _kGold);
  t.stroke(Path()..addOval(co.deflate(cw * 0.14)), w: t.lw * 0.5, col: _kWallet.withValues(alpha: .6));
  x.c.restore();
  for (var i = 0; i < 3; i++) {
    final y = coin.dy - cw * 0.2 + i * 1.6 * u;
    t.stroke(_line(Offset(coin.dx + cw * 0.55, y), Offset(coin.dx + cw * 0.85, y - 1 * u)),
        w: t.lw * 0.7, col: x.pal.ink.withValues(alpha: .6));
  }
}

/// ٢) شاشة كاميرا: الرمز تحت عين الكاميرا والإشعار طالع.
void _ideaCamera(_Ctx x) {
  final u = x.u;
  final story = x.aspect > 1.6;
  final t = _toon(x);
  final dark = Color.lerp(x.pal.ink, const Color(0xFF000000), 0.3)!;
  // الشاشة كلها.
  x.c.drawRect(Offset.zero & Size(x.w, x.h), Paint()..color = dark);
  final view = Rect.fromLTRB(0, story ? 16 * u : 9 * u, x.w, x.h - (story ? 34 * u : 22 * u));
  x.c.drawRect(view, Paint()..color = x.pal.bg);
  // خطوط الثلث.
  final g = Paint()
    ..color = x.pal.text.withValues(alpha: .15)
    ..strokeWidth = u * 0.3;
  for (final k in [1 / 3, 2 / 3]) {
    x.c.drawLine(Offset(view.left + view.width * k, view.top), Offset(view.left + view.width * k, view.bottom), g);
    x.c.drawLine(Offset(view.left, view.top + view.height * k), Offset(view.right, view.top + view.height * k), g);
  }
  // الشريط الفوق: فلاش ودوائر.
  final topY = view.top / 2;
  final bolt = Path()
    ..moveTo(8 * u, topY - 2.4 * u)
    ..lineTo(6.2 * u, topY + 0.3 * u)
    ..lineTo(7.8 * u, topY + 0.3 * u)
    ..lineTo(6.8 * u, topY + 2.6 * u)
    ..lineTo(9.6 * u, topY - 0.6 * u)
    ..lineTo(8 * u, topY - 0.6 * u)
    ..close();
  x.c.drawPath(bolt, Paint()..color = _kGlove);
  for (final k in [0, 1]) {
    x.c.drawCircle(Offset(88 * u - k * 7 * u, topY), 1.8 * u,
        Paint()
          ..color = Colors.white.withValues(alpha: .8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = u * 0.4);
  }
  // الإشعار = الجملة.
  final pill = Rect.fromLTWH(8 * u, view.top + 4 * u, 84 * u, story ? 20 * u : 15 * u);
  final pr = RRect.fromRectAndRadius(pill, Radius.circular(4 * u));
  x.c.drawRRect(pr.shift(Offset(0, 0.8 * u)), Paint()..color = Colors.black.withValues(alpha: .18));
  x.c.drawRRect(pr, Paint()..color = Colors.white);
  final ic = Rect.fromLTWH(pill.left + 2.5 * u, pill.center.dy - 4 * u, 8 * u, 8 * u);
  x.c.drawRRect(RRect.fromRectAndRadius(ic, Radius.circular(2 * u)), Paint()..color = _pop(x));
  for (final (dx, dy) in [(0.0, 0.0), (1.0, 0.0), (0.0, 1.0)]) {
    x.c.drawRect(
        Rect.fromLTWH(ic.left + 1.4 * u + dx * 3 * u, ic.top + 1.4 * u + dy * 3 * u, 2.2 * u, 2.2 * u),
        Paint()..color = Colors.white);
  }
  x.text(x.o.caption, Rect.fromLTRB(ic.right + 2 * u, pill.top + 1 * u, pill.right - 3 * u, pill.bottom - 1 * u),
      maxSize: (story ? 6.5 : 5.5) * u, maxLines: 2, color: const Color(0xFF15171A), height: 1.3);
  // الرمز وأقواس التركيز.
  final avail = view.bottom - pill.bottom - 8 * u;
  final s = math.min(story ? 60 * u : 50 * u, avail * 0.86);
  final plate = Rect.fromCenter(center: Offset(50 * u, pill.bottom + 4 * u + avail / 2), width: s, height: s);
  x.codePlate(plate, radius: 0.05, shadow: false, border: false);
  final fr = plate.inflate(3 * u);
  final br = Paint()
    ..color = _kGlove
    ..style = PaintingStyle.stroke
    ..strokeWidth = u * 1.1
    ..strokeCap = StrokeCap.round;
  final l = s * 0.18;
  for (final (cx, cy, sx, sy) in [
    (fr.left, fr.top, 1.0, 1.0),
    (fr.right, fr.top, -1.0, 1.0),
    (fr.left, fr.bottom, 1.0, -1.0),
    (fr.right, fr.bottom, -1.0, -1.0),
  ]) {
    x.c.drawPath(
        Path()
          ..moveTo(cx, cy + sy * l)
          ..lineTo(cx, cy)
          ..lineTo(cx + sx * l, cy),
        br);
  }
  // خط المسح فوق الرمز.
  final sy = fr.top - 1.8 * u;
  x.c.drawRect(Rect.fromLTRB(fr.left, sy - 2.4 * u, fr.right, sy),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, sy - 2.4 * u), Offset(0, sy),
            [_kGlove.withValues(alpha: 0), _kGlove.withValues(alpha: .55)]));
  x.c.drawLine(Offset(fr.left, sy), Offset(fr.right, sy),
      Paint()
        ..color = _kGlove
        ..strokeWidth = u * 0.5);
  // الشريط التحت: أوضاع وزر التصوير.
  final ar = _ar(x);
  final modes = ar ? ['فيديو', 'صورة', 'رمز'] : ['VIDEO', 'PHOTO', 'QR'];
  final my = view.bottom + (story ? 6 * u : 4 * u);
  for (final (i, m) in modes.indexed) {
    final on = i == (ar ? 2 : 2);
    final cx = 50 * u + (i - 1) * 22 * u * (ar ? -1 : 1);
    x.text(m, Rect.fromCenter(center: Offset(cx, my), width: 20 * u, height: 5 * u),
        maxSize: 3.6 * u, maxLines: 1, family: kHandFont,
        color: on ? _kGlove : Colors.white.withValues(alpha: .75));
  }
  final sc = Offset(50 * u, (my + 3 * u + x.h) / 2);
  final sr = story ? 8.5 * u : 6.5 * u;
  x.c.drawCircle(sc, sr, Paint()
    ..color = Colors.white
    ..style = PaintingStyle.stroke
    ..strokeWidth = u * 0.8);
  x.c.drawCircle(sc, sr * 0.8, Paint()..color = Colors.white);
  // صورة صغيرة وتبديل الكاميرا.
  x.c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(20 * u, sc.dy), width: 9 * u, height: 9 * u),
      Radius.circular(2 * u)), Paint()..color = _pop(x));
  x.c.drawCircle(Offset(80 * u, sc.dy), 4.5 * u, Paint()..color = Colors.white.withValues(alpha: .2));
  t.stroke(Path()..addArc(Rect.fromCircle(center: Offset(80 * u, sc.dy), radius: 2.4 * u), 0.3, 4.6),
      w: u * 0.5, col: Colors.white);
}

/// ٣) لوحة فحص النظر، وآخر سطر هو الرمز.
void _ideaEyeChart(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final floor = x.h - (story ? 12 * u : 4 * u);
  final t = _toon(x);
  final card = Rect.fromLTRB(10 * u, cap.bottom + 2 * u, 90 * u, floor);
  final cr = RRect.fromRectAndRadius(card, Radius.circular(2 * u));
  x.c.drawRRect(cr.shift(Offset(1.2 * u, 1.5 * u)), Paint()..color = x.pal.ink);
  t.shape(Path()..addRRect(cr), Colors.white);
  final ar = _ar(x);
  final rows = ar
      ? ['ع', 'ب ن', 'ق ف ك', 'ر ط ض م', 'س ح ي ل و']
      : ['E', 'F P', 'T O Z', 'L P E D', 'P E C F D'];
  final s = math.min(card.width * 0.66, card.height * 0.46);
  final rowsH = card.height - s - 9 * u;
  var y = card.top + 2.5 * u;
  final sizes = [0.3, 0.22, 0.17, 0.13, 0.1];
  final tot = sizes.fold<double>(0, (a, b) => a + b);
  for (final (i, r) in rows.indexed) {
    final h = rowsH * sizes[i] / tot;
    x.text(r, Rect.fromLTWH(card.left + 4 * u, y, card.width - 8 * u, h),
        family: kDisplayFont, weight: FontWeight.w400, maxSize: h * 0.95, maxLines: 1,
        color: const Color(0xFF15171A), height: 1.0);
    // رقم السطر على الجنب.
    x.text('${i + 1}', Rect.fromLTWH(card.left + 1 * u, y, 4 * u, h),
        maxSize: 2.6 * u, maxLines: 1, color: const Color(0xFF9AA3B0));
    y += h;
  }
  // خط أحمر قبل السطر الأخير.
  t.stroke(_line(Offset(card.left + 5 * u, y + 2 * u), Offset(card.right - 5 * u, y + 2 * u)),
      w: u * 0.5, col: const Color(0xFFE63946));
  final plate = Rect.fromLTWH(card.center.dx - s / 2, y + 4.5 * u, s, s);
  x.code(plate);
}

/// ٤) متاهة، والرمز هو المخرج.
void _ideaMaze(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final floor = x.h - (story ? 10 * u : 4 * u);
  final t = _toon(x);
  const cols = 11;
  final cell = 84 * u / cols;
  final rows = ((floor - cap.bottom - 9 * u) / cell).floor();
  final left = 8 * u;
  final top = floor - 6 * u - rows * cell;
  final area = Rect.fromLTWH(left, top, cols * cell, rows * cell);
  x.c.drawRRect(RRect.fromRectAndRadius(area.inflate(2 * u), Radius.circular(3 * u)),
      Paint()..color = Colors.white.withValues(alpha: x.pal.isDark ? .08 : .55));
  // مكان الرمز: مربع خلايا فوق يمين.
  final pc = math.min(6, math.min(cols - 2, rows - 3));
  final pr0 = 0;
  final pc0 = cols - pc;
  // متاهة بالرجوع للخلف.
  final rnd = math.Random(21);
  final visited = List.generate(rows, (_) => List.filled(cols, false));
  final right = List.generate(rows, (_) => List.filled(cols, true));
  final down = List.generate(rows, (_) => List.filled(cols, true));
  final stack = <(int, int)>[(rows - 1, 0)];
  visited[rows - 1][0] = true;
  while (stack.isNotEmpty) {
    final (r, c) = stack.last;
    final opts = <(int, int)>[];
    for (final (dr, dc) in [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
      final nr = r + dr, nc = c + dc;
      if (nr >= 0 && nr < rows && nc >= 0 && nc < cols && !visited[nr][nc]) opts.add((nr, nc));
    }
    if (opts.isEmpty) {
      stack.removeLast();
      continue;
    }
    final (nr, nc) = opts[rnd.nextInt(opts.length)];
    if (nr == r) {
      right[r][math.min(c, nc)] = false;
    } else {
      down[math.min(r, nr)][c] = false;
    }
    visited[nr][nc] = true;
    stack.add((nr, nc));
  }
  bool inPlate(int r, int c) => r >= pr0 && r < pr0 + pc && c >= pc0 && c < pc0 + pc;
  final wall = Paint()
    ..color = x.pal.ink
    ..strokeWidth = u * 0.9
    ..strokeCap = StrokeCap.round;
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      final o = Offset(left + c * cell, top + r * cell);
      if (c < cols - 1 && right[r][c] && !(inPlate(r, c) && inPlate(r, c + 1))) {
        x.c.drawLine(o + Offset(cell, 0), o + Offset(cell, cell), wall);
      }
      if (r < rows - 1 && down[r][c] && !(inPlate(r, c) && inPlate(r + 1, c))) {
        x.c.drawLine(o + Offset(0, cell), o + Offset(cell, cell), wall);
      }
    }
  }
  // الحدود مع فتحة البداية تحت يسار.
  final b = Paint()
    ..color = x.pal.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = u * 1.2
    ..strokeCap = StrokeCap.round;
  x.c.drawPath(
      Path()
        ..moveTo(area.left, area.bottom - cell)
        ..lineTo(area.left, area.top)
        ..lineTo(area.right, area.top)
        ..lineTo(area.right, area.bottom)
        ..lineTo(area.left, area.bottom),
      b);
  // الرمز.
  final plate = Rect.fromLTWH(left + pc0 * cell, top + pr0 * cell, pc * cell, pc * cell).deflate(cell * 0.18);
  x.codePlate(plate, radius: 0.06, shadow: false);
  // نقطة البداية.
  final start = Offset(area.left - 2.5 * u, area.bottom - cell / 2);
  t.shape(Path()..addOval(Rect.fromCircle(center: start, radius: cell * 0.32)), _pop(x));
  final ar = _ar(x);
  x.text(ar ? 'إنت هون' : 'YOU', Rect.fromLTWH(area.left - 4 * u, area.bottom + 2.2 * u, 26 * u, 5.5 * u),
      maxSize: 4.6 * u, maxLines: 1, color: x.pal.text);
  // علم صغير عند الرمز.
  final fl = Offset(plate.left - cell * 0.1, plate.bottom + cell * 0.1);
  t.stroke(_line(fl, fl + Offset(0, -cell * 0.9)), w: u * 0.6);
  t.shape(Path()
    ..moveTo(fl.dx, fl.dy - cell * 0.9)
    ..lineTo(fl.dx - cell * 0.6, fl.dy - cell * 0.7)
    ..lineTo(fl.dx, fl.dy - cell * 0.5)
    ..close(), _pop(x), w: t.lw * 0.5);
}

/// ٥) الرمز تحفة فنية بمتحف.
void _ideaMuseum(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final t = _toon(x);
  final floorY = x.h - (story ? 34 * u : 16 * u);
  // الأرضية.
  x.c.drawRect(Rect.fromLTRB(0, floorY, x.w, x.h), Paint()..color = _kWood.withValues(alpha: .55));
  x.c.drawLine(Offset(0, floorY), Offset(x.w, floorY), Paint()
    ..color = x.pal.ink
    ..strokeWidth = x.lw);
  // البرواز.
  final s = math.min(story ? 54 * u : 44 * u, (floorY - cap.bottom) * 0.56);
  final cy = cap.bottom + (floorY - cap.bottom - 12 * u) / 2 + 2 * u;
  final plate = Rect.fromCenter(center: Offset(50 * u, cy), width: s, height: s);
  // ضو السبوت.
  x.c.drawPath(
      Path()
        ..moveTo(50 * u - 5 * u, cap.bottom)
        ..lineTo(50 * u + 5 * u, cap.bottom)
        ..lineTo(plate.right + 10 * u, floorY)
        ..lineTo(plate.left - 10 * u, floorY)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: .25));
  final fw = s * 0.16;
  final outer = plate.inflate(fw);
  x.c.drawRect(outer.shift(Offset(1.2 * u, 1.6 * u)), Paint()..color = Colors.black.withValues(alpha: .25));
  t.shape(Path()..addRect(outer), _kFrameGold, w: t.lw);
  t.shape(Path()..addRect(plate.inflate(fw * 0.45)), _kFrameGoldDark, w: t.lw * 0.6);
  for (final c in [outer.topLeft, outer.topRight, outer.bottomLeft, outer.bottomRight]) {
    t.shape(Path()..addOval(Rect.fromCircle(center: c, radius: fw * 0.55)), _kFrameGold, w: t.lw * 0.7);
  }
  for (final c in [outer.topCenter, outer.bottomCenter, outer.centerLeft, outer.centerRight]) {
    t.shape(Path()..addOval(Rect.fromCircle(center: c, radius: fw * 0.32)), _kFrameGoldDark, w: t.lw * 0.5);
  }
  x.codePlate(plate, radius: 0, shadow: false);
  // اليافطة.
  final ar = _ar(x);
  final lab = Rect.fromLTWH(outer.right - 22 * u, outer.bottom + 3 * u, 22 * u, 8 * u);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(lab, Radius.circular(0.8 * u))), Colors.white, w: t.lw * 0.6);
  x.text(ar ? 'بدون عنوان، ٢٠٢٦' : 'Untitled, 2026',
      Rect.fromLTWH(lab.left + 1 * u, lab.top + 0.6 * u, lab.width - 2 * u, 3.6 * u),
      maxSize: 2.8 * u, maxLines: 1, color: const Color(0xFF15171A));
  x.text(ar ? 'رمز على ورق' : 'Code on paper',
      Rect.fromLTWH(lab.left + 1 * u, lab.top + 4 * u, lab.width - 2 * u, 3.2 * u),
      maxSize: 2.2 * u, maxLines: 1, color: const Color(0xFF6B7280), weight: FontWeight.w400);
  // الحبل المخملي.
  final ry = floorY + (story ? 8 * u : 1 * u);
  for (final px in [10 * u, 90 * u]) {
    t.tube(_line(Offset(px, ry), Offset(px, ry + (story ? 22 * u : 13 * u))), u * 1.4, _kFrameGold);
    t.shape(Path()..addOval(Rect.fromCircle(center: Offset(px, ry - 0.6 * u), radius: 1.8 * u)), _kFrameGold);
    t.shape(Path()..addOval(Rect.fromCenter(center: Offset(px, ry + (story ? 22 * u : 13 * u)),
        width: 8 * u, height: 2.4 * u)), _kFrameGoldDark);
  }
  final rope = Path()
    ..moveTo(10 * u, ry + 1 * u)
    ..quadraticBezierTo(50 * u, ry + (story ? 14 * u : 9 * u), 90 * u, ry + 1 * u);
  t.tube(rope, u * 1.6, _kVelvet);
  // زائر محتار.
  x.question(Offset(outer.left - 7 * u, outer.top + 4 * u), 9 * u, angle: -0.2);
}

/// ٦) ماكينة الملقط، والرمز هو الجائزة.
void _ideaClaw(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final floor = x.h - (story ? 10 * u : 3 * u);
  final t = _toon(x);
  final pop = _pop(x);
  final mach = Rect.fromLTRB(8 * u, cap.bottom + 2 * u, 92 * u, floor);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(mach, Radius.circular(4 * u))), pop, w: t.lw * 1.15);
  // لمبات فوق.
  final lightsY = mach.top + 3 * u;
  for (var i = 0; i < 9; i++) {
    final p = Offset(mach.left + 6 * u + i * (mach.width - 12 * u) / 8, lightsY);
    t.shape(Path()..addOval(Rect.fromCircle(center: p, radius: 1.3 * u)), i.isEven ? _kGlove : Colors.white,
        w: t.lw * 0.5);
  }
  final panelH = story ? 22 * u : 14 * u;
  final glass = Rect.fromLTRB(mach.left + 5 * u, lightsY + 3.5 * u, mach.right - 5 * u, mach.bottom - panelH);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(glass, Radius.circular(2 * u))),
      Color.lerp(const Color(0xFFDFF3FF), x.pal.bg, 0.2)!, w: t.lw * 0.8);
  // كرات الجوائز تحت.
  final ballR = math.min(4.2 * u, glass.width / 18);
  final rnd = math.Random(4);
  final ballCols = [const Color(0xFFFF7A9C), const Color(0xFF7BD389), const Color(0xFF4CC9F0), _kGlove, _kOrange];
  for (var row = 0; row < 2; row++) {
    for (var i = 0; i < 9; i++) {
      final p = Offset(glass.left + ballR * 1.1 + i * (glass.width - ballR * 2.2) / 8 + (row.isOdd ? ballR : 0),
          glass.bottom - ballR * 1.05 - row * ballR * 1.5);
      if (p.dx > glass.right - ballR) continue;
      t.shape(Path()..addOval(Rect.fromCircle(center: p, radius: ballR)), ballCols[rnd.nextInt(ballCols.length)],
          w: t.lw * 0.6);
      t.dot(p + Offset(-ballR * 0.35, -ballR * 0.35), ballR * 0.22, Colors.white.withValues(alpha: .8));
    }
  }
  final pileTop = glass.bottom - ballR * 3.7;
  // السكة والكابل والملقط.
  t.tube(_line(Offset(glass.left + 2 * u, glass.top + 2.5 * u), Offset(glass.right - 2 * u, glass.top + 2.5 * u)),
      u * 1.2, _kRobotDark);
  final clawY = glass.top + 4 * u;
  final s = math.min(glass.width * 0.6, pileTop - clawY - 10 * u);
  final cx = glass.center.dx + 3 * u;
  final plate = Rect.fromLTWH(cx - s / 2, clawY + 7.5 * u, s, s);
  t.shape(Path()..addRect(Rect.fromCenter(center: Offset(cx, glass.top + 2.5 * u), width: 6 * u, height: 3 * u)),
      _kRobot, w: t.lw * 0.6);
  t.stroke(_line(Offset(cx, glass.top + 3 * u), Offset(cx, clawY + 2 * u)), w: u * 0.5);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, clawY + 3 * u), width: 9 * u, height: 4.5 * u), Radius.circular(1.5 * u))),
      _kRobot, w: t.lw * 0.8);
  // أصابع الملقط ماسكة جوانب البطاقة.
  for (final sd in [-1.0, 1.0]) {
    final a = Offset(cx + sd * 3.5 * u, clawY + 4.5 * u);
    final elbow = Offset(cx + sd * (s / 2 + 2.2 * u), plate.top + s * 0.05);
    final tip = Offset(cx + sd * (s / 2 - 0.6 * u), plate.top + s * 0.2);
    t.tube(Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(elbow.dx, elbow.dy)
      ..lineTo(tip.dx, tip.dy), u * 1.4, _kRobot);
  }
  x.codePlate(plate, radius: 0.06, shadow: false);
  // اللوحة التحت: عصاية وزر وفتحة الجائزة.
  final py = glass.bottom + panelH / 2;
  final stick = Offset(mach.left + 16 * u, py);
  t.shape(Path()..addOval(Rect.fromCenter(center: stick + Offset(0, 1.6 * u), width: 9 * u, height: 3 * u)),
      x.pal.ink);
  t.tube(_line(stick, stick + Offset(1.5 * u, -5 * u)), u * 1, _kRobotDark);
  t.shape(Path()..addOval(Rect.fromCircle(center: stick + Offset(1.5 * u, -5.5 * u), radius: 2 * u)),
      const Color(0xFFE63946));
  t.shape(Path()..addOval(Rect.fromCircle(center: Offset(mach.left + 30 * u, py), radius: 2.6 * u)), _kGlove);
  final chute = Rect.fromCenter(center: Offset(mach.right - 18 * u, py), width: 18 * u, height: panelH * 0.55);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(chute, Radius.circular(1.5 * u))),
      Color.lerp(pop, Colors.black, 0.45)!, w: t.lw * 0.7);
  final ar = _ar(x);
  x.text(ar ? 'جائزة' : 'PRIZE', chute.deflate(0.8 * u), maxSize: 3.2 * u, maxLines: 1, color: Colors.white);
  x.sparkles([plate.topLeft + Offset(-3 * u, s * 0.4), plate.topRight + Offset(3 * u, s * 0.6)], 2.2 * u);
}

/// ٧) نافذة كمبيوتر بتحمّل الفضول ٩٩٪.
void _ideaPopup(_Ctx x) {
  final u = x.u;
  final story = x.aspect > 1.6;
  final t = _toon(x);
  final pop = _pop(x);
  final ar = _ar(x);
  final capH = story ? 24 * u : x.aspect > 1.2 ? 16 * u : 12 * u;
  final s = math.min(story ? 60 * u : 48 * u, x.h - 14 * u - 29 * u - capH);
  final winH = 29 * u + capH + s;
  final win = Rect.fromLTWH(7 * u, (x.h - winH) / 2 + 3 * u, 86 * u, winH);
  // نوافذ ورا (كتير منها).
  for (final k in [2.0, 1.0]) {
    final w2 = win.shift(Offset(-k * 2.4 * u, -k * 3.2 * u));
    final r2 = RRect.fromRectAndRadius(w2, Radius.circular(2 * u));
    t.shape(Path()..addRRect(r2), Color.lerp(Colors.white, x.pal.bg, 0.5)!, w: t.lw * 0.7);
    t.shape(Path()..addRRect(RRect.fromRectAndCorners(Rect.fromLTWH(w2.left, w2.top, w2.width, 7 * u),
        topLeft: Radius.circular(2 * u), topRight: Radius.circular(2 * u))), Color.lerp(pop, x.pal.bg, 0.5)!,
        w: t.lw * 0.7);
  }
  final wr = RRect.fromRectAndRadius(win, Radius.circular(2 * u));
  x.c.drawRRect(wr.shift(Offset(1.4 * u, 1.8 * u)), Paint()..color = x.pal.ink);
  t.shape(Path()..addRRect(wr), Colors.white, w: t.lw);
  final bar = Rect.fromLTWH(win.left, win.top, win.width, 7 * u);
  t.shape(Path()..addRRect(RRect.fromRectAndCorners(bar,
      topLeft: Radius.circular(2 * u), topRight: Radius.circular(2 * u))), pop, w: t.lw);
  x.text(ar ? 'رسالة مهمة جدًا' : 'Very important',
      Rect.fromLTWH(bar.left + 4 * u, bar.top + 0.5 * u, 50 * u, 6 * u),
      maxSize: 3.8 * u, maxLines: 1, color: Colors.white, align: Alignment.centerLeft);
  for (final (i, col) in [const Color(0xFFFF5F57), _kGlove, const Color(0xFF28C840)].indexed) {
    t.shape(Path()..addOval(Rect.fromCircle(center: Offset(bar.right - 4 * u - i * 4.5 * u, bar.center.dy), radius: 1.4 * u)),
        col, w: t.lw * 0.5);
  }
  // الرسالة = الجملة.
  final msg = Rect.fromLTWH(win.left + 5 * u, bar.bottom + 2 * u, win.width - 10 * u, capH);
  x.text(x.o.caption, msg, maxSize: (story ? 7.5 : 6) * u, maxLines: 3, color: const Color(0xFF15171A));
  final plate = Rect.fromLTWH(win.center.dx - s / 2, msg.bottom + 1 * u, s, s);
  x.code(plate);
  // شريط التحميل ٩٩٪.
  final pb = Rect.fromLTWH(win.left + 8 * u, plate.bottom + 2.5 * u, win.width - 16 * u, 4 * u);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(pb, Radius.circular(2 * u))), const Color(0xFFE6E8EC),
      w: t.lw * 0.6);
  final fill = Rect.fromLTWH(pb.left, pb.top, pb.width * 0.99, pb.height);
  x.c.drawRRect(RRect.fromRectAndRadius(fill.deflate(0.6 * u), Radius.circular(2 * u)), Paint()..color = pop);
  x.text(ar ? '٩٩٪' : '99%', Rect.fromLTWH(pb.center.dx - 8 * u, pb.top, 16 * u, pb.height),
      maxSize: 2.8 * u, maxLines: 1, color: Colors.white);
  // الأزرار.
  final by = pb.bottom + 2.5 * u;
  final scanB = Rect.fromLTWH(win.center.dx + 2 * u, by, 24 * u, 7 * u);
  final laterB = Rect.fromLTWH(win.center.dx - 26 * u, by, 24 * u, 7 * u);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(scanB, Radius.circular(1.8 * u))), pop, w: t.lw * 0.7);
  t.shape(Path()..addRRect(RRect.fromRectAndRadius(laterB, Radius.circular(1.8 * u))), const Color(0xFFE6E8EC),
      w: t.lw * 0.7);
  final primary = scanB;
  x.text(ar ? 'امسح' : 'Scan', primary.deflate(0.8 * u), maxSize: 3.8 * u, maxLines: 1, color: Colors.white);
  final tr = x.text(ar ? 'لاحقًا' : 'Later', laterB.deflate(0.8 * u),
      maxSize: 3.6 * u, maxLines: 1, color: const Color(0xFF9AA3B0));
  t.stroke(_line(Offset(tr.left - 0.5 * u, tr.center.dy), Offset(tr.right + 0.5 * u, tr.center.dy)),
      w: u * 0.4, col: const Color(0xFF9AA3B0));
  // الماوس فوق زر امسح.
  final m = primary.center + Offset(3 * u, 1.5 * u);
  final cur = Path()
    ..moveTo(m.dx, m.dy)
    ..lineTo(m.dx, m.dy + 7 * u)
    ..lineTo(m.dx + 1.8 * u, m.dy + 5.3 * u)
    ..lineTo(m.dx + 3.2 * u, m.dy + 8.2 * u)
    ..lineTo(m.dx + 4.4 * u, m.dy + 7.6 * u)
    ..lineTo(m.dx + 3 * u, m.dy + 4.8 * u)
    ..lineTo(m.dx + 5.4 * u, m.dy + 4.8 * u)
    ..close();
  t.shape(cur, Colors.white, w: t.lw * 0.7);
}

/// ٨) دوامة تنويم، والرمز بالنص.
void _ideaHypno(_Ctx x) {
  final u = x.u;
  final cap = _topCaption(x);
  final story = x.aspect > 1.6;
  final floor = x.h - (story ? 12 * u : 3 * u);
  final cy = (cap.bottom + floor) / 2 + 1 * u;
  final c = Offset(50 * u, cy);
  x.c.save();
  x.c.clipRect(Rect.fromLTRB(0, cap.bottom + 1 * u, x.w, x.h));
  // دوامة بخطين.
  for (final (off, col) in [(0.0, x.pal.ink), (math.pi, _pop(x))]) {
    final p = Path();
    for (var i = 0; i <= 3000; i++) {
      final a = i * 0.03;
      final r = 2 * u + a * 2.55 * u;
      final aa = a + off;
      final pt = c + Offset(math.cos(aa), math.sin(aa)) * r;
      if (i == 0) {
        p.moveTo(pt.dx, pt.dy);
      } else {
        p.lineTo(pt.dx, pt.dy);
      }
      if (r > 120 * u) break;
    }
    x.c.drawPath(p, Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6 * u
      ..strokeCap = StrokeCap.round);
  }
  x.c.restore();
  final s = math.min(story ? 56 * u : 46 * u, (floor - cap.bottom) * 0.56);
  final plate = Rect.fromCenter(center: c, width: s, height: s);
  final t = _toon(x);
  t.shape(Path()..addOval(Rect.fromCircle(center: c, radius: s * 0.75)), Colors.white, w: t.lw * 1.2);
  x.codePlate(plate, radius: 0.04, shadow: false, border: false);
  // نجوم دوخة.
  x.sparkles([
    Offset(c.dx - s * 0.62, c.dy - s * 0.62),
    Offset(c.dx + s * 0.66, c.dy - s * 0.5),
    Offset(c.dx + s * 0.6, c.dy + s * 0.66),
  ], 2.6 * u);
}
