import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// الرمز المتحرك للستوري: نفس التصميم (قالب أو تصميم من الصفر) بحركة قصيرة
/// على خلفية غامقة بمقاس الستوري ٩:١٦.
///
/// الحركة (٤ ثواني):
///   ٠ – ٠٫٧: التصميم بيظهر ويكبر شوي (easeOutBack)، وإطار المسح بيقرّب عليه.
///   ٠٫٧ – ٢٫٨: خط مسح أخضر بينزل ويرجع على التصميم.
///   ٢٫٩ – ٣٫٥: لمعة مايلة بتمر عليه.
///   بعدين ثابت عشان الناس تقدر تمسحه من الستوري.
///
/// الفيديو (MP4) بينعمل بالجهاز نفسه على القناة "ramz/video"
/// (AVAssetWriter على iOS و MediaCodec على أندرويد)، والـ GIF بـ Dart.
/// كله بدون إنترنت.

const kStorySeconds = 4.0;

/// مقاس الفيديو (مضاعفات ١٦ عشان المشفّر).
const kStoryVideoW = 720;
const kStoryVideoH = 1280;
const kStoryVideoFps = 24;

/// الـ GIF أصغر عشان الحجم.
const kStoryGifW = 360;
const kStoryGifH = 640;
const kStoryGifFps = 12;

const _bgTop = ui.Color(0xFF0B0E12);
const _bgBottom = ui.Color(0xFF11170D);
const _lime = ui.Color(0xFFC8F23C);

double _clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

/// المستطيل اللي بيتحط فيه التصميم بإطار [size] (قبل التكبير).
ui.Rect storyDesignRect(ui.Size size, int baseW, int baseH) {
  final maxW = size.width * .80, maxH = size.height * .70;
  final k = math.min(maxW / baseW, maxH / baseH);
  final w = baseW * k, h = baseH * k;
  return ui.Rect.fromCenter(
      center: ui.Offset(size.width / 2, size.height * .47),
      width: w,
      height: h);
}

