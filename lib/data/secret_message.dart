import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// سبب فشل فتح الرسالة السرية.
enum SecretError {
  /// الكود مش بصيغة RAMZ1 أو ناقص.
  badFormat,

  /// كلمة السر غلط، أو الكود انعدّل بعد التشفير (ما بنقدر نفرّق بينهم).
  wrongPassword,
}

class SecretMessageException implements Exception {
  final SecretError error;
  const SecretMessageException(this.error);

  @override
  String toString() => 'SecretMessageException(${error.name})';
}

/// رسالة سرية مشفّرة داخل الرمز، كلها على الجهاز وبدون إنترنت.
///
/// الصيغة: `RAMZ1:` + base64url (بدون =) لـ:
/// salt (16 بايت) | nonce (12 بايت) | نص مشفّر AES-GCM-256 + الـ MAC (16 بايت).
/// المفتاح: PBKDF2-HMAC-SHA256(كلمة السر، salt، 150000 دورة، 32 بايت).
class SecretMessage {
  static const prefix = 'RAMZ1:';
  static const iterations = 150000;
  static const saltLength = 16;
  static const nonceLength = 12;
  static const macLength = 16;

  /// أقصى طول للرسالة (حتى يضل الرمز سهل المسح).
  static const maxChars = 300;

  /// هل النص شكله رسالة سرية من رَمز؟
  static bool looksLike(String raw) {
    final s = raw.trim();
    if (!s.startsWith(prefix)) return false;
    final bytes = _decode(s.substring(prefix.length));
    return bytes != null && bytes.length >= saltLength + nonceLength + macLength;
  }

  /// يشفّر الرسالة ويرجّع نص الرمز. الشغل الثقيل بيصير بـ isolate منفصل
  /// حتى ما توقف الواجهة.
  static Future<String> encrypt(String message, String password) {
    final rnd = Random.secure();
    final salt = List<int>.generate(saltLength, (_) => rnd.nextInt(256));
    final nonce = List<int>.generate(nonceLength, (_) => rnd.nextInt(256));
    return Isolate.run(
        () => encryptWith(message, password, salt: salt, nonce: nonce));
  }

  /// نفس encrypt بس بملح وnonce محددين (للاختبارات). بيشتغل على نفس الـ isolate.
  static Future<String> encryptWith(
    String message,
    String password, {
    required List<int> salt,
    required List<int> nonce,
  }) async {
    final key = await _deriveKey(password, salt);
    final box = await AesGcm.with256bits().encrypt(
      utf8.encode(message),
      secretKey: key,
      nonce: nonce,
    );
    final out = BytesBuilder(copy: false)
      ..add(salt)
      ..add(nonce)
      ..add(box.cipherText)
      ..add(box.mac.bytes);
    return '$prefix${_encode(out.toBytes())}';
  }

  /// يفتح الرسالة. بيرمي [SecretMessageException] إذا الصيغة غلط أو كلمة السر غلط.
  static Future<String> decrypt(String raw, String password) {
    final s = raw.trim();
    // نفحص الصيغة هون حتى الخطأ يوصل بسرعة وبدون isolate.
    _split(s);
    return Isolate.run(() => decryptHere(s, password));
  }

  /// نفس decrypt بس على نفس الـ isolate.
  static Future<String> decryptHere(String raw, String password) async {
    final (salt, nonce, cipher, mac) = _split(raw.trim());
    final key = await _deriveKey(password, salt);
    try {
      final clear = await AesGcm.with256bits().decrypt(
        SecretBox(cipher, nonce: nonce, mac: Mac(mac)),
        secretKey: key,
      );
      return utf8.decode(clear);
    } on SecretBoxAuthenticationError {
      throw const SecretMessageException(SecretError.wrongPassword);
    } on FormatException {
      throw const SecretMessageException(SecretError.wrongPassword);
    }
  }

  /// طول نص الرمز لرسالة بهالطول (للمعاينة قبل التشفير).
  static int payloadLength(String message) {
    final n = saltLength + nonceLength + utf8.encode(message).length + macLength;
    return prefix.length + (n * 4 / 3).ceil();
  }

  /// نص بنفس طول الرمز الحقيقي، للمعاينة فقط (مش مشفّر ولا بيحتوي الرسالة).
  static String placeholder(String message) {
    final n = payloadLength(message) - prefix.length;
    const pool =
        'Q7xk2Lm9Vb4Nc8Zr1Tg6Hy3Jw5Pd0Fs-Ea_KoUiRtYqWzXcVbNmLkJhGfDsApOiU';
    final b = StringBuffer(prefix);
    for (var i = 0; i < n; i++) {
      b.write(pool[(i * 37 + i ~/ 7) % pool.length]);
    }
    return b.toString();
  }

  static Future<SecretKey> _deriveKey(String password, List<int> salt) {
    final kdf = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    return kdf.deriveKeyFromPassword(password: password, nonce: salt);
  }

  static (List<int>, List<int>, List<int>, List<int>) _split(String s) {
    if (!s.startsWith(prefix)) {
      throw const SecretMessageException(SecretError.badFormat);
    }
    final bytes = _decode(s.substring(prefix.length));
    if (bytes == null || bytes.length < saltLength + nonceLength + macLength) {
      throw const SecretMessageException(SecretError.badFormat);
    }
    final a = saltLength;
    final b = a + nonceLength;
    final c = bytes.length - macLength;
    return (
      bytes.sublist(0, a),
      bytes.sublist(a, b),
      bytes.sublist(b, c),
      bytes.sublist(c),
    );
  }

  static String _encode(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  static Uint8List? _decode(String s) {
    final t = s.trim();
    if (t.isEmpty || !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(t)) return null;
    try {
      return base64Url.decode(base64Url.normalize(t));
    } on FormatException {
      return null;
    }
  }
}
