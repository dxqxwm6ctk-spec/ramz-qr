import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../data/pro.dart';
import '../l10n.dart';
import '../native/capture_guard.dart';
import '../native/text_reader.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/event_kit.dart';
import '../widgets/qr_view.dart' show textDirFor;
import 'paywall_screen.dart';

/// كم حرف بيشوف المجاني من النص قبل ما يتغبّش.
const kFreeOcrPreview = 70;

/// نسخ النص من صورة (على الجهاز، بدون نت). المجاني بيشوف أول سطر،
/// والنسخ والمشاركة من برو.
class OcrScreen extends StatefulWidget {
  const OcrScreen({super.key});

  /// للاختبار والمعاينة: صورة ونتيجة جاهزين بدل ما نفتح الكاميرا.
  @visibleForTesting
  static (String path, TextReadResult result)? debugInitial;

  @override
  State<OcrScreen> createState() => _OcrScreenState();
}

class _OcrScreenState extends State<OcrScreen> {
  final _text = TextEditingController();
  Uint8List? _bytes;
  bool _busy = false;
  bool _arabic = true;
  bool _read = false;

  bool get _pro => Pro.instance.isPro;

  @override
  void initState() {
    super.initState();
    Pro.instance.addListener(_onPro);
    final d = OcrScreen.debugInitial;
    if (d != null) {

      _bytes = File(d.$1).readAsBytesSync();
      _read = true;
      _arabic = d.$2.arabic;
      _text.text = d.$2.text;
    }
  }

  void _onPro() => setState(() {});

