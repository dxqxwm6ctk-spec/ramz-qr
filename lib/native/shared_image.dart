import 'dart:async';
import 'dart:io' show File, Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../data/history_store.dart';
import '../data/qr_content.dart';
import '../data/qr_item.dart';
import '../data/scan_feedback.dart';
import '../data/settings.dart';
import '../l10n.dart';
import '../screens/result_screen.dart';
import '../widgets/common.dart';

/// "افتح في رَمز": صورة أو لقطة شاشة مشاركة من تطبيق ثاني (أندرويد).
///
/// الجانب الأصلي (ShareTargetActivity و MainActivity) بينسخ الصورة لمجلد الكاش
/// وبيعطي Dart مسار الملف على القناة "ramz/shared_image":
/// - Dart بيسأل "takePendingImage" عند التشغيل (التطبيق كان مسكّر).
/// - الجانب الأصلي بينادي "onSharedImage" لما توصل صورة والتطبيق شغّال،
///   وDart بيرجع يسأل "takePendingImage" (بيرجع المسار مرة وحدة بس).
///
/// على iOS ما في Share Extension بهالإصدار، فالقناة مش موجودة وما بيصير إشي.
class SharedImage {
  SharedImage._();

  static const MethodChannel _channel = MethodChannel('ramz/shared_image');

  static GlobalKey<NavigatorState>? _navigatorKey;
  static bool _initialized = false;
  static bool _busy = false;

  /// نادِه مرة وحدة بعد runApp. [navigatorKey] هو مفتاح الـ Navigator الرئيسي.
  static Future<void> init(GlobalKey<NavigatorState> navigatorKey) async {
    _navigatorKey = navigatorKey;
    if (_initialized || !_supported) return;
    _initialized = true;
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onSharedImage') unawaited(_takeAndHandle());
      return null;
    });
    await _takeAndHandle();
  }

  static Future<void> _takeAndHandle() async {
    String? path;
    try {
      path = await _channel.invokeMethod<String>('takePendingImage');
    } on MissingPluginException {
      return;
    } catch (e) {
      debugPrint('SharedImage: $e');
      return;
    }
    if (path == null || path.isEmpty) return;
    // نستنى أول إطار حتى يكون الـ Navigator جاهز.
    final binding = WidgetsBinding.instance;
    final ready = Completer<void>();
    binding.addPostFrameCallback((_) => ready.complete());
    binding.scheduleFrame();
    await ready.future;
    await handlePath(path);
  }

  /// يقرأ الرمز من الصورة، يحفظه بالسجل ويفتح صفحة النتيجة.
  /// إذا ما في رمز بيعرض رسالة لطيفة. الملف المؤقت بينحذف بالآخر.
  @visibleForTesting
  static Future<void> handlePath(String path) async {
    if (_busy) return;
    _busy = true;
    final controller = MobileScannerController(
      autoStart: false,
      formats: _formats(),
    );
    try {
      BarcodeCapture? capture;
      var unsupported = false;
      try {
        capture = await controller.analyzeImage(path, formats: _formats());
      } on UnsupportedError {
        unsupported = true;
      } catch (e) {
        debugPrint('SharedImage: analyze failed: $e');
      }

      Barcode? hit;
      for (final b in capture?.barcodes ?? const <Barcode>[]) {
        if ((b.rawValue ?? '').isNotEmpty) {
          hit = b;
          break;
        }
      }

      final nav = _navigatorKey?.currentState;
      if (hit == null) {
        final ctx = nav?.context;
        if (ctx != null && ctx.mounted) {
          showToast(
            ctx,
            unsupported
                ? tr('قراءة الصور مش مدعومة على هذا الجهاز',
                    "Reading photos isn't supported on this device")
                : tr('ما لقينا رمز بالصورة. جرّب لقطة أوضح أو قرّب على الرمز.',
                    "We couldn't find a code in this image. Try a clearer shot or zoom in on the code."),
          );
        }
        return;
      }

      final raw = hit.rawValue!;
      final format = _formatName(hit);
      final parsed = QrContent.parse(raw, format: format);
      final item = await HistoryStore.instance.add(QrItem(
        id: HistoryStore.newId(),
        kind: QrKind.scan,
        type: parsed.type,
        title: parsed.title,
        data: raw,
        display: parsed.display,
        createdAt: DateTime.now(),
        format: format,
      ));
      unawaited(ScanFeedback.success());
      await nav?.push(MaterialPageRoute<void>(
        builder: (_) => ResultScreen(itemId: item.id, justSaved: true),
      ));
    } finally {
      _busy = false;
      unawaited(controller.dispose().catchError((Object _) {}));
      unawaited(_deleteQuietly(path));
    }
  }

  static Future<void> _deleteQuietly(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  /// نفس صيغ شاشة المسح (scan_screen.dart).
  static List<BarcodeFormat> _formats() => AppSettings.instance.allBarcodes
      ? const [
          BarcodeFormat.qrCode,
          BarcodeFormat.ean13,
          BarcodeFormat.ean8,
          BarcodeFormat.upcA,
          BarcodeFormat.upcE,
          BarcodeFormat.code128,
          BarcodeFormat.code39,
          BarcodeFormat.code93,
          BarcodeFormat.itf14,
          BarcodeFormat.codabar,
          BarcodeFormat.dataMatrix,
          BarcodeFormat.pdf417,
          BarcodeFormat.aztec,
        ]
      : const [BarcodeFormat.qrCode];

  static String _formatName(Barcode b) =>
      (b.format == BarcodeFormat.unknown || b.format == BarcodeFormat.all)
          ? 'qrCode'
          : b.format.name;

  static bool get _supported {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    if (Platform.environment.containsKey('FLUTTER_TEST')) return false;
    return true;
  }
}
