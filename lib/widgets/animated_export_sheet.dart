import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/animated_export.dart';
import '../data/pro.dart';
import '../l10n.dart';
import '../native/capture_guard.dart';
import '../screens/paywall_screen.dart';
import '../theme.dart';
import 'common.dart';
import 'event_kit.dart' show PickChip, SecondaryButton, originOf;

/// شيت "متحرك للستوري": معاينة الحركة على تصميمك (للكل)، والحفظ والمشاركة
/// كفيديو أو GIF (برو).
///
/// [png] بيرجع صورة التصميم كاملة، وبعلامة رَمز إذا المستخدم مش برو
/// (نفس دالة الحفظ العادية بالشاشة). بننادي عليها مرة ثانية بعد ما يفتح برو.
Future<void> showAnimatedExportSheet(
  BuildContext context, {
  required Future<Uint8List> Function() png,
  required String fileName,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: AppColors.bg,
      builder: (_) => AnimatedExportSheet(png: png, fileName: fileName),
    );

enum StoryFormat { video, gif }

class AnimatedExportSheet extends StatefulWidget {
  const AnimatedExportSheet(
      {super.key, required this.png, required this.fileName});
  final Future<Uint8List> Function() png;
  final String fileName;

  @override
  State<AnimatedExportSheet> createState() => _AnimatedExportSheetState();
}

class _AnimatedExportSheetState extends State<AnimatedExportSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (kStorySeconds * 1000).round()),
  )..repeat();

  ui.Image? _base;

  /// الصورة اللي معنا انعملت وهو برو (بدون علامة)؟
  bool _baseClean = false;
  bool _failed = false;

  StoryFormat _format =
      storyVideoSupported ? StoryFormat.video : StoryFormat.gif;

  bool _busy = false;
  double _progress = 0;

  /// الملفات الجاهزة، عشان "احفظ" وبعدين "شارك" ما يعيدوا الشغل.
  final Map<StoryFormat, String> _ready = {};

  bool get _pro => Pro.instance.isPro;

  @override
  void initState() {
    super.initState();
    _loadBase();
  }

  @override
  void dispose() {
    _anim.dispose();
    _base?.dispose();
    super.dispose();
  }

  Future<void> _loadBase() async {
    try {
      final clean = _pro;
      final bytes = await widget.png();
      final im = await decodeStoryBase(bytes);
      if (!mounted) {
        im.dispose();
        return;
      }
      setState(() {
        _base?.dispose();
        _base = im;
        _baseClean = clean;
        _failed = false;
        _ready.clear();
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<String?> _build() async {
    if (_ready[_format] case final path?) return path;
    final base = _base;
    if (base == null) return null;
    setState(() {
      _busy = true;
      _progress = 0;
    });
    void onProgress(double p) {
      if (mounted) setState(() => _progress = p);
    }

    try {
      if (_format == StoryFormat.video) {
        try {
          final path = await buildStoryMp4(base, onProgress: onProgress);
          _ready[StoryFormat.video] = path;
          return path;
        } catch (_) {
          // المشفّر ما زبط على هالجهاز: بنعمله GIF بدل ما نوقف.
          if (mounted) {
            showToast(context,
                tr('ما زبط الفيديو على جهازك، عملناه GIF', "Video didn't work on this device, made a GIF"));
            setState(() => _format = StoryFormat.gif);
          }
        }
      }
      final gif = await buildStoryGif(base, onProgress: onProgress);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/${widget.fileName}.gif');
      await f.writeAsBytes(gif, flush: true);
      _ready[StoryFormat.gif] = f.path;
      return f.path;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// برو أول، وبعدين نتأكد إن الصورة بدون علامة.
  Future<bool> _unlock() async {
    if (!_pro && !await requirePro(context, ProFeature.animate)) return false;
    if (!_baseClean) await _loadBase();
    return _base != null && _baseClean;
  }

  Future<void> _save() async {
    if (_busy || !await _unlock()) return;
    try {
      final path = await _build();
      if (path == null || !mounted) return;
      if (!await Gal.hasPermission()) {
        if (!await Gal.requestPermission()) {
          if (mounted) {
            showToast(context,
                tr('لازم تسمح بحفظ الصور من الإعدادات', 'Allow saving photos in Settings'));
          }
          return;
        }
      }
      if (path.endsWith('.mp4')) {
        await Gal.putVideo(path);
      } else {
        await Gal.putImage(path);
      }
      if (mounted) {
        showToast(context,
            path.endsWith('.mp4')
                ? tr('انحفظ الفيديو بالصور', 'Video saved to Photos')
                : tr('انحفظ الـ GIF بالصور', 'GIF saved to Photos'));
      }
    } catch (_) {
      if (mounted) showToast(context, tr('صار خطأ، جرّب مرة ثانية', 'Something went wrong, try again'));
    }
  }

  Future<void> _share(Rect? origin) async {
    if (_busy || !await _unlock()) return;
    try {
      final path = await _build();
      if (path == null) return;
      await SharePlus.instance.share(ShareParams(
        files: [
          XFile(path,
              mimeType: path.endsWith('.mp4') ? 'video/mp4' : 'image/gif'),
        ],
        sharePositionOrigin: origin,
      ));
    } catch (_) {
      if (mounted) showToast(context, tr('صار خطأ، جرّب مرة ثانية', 'Something went wrong, try again'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Pro.instance,
      builder: (context, _) {
        final pro = _pro;
        final screenH = MediaQuery.sizeOf(context).height;
        final previewH = (screenH * .46).clamp(260.0, 520.0);
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 6, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: Text(tr('رمزك متحرك للستوري', 'Animated code for stories'),
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppColors.tx)),
                ),
                if (!pro) ProBadge(),
              ]),
              SizedBox(height: 4),
              Text(
                  tr('فيديو قصير بلفت النظر، والرمز بيضل واضح عشان ينمسح من الستوري.',
                      'A short eye-catching clip, and the code stays clear to scan from the story.'),
                  style: TextStyle(fontSize: 13.5, color: AppColors.mut)),
              SizedBox(height: 14),
              Center(
                child: ProCaptureGuard(
                  active: !pro,
                  feature: ProFeature.animate,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: SizedBox(
                      height: previewH,
                      width: previewH * 9 / 16,
                      child: _preview(),
                    ),
                  ),
                ),
              ),
              if (!pro) ...[
                SizedBox(height: 10),
                Text(
                    tr('هاي معاينة على تصميمك. الحفظ والمشاركة بدون علامة من برو.',
                        'This is a preview on your design. Saving and sharing without the mark is Pro.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: AppColors.mut)),
              ],
              SizedBox(height: 14),
              Row(children: [
                if (storyVideoSupported) ...[
                  Expanded(
                    child: PickChip(
                      label: tr('فيديو MP4', 'MP4 video'),
                      icon: Icons.movie_outlined,
                      selected: _format == StoryFormat.video,
                      onTap: _busy
                          ? () {}
                          : () => setState(() => _format = StoryFormat.video),
                    ),
                  ),
                  SizedBox(width: 8),
                ],
                Expanded(
                  child: PickChip(
                    label: 'GIF',
                    icon: Icons.gif_box_outlined,
                    selected: _format == StoryFormat.gif,
                    onTap: _busy
                        ? () {}
                        : () => setState(() => _format = StoryFormat.gif),
                  ),
                ),
              ]),
              SizedBox(height: 14),
              if (_busy) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: _progress <= 0 ? null : _progress,
                    minHeight: 8,
                    color: AppColors.lime,
                    backgroundColor: AppColors.s2,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                    _format == StoryFormat.video
                        ? tr('عم نجهّز الفيديو…', 'Making the video…')
                        : tr('عم نجهّز الـ GIF…', 'Making the GIF…'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.tx2)),
                SizedBox(height: 10),
              ],
              PrimaryButton(
                label: pro
                    ? tr('احفظ بالصور', 'Save to Photos')
                    : tr('افتح برو واحفظه', 'Unlock Pro to save'),
                icon: pro ? Icons.download_rounded : Icons.lock_outline_rounded,
                iconFirst: true,
                onTap: _busy || _base == null ? null : _save,
              ),
              SizedBox(height: 10),
              Builder(
                builder: (b) => SecondaryButton(
                  label: tr('شارك عالستوري', 'Share to a story'),
                  icon: Icons.ios_share_rounded,
                  onTap: _busy || _base == null
                      ? null
                      : () => _share(originOf(b)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _preview() {
    final base = _base;
    if (base == null) {
      return Container(
        color: const Color(0xFF0B0E12),
        alignment: Alignment.center,
        child: _failed
            ? Text(tr('ما قدرنا نجهّز المعاينة', "Couldn't make the preview"),
                style: TextStyle(color: Colors.white70, fontSize: 13))
            : CircularProgressIndicator(color: AppColors.lime),
      );
    }
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => CustomPaint(
        painter: StoryPainter(base, _anim.value * kStorySeconds),
      ),
    );
  }
}

/// نفس رسم الفيديو بالضبط، للمعاينة الحيّة.
class StoryPainter extends CustomPainter {
  StoryPainter(this.base, this.seconds);
  final ui.Image base;
  final double seconds;

  @override
  void paint(Canvas canvas, Size size) =>
      paintStoryFrame(canvas, size, base, seconds);

  @override
  bool shouldRepaint(StoryPainter old) =>
      old.seconds != seconds || old.base != base;
}
