import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../data/history_store.dart';
import '../data/qr_content.dart';
import '../data/qr_item.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'result_screen.dart';
import 'settings_sheet.dart';

/// شاشة ١: المسح بالكاميرا.
class ScanScreen extends StatefulWidget {
  /// هل تبويب المسح ظاهر الآن؟ (نطفي الكاميرا إذا لا).
  final bool active;
  const ScanScreen({super.key, required this.active});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.normal,
  );

  late final AnimationController _line = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat(reverse: true);

  bool _routeOpen = false;
  bool _appPaused = false;
  int _zoom = 1;
  QrItem? _found;

  bool get _cameraOn => widget.active && !_routeOpen && !_appPaused;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // نطفي الكاميرا لما يطلع المستخدم من التطبيق، ونرجعها لما يرجع.
    final paused = state != AppLifecycleState.resumed;
    if (paused != _appPaused) setState(() => _appPaused = paused);
  }

  @override
  void didUpdateWidget(ScanScreen old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active && !widget.active) _zoom = 1;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _line.dispose();
    _pulse.dispose();
    unawaited(_controller.dispose());
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (!_cameraOn) return;
    String? raw;
    for (final b in capture.barcodes) {
      if (b.rawValue != null && b.rawValue!.isNotEmpty) {
        raw = b.rawValue;
        break;
      }
    }
    if (raw == null || raw == _found?.data) return;
    final parsed = QrContent.parse(raw);
    final item = await HistoryStore.instance.add(QrItem(
      id: HistoryStore.newId(),
      kind: QrKind.scan,
      type: parsed.type,
      title: parsed.title,
      data: raw,
      display: parsed.display,
      createdAt: DateTime.now(),
    ));
    if (HistoryStore.instance.vibrate) unawaited(HapticFeedback.mediumImpact());
    if (mounted) setState(() => _found = item);
  }

  Future<void> _openFound() async {
    final item = _found;
    if (item == null) return;
    setState(() => _routeOpen = true);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ResultScreen(itemId: item.id, justSaved: true),
      ),
    );
    if (mounted) {
      setState(() {
        _routeOpen = false;
        _found = null;
        _zoom = 1;
      });
    }
  }

  Future<void> _setZoom(int z) async {
    setState(() => _zoom = z);
    try {
      await _controller.setZoomScale(z == 2 ? 0.4 : 0.0);
    } catch (_) {}
  }

  Future<void> _toggleFlash() async {
    try {
      await _controller.toggleTorch();
    } catch (_) {
      if (mounted) showToast(context, 'الفلاش غير متاح على هذا الجهاز');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
          child: Row(
            children: [
              const RamzLogo(),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('رَمز',
                        style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            height: 1.1)),
                    Text('امسح وأنشئ رموز QR',
                        style: TextStyle(
                            fontSize: 11.5, color: AppColors.dim, height: 1.3)),
                  ],
                ),
              ),
              IconBtn(
                icon: Icons.settings_outlined,
                label: 'الإعدادات',
                onTap: () => showSettingsSheet(context),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 6, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('امسح أي رمز',
                  style: TextStyle(
                      fontSize: 27, fontWeight: FontWeight.w700, height: 1.35)),
              SizedBox(height: 4),
              Text('وجّه الكاميرا نحو الرمز، والباقي علينا.',
                  style: TextStyle(fontSize: 14.5, color: AppColors.mut)),
            ],
          ),
        ),
        Expanded(child: _viewfinder()),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          child: _found == null
              ? const SizedBox(width: double.infinity)
              : _foundCard(_found!),
        ),
      ],
    );
  }

  Widget _viewfinder() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      constraints: const BoxConstraints(minHeight: 300),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF11151B),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: AppColors.line),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_cameraOn)
            MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              errorBuilder: (context, error) => _cameraError(error),
              placeholderBuilder: (_) =>
                  const ColoredBox(color: Color(0xFF11151B)),
            ),
          // تظليل خفيف على الأطراف.
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [Colors.transparent, Color(0x80000000)],
                  stops: [0.55, 1],
                  radius: 0.9,
                ),
              ),
            ),
          ),
          Center(child: _frame()),
          Positioned(top: 14, right: 14, left: 14, child: _topControls()),
          Positioned(
              bottom: 16,
              left: 0,
              right: 0,
              child: Center(child: _statusPill())),
        ],
      ),
    );
  }

  Widget _cameraError(MobileScannerException error) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: const Color(0xFF11151B),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.no_photography_outlined,
                color: AppColors.mut, size: 36),
            const SizedBox(height: 12),
            Text(
              denied ? 'التطبيق يحتاج إذن الكاميرا' : 'ما قدرنا نشغّل الكاميرا',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              denied
                  ? 'افتح إعدادات الجهاز واسمح لـ «رَمز» باستخدام الكاميرا، ثم ارجع هنا.'
                  : 'جرّب تسكّر التطبيق وتفتحه مرة ثانية.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppColors.mut),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topControls() {
    return Row(
      children: [
        ValueListenableBuilder<MobileScannerState>(
          valueListenable: _controller,
          builder: (context, state, _) {
            final on = state.torchState == TorchState.on;
            return Tap(
              onTap: _toggleFlash,
              semanticLabel: on ? 'إطفاء الفلاش' : 'تشغيل الفلاش',
              selected: on,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? AppColors.lime : const Color(0xB80B0E12),
                  border: Border.all(color: const Color(0x14FFFFFF)),
                ),
                child: Icon(
                  on ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                  size: 20,
                  color: on ? AppColors.onLime : AppColors.lime,
                ),
              ),
            );
          },
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xB80B0E12),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0x14FFFFFF)),
          ),
          child: Row(
            children: [
              for (final z in const [(1, '١×'), (2, '٢×')])
                Tap(
                  onTap: () => _setZoom(z.$1),
                  semanticLabel: 'تكبير ${z.$2}',
                  selected: _zoom == z.$1,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    constraints: const BoxConstraints(minWidth: 46),
                    height: 36,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: _zoom == z.$1 ? AppColors.tx : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      z.$2,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: _zoom == z.$1 ? AppColors.onLime : AppColors.tx2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _frame() {
    const size = 236.0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _CornersPainter())),
          AnimatedBuilder(
            animation: _line,
            builder: (context, _) {
              final t = Curves.easeInOut.transform(_line.value);
              return Positioned(
                left: 16,
                right: 16,
                top: size * (0.06 + 0.86 * t),
                child: Container(
                  height: 3,
                  decoration: BoxDecoration(
                    color: AppColors.lime,
                    borderRadius: BorderRadius.circular(3),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.lime.withValues(alpha: .42),
                        blurRadius: 18,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _statusPill() {
    final found = _found != null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xCC0B0E12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x14FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: found
                ? const AlwaysStoppedAnimation(1)
                : Tween(begin: 1.0, end: .35).animate(_pulse),
            child: Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                  color: AppColors.lime, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            found ? 'تم العثور على رمز' : 'جارٍ البحث عن رمز…',
            style: const TextStyle(fontSize: 13, color: AppColors.tx2),
          ),
        ],
      ),
    );
  }

  Widget _foundCard(QrItem item) {
    final isUrl = item.type == QrType.url;
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Color.alphaBlend(const Color(0x12C8F23C), AppColors.s1),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.limeLine),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.lime,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(item.type.icon, size: 20, color: AppColors.onLime),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'تم العثور على ${item.type == QrType.text ? 'نص' : item.type.label}',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.lime),
                  ),
                  Text(
                    isUrl ? item.display : item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: isUrl ? TextDirection.ltr : null,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Tap(
              onTap: _openFound,
              semanticLabel: 'فتح',
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  children: [
                    Text('فتح',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.onLime)),
                    SizedBox(width: 6),
                    Icon(Icons.arrow_forward_rounded,
                        size: 16, color: AppColors.onLime),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// زوايا الإطار الليمونية الأربعة.
class _CornersPainter extends CustomPainter {
  const _CornersPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const len = 46.0;
    const r = 22.0;
    const w = 4.0;
    final p = Paint()
      ..color = AppColors.lime
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    const h = w / 2;
    final W = size.width, H = size.height;
    // أعلى يسار
    canvas.drawPath(
      Path()
        ..moveTo(h, len)
        ..lineTo(h, r)
        ..arcToPoint(const Offset(r, h), radius: const Radius.circular(r - h))
        ..lineTo(len, h),
      p,
    );
    // أعلى يمين
    canvas.drawPath(
      Path()
        ..moveTo(W - len, h)
        ..lineTo(W - r, h)
        ..arcToPoint(Offset(W - h, r), radius: const Radius.circular(r - h))
        ..lineTo(W - h, len),
      p,
    );
    // أسفل يمين
    canvas.drawPath(
      Path()
        ..moveTo(W - h, H - len)
        ..lineTo(W - h, H - r)
        ..arcToPoint(Offset(W - r, H - h), radius: const Radius.circular(r - h))
        ..lineTo(W - len, H - h),
      p,
    );
    // أسفل يسار
    canvas.drawPath(
      Path()
        ..moveTo(len, H - h)
        ..lineTo(r, H - h)
        ..arcToPoint(Offset(h, H - r), radius: const Radius.circular(r - h))
        ..lineTo(h, H - len),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
