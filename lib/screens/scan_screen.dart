import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../data/history_store.dart';
import '../data/link_check.dart';
import '../data/qr_content.dart';
import '../data/qr_item.dart';
import '../data/scan_feedback.dart';
import '../data/settings.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/link_guard.dart';
import '../widgets/special_cards.dart';
import 'nav.dart';
import 'result_screen.dart';
import 'settings_sheet.dart';

/// كل الصيغ اللي بنقرأها لما يكون "كل أنواع الباركود" شغّال.
const _allFormats = <BarcodeFormat>[
  BarcodeFormat.qrCode,
  BarcodeFormat.ean13,
  BarcodeFormat.ean8,
  BarcodeFormat.upcA,
  BarcodeFormat.upcE,
  BarcodeFormat.code128,
  BarcodeFormat.code39,
  BarcodeFormat.code93,
  // itf14 هو نفس قيمة itf القديمة (itf صار deprecated بـ mobile_scanner 7).
  BarcodeFormat.itf14,
  BarcodeFormat.codabar,
  BarcodeFormat.dataMatrix,
  BarcodeFormat.pdf417,
  BarcodeFormat.aztec,
];

/// الصيغ المطلوبة حسب الإعدادات.
List<BarcodeFormat> _scanFormats() => AppSettings.instance.allBarcodes
    ? _allFormats
    : const [BarcodeFormat.qrCode];

/// ألوان ثابتة فوق الكاميرا (منطقة الكاميرا غامقة بالوضعين).
const _glass = Color(0xB80B0E12);
const _glassStrong = Color(0xCC0B0E12);
const _glassLine = Color(0x14FFFFFF);
const _camText = Color(0xFFF3F5F0);
const _camText2 = Color(0xFFD3D9D0);
const _camMut = Color(0xFFA3ACB7);

/// يبني عنصر سجل من رمز ممسوح.
QrItem _itemFrom(String raw, String format) {
  final parsed = QrContent.parse(raw, format: format);
  return QrItem(
    id: HistoryStore.newId(),
    kind: QrKind.scan,
    type: parsed.type,
    title: parsed.title,
    data: raw,
    display: parsed.display,
    createdAt: DateTime.now(),
    format: format,
  );
}

/// اسم صيغة الرمز اللي بنخزنه (qrCode لو مش معروفة).
String _formatName(Barcode b) =>
    (b.format == BarcodeFormat.unknown || b.format == BarcodeFormat.all)
        ? 'qrCode'
        : b.format.name;

/// يختار صورة من المعرض ويقرأ الرمز اللي فيها.
/// يرجّع العنصر المحفوظ، أو null (ألغى، ما في رمز، أو خطأ؛ وبيعرض رسالة).
Future<QrItem?> _pickAndAnalyze(
  BuildContext context,
  MobileScannerController controller,
) async {
  XFile? file;
  try {
    file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
  } on PlatformException catch (e) {
    if (context.mounted) {
      final denied =
          e.code.contains('access_denied') || e.code.contains('permission');
      showToast(
        context,
        denied
            ? tr('اسمح لـ «رَمز» يوصل للصور من إعدادات الجهاز',
                'Allow Ramz to access your photos in the device settings')
            : tr('ما قدرنا نفتح الصور', "Couldn't open your photos"),
      );
    }
    return null;
  } catch (_) {
    if (context.mounted) {
      showToast(
          context, tr('ما قدرنا نفتح الصور', "Couldn't open your photos"));
    }
    return null;
  }
  // المستخدم سكّر المعرض بدون ما يختار: ولا رسالة.
  if (file == null) return null;

  BarcodeCapture? capture;
  try {
    capture =
        await controller.analyzeImage(file.path, formats: _scanFormats());
  } on UnsupportedError {
    if (context.mounted) {
      showToast(
          context,
          tr('قراءة الصور مش مدعومة على هذا الجهاز',
              "Reading photos isn't supported on this device"));
    }
    return null;
  } catch (_) {
    capture = null;
  }

  Barcode? hit;
  for (final b in capture?.barcodes ?? const <Barcode>[]) {
    if ((b.rawValue ?? '').isNotEmpty) {
      hit = b;
      break;
    }
  }
  if (hit == null) {
    if (context.mounted) {
      showToast(context,
          tr('ما لقينا رمز بالصورة', "We couldn't find a code in this photo"));
    }
    return null;
  }
  final item = await HistoryStore.instance
      .add(_itemFrom(hit.rawValue!, _formatName(hit)));
  unawaited(ScanFeedback.success());
  return item;
}

