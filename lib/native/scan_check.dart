import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';

/// بنجرّب نقرا الرمز من الصورة بنفس قارئ الكاميرا (على الجهاز، بدون نت).
///
/// true: انقرا وطلع نفس النص. false: ما انقرا أو طلع غلط.
/// null: الجهاز ما بيدعم قراءة الصور (أو صار خطأ)، فما بنعرض شي.
class ScanCheck {
  ScanCheck._();

  @visibleForTesting
  static Future<bool?> Function(Uint8List png, String expected)? debugOverride;

  static Future<bool?> check(Uint8List png, String expected) async {
    final o = debugOverride;
    if (o != null) return o(png, expected);
    File? f;
    final controller = MobileScannerController(
      autoStart: false,
      formats: const [BarcodeFormat.qrCode],
    );
    try {
      final dir = await getTemporaryDirectory();
      f = File('${dir.path}/ramz_check_${DateTime.now().microsecondsSinceEpoch}.png');
      await f.writeAsBytes(png, flush: true);
      final cap = await controller.analyzeImage(f.path,
          formats: const [BarcodeFormat.qrCode]);
      for (final b in cap?.barcodes ?? const <Barcode>[]) {
        if (b.rawValue == expected) return true;
      }
      return false;
    } on UnsupportedError {
      return null;
    } catch (e) {
      debugPrint('ScanCheck: $e');
      return null;
    } finally {
      controller.dispose().catchError((Object _) {});
      try {
        if (f != null && await f.exists()) await f.delete();
      } catch (_) {}
    }
  }
}
