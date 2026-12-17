import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/pro.dart';
import '../l10n.dart';
import '../native/nfc_writer.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/event_kit.dart';
import '../widgets/qr_view.dart' show textDirFor;
import 'paywall_screen.dart';

/// الكتابة على ستيكر NFC: نفس محتوى الرمز، بس بتقرّب الجوال بدل ما تمسح.
/// المجاني بيجهّز وبيشوف المعاينة، والكتابة نفسها من برو.
class NfcWriteScreen extends StatefulWidget {
  const NfcWriteScreen({super.key, this.initialData});
  final String? initialData;

  @override
  State<NfcWriteScreen> createState() => _NfcWriteScreenState();
}

class _NfcWriteScreenState extends State<NfcWriteScreen> {
  late final _text =
      TextEditingController(text: widget.initialData ?? 'https://');
  String _status = 'ready';
  bool _busy = false;

  bool get _pro => Pro.instance.isPro;
  String get _data => _text.text.trim();

  @override
  void initState() {
    super.initState();
    Pro.instance.addListener(_onPro);
    _text.addListener(_onPro);
    NfcWriter.status().then((s) {
      if (mounted) setState(() => _status = s);
    });
  }

  void _onPro() => setState(() {});

  @override
  void dispose() {
    Pro.instance.removeListener(_onPro);
    _text.dispose();
    super.dispose();
  }

  Future<void> _write() async {
    if (_busy || _data.isEmpty) return;
    if (!_pro && !await requirePro(context, ProFeature.nfc)) return;
    if (!mounted) return;
    _status = await NfcWriter.status();
    if (!mounted) return;
    if (_status != 'ready') {
      setState(() {});
      showToast(context, _statusText(_status)!);
      return;
    }
    final payload = NfcPayload.from(_data);
    setState(() => _busy = true);
    // أندرويد ما عنده نافذة نظام: بنعرض شيتنا وإحنا مستنيين الستيكر.
    final android = defaultTargetPlatform == TargetPlatform.android;
    var sheetOpen = false;
    if (android) {
      sheetOpen = true;
      unawaited(showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        backgroundColor: AppColors.bg,
        builder: (_) => const _HoldSticker(),
      ).then((_) {
        // سكّر الشيت قبل ما نخلص = إلغاء.
        if (sheetOpen) {
          sheetOpen = false;
          NfcWriter.cancel();
        }
      }));
    }
    final r = await NfcWriter.write(
      payload,
      lang: isEn ? 'en' : 'ar',
      prompt: tr('قرّب ضهر الآيفون من الستيكر', 'Hold the top of your iPhone near the sticker'),
      done: tr('تمام! انكتب على الستيكر', 'Done! The sticker is written'),
      failed: tr('ما زبطت الكتابة، جرّب مرة ثانية', "Couldn't write it, try again"),
      tooSmall: tr('الستيكر صغير على هالنص', 'This sticker is too small for this text'),
      readOnly: tr('الستيكر مقفول وما بننكتب عليه', 'This sticker is locked'),
    );
    if (!mounted) return;
    if (sheetOpen) {
      sheetOpen = false;
      Navigator.of(context, rootNavigator: true).maybePop();
    }
    setState(() => _busy = false);
    final msg = switch (r) {
      NfcWriteStatus.ok => tr('انكتب! قرّب أي جوال من الستيكر وبيفتح',
          'Written! Any phone held near it will open it'),
      NfcWriteStatus.cancelled => null,
      NfcWriteStatus.unavailable => _statusText('unavailable'),
      NfcWriteStatus.off => _statusText('off'),
      NfcWriteStatus.readonly =>
        tr('الستيكر مقفول وما بننكتب عليه', 'This sticker is locked'),
      NfcWriteStatus.tooSmall => tr(
          'الستيكر صغير على هالنص، جرّب ${nfcStickerFor(payload.bytes).isEmpty ? 'رابط أقصر' : nfcStickerFor(payload.bytes)}',
          'Sticker too small. Try ${nfcStickerFor(payload.bytes).isEmpty ? 'a shorter link' : nfcStickerFor(payload.bytes)}'),
      NfcWriteStatus.unsupported => tr('هذا النوع من الستيكرات ما بنكتب عليه، جرّب NTAG',
          "This kind of tag isn't supported. Try an NTAG sticker"),
      NfcWriteStatus.error =>
        tr('ما زبطت الكتابة، جرّب مرة ثانية', "Couldn't write it, try again"),
    };
    if (msg != null) showToast(context, msg);
  }

  String? _statusText(String s) => switch (s) {
        'off' => tr('NFC مطفي، شغّله من الإعدادات', 'NFC is off. Turn it on in Settings'),
        'unavailable' => tr('جهازك ما فيه NFC للكتابة', "This device can't write NFC"),
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final pro = _pro;
    final payload = _data.isEmpty ? null : NfcPayload.from(_data);
    final sticker = payload == null ? '' : nfcStickerFor(payload.bytes);
    final warn = _statusText(_status);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(children: [
          ScreenHeader(
            title: tr('ستيكر NFC', 'NFC sticker'),
            subtitle: tr('بتقرّب الجوال وبيفتح، بدون مسح',
                'Tap a phone to open it, no scanning'),
            busy: _busy,
            trailing: [if (!pro) ProBadge()],
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.only(bottom: 20),
              children: [
                _StickerPreview(payload: payload),
                if (warn != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(children: [
                      Icon(Icons.info_outline, size: 18, color: Color(0xFFF2A93B)),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(warn,
                            style: TextStyle(fontSize: 13, color: Color(0xFFF2A93B))),
                      ),
                    ]),
                  ),
                Panel(
                  title: tr('شو بدو يفتح الستيكر؟', 'What should the sticker open?'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _text,
                        textDirection: textDirFor(_text.text),
                        keyboardType: TextInputType.url,
                        decoration: fieldDecoration(hint: tr('رابط، رقم تلفون، أو نص', 'A link, phone number or text')),
                      ),
                      if (payload != null) ...[
                        SizedBox(height: 10),
                        _infoRow(
                            Icons.label_outline,
                            payload.isLink
                                ? tr('بينكتب كرابط: الجوال بيفتحه لحاله',
                                    'Written as a link: phones open it right away')
                                : tr('بينكتب كنص: الجوال بيعرضه',
                                    'Written as text: phones show it')),
                        SizedBox(height: 6),
                        _infoRow(
                            Icons.sd_storage_outlined,
                            sticker.isEmpty
                                ? tr('النص طويل على الستيكرات العادية',
                                    'Too long for common stickers')
                                : tr('${arDigits('${payload.bytes}')} بايت، بيكفيه ستيكر $sticker',
                                    '${payload.bytes} bytes, a $sticker sticker is enough')),
                      ],
                    ],
                  ),
                ),
                Panel(
                  title: tr('كيف بتستعمله؟', 'How to use it'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _step('١', '1', tr('جيب ستيكرات NFC فاضية (NTAG213 أو 215)',
                          'Get blank NFC stickers (NTAG213 or 215)')),
                      _step('٢', '2', tr('اضغط "اكتب" وقرّب الجوال من الستيكر',
                          'Tap "Write" and hold your phone near the sticker')),
                      _step('٣', '3', tr('الصقه عالطاولة أو الباب أو كرت الشغل',
                          'Stick it on a table, door or business card')),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: PrimaryButton(
                    label: tr('اكتب على الستيكر', 'Write to sticker'),
                    icon: pro ? Icons.nfc_rounded : Icons.lock_outline,
                    iconFirst: true,
                    onTap: payload == null || _busy ? null : _write,
                  ),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) => Row(children: [
        Icon(icon, size: 16, color: AppColors.mut),
        SizedBox(width: 6),
        Expanded(
          child: Text(text, style: TextStyle(fontSize: 12.5, color: AppColors.tx2)),
        ),
      ]);

  Widget _step(String ar, String en, String text) => Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: AppColors.limeSoft, shape: BoxShape.circle),
            child: Text(tr(ar, en),
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accent)),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: TextStyle(fontSize: 13.5, color: AppColors.tx, height: 1.35)),
          ),
        ]),
      );
}

