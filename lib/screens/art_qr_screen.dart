import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/art_qr.dart';
import '../data/brand_kit.dart';
import '../data/pro.dart';
import '../l10n.dart';
import '../native/capture_guard.dart';
import '../native/scan_check.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/event_kit.dart';
import '../widgets/qr_view.dart';
import 'paywall_screen.dart';

/// الرمز الفني: رمزك جوا صورتك أو لوجوك، وبنجرّب نمسحه قبل ما تحفظه.
/// المجاني بيشوف المعاينة على صورته (والرمز ما بينقرا من لقطة الشاشة)،
/// والحفظ والمشاركة من برو.
class ArtQrScreen extends StatefulWidget {
  const ArtQrScreen({super.key, this.initialData});

  /// للاختبار والمعاينة: صورة جاهزة بدل ما نفتح المعرض.
  @visibleForTesting
  static ui.Image? debugPhoto;
  final String? initialData;

  @override
  State<ArtQrScreen> createState() => _ArtQrScreenState();
}

/// ألوان النقاط الغامقة (كلهم غامقين كفاية للمسح).
const kArtDarks = <Color>[
  Color(0xFF0B0E12),
  Color(0xFF14213D),
  Color(0xFF123524),
  Color(0xFF5A1220),
  Color(0xFF2E1A47),
];

class _ArtQrScreenState extends State<ArtQrScreen> {
  late final _text =
      TextEditingController(text: widget.initialData ?? 'https://');
  ArtQrOptions _o = const ArtQrOptions();
  ui.Image? _photo;
  bool _usingBrandLogo = false;

  /// نتيجة تجربة المسح: true/false، أو null (لسا بنفحص أو مش مدعوم).
  bool? _scans;
  bool _checking = false;
  Timer? _debounce;
  int _checkId = 0;
  bool _busy = false;

  bool get _pro => Pro.instance.isPro;
  String get _data => _text.text.trim();

  @override
  void initState() {
    super.initState();
    Pro.instance.addListener(_onPro);
    _photo = ArtQrScreen.debugPhoto;
    _text.addListener(_changed);
    BrandKit.instance.load().then((_) {
      if (mounted) setState(() {});
    });
    _changed();
  }

  void _onPro() => setState(() {});

  @override
  void dispose() {
    Pro.instance.removeListener(_onPro);
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  /// أي تغيير: نعيد الرسم ونجرّب المسح بعد شوي.
  void _changed() {
    setState(() {
      _scans = null;
      _checking = true;
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 650), _check);
  }

  Future<void> _check() async {
    final id = ++_checkId;
    final data = _data;
    if (data.isEmpty || artMatrix(data) == null) {
      if (mounted) setState(() => _checking = false);
      return;
    }
    // بنفحص النسخة النظيفة (حتى للمجاني) بس ما بنعرضها.
    final png = await renderArtQrPng(data, _o, photo: _photo, size: 900);
    final ok = png == null ? false : await ScanCheck.check(png, data);
    if (!mounted || id != _checkId) return;
    setState(() {
      _scans = ok;
      _checking = false;
    });
  }

  Future<ui.Image?> _decode(Uint8List bytes) async {
    final codec =
        await ui.instantiateImageCodec(bytes, targetWidth: 1400);
    return (await codec.getNextFrame()).image;
  }

  Future<void> _pickPhoto() async {
    try {
      final x = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 2000, maxHeight: 2000);
      if (x == null) return;
      final img = await _decode(await x.readAsBytes());
      if (!mounted) return;
      _photo = img;
      _usingBrandLogo = false;
      _changed();
    } catch (_) {
      if (mounted) {
        showToast(context, tr('ما قدرنا نفتح الصورة', "Couldn't open the image"));
      }
    }
  }

  Future<void> _useBrandLogo() async {
    final img = await LogoStore.instance.load(BrandKit.instance.logo);
    if (img == null || !mounted) return;
    _photo = img;
    _usingBrandLogo = true;
    _changed();
  }

  void _set(ArtQrOptions o) {
    _o = o;
    _changed();
  }

  // ---------- الحفظ والمشاركة ----------

  Future<String?> _cleanFile() async {
    final data = _data;
    if (artMatrix(data) == null) {
      showToast(context, tr('النص طويل كثير على رمز', 'The text is too long for a code'));
      return null;
    }
    final png = await renderArtQrPng(data, _o, photo: _photo, size: 1600);
    if (png == null) return null;
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/ramz_art_${DateTime.now().millisecondsSinceEpoch}.png');
    await f.writeAsBytes(png, flush: true);
    return f.path;
  }

