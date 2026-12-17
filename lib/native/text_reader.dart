import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// نتيجة قراءة النص من صورة.
class TextReadResult {
  const TextReadResult(this.text, {this.arabic = true});
  final String text;

  /// القارئ على هالجهاز بيقرا عربي؟ (أندرويد: لا، بدون نت).
  final bool arabic;
}

/// قراءة النص من الصور على الجهاز، بدون نت، على القناة "ramz/ocr".
///
/// iOS: Apple Vision (عربي وإنجليزي من iOS 17 ولفوق، حسب الجهاز).
/// أندرويد: ML Kit (حروف لاتينية بس: ما في نموذج عربي بدون نت).
class TextReader {
  TextReader._();

  static const MethodChannel _channel = MethodChannel('ramz/ocr');

  @visibleForTesting
  static Future<TextReadResult?> Function(String path)? debugRead;

  /// null: صار خطأ أو الجهاز ما بيدعم.
  static Future<TextReadResult?> read(String path, {required bool arabicFirst}) async {
    final d = debugRead;
    if (d != null) return d(path);
    try {
      final r = await _channel.invokeMapMethod<String, Object?>('recognize', {
        'path': path,
        'arabicFirst': arabicFirst,
      });
      if (r == null) return null;
      return TextReadResult(
        (r['text'] as String? ?? '').trim(),
        arabic: r['arabic'] as bool? ?? false,
      );
    } on MissingPluginException {
      return null;
    } catch (e) {
      debugPrint('TextReader: $e');
      return null;
    }
  }
}
