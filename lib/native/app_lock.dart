import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../data/settings.dart';
import '../l10n.dart';

/// نتيجة محاولة فتح القفل.
enum AuthOutcome {
  /// نجح (بصمة، وجه، أو رمز الجهاز).
  success,

  /// المستخدم لغى أو البصمة ما زبطت.
  failed,

  /// الجهاز ما عليه بصمة ولا رمز قفل، أو ما بيدعم.
  unavailable,

  /// محاولات كثيرة غلط، الجهاز قافل البصمة مؤقتًا.
  lockedOut,
}

/// الطبقة اللي بتسأل النظام عن البصمة. قابلة للاستبدال بالاختبارات.
abstract class Authenticator {
  /// هل الجهاز عليه بصمة أو رمز قفل نقدر نستعمله؟
  Future<bool> isAvailable();

  Future<AuthOutcome> authenticate(String reason);
}

/// التنفيذ الحقيقي عن طريق local_auth (بصمة أو وجه، ومع رمز الجهاز كبديل).
class LocalAuthenticator implements Authenticator {
  final LocalAuthentication _auth = LocalAuthentication();

  @override
  Future<bool> isAvailable() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (e) {
      debugPrint('AppLock: isDeviceSupported failed: $e');
      return false;
    }
  }

  @override
  Future<AuthOutcome> authenticate(String reason) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        // بصمة أو وجه، وإذا ما زبط بيقدر يدخل رمز الجهاز.
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      return ok ? AuthOutcome.success : AuthOutcome.failed;
    } on LocalAuthException catch (e) {
      switch (e.code) {
        case LocalAuthExceptionCode.noCredentialsSet:
        case LocalAuthExceptionCode.noBiometricsEnrolled:
        case LocalAuthExceptionCode.noBiometricHardware:
        case LocalAuthExceptionCode.uiUnavailable:
          return AuthOutcome.unavailable;
        case LocalAuthExceptionCode.temporaryLockout:
        case LocalAuthExceptionCode.biometricLockout:
          return AuthOutcome.lockedOut;
        default:
          return AuthOutcome.failed;
      }
    } on MissingPluginException {
      return AuthOutcome.unavailable;
    } on PlatformException catch (e) {
      debugPrint('AppLock: authenticate failed: $e');
      return AuthOutcome.failed;
    }
  }
}

/// حالة قفل السجل خلال الجلسة.
///
/// القفل بيشتغل لما يكون [AppSettings.lockHistory] مفعّل. بعد ما المستخدم يفتحه بيضل
/// مفتوح لحد ما التطبيق يروح للخلفية ([lock] بتنادى من home_shell).
class AppLock extends ChangeNotifier {
  AppLock._();
  static final instance = AppLock._();

  /// بالاختبارات بنحط بداله واحد وهمي.
  static Authenticator authenticator = LocalAuthenticator();

  bool _unlocked = false;
  bool _busy = false;

  /// هل في طلب بصمة شغّال الآن؟
  bool get busy => _busy;

  /// هل السجل مقفول الآن؟
  bool get historyLocked => AppSettings.instance.lockHistory && !_unlocked;

  /// يرجّع القفل (مثلاً لما التطبيق يروح للخلفية).
  void lock() {
    if (!_unlocked) return;
    _unlocked = false;
    notifyListeners();
  }

  /// يطلب البصمة ويفتح السجل إذا نجحت.
  Future<AuthOutcome> unlock({String? reason}) async {
    if (!historyLocked) return AuthOutcome.success;
    final r =
        await _ask(reason ?? tr('افتح سجل رَمز', 'Unlock your Ramz history'));
    if (r == AuthOutcome.success) {
      _unlocked = true;
      notifyListeners();
    }
    return r;
  }

  /// يطلب البصمة بدون ما يغيّر حالة القفل (مثلاً قبل تشغيل أو إطفاء القفل).
  /// إذا نجحت بيعتبر السجل مفتوح لهالجلسة.
  Future<AuthOutcome> confirm(String reason) async {
    final r = await _ask(reason);
    if (r == AuthOutcome.success && !_unlocked) {
      _unlocked = true;
      notifyListeners();
    }
    return r;
  }

  Future<AuthOutcome> _ask(String reason) async {
    if (_busy) return AuthOutcome.failed;
    _busy = true;
    notifyListeners();
    try {
      return await authenticator.authenticate(reason);
    } catch (e) {
      debugPrint('AppLock: $e');
      return AuthOutcome.failed;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  @visibleForTesting
  void resetForTest() {
    _unlocked = false;
    _busy = false;
  }
}

/// رسالة قصيرة للمستخدم حسب نتيجة البصمة (null = ما في داعي لرسالة).
String? authOutcomeMessage(AuthOutcome r) => switch (r) {
      AuthOutcome.success => null,
      AuthOutcome.failed => null,
      AuthOutcome.unavailable => tr(
          'جهازك ما عليه بصمة ولا رمز قفل. فعّل واحد من إعدادات الجهاز أولًا.',
          'Your device has no fingerprint, face or passcode set up. Turn one on in the device settings first.'),
      AuthOutcome.lockedOut => tr(
          'محاولات كثيرة. جرّب بعد شوي أو افتح الجهاز برمزه.',
          'Too many attempts. Try again in a bit or unlock your device with its passcode.'),
    };
