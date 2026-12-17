import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'settings.dart';

/// تنبيه لما ينمسح رمز: اهتزاز خفيف و/أو صوت قصير، حسب الإعدادات.
///
/// الصوت ما بيوقف موسيقى المستخدم (بيختلط معها)، وعلى الآيفون بيحترم
/// زر الصامت. أي خطأ (جهاز بدون صوت، اختبارات…) بنتجاهله بهدوء.
class ScanFeedback {
  ScanFeedback._();

  static AudioPlayer? _player;
  static bool _broken = false;
  static DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  /// يوقف الصوت والاهتزاز (للاختبارات).
  @visibleForTesting
  static bool muted = _isTest();

  /// عدد المرات اللي طلبنا فيها تنبيه (للاختبارات).
  @visibleForTesting
  static int calls = 0;

  static bool _isTest() {
    if (kIsWeb) return false;
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }

  /// سياق صوت ما بيقاطع الموسيقى وبيحترم الصامت.
  static AudioContext get _context => AudioContext(
        android: AudioContextAndroid(
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.assistanceSonification,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(
          // ambient: بيسكت مع زر الصامت وبيختلط مع باقي الأصوات من حاله
          // (ما بنقدر نحط mixWithOthers صراحة مع ambient).
          category: AVAudioSessionCategory.ambient,
        ),
      );

  /// تنبيه نجاح المسح. ما بيرمي أخطاء أبدًا.
  static Future<void> success() async {
    calls++;
    if (muted) return;
    final s = AppSettings.instance;
    // نتجنّب تنبيهين ورا بعض بنفس اللحظة (مسح متعدد سريع).
    final now = DateTime.now();
    if (now.difference(_last).inMilliseconds < 120) return;
    _last = now;
    if (s.vibrate) {
      try {
        await HapticFeedback.mediumImpact();
      } catch (_) {}
    }
    if (s.sound) unawaited(_beep());
  }

  static Future<void> _beep() async {
    if (_broken) return;
    try {
      var p = _player;
      if (p == null) {
        p = AudioPlayer(playerId: 'ramz_beep');
        _player = p;
        await p.setAudioContext(_context);
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setVolume(0.6);
        await p.setSource(AssetSource('sounds/beep.wav'));
      } else {
        await p.stop();
      }
      await p.resume();
    } catch (_) {
      // جهاز بدون دعم للصوت: نوقف المحاولة حتى ما نعيد نفس الخطأ.
      _broken = true;
      final p = _player;
      _player = null;
      try {
        await p?.dispose();
      } catch (_) {}
    }
  }
}
