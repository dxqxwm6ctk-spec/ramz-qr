import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/pro.dart';
import '../l10n.dart';
import '../screens/paywall_screen.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// حماية معاينات برو من لقطات الشاشة، على القناة "ramz/capture".
///
/// - أندرويد: FLAG_SECURE بس وإحنا على شاشة فيها معاينة برو (اللقطة بتطلع سودا).
/// - iOS: ما في منع، فبنعرف لما ينعمل سكرين شوت ونعرض رسالة لطيفة لبرو،
///   ولما الشاشة تنسجّل بنغبّش المعاينة.
/// الجهة الثانية: MainActivity.kt و AppDelegate.swift.
class CaptureGuard {
  CaptureGuard._() {
    _ch.setMethodCallHandler(_onCall);
  }
  static final instance = CaptureGuard._();
  static const _ch = MethodChannel('ramz/capture');

  /// الشاشة عم تنسجّل أو تنعرض على شاشة ثانية (iOS).
  final recording = ValueNotifier<bool>(false);

  final _shots = StreamController<void>.broadcast();
  Stream<void> get screenshots => _shots.stream;

  int _secure = 0;
  bool _asked = false;
  DateTime _lastPrompt = DateTime.fromMillisecondsSinceEpoch(0);

  Future<dynamic> _onCall(MethodCall c) async {
    switch (c.method) {
      case 'screenshot':
        _shots.add(null);
      case 'captured':
        recording.value = c.arguments == true;
    }
    return null;
  }

  Future<void> _invoke(String method, [Object? args]) async {
    try {
      await _ch.invokeMethod<Object?>(method, args);
    } catch (_) {
      // منصة بدون القناة (اختبارات، ويب...).
    }
  }

  void _start() {
    if (_asked) return;
    _asked = true;
    () async {
      try {
        recording.value =
            await _ch.invokeMethod<bool>('isCaptured') ?? false;
      } catch (_) {}
    }();
  }

  void _setSecure(bool on) {
    final before = _secure > 0;
    _secure = (_secure + (on ? 1 : -1)).clamp(0, 1 << 20);
    final now = _secure > 0;
    if (before != now) _invoke('setSecure', now);
  }

  /// رسالة وحدة كل نص دقيقة كحد أقصى، حتى لو في أكثر من معاينة بالشاشة.
  bool _mayPrompt() {
    final now = DateTime.now();
    if (now.difference(_lastPrompt) < const Duration(seconds: 30)) return false;
    _lastPrompt = now;
    return true;
  }
}

/// يلف معاينة برو: بيمنع/بيلاحظ لقطات الشاشة وهو [active].
class ProCaptureGuard extends StatefulWidget {
  const ProCaptureGuard({
    super.key,
    required this.active,
    required this.child,
    this.feature = ProFeature.templates,
    this.prompt = true,
  });

  final bool active;
  final Widget child;
  final ProFeature feature;

  /// نعرض رسالة برو بعد السكرين شوت (مش على صفحة برو نفسها).
  final bool prompt;

  @override
  State<ProCaptureGuard> createState() => _ProCaptureGuardState();
}

class _ProCaptureGuardState extends State<ProCaptureGuard> {
  StreamSubscription<void>? _sub;

  CaptureGuard get _g => CaptureGuard.instance;

  @override
  void initState() {
    super.initState();
    _g._start();
    if (widget.active) _g._setSecure(true);
    _sub = _g.screenshots.listen((_) => _onShot());
  }

  @override
  void didUpdateWidget(ProCaptureGuard old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _g._setSecure(widget.active);
  }

  @override
  void dispose() {
    _sub?.cancel();
    if (widget.active) _g._setSecure(false);
    super.dispose();
  }

  void _onShot() {
    if (!mounted || !widget.active || !widget.prompt) return;
    if (Pro.instance.isPro) return;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    if (!_g._mayPrompt()) return;
    showScreenshotProPrompt(context, widget.feature);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return ValueListenableBuilder<bool>(
      valueListenable: _g.recording,
      builder: (context, rec, child) => !rec
          ? child!
          : Stack(
              fit: StackFit.passthrough,
              children: [
                ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                  child: child!,
                ),
                Positioned.fill(
                  child: Center(
                    child: Container(
                      margin: const EdgeInsets.all(16),
                      padding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: .6),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        tr('معاينة برو مخفية وقت تسجيل الشاشة',
                            'Pro preview is hidden while recording'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ),
                  ),
                ),
              ],
            ),
      child: widget.child,
    );
  }
}

/// الرسالة اللي بتطلع بعد سكرين شوت لمعاينة برو.
Future<void> showScreenshotProPrompt(BuildContext context, ProFeature feature) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: AppColors.s1,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.auto_awesome_rounded, size: 34, color: AppColors.accent),
              const SizedBox(height: 10),
              Text(
                tr('عجبك التصميم؟', 'Like this design?'),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.tx),
              ),
              const SizedBox(height: 6),
              Text(
                tr('اللقطة بتطلع بعلامة برو والرمز فيها ما بينقرا. مع رَمز برو بتحفظه بجودة كاملة وبدون علامة.',
                    "Screenshots carry the Pro mark and the code in them won't scan. With Ramz Pro you save it in full quality, with no mark."),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, height: 1.5, color: AppColors.tx2),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                label: tr('شوف رَمز برو', 'See Ramz Pro'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  showPaywall(context, feature: feature);
                },
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(tr('مش هلأ', 'Not now'),
                    style: TextStyle(color: AppColors.mut)),
              ),
            ],
          ),
        ),
      ),
    );