  Future<bool> _unlock() async {
    if (_pro) return true;
    return requirePro(context, ProFeature.art);
  }

  Future<void> _save() async {
    if (_busy || !await _unlock() || !mounted) return;
    setState(() => _busy = true);
    try {
      final path = await _cleanFile();
      if (path == null || !mounted) return;
      if (!await Gal.hasPermission() && !await Gal.requestPermission()) {
        if (mounted) {
          showToast(context,
              tr('لازم تسمح بحفظ الصور من الإعدادات', 'Allow saving photos in Settings'));
        }
        return;
      }
      await Gal.putImage(path);
      if (mounted) showToast(context, tr('انحفظ بالصور', 'Saved to Photos'));
    } catch (_) {
      if (mounted) showToast(context, tr('صار خطأ، جرّب مرة ثانية', 'Something went wrong, try again'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(Rect? origin) async {
    if (_busy || !await _unlock() || !mounted) return;
    setState(() => _busy = true);
    try {
      final path = await _cleanFile();
      if (path == null) return;
      await SharePlus.instance.share(ShareParams(
        files: [XFile(path, mimeType: 'image/png')],
        sharePositionOrigin: origin,
      ));
    } catch (_) {
      if (mounted) showToast(context, tr('صار خطأ، جرّب مرة ثانية', 'Something went wrong, try again'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------- الواجهة ----------

  @override
  Widget build(BuildContext context) {
    final pro = _pro;
    final matrix = _data.isEmpty ? null : artMatrix(_data);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(children: [
          ScreenHeader(
            title: tr('الرمز الفني', 'Artistic QR'),
            subtitle: tr('رمزك جوا صورتك أو لوجوك',
                'Your code inside your photo or logo'),
            busy: _busy,
            trailing: [if (!pro) ProBadge()],
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.only(bottom: 20),
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(40, 4, 40, 10),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: ProCaptureGuard(
                      active: !pro,
                      feature: ProFeature.art,
                      child: matrix == null
                          ? _emptyPreview()
                          : CustomPaint(
                              painter: ArtQrPainter(
                                matrix: matrix,
                                options: _o,
                                photo: _photo,
                                preview: !pro,
                              ),
                            ),
                    ),
                  ),
                ),
                _scanBadge(matrix != null),
                Panel(
                  title: tr('شو بدو يفتح الرمز؟', 'What should the code open?'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _text,
                        textDirection: textDirFor(_text.text),
                        keyboardType: TextInputType.url,
                        decoration: fieldDecoration(hint: tr('رابط أو نص', 'A link or text')),
                      ),
                      if (_data.length > kArtSoftLimit)
                        Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            tr('النص طويل، الرمز الفني بطلع أحلى مع رابط قصير',
                                'Long text. Artistic codes look best with a short link'),
                            style: TextStyle(fontSize: 12.5, color: AppColors.mut),
                          ),
                        ),
                    ],
                  ),
                ),
                Panel(
                  title: tr('الصورة', 'Photo'),
                  child: Row(children: [
                    Expanded(
                      child: SecondaryButton(
                        label: _photo == null || _usingBrandLogo
                            ? tr('اختار صورة', 'Pick a photo')
                            : tr('غيّر الصورة', 'Change photo'),
                        icon: Icons.image_outlined,
                        height: 46,
                        onTap: _pickPhoto,
                      ),
                    ),
                    if (BrandKit.instance.logo != null) ...[
                      SizedBox(width: 10),
                      Expanded(
                        child: SecondaryButton(
                          label: tr('شعار علامتك', 'Your logo'),
                          icon: Icons.workspace_premium_outlined,
                          height: 46,
                          onTap: _useBrandLogo,
                        ),
                      ),
                    ],
                  ]),
                ),
                Panel(
                  title: tr('الشكل', 'Look'),
                  child: Wrap(spacing: 8, runSpacing: 8, children: [
                    PickChip(
                      label: tr('نقاط', 'Dots'),
                      icon: Icons.blur_on,
                      selected: _o.style == ArtStyle.dots,
                      onTap: () => _set(_o.copyWith(style: ArtStyle.dots)),
                    ),
                    PickChip(
                      label: tr('مدموج بالصورة', 'Blended'),
                      icon: Icons.gradient,
                      selected: _o.style == ArtStyle.blend,
                      onTap: () => _set(_o.copyWith(style: ArtStyle.blend)),
                    ),
                    PickChip(
                      label: tr('دوائر', 'Circles'),
                      selected: _o.round,
                      onTap: () => _set(_o.copyWith(round: true)),
                    ),
                    PickChip(
                      label: tr('مربعات', 'Squares'),
                      selected: !_o.round,
                      onTap: () => _set(_o.copyWith(round: false)),
                    ),
                  ]),
                ),
                Panel(
                  title: tr('حجم النقاط', 'Dot size'),
                  child: Column(children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: AppColors.accent,
                        thumbColor: AppColors.accent,
                        inactiveTrackColor: AppColors.line2,
                        overlayColor: AppColors.accent.withValues(alpha: .15),
                      ),
                      child: Slider(
                        value: _o.dot,
                        min: kArtMinDot,
                        max: kArtMaxDot,
                        onChanged: (v) {
                          setState(() => _o = _o.copyWith(dot: v));
                        },
                        onChangeEnd: (v) => _set(_o.copyWith(dot: v)),
                      ),
                    ),
                    Row(children: [
                      Text(tr('فنّي أكثر', 'More artistic'),
                          style: TextStyle(fontSize: 12, color: AppColors.mut)),
                      Spacer(),
                      Text(tr('أوضح للمسح', 'Easier to scan'),
                          style: TextStyle(fontSize: 12, color: AppColors.mut)),
                    ]),
                  ]),
                ),
                Panel(
                  title: tr('لون النقاط', 'Dot colour'),
                  child: Wrap(spacing: 12, runSpacing: 10, children: [
                    for (final c in kArtDarks)
                      Tap(
                        onTap: () => _set(_o.copyWith(dark: c)),
                        semanticLabel: tr('لون', 'Colour'),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: _o.dark == c
                                    ? AppColors.accent
                                    : AppColors.line2,
                                width: _o.dark == c ? 3 : 1.5),
                          ),
                        ),
                      ),
                  ]),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Row(children: [
                    Expanded(
                      child: PrimaryButton(
                        label: tr('احفظ بالصور', 'Save to Photos'),
                        icon: pro ? Icons.download_rounded : Icons.lock_outline,
                        iconFirst: true,
                        onTap: matrix == null ? null : _save,
                      ),
                    ),
                    SizedBox(width: 10),
                    Builder(
                      builder: (ctx) => SizedBox(
                        width: 130,
                        child: SecondaryButton(
                          label: tr('شارك', 'Share'),
                          icon: Icons.ios_share_rounded,
                          onTap: matrix == null
                              ? null
                              : () => _share(originOf(ctx)),
                        ),
                      ),
                    ),
                  ]),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _emptyPreview() => Container(
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.line),
        ),
        alignment: Alignment.center,
        padding: EdgeInsets.all(20),
        child: Text(
          _data.isEmpty
              ? tr('اكتب الرابط أو النص تحت', 'Type the link or text below')
              : tr('النص طويل كثير على رمز', 'The text is too long for a code'),
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.mut, fontSize: 14),
        ),
      );

  Widget _scanBadge(bool hasCode) {
    if (!hasCode) return SizedBox(height: 8);
    final (IconData icon, String text, Color color) = _checking
        ? (Icons.hourglass_top_rounded,
            tr('بنجرّب نمسحه…', 'Test-scanning it…'), AppColors.mut)
        : _scans == true
            ? (Icons.verified_rounded,
                tr('جرّبناه وبينمسح', 'Tested: it scans'), AppColors.accent)
            : _scans == false
                ? (Icons.warning_amber_rounded,
                    tr('صعب ينمسح، كبّر النقاط أو جرّب "مدموج"',
                        'Hard to scan. Make the dots bigger or try "Blended"'),
                    const Color(0xFFF2A93B))
                : (Icons.info_outline,
                    tr('جرّبه بكاميرا ثانية قبل الطباعة',
                        'Test it with another camera before printing'),
                    AppColors.mut);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, size: 17, color: color),
        SizedBox(width: 6),
        Flexible(
          child: Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

class ArtQrPainter extends CustomPainter {
  ArtQrPainter({
    required this.matrix,
    required this.options,
    this.photo,
    this.preview = false,
  });

  final QrMatrix matrix;
  final ArtQrOptions options;
  final ui.Image? photo;

  /// معاينة برو: رمز مخرّب وعلامة "رَمز برو".
  final bool preview;

  @override
  void paint(Canvas canvas, Size size) {
    paintArtQr(canvas, size, matrix, options, photo: photo, scramble: preview);
    if (preview) paintProTiles(canvas, Size.square(size.shortestSide));
  }

  @override
  bool shouldRepaint(ArtQrPainter old) =>
      old.matrix != matrix ||
      old.options != options ||
      old.photo != photo ||
      old.preview != preview;
}