/// مسح رمز من صورة بالمعرض (تقدر تستدعيه أي شاشة، مثل الأدوات).
/// إذا لقينا رمز بنحفظه بالسجل ونفتح صفحة النتيجة، وإذا لا بنعرض رسالة.
Future<void> scanFromGallery(BuildContext context) async {
  final controller = MobileScannerController(
    autoStart: false,
    formats: _scanFormats(),
  );
  try {
    final item = await _pickAndAnalyze(context, controller);
    if (item != null && context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ResultScreen(itemId: item.id, justSaved: true),
        ),
      );
    }
  } finally {
    // ما بيأثر على كاميرا شاشة المسح إذا كانت شغّالة.
    unawaited(controller.dispose().catchError((Object _) {}));
  }
}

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
  late MobileScannerController _controller;
  late bool _allFormatsOn;
  int _controllerGen = 0;

  late final AnimationController _line = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 700),
  )..repeat(reverse: true);

  /// وميض الإطار لما ينمسح رمز.
  late final AnimationController _hit = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 360),
  );

  bool _routeOpen = false;
  bool _appPaused = false;
  bool _picking = false;
  bool _busy = false;

  /// التكبير اليدوي: ١ أو ٢.
  int _zoom = 1;

  /// التكبير التلقائي الحالي (٠ = بدون، أقصاه ٠٫٥).
  double _autoZoom = 0;

  /// المستخدم رجّع ١× بنفسه بعد ما قرّبنا: ما نقرّب لحالنا لحد ما يلاقي رمز.
  bool _autoSuppressed = false;
  DateTime _idleSince = DateTime.now();
  DateTime _lastNudge = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _autoTimer;

  QrItem? _found;

  /// المسح المتعدد: الرموز اللي انمسحت بهالجلسة (الأحدث أولًا).
  final List<QrItem> _session = [];
  final Set<String> _sessionKeys = {};

  bool get _batch => AppSettings.instance.batchScan;
  bool get _cameraOn =>
      widget.active && !_routeOpen && !_appPaused && !_picking;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _allFormatsOn = AppSettings.instance.allBarcodes;
    _controller = _makeController();
    AppSettings.instance.addListener(_onSettings);
    _autoTimer =
        Timer.periodic(Duration(milliseconds: 500), (_) => _autoZoomTick());
  }

  MobileScannerController _makeController() => MobileScannerController(
        formats: _scanFormats(),
        detectionSpeed: DetectionSpeed.normal,
      );

  void _onSettings() {
    if (!mounted) return;
    final s = AppSettings.instance;
    if (s.allBarcodes != _allFormatsOn) {
      // الصيغ ثابتة داخل الـ controller: نعمل واحد جديد ونسكّر القديم.
      _allFormatsOn = s.allBarcodes;
      final old = _controller;
      _controller = _makeController();
      _controllerGen++;
      _resetZoomState();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(old.dispose().catchError((Object _) {}));
      });
    }
    if (!s.batchScan && _session.isNotEmpty) {
      _session.clear();
      _sessionKeys.clear();
    }
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // نطفي الكاميرا لما يطلع المستخدم من التطبيق، ونرجعها لما يرجع.
    final paused = state != AppLifecycleState.resumed;
    if (paused != _appPaused) {
      setState(() {
        _appPaused = paused;
        if (paused) _resetZoomState();
      });
    }
  }

  @override
  void didUpdateWidget(ScanScreen old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active && !widget.active) _resetZoomState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppSettings.instance.removeListener(_onSettings);
    _autoTimer?.cancel();
    _line.dispose();
    _pulse.dispose();
    _hit.dispose();
    unawaited(_controller.dispose().catchError((Object _) {}));
    super.dispose();
  }

  // ───────────── التكبير ─────────────

  /// الكاميرا انطفت أو رجعت: نرجّع التكبير للبداية.
  void _resetZoomState() {
    _zoom = 1;
    _autoZoom = 0;
    _autoSuppressed = false;
    _idleSince = DateTime.now();
  }

  Future<void> _applyZoom(double scale) async {
    try {
      if (_controller.value.isRunning) await _controller.setZoomScale(scale);
    } catch (_) {}
  }

  Future<void> _setZoom(int z) async {
    final hadAuto = _autoZoom > 0;
    setState(() {
      _zoom = z;
      _autoZoom = 0;
      if (z == 1 && hadAuto) _autoSuppressed = true;
      _idleSince = DateTime.now();
    });
    await _applyZoom(z == 2 ? 0.4 : 0.0);
  }

  bool get _autoAllowed =>
      _cameraOn &&
      _zoom == 1 &&
      !_autoSuppressed &&
      (_batch || _found == null) &&
      _controller.value.isRunning &&
      _controller.value.error == null;

  /// كل نص ثانية: إذا مرّ ٢٫٥ ث بدون نتيجة، نقرّب خطوة خطوة لحد ٠٫٥.
  void _autoZoomTick() {
    if (!mounted) return;
    if (!_autoAllowed) {
      if (!_controller.value.isRunning) _idleSince = DateTime.now();
      return;
    }
    final idle = DateTime.now().difference(_idleSince).inMilliseconds;
    if (idle < 2500) return;
    final steps = 1 + (idle - 2500) ~/ 1800;
    final target = math.min(0.5, 0.12 * steps);
    if (target > _autoZoom + 0.001) _stepAutoZoom(target);
  }

  void _stepAutoZoom(double target) {
    final t = target.clamp(0.0, 0.5);
    if ((t - _autoZoom).abs() < 0.001) return;
    setState(() => _autoZoom = t);
    unawaited(_applyZoom(t));
  }

  /// لقينا رمز: نرجّع التكبير التلقائي ونبدأ العدّ من جديد.
  void _resetAutoZoom() {
    _idleSince = DateTime.now();
    _autoSuppressed = false;
    if (_autoZoom > 0) {
      _autoZoom = 0;
      if (_zoom == 1) unawaited(_applyZoom(0));
    }
  }

  /// حجم الرمز نسبة لأصغر بُعد بالصورة (٠..١)، أو null إذا مش معروف.
  double? _relSize(Barcode b, Size image) {
    final side = image.shortestSide;
    if (side <= 0) return null;
    double w = b.size.width, h = b.size.height;
    if ((w <= 0 || h <= 0) && b.corners.length >= 3) {
      final xs = b.corners.map((o) => o.dx);
      final ys = b.corners.map((o) => o.dy);
      w = xs.reduce(math.max) - xs.reduce(math.min);
      h = ys.reduce(math.max) - ys.reduce(math.min);
    }
    if (w <= 0 || h <= 0) return null;
    return math.max(w, h) / side;
  }

  /// رمز ظاهر بالكاميرا بس صغير وما انقرأ: نقرّب خطوة.
  void _maybeNudgeForSmall(BarcodeCapture capture) {
    if (!_autoAllowed || _autoZoom >= 0.5) return;
    final now = DateTime.now();
    if (now.difference(_lastNudge).inMilliseconds < 800) return;
    final image = capture.size.isEmpty ? _controller.value.size : capture.size;
    for (final b in capture.barcodes) {
      if ((b.rawValue ?? '').isNotEmpty) continue;
      final rel = _relSize(b, image);
      if (rel != null && rel < 0.22) {
        _lastNudge = now;
        _stepAutoZoom(_autoZoom + 0.12);
        return;
      }
    }
  }

  // ───────────── المسح ─────────────

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (!_cameraOn || !mounted) return;
    final hits = [
      for (final b in capture.barcodes)
        if ((b.rawValue ?? '').isNotEmpty) b,
    ];
    if (hits.isEmpty) {
      _maybeNudgeForSmall(capture);
      return;
    }
    if (_batch) {
      await _onBatchHits(hits);
    } else {
      await _onSingleHit(hits.first);
    }
  }

  void _flashFrame() {
    unawaited(_hit.forward(from: 0).then((_) {
      if (mounted) _hit.reverse();
    }));
  }

  Future<void> _onSingleHit(Barcode b) async {
    final raw = b.rawValue!;
    if (_busy || raw == _found?.data) return;
    _busy = true;
    try {
      final item =
          await HistoryStore.instance.add(_itemFrom(raw, _formatName(b)));
      unawaited(ScanFeedback.success());
      if (!mounted) return;
      _resetAutoZoom();
      _flashFrame();
      setState(() => _found = item);
    } finally {
      _busy = false;
    }
  }

  Future<void> _onBatchHits(List<Barcode> hits) async {
    final fresh = <Barcode>[];
    for (final b in hits) {
      // نفس الرمز بنفس الجلسة: نتجاهله.
      if (_sessionKeys.add(b.rawValue!)) fresh.add(b);
    }
    if (fresh.isEmpty) return;
    for (final b in fresh) {
      final item = await HistoryStore.instance
          .add(_itemFrom(b.rawValue!, _formatName(b)));
      if (!mounted) return;
      _session.removeWhere((e) => e.id == item.id);
      _session.insert(0, item);
    }
    unawaited(ScanFeedback.success());
    if (!mounted) return;
    _resetAutoZoom();
    _flashFrame();
    setState(() {});
  }

  Future<void> _openItem(QrItem item) async {
    setState(() => _routeOpen = true);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ResultScreen(itemId: item.id, justSaved: true),
      ),
    );
    if (mounted) {
      setState(() {
        _routeOpen = false;
        if (identical(item, _found)) _found = null;
        _resetZoomState();
      });
    }
  }

  Future<void> _fromGallery() async {
    if (_picking) return;
    setState(() => _picking = true);
    final item = await _pickAndAnalyze(context, _controller);
    if (!mounted) return;
    setState(() => _picking = false);
    if (item == null) return;
    if (_batch) {
      _sessionKeys.add(item.data);
      _session.removeWhere((e) => e.id == item.id);
      _session.insert(0, item);
    }
    await _openItem(item);
  }

  Future<void> _toggleFlash() async {
    try {
      await _controller.toggleTorch();
    } catch (_) {
      if (mounted) {
        showToast(
            context,
            tr('الفلاش غير متاح على هذا الجهاز',
                "Flash isn't available on this device"));
      }
    }
  }

  void _toggleBatch() {
    final on = !_batch;
    if (on) setState(() => _found = null);
    unawaited(AppSettings.instance.setBatchScan(on));
  }

  void _finishBatch() {
    setState(() {
      _session.clear();
      _sessionKeys.clear();
    });
    homeTab.value = Tabs.history;
  }

  Future<void> _copy(QrItem item) async {
    final parsed = QrContent.parse(item.data, format: item.format);
    await Clipboard.setData(ClipboardData(text: parsed.copyText));
    if (mounted) showToast(context, tr('انتسخ', 'Copied'));
  }

  Future<void> _openContent(QrItem item) async {
    final uri = QrContent.parse(item.data, format: item.format).openUri;
    if (uri == null) return;
    final ok = await openLinkSafely(context, uri);
    // رابط ويب ما انفتح غالبًا لأن المستخدم اختار "لا تفتحه": بدون رسالة.
    final web = uri.scheme == 'http' || uri.scheme == 'https';
    if (!ok && !web && mounted) {
      showToast(
          context, tr('ما في تطبيق يفتح هذا الرمز', 'No app can open this code'));
    }
  }

  // ───────────── الواجهة ─────────────

  @override
  Widget build(BuildContext context) {
    // فوق شريط التبويب الزجاجي العائم.
    final bottom = MediaQuery.paddingOf(context).bottom + 96;
    return LayoutBuilder(
      builder: (context, c) {
        // الشاشات القصيرة: نخبّي العنوان الكبير حتى تضل الكاميرا مريحة.
        final roomy = c.maxHeight > 660;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(),
            if (roomy) _heading() else SizedBox(height: 6),
            Expanded(child: _viewfinder()),
            AnimatedSize(
              duration: Duration(milliseconds: 220),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: _batch
                  ? _batchTray()
                  : _found == null
                      ? SizedBox(width: double.infinity, height: 14)
                      : _foundCard(_found!),
            ),
            SizedBox(height: bottom),
          ],
        );
      },
    );
  }

  Widget _header() {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Row(
        children: [
          RamzLogo(),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('رَمز', 'Ramz'),
                    style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                        color: AppColors.tx)),
                Text(tr('امسح وأنشئ رموز QR', 'Scan and create QR codes'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11.5, color: AppColors.dim, height: 1.3)),
              ],
            ),
          ),
          SizedBox(width: 8),
          _batchChip(),
          SizedBox(width: 8),
          IconBtn(
            icon: Icons.settings_outlined,
            label: tr('الإعدادات', 'Settings'),
            onTap: () => showSettingsSheet(context),
          ),
        ],
      ),
    );
  }

  Widget _batchChip() {
    final on = _batch;
    return Tap(
      onTap: _toggleBatch,
      semanticLabel: tr('مسح متعدد', 'Batch scan'),
      selected: on,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 180),
        height: 44,
        padding: EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: on ? AppColors.lime : AppColors.s1,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: on ? AppColors.lime : AppColors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              on ? Icons.library_add_check_rounded : Icons.burst_mode_outlined,
              size: 18,
              color: on ? AppColors.onLime : AppColors.tx,
            ),
            SizedBox(width: 6),
            Text(
              tr('مسح متعدد', 'Batch'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: on ? AppColors.onLime : AppColors.tx,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heading() {
    final all = AppSettings.instance.allBarcodes;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 6, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _batch
                ? tr('امسح كذا رمز ورا بعض', 'Scan several codes in a row')
                : tr('امسح أي رمز', 'Scan any code'),
            style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w700,
                height: 1.35,
                color: AppColors.tx),
          ),
          SizedBox(height: 4),
          Text(
            _batch
                ? tr('كل رمز جديد بينحفظ بالسجل لحاله، والكاميرا بتضل شغّالة.',
                    'Each new code is saved to history and the camera keeps going.')
                : all
                    ? tr('وجّه الكاميرا نحو رمز QR أو باركود، والباقي علينا.',
                        'Point the camera at a QR code or barcode. We do the rest.')
                    : tr('وجّه الكاميرا نحو الرمز، والباقي علينا.',
                        'Point the camera at the code. We do the rest.'),
            style: TextStyle(fontSize: 14.5, color: AppColors.mut),
          ),
        ],
      ),
    );
  }

  Widget _viewfinder() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 20),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.camBg,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: AppColors.line),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_cameraOn)
            MobileScanner(
              key: ValueKey('scanner-$_controllerGen'),
              controller: _controller,
              onDetect: _onDetect,
              errorBuilder: (context, error) => _cameraError(error),
              placeholderBuilder: (_) => ColoredBox(color: AppColors.camBg),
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
          ValueListenableBuilder<MobileScannerState>(
            valueListenable: _controller,
            builder: (context, state, child) => state.error != null
                ? SizedBox.shrink()
                : IgnorePointer(child: Center(child: child)),
            child: _frame(),
          ),
          Positioned(top: 14, right: 14, left: 14, child: _topControls()),
          Positioned(
            bottom: 16,
            left: 14,
            right: 14,
            child: ValueListenableBuilder<MobileScannerState>(
              valueListenable: _controller,
              builder: (context, state, _) => state.error != null
                  ? SizedBox.shrink()
                  : IgnorePointer(child: Center(child: _statusPill())),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cameraError(MobileScannerException error) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: AppColors.camBg,
      child: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 72, 24, 56),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.no_photography_outlined, color: _camMut, size: 36),
              SizedBox(height: 12),
              Text(
                denied
                    ? tr('التطبيق يحتاج إذن الكاميرا', 'Ramz needs camera access')
                    : tr('ما قدرنا نشغّل الكاميرا',
                        "We couldn't start the camera"),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600, color: _camText),
              ),
              SizedBox(height: 6),
              Text(
                denied
                    ? tr(
                        'افتح إعدادات الجهاز واسمح لـ «رَمز» باستخدام الكاميرا، ثم ارجع هنا.',
                        'Open your device settings, allow Ramz to use the camera, then come back.')
                    : tr('جرّب تسكّر التطبيق وتفتحه مرة ثانية.',
                        'Try closing the app and opening it again.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: _camMut, height: 1.5),
              ),
              SizedBox(height: 16),
              Tap(
                onTap: _fromGallery,
                semanticLabel: tr('امسح من صورة', 'Scan from a photo'),
                child: Container(
                  height: 44,
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: AppColors.lime,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.photo_library_outlined,
                          size: 18, color: AppColors.onLime),
                      SizedBox(width: 8),
                      Text(
                        tr('امسح من صورة بدالها', 'Scan from a photo instead'),
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.onLime),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roundGlassBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool on = false,
  }) {
    return Tap(
      onTap: onTap,
      semanticLabel: label,
      selected: on,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 180),
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? AppColors.lime : _glass,
          border: Border.all(color: _glassLine),
        ),
        child:
            Icon(icon, size: 20, color: on ? AppColors.onLime : AppColors.lime),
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
            return _roundGlassBtn(
              icon: on ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              label: on
                  ? tr('إطفاء الفلاش', 'Turn flash off')
                  : tr('تشغيل الفلاش', 'Turn flash on'),
              onTap: _toggleFlash,
              on: on,
            );
          },
        ),
        SizedBox(width: 8),
        _roundGlassBtn(
          icon: Icons.photo_library_outlined,
          label: tr('امسح من صورة', 'Scan from a photo'),
          onTap: _fromGallery,
        ),
        Spacer(),
        _zoomPill(),
      ],
    );
  }

  Widget _zoomPill() {
    final opts = [(1, '${arDigits(1)}×'), (2, '${arDigits(2)}×')];
    return Container(
      padding: EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _glass,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _glassLine),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final z in opts)
            Tap(
              onTap: () => _setZoom(z.$1),
              semanticLabel: tr('تكبير ${z.$2}', 'Zoom ${z.$2}'),
              selected: _zoom == z.$1,
              child: AnimatedContainer(
                duration: Duration(milliseconds: 180),
                constraints: BoxConstraints(minWidth: 46),
                height: 36,
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: _zoom == z.$1 ? _camText : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      z.$2,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: _zoom == z.$1 ? AppColors.onLime : _camText2,
                      ),
                    ),
                    // نقطة صغيرة لما نكون مقرّبين تلقائيًا.
                    if (z.$1 == 1 && _autoZoom > 0) ...[
                      SizedBox(width: 4),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                            color: Color(0xFF6E8F00), shape: BoxShape.circle),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _frame() {
    const size = 236.0;
    return AnimatedBuilder(
      animation: _hit,
      builder: (context, child) {
        final t = Curves.easeOut.transform(_hit.value);
        return Transform.scale(
          scale: 1 + 0.05 * t,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: AppColors.lime.withValues(alpha: 0.14 * t),
            ),
            child: child,
          ),
        );
      },
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _CornersPainter())),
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
      ),
    );
  }

  Widget _statusPill() {
    final found = !_batch && _found != null;
    final String text;
    if (found) {
      text = tr('تم العثور على رمز', 'Code found');
    } else if (_batch && _session.isNotEmpty) {
      text = tr('انمسح ${arDigits(_session.length)}، كمّل للي بعده',
          '${_session.length} scanned, keep going');
    } else if (_autoZoom > 0) {
      text = tr('عم نقرّب شوي…', 'Zooming in a little…');
    } else {
      text = tr('جارٍ البحث عن رمز…', 'Looking for a code…');
    }
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: _glassStrong,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _glassLine),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: found
                ? AlwaysStoppedAnimation(1)
                : Tween(begin: 1.0, end: .35).animate(_pulse),
            child: Container(
              width: 8,
              height: 8,
              decoration:
                  BoxDecoration(color: AppColors.lime, shape: BoxShape.circle),
            ),
          ),
          SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: _camText2),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────── بطاقة النتيجة ─────────────

  Widget _foundCard(QrItem item) {
    final parsed = QrContent.parse(item.data, format: item.format);
    final isUrl = item.type == QrType.url;
    final linear = item.isLinear;
    final report =
        isUrl ? checkLink(parsed.openUri?.toString() ?? item.data) : null;
    final risky = report != null && report.level != LinkRisk.safe;

    final String kindLabel;
    if (linear) {
      kindLabel = '${item.type.label} · ${formatLabel(item.format)}';
    } else {
      kindLabel = tr(
          'تم العثور على ${item.type == QrType.text ? 'نص' : item.type.label}',
          'Found: ${item.type.label}');
    }

    final String main;
    TextDirection? mainDir;
    if (report != null) {
      main = report.site;
      mainDir = TextDirection.ltr;
    } else if (linear) {
      main = item.data;
      mainDir = TextDirection.ltr;
    } else {
      main = item.title.isNotEmpty ? item.title : item.display;
    }

    String? openLabel;
    var openIcon = Icons.open_in_new_rounded;
    if (parsed.openUri != null) {
      if (linear) {
        openLabel = tr('ابحث عن المنتج', 'Search product');
        openIcon = Icons.search_rounded;
      } else {
        openLabel = tr('افتح', 'Open');
      }
    }

    return Semantics(
      liveRegion: true,
      child: Container(
        margin: EdgeInsets.fromLTRB(20, 14, 20, 0),
        padding: EdgeInsetsDirectional.fromSTEB(12, 12, 4, 12),
        decoration: BoxDecoration(
          color: Color.alphaBlend(AppColors.limeSoft, AppColors.s1),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.limeLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.lime,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child:
                      Icon(item.type.icon, size: 20, color: AppColors.onLime),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        kindLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.accent),
                      ),
                      SizedBox(height: 1),
                      Row(
                        children: [
                          if (report != null) ...[
                            Icon(
                              report.https
                                  ? Icons.lock_rounded
                                  : Icons.lock_open_rounded,
                              size: 14,
                              color:
                                  report.https ? AppColors.ok : AppColors.warn,
                            ),
                            SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              main,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: mainDir,
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.tx),
                            ),
                          ),
                        ],
                      ),
                      if (risky) ...[
                        SizedBox(height: 3),
                        _riskTag(report.level),
                      ],
                      ..._typeExtra(parsed),
                    ],
                  ),
                ),
                Tap(
                  onTap: () => setState(() => _found = null),
                  semanticLabel: tr('إخفاء', 'Dismiss'),
                  child: SizedBox(
                    width: 40,
                    height: 44,
                    child: Icon(Icons.close_rounded,
                        size: 18, color: AppColors.mut),
                  ),
                ),
              ],
            ),
            if (parsed.type == QrType.secret) ...[
              SizedBox(height: 10),
              Padding(
                padding: EdgeInsetsDirectional.only(end: 8),
                child: SecretUnlockCard(data: item.data, compact: true),
              ),
            ],
            SizedBox(height: 10),
            Padding(
              padding: EdgeInsetsDirectional.only(end: 8),
              child: Row(
                children: [
                  _cardAction(
                    icon: Icons.copy_rounded,
                    label: tr('نسخ', 'Copy'),
                    onTap: () => _copy(item),
                  ),
                  if (openLabel != null) ...[
                    SizedBox(width: 8),
                    _cardAction(
                      icon: openIcon,
                      label: openLabel,
                      onTap: () => _openContent(item),
                      flex: linear ? 3 : 2,
                    ),
                  ],
                  SizedBox(width: 8),
                  _cardAction(
                    icon: Icons.arrow_forward_rounded,
                    label: tr('التفاصيل', 'Details'),
                    onTap: () => _openItem(item),
                    primary: true,
                    flex: 3,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// سطر إضافي للدفع والفاتورة تحت الاسم.
  List<Widget> _typeExtra(ParsedQr parsed) {
    final pay = parsed.payment;
    if (pay != null) {
      return [
        SizedBox(height: 2),
        Text(
          pay.amountLabel ?? tr('المبلغ بتدخله أنت', 'You enter the amount'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13, color: AppColors.tx2),
        ),
        if (!pay.crcValid) ...[
          SizedBox(height: 3),
          _tag(paymentTamperWarning(), AppColors.danger),
        ],
      ];
    }
    final inv = parsed.invoice;
    if (inv != null) {
      return [
        if (inv.total != null) ...[
          SizedBox(height: 2),
          Text(
            '${tr('الإجمالي', 'Total')}: ${inv.total}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: AppColors.tx2),
          ),
        ],
        SizedBox(height: 3),
        _tag(invoiceTrialNote(), AppColors.warn),
      ];
    }
    return const [];
  }

  Widget _tag(String text, Color c) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style:
                TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c),
          ),
        ),
      ],
    );
  }

  Widget _riskTag(LinkRisk level) {
    final c = linkRiskColor(level);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        SizedBox(width: 6),
        Flexible(
          child: Text(
            level == LinkRisk.danger
                ? tr('الرابط مشبوه', 'Looks suspicious')
                : tr('انتبه قبل ما تفتحه', 'Be careful before opening'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style:
                TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c),
          ),
        ),
      ],
    );
  }

  Widget _cardAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool primary = false,
    int flex = 2,
  }) {
    final fg = primary ? AppColors.onLime : AppColors.tx;
    final iconW = Icon(icon, size: 16, color: fg);
    return Expanded(
      flex: flex,
      child: Tap(
        onTap: onTap,
        semanticLabel: label,
        child: Container(
          height: 44,
          padding: EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: primary ? AppColors.lime : AppColors.s1,
            borderRadius: BorderRadius.circular(14),
            border: primary ? null : Border.all(color: AppColors.line),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (!primary) ...[iconW, SizedBox(width: 6)],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w600, color: fg),
                ),
              ),
              if (primary) ...[SizedBox(width: 6), iconW],
            ],
          ),
        ),
      ),
    );
  }

  // ───────────── شريط المسح المتعدد ─────────────

  Widget _batchTray() {
    final n = _session.length;
    final shown = _session.take(8).toList();
    return Container(
      margin: EdgeInsets.fromLTRB(20, 14, 20, 0),
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.s1,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: n > 0 ? AppColors.limeLine : AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AnimatedSwitcher(
                duration: Duration(milliseconds: 200),
                transitionBuilder: (child, a) =>
                    ScaleTransition(scale: a, child: child),
                child: Container(
                  key: ValueKey(n),
                  constraints: BoxConstraints(minWidth: 40),
                  height: 40,
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: n > 0 ? AppColors.lime : AppColors.s3,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    arDigits(n),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: n > 0 ? AppColors.onLime : AppColors.mut,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('مسح متعدد', 'Batch scan'),
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.accent),
                      ),
                      Text(
                        n == 0
                            ? tr('امسح الرموز وحدة ورا الثانية',
                                'Scan codes one after another')
                            : tr('انحفظ ${arDigits(n)} بالسجل',
                                '$n saved to history'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.tx),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: 10),
              Tap(
                onTap: _finishBatch,
                semanticLabel: tr('خلصت', 'Done'),
                child: Container(
                  height: 44,
                  padding: EdgeInsets.symmetric(horizontal: 18),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.lime,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    tr('خلصت', 'Done'),
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onLime),
                  ),
                ),
              ),
            ],
          ),
          if (shown.isNotEmpty) ...[
            SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: shown.length,
                separatorBuilder: (_, __) => SizedBox(width: 6),
                itemBuilder: (context, i) => _sessionChip(shown[i]),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sessionChip(QrItem item) {
    final isUrl = item.type == QrType.url;
    final text = isUrl
        ? (checkLink(item.data)?.site ?? item.display)
        : item.isLinear
            ? item.data
            : (item.title.isNotEmpty ? item.title : item.display);
    return Tap(
      onTap: () => _openItem(item),
      semanticLabel: '${item.type.label}: $text',
      child: Container(
        constraints: BoxConstraints(maxWidth: 170),
        padding: EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.s2,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(item.type.icon, size: 15, color: AppColors.accent),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection:
                    isUrl || item.isLinear ? TextDirection.ltr : null,
                style: TextStyle(fontSize: 12.5, color: AppColors.tx2),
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
        ..arcToPoint(Offset(r, h), radius: Radius.circular(r - h))
        ..lineTo(len, h),
      p,
    );
    // أعلى يمين
    canvas.drawPath(
      Path()
        ..moveTo(W - len, h)
        ..lineTo(W - r, h)
        ..arcToPoint(Offset(W - h, r), radius: Radius.circular(r - h))
        ..lineTo(W - h, len),
      p,
    );
    // أسفل يمين
    canvas.drawPath(
      Path()
        ..moveTo(W - h, H - len)
        ..lineTo(W - h, H - r)
        ..arcToPoint(Offset(W - r, H - h), radius: Radius.circular(r - h))
        ..lineTo(W - len, H - h),
      p,
    );
    // أسفل يسار
    canvas.drawPath(
      Path()
        ..moveTo(len, H - h)
        ..lineTo(r, H - h)
        ..arcToPoint(Offset(h, H - r), radius: Radius.circular(r - h))
        ..lineTo(h, H - len),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