/// شكل الستيكر: دائرة فيها علامة NFC وشو بيفتح.
class _StickerPreview extends StatelessWidget {
  const _StickerPreview({required this.payload});
  final NfcPayload? payload;

  @override
  Widget build(BuildContext context) {
    final p = payload;
    final label = p == null ? '…' : (p.uri ?? p.text!);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Row(children: [
        Container(
          width: 112,
          height: 112,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Color(0xFF1C2230), Color(0xFF0E1218)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: AppColors.accent, width: 2),
            boxShadow: [
              BoxShadow(
                  color: AppColors.accent.withValues(alpha: .18),
                  blurRadius: 24,
                  spreadRadius: 2),
            ],
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.nfc_rounded, size: 36, color: AppColors.accent),
            SizedBox(height: 4),
            Text(tr('قرّب جوالك', 'Tap here'),
                style: TextStyle(fontSize: 11, color: AppColors.tx2)),
          ]),
        ),
        SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('لما حد يقرّب جواله:', 'When someone taps their phone:'),
                style: TextStyle(fontSize: 12.5, color: AppColors.mut)),
            SizedBox(height: 6),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.s1,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.line),
              ),
              child: Text(label,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textDirection: textDirFor(label),
                  style: TextStyle(fontSize: 13.5, color: AppColors.tx, height: 1.3)),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// شيت أندرويد وإحنا مستنيين الستيكر.
class _HoldSticker extends StatelessWidget {
  const _HoldSticker();

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.nfc_rounded, size: 56, color: AppColors.accent),
          SizedBox(height: 12),
          Text(tr('قرّب ضهر الجوال من الستيكر', 'Hold the back of your phone near the sticker'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.tx)),
          SizedBox(height: 6),
          Text(tr('وخليه ثابت لحد ما يخلص', 'Keep it still until it finishes'),
              style: TextStyle(fontSize: 13.5, color: AppColors.mut)),
          SizedBox(height: 18),
          SecondaryButton(
            label: tr('إلغاء', 'Cancel'),
            height: 48,
            onTap: () => Navigator.of(context).pop(),
          ),
        ]),
      );
}
