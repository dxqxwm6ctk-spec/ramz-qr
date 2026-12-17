import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/qr_item.dart';
import '../widgets/qr_view.dart';

/// أقصى عدد رموز على الساعة، وكم رمز للمجاني.
const kWatchMax = 8;
const kFreeWatchCodes = 1;

/// حالة الساعة: مربوطة؟ رَمز منزّل عليها؟
class WatchState {
  const WatchState({this.supported = false, this.paired = false, this.installed = false});
  final bool supported, paired, installed;
}

/// رموزك على Apple Watch: بنبعتهم من الآيفون (WatchConnectivity) على "ramz/watch".
class WatchSync {
  WatchSync._();
  static const MethodChannel _channel = MethodChannel('ramz/watch');
  static const _prefsKey = 'watch_codes_v1';

  @visibleForTesting
  static WatchState? debugState;
  @visibleForTesting
  static List<Map<String, Object?>>? lastSent;

  /// الساعة بس على آيفون.
  static bool get platformSupported =>
      debugState != null || (!kIsWeb && Platform.isIOS);

  static Future<WatchState> state() async {
    if (debugState != null) return debugState!;
    if (!platformSupported) return const WatchState();
    try {
      final m = await _channel.invokeMapMethod<String, Object?>('status');
      return WatchState(
        supported: m?['supported'] == true,
        paired: m?['paired'] == true,
        installed: m?['installed'] == true,
      );
    } catch (_) {
      return const WatchState();
    }
  }

  static Future<List<String>> selected() async {
    final p = await SharedPreferences.getInstance();
    return p.getStringList(_prefsKey) ?? const [];
  }

  static Future<void> saveSelection(List<String> ids) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_prefsKey, ids);
  }

  /// بيرسم الرموز صغار وبيبعتهم. الساعة بتحفظ آخر نسخة حتى لو الآيفون بعيد.
  static Future<bool> send(List<QrItem> items) async {
    final codes = <Map<String, Object?>>[];
    for (final it in items.take(kWatchMax)) {
      final png = await renderItemPng(it, size: 360);
      if (png == null) continue;
      codes.add({
        'id': it.id,
        'title': it.title.isNotEmpty ? it.title : it.display,
        'linear': it.isLinear,
        'png': png,
      });
    }
    if (debugState != null) {
      lastSent = codes;
      return true;
    }
    try {
      return await _channel.invokeMethod<bool>('sync', {
            'codes': [
              for (final c in codes)
                {...c, 'png': c['png'] as Uint8List},
            ],
          }) ??
          false;
    } catch (e) {
      debugPrint('WatchSync: $e');
      return false;
    }
  }
}