/// يرسم إطار الثانية [s] (من ٠ لـ [kStorySeconds]).
void paintStoryFrame(ui.Canvas c, ui.Size size, ui.Image base, double s) {
  final w = size.width, h = size.height;
  final u = w / 720;
  final full = ui.Offset.zero & size;

  // الخلفية.
  c.drawRect(
      full,
      ui.Paint()
        ..shader = ui.Gradient.linear(
            ui.Offset.zero, ui.Offset(0, h), [_bgTop, _bgBottom]));

  final rect = storyDesignRect(size, base.width, base.height);
  final center = rect.center;

  final tIn = _clamp01(s / .7);
  final appear = Curves.easeOutBack.transform(tIn);
  final opacity = Curves.easeOut.transform(tIn);
  final k = .86 + .14 * appear;

  // توهّج أخضر خفيف ورا التصميم.
  final pulse = .5 + .5 * math.sin(s * math.pi);
  final glowR = math.max(rect.width, rect.height) * .78;
  c.drawCircle(
      center,
      glowR,
      ui.Paint()
        ..shader = ui.Gradient.radial(center, glowR, [
          _lime.withValues(alpha: .16 * opacity * (.75 + .25 * pulse)),
          _lime.withValues(alpha: 0),
        ]));

  c.save();
  c.translate(center.dx, center.dy);
  c.scale(k);
  c.translate(-center.dx, -center.dy);

  final rr = ui.RRect.fromRectAndRadius(rect, ui.Radius.circular(18 * u));

  // ظل.
  c.drawRRect(
      rr.shift(ui.Offset(0, 12 * u)),
      ui.Paint()
        ..color = const ui.Color(0xFF000000).withValues(alpha: .5 * opacity)
        ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, 26 * u));

  c.saveLayer(rect.inflate(2),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF).withValues(alpha: opacity));
  c.clipRRect(rr);
  c.drawImageRect(
      base,
      ui.Rect.fromLTWH(0, 0, base.width.toDouble(), base.height.toDouble()),
      rect,
      ui.Paint()..filterQuality = ui.FilterQuality.high);

  // خط المسح: بينزل وبيرجع.
  final ts = (s - .7) / 2.1;
  if (ts > 0 && ts < 1) {
    final p = .5 - .5 * math.cos(ts * 2 * math.pi);
    final y = rect.top + p * rect.height;
    final fade = _clamp01(math.sin(ts * math.pi) * 4);
    final down = ts < .5;
    final trail = 90 * u;
    final band = down
        ? ui.Rect.fromLTRB(rect.left, y - trail, rect.right, y)
        : ui.Rect.fromLTRB(rect.left, y, rect.right, y + trail);
    c.drawRect(
        band,
        ui.Paint()
          ..shader = ui.Gradient.linear(
              ui.Offset(0, down ? band.top : band.bottom),
              ui.Offset(0, y),
              [_lime.withValues(alpha: 0), _lime.withValues(alpha: .32 * fade)]));
    c.drawRect(
        ui.Rect.fromLTRB(rect.left, y - 6 * u, rect.right, y + 6 * u),
        ui.Paint()
          ..color = _lime.withValues(alpha: .55 * fade)
          ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, 8 * u));
    c.drawRect(ui.Rect.fromLTRB(rect.left, y - 1.6 * u, rect.right, y + 1.6 * u),
        ui.Paint()..color = _lime.withValues(alpha: fade));
  }

  // لمعة مايلة.
  final tsh = (s - 2.9) / .6;
  if (tsh > 0 && tsh < 1) {
    final bw = rect.width * .28;
    final x = rect.left - bw * 2 + Curves.easeInOut.transform(tsh) * (rect.width + bw * 4);
    final shine = ui.Path()
      ..moveTo(x, rect.bottom)
      ..lineTo(x + bw, rect.bottom)
      ..lineTo(x + bw * 2, rect.top)
      ..lineTo(x + bw, rect.top)
      ..close();
    c.drawPath(
        shine,
        ui.Paint()
          ..shader = ui.Gradient.linear(
              ui.Offset(x, 0),
              ui.Offset(x + bw * 2, 0),
              [
                const ui.Color(0x00FFFFFF),
                const ui.Color(0x55FFFFFF),
                const ui.Color(0x00FFFFFF),
              ],
              [0, .5, 1]));
  }
  c.restore(); // الطبقة

  // زوايا إطار المسح.
  final tb = _clamp01((s - .45) / .45);
  if (tb > 0) {
    final e = Curves.easeOut.transform(tb);
    final breathe = s > 1 ? 3 * u * math.sin((s - 1) * math.pi * 1.5) : 0.0;
    final f = rect.inflate(16 * u + (1 - e) * 34 * u + breathe);
    final len = math.min(f.width, f.height) * .13;
    final p = ui.Paint()
      ..color = _lime.withValues(alpha: e)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 6 * u
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round;
    final r = 14 * u;
    void corner(ui.Offset o, double dx, double dy) {
      c.drawPath(
          ui.Path()
            ..moveTo(o.dx, o.dy + dy * len)
            ..lineTo(o.dx, o.dy + dy * r)
            ..quadraticBezierTo(o.dx, o.dy, o.dx + dx * r, o.dy)
            ..lineTo(o.dx + dx * len, o.dy),
          p);
    }

    corner(f.topLeft, 1, 1);
    corner(f.topRight, -1, 1);
    corner(f.bottomLeft, 1, -1);
    corner(f.bottomRight, -1, -1);
  }
  c.restore();
}

/// يحوّل PNG لصورة، بعرض [maxWidth] بالأكثر (البوسترات بتكون كبيرة).
Future<ui.Image> decodeStoryBase(Uint8List png, {int maxWidth = 1200}) async {
  final buf = await ui.ImmutableBuffer.fromUint8List(png);
  final desc = await ui.ImageDescriptor.encoded(buf);
  final codec = desc.width > maxWidth
      ? await desc.instantiateCodec(targetWidth: maxWidth)
      : await desc.instantiateCodec();
  final frame = await codec.getNextFrame();
  codec.dispose();
  desc.dispose();
  buf.dispose();
  return frame.image;
}