  @override
  void dispose() {
    Pro.instance.removeListener(_onPro);
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    XFile? x;
    try {
      x = await ImagePicker()
          .pickImage(source: source, maxWidth: 2400, maxHeight: 2400);
    } catch (_) {
      if (mounted) {
        showToast(context, tr('ما قدرنا نفتح الصورة', "Couldn't open the image"));
      }
      return;
    }
    if (x == null || !mounted) return;
    final bytes = await x.readAsBytes();
    if (!mounted) return;
    setState(() {
      _bytes = bytes;

      _busy = true;
      _read = false;
      _text.clear();
    });
    final r = await TextReader.read(x.path, arabicFirst: !isEn);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _read = true;
      _arabic = r?.arabic ?? true;
      _text.text = r?.text ?? '';
    });
    if (r == null) {
      showToast(context,
          tr('ما قدرنا نقرا الصورة على هالجهاز', "Couldn't read the image on this device"));
    }
  }

  Future<bool> _unlock() async =>
      _pro || await requirePro(context, ProFeature.ocr);

  Future<void> _copy() async {
    if (!await _unlock() || !mounted) return;
    await Clipboard.setData(ClipboardData(text: _text.text));
    if (mounted) showToast(context, tr('انتسخ النص', 'Text copied'));
  }

  Future<void> _share(Rect? origin) async {
    if (!await _unlock()) return;
    await SharePlus.instance
        .share(ShareParams(text: _text.text, sharePositionOrigin: origin));
  }

  @override
  Widget build(BuildContext context) {
    final pro = _pro;
    final hasText = _text.text.trim().isNotEmpty;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(children: [
          ScreenHeader(
            title: tr('نسخ النص من صورة', 'Copy text from a photo'),
            subtitle: defaultTargetPlatform == TargetPlatform.android
                ? tr('إنجليزي وأرقام، على جوالك بدون نت',
                    'English and numbers, on your phone, offline')
                : tr('عربي وإنجليزي، على جوالك بدون نت',
                    'Arabic and English, on your phone, offline'),
            busy: _busy,
            trailing: [if (!pro) ProBadge()],
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.only(bottom: 20),
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Row(children: [
                    Expanded(
                      child: SecondaryButton(
                        label: tr('صوّر', 'Camera'),
                        icon: Icons.photo_camera_outlined,
                        height: 50,
                        onTap: () => _pick(ImageSource.camera),
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: SecondaryButton(
                        label: tr('من الصور', 'From Photos'),
                        icon: Icons.photo_library_outlined,
                        height: 50,
                        onTap: () => _pick(ImageSource.gallery),
                      ),
                    ),
                  ]),
                ),
                if (_bytes != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        height: 180,
                        color: AppColors.s1,
                        child: Image.memory(_bytes!, fit: BoxFit.contain),
                      ),
                    ),
                  )
                else
                  _hint(),
                if (_busy)
                  Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(
                      child: Text(tr('بنقرا النص…', 'Reading the text…'),
                          style: TextStyle(color: AppColors.mut)),
                    ),
                  ),
                if (_read && !_busy)
                  Panel(
                    title: tr('النص', 'Text'),
                    child: hasText
                        ? ProCaptureGuard(
                            active: !pro,
                            feature: ProFeature.ocr,
                            child: pro ? _editor() : _teaser(),
                          )
                        : Text(
                            tr('ما لقينا نص بالصورة. جرّب صورة أوضح.',
                                'No text found. Try a clearer photo.'),
                            style: TextStyle(color: AppColors.mut, fontSize: 13.5)),
                  ),
                if (_read && !_busy && !_arabic)
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Icons.info_outline, size: 17, color: AppColors.mut),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          tr('على هالجهاز بنقرا الإنجليزي والأرقام بس. العربي لسا مش متوفر بدون نت.',
                              'On this device we read English and numbers only. Arabic is not available offline yet.'),
                          style: TextStyle(fontSize: 12.5, color: AppColors.mut, height: 1.35),
                        ),
                      ),
                    ]),
                  ),
                if (hasText && !_busy)
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Row(children: [
                      Expanded(
                        child: PrimaryButton(
                          label: tr('انسخ النص', 'Copy text'),
                          icon: pro ? Icons.copy_rounded : Icons.lock_outline,
                          iconFirst: true,
                          onTap: _copy,
                        ),
                      ),
                      SizedBox(width: 10),
                      Builder(
                        builder: (ctx) => SizedBox(
                          width: 130,
                          child: SecondaryButton(
                            label: tr('شارك', 'Share'),
                            icon: Icons.ios_share_rounded,
                            onTap: () => _share(originOf(ctx)),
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

  Widget _hint() => Container(
        margin: EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(children: [
          Icon(Icons.document_scanner_outlined, size: 34, color: AppColors.accent),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              tr('صوّر منيو، كرت، فاتورة، أو ورقة، وبنطلعلك النص جاهز للنسخ',
                  'Snap a menu, card, receipt or page and get the text ready to copy'),
              style: TextStyle(fontSize: 13.5, color: AppColors.tx2, height: 1.4),
            ),
          ),
        ]),
      );

  Widget _editor() => TextField(
        controller: _text,
        maxLines: null,
        minLines: 4,
        textDirection: textDirFor(_text.text),
        style: TextStyle(fontSize: 14.5, color: AppColors.tx, height: 1.45),
        decoration: fieldDecoration(),
      );

  /// أول سطر واضح، والباقي مغبّش (المعاينة للمجاني).
  Widget _teaser() {
    final t = _text.text;
    final cut = t.length <= kFreeOcrPreview ? t.length : kFreeOcrPreview;
    final head = t.substring(0, cut);
    final tail = t.substring(cut);
    final style = TextStyle(fontSize: 14.5, color: AppColors.tx, height: 1.45);
    final dir = textDirFor(t);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(head + (tail.isEmpty ? '' : '…'), textDirection: dir, style: style),
      if (tail.isNotEmpty) ...[
        SizedBox(height: 6),
        ClipRect(
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: Text(
              tail.length > 260 ? tail.substring(0, 260) : tail,
              maxLines: 4,
              overflow: TextOverflow.clip,
              textDirection: dir,
              style: style,
            ),
          ),
        ),
        SizedBox(height: 10),
        Tap(
          onTap: () => requirePro(context, ProFeature.ocr),
          semanticLabel: tr('افتح النص كامل', 'Unlock the full text'),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            ProBadge(small: true),
            SizedBox(width: 8),
            Text(
                tr('النص كامل (${arDigits('${t.length}')} حرف) مع برو',
                    'Full text (${t.length} characters) with Pro'),
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.accent)),
          ]),
        ),
      ],
    ]);
  }
}
