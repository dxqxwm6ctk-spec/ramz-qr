import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// شو صار لما حاولنا نكتب على الستيكر.
enum NfcWriteStatus {
  ok,
  cancelled,

  /// الجهاز ما فيه NFC (أو آيفون قديم/آيباد).
  unavailable,

  /// NFC مطفي بالإعدادات (أندرويد).
  off,

  /// الستيكر مقفول ما بنكتب عليه.
  readonly,

  /// الستيكر صغير على هالنص.
  tooSmall,

  /// مش ستيكر NDEF (نوع ما بندعمه).
  unsupported,
  error,
}

/// شو بننكتب على الستيكر: رابط (URI) أو نص.
class NfcPayload {
  const NfcPayload._({this.uri, this.text});
  final String? uri;
  final String? text;

  bool get isLink => uri != null;

  /// الروابط والأرقام والإيميلات بتنكتب URI (الجوال بيفتحها لحاله)، والباقي نص.
  factory NfcPayload.from(String data) {
    final d = data.trim();
    final lower = d.toLowerCase();
    const schemes = [
      'http://', 'https://', 'tel:', 'mailto:', 'sms:', 'smsto:', 'geo:', //
      'whatsapp:', 'tg:', 'facetime:', 'maps:',
    ];
    if (!d.contains(RegExp(r'\s')) && schemes.any(lower.startsWith)) {
      return NfcPayload._(uri: d);
    }
    // رابط بدون https (مثل example.com/menu).
    if (RegExp(r'^[a-z0-9-]+(\.[a-z0-9-]+)+(/\S*)?$', caseSensitive: false)
        .hasMatch(d)) {
      return NfcPayload._(uri: 'https://$d');
    }
    return NfcPayload._(text: d);
  }

  /// حجم الرسالة التقريبي بالبايت (عشان نقول أي ستيكر بيكفي).
  int get bytes {
    if (uri != null) {
      // بادئة https://www. أو https:// بتنضغط لبايت واحد.
      var u = uri!;
      for (final p in ['https://www.', 'http://www.', 'https://', 'http://', 'tel:', 'mailto:']) {
        if (u.startsWith(p)) {
          u = u.substring(p.length);
          break;
        }
      }
      return 3 + 1 + 1 + utf8.encode(u).length + 2;
    }
    return 3 + 1 + 3 + utf8.encode(text!).length + 2;
  }
}

/// أصغر ستيكر بيكفي، من المشهورين: NTAG213 (١٤٤)، NTAG215 (٥٠٤)، NTAG216 (٨٨٨).
String nfcStickerFor(int bytes) {
  if (bytes <= 137) return 'NTAG213';
  if (bytes <= 496) return 'NTAG215';
  if (bytes <= 868) return 'NTAG216';
  return '';
}

/// الكتابة على ستيكرات NFC، على القناة "ramz/nfc".
///
/// iOS: Core NFC (النظام بيعرض نافذة "قرّب الستيكر").
/// أندرويد: reader mode، والتطبيق بيعرض شيته.
class NfcWriter {
  NfcWriter._();

  static const MethodChannel _channel = MethodChannel('ramz/nfc');

  @visibleForTesting
  static Future<NfcWriteStatus> Function(NfcPayload p)? debugWrite;
  @visibleForTesting
  static String? debugStatus;

  /// ready / off / unavailable.
  static Future<String> status() async {
    if (debugStatus != null) return debugStatus!;
    try {
      return await _channel.invokeMethod<String>('status') ?? 'unavailable';
    } catch (_) {
      return 'unavailable';
    }
  }

  static Future<NfcWriteStatus> write(
    NfcPayload p, {
    required String lang,
    required String prompt,
    required String done,
    required String failed,
    required String tooSmall,
    required String readOnly,
  }) async {
    final w = debugWrite;
    if (w != null) return w(p);
    try {
      final r = await _channel.invokeMethod<String>('write', {
        if (p.uri != null) 'uri': p.uri,
        if (p.text != null) 'text': p.text,
        'lang': lang,
        'prompt': prompt,
        'done': done,
        'failed': failed,
        'tooSmall': tooSmall,
        'readOnly': readOnly,
      });
      return switch (r) {
        'ok' => NfcWriteStatus.ok,
        'cancelled' => NfcWriteStatus.cancelled,
        'unavailable' => NfcWriteStatus.unavailable,
        'off' => NfcWriteStatus.off,
        'readonly' => NfcWriteStatus.readonly,
        'too_small' => NfcWriteStatus.tooSmall,
        'unsupported' => NfcWriteStatus.unsupported,
        _ => NfcWriteStatus.error,
      };
    } on MissingPluginException {
      return NfcWriteStatus.unavailable;
    } catch (e) {
      debugPrint('NfcWriter: $e');
      return NfcWriteStatus.error;
    }
  }

  static Future<void> cancel() async {
    try {
      await _channel.invokeMethod<void>('cancel');
    } catch (_) {}
  }
}