/// إطار واحد كـ RGBA خام (معتم بالكامل).
Future<Uint8List> storyFrameRgba(ui.Image base, int w, int h, double s) async {
  final rec = ui.PictureRecorder();
  paintStoryFrame(ui.Canvas(rec), ui.Size(w.toDouble(), h.toDouble()), base, s);
  final pic = rec.endRecording();
  final im = await pic.toImage(w, h);
  pic.dispose();
  final bd = await im.toByteData(format: ui.ImageByteFormat.rawRgba);
  im.dispose();
  return bd!.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
}

/// مدة كل إطار بالـ GIF (بأجزاء المية من الثانية)، موزّعة عشان المجموع يطلع
/// [kStorySeconds] بالضبط.
List<int> gifDurations(int frames, int fps) => [
      for (var i = 0; i < frames; i++)
        ((i + 1) * 100 / fps).round() - (i * 100 / fps).round(),
    ];

/// GIF للستوري. الرسم هون، والترميز (التقيل) بـ isolate ثاني.
Future<Uint8List> buildStoryGif(ui.Image base,
    {void Function(double progress)? onProgress}) async {
  final n = (kStorySeconds * kStoryGifFps).round();
  final frames = <TransferableTypedData>[];
  for (var i = 0; i < n; i++) {
    frames.add(TransferableTypedData.fromList(
        [await storyFrameRgba(base, kStoryGifW, kStoryGifH, i / kStoryGifFps)]));
    onProgress?.call(.45 * (i + 1) / n);
  }
  final durations = gifDurations(n, kStoryGifFps);
  final out = await Isolate.run(
      () => encodeStoryGif(frames, kStoryGifW, kStoryGifH, durations));
  onProgress?.call(1);
  return out;
}

@visibleForTesting
Uint8List encodeStoryGif(List<TransferableTypedData> frames, int w, int h,
    List<int> durations) {
  final enc = img.GifEncoder(repeat: 0, samplingFactor: 20);
  for (var i = 0; i < frames.length; i++) {
    final bytes = frames[i].materialize();
    enc.addFrame(
        img.Image.fromBytes(
            width: w, height: h, bytes: bytes, numChannels: 4),
        duration: durations[i]);
  }
  return enc.finish()!;
}

/// الفيديو بيشتغل على الموبايل بس.
bool get storyVideoSupported =>
    debugStoryVideoSupported ??
    (!kIsWeb && (Platform.isIOS || Platform.isAndroid));

@visibleForTesting
bool? debugStoryVideoSupported;

const _video = MethodChannel('ramz/video');

/// MP4 للستوري (H.264، ٧٢٠×١٢٨٠، ٢٤ إطار بالثانية). بيرجع مسار الملف.
/// إذا صار خطأ بالمشفّر بيرمي استثناء، والشاشة بترجع للـ GIF.
Future<String> buildStoryMp4(ui.Image base,
    {void Function(double progress)? onProgress}) async {
  final dir = await getTemporaryDirectory();
  final path =
      '${dir.path}/ramz_story_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}.mp4';
  final n = (kStorySeconds * kStoryVideoFps).round();
  await _video.invokeMethod<void>('start', {
    'path': path,
    'width': kStoryVideoW,
    'height': kStoryVideoH,
    'fps': kStoryVideoFps,
  });
  try {
    for (var i = 0; i < n; i++) {
      final rgba =
          await storyFrameRgba(base, kStoryVideoW, kStoryVideoH, i / kStoryVideoFps);
      await _video.invokeMethod<void>('frame', rgba);
      onProgress?.call(.95 * (i + 1) / n);
    }
    await _video.invokeMethod<void>('finish');
  } catch (_) {
    try {
      await _video.invokeMethod<void>('cancel');
    } catch (_) {}
    rethrow;
  }
  final f = File(path);
  if (!await f.exists() || await f.length() < 1000) {
    throw StateError('empty video');
  }
  onProgress?.call(1);
  return path;
}
