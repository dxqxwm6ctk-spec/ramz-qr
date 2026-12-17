import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/qr_item.dart';
import '../widgets/qr_view.dart';

/// ويدجت "رمزي": رمز بيختاره المستخدم بيضل على الشاشة الرئيسية.
///
/// - أندرويد: PNG بملفات التطبيق + مساره وعنوانه بـ home_widget،
///   والـ CodeWidgetProvider بيقرأهم.
/// - iOS: القناة "ramz/code_widget" (AppDelegate.swift) بتحفظ الصورة بالـ
///   Keychain المشترك مع إضافة الويدجت (بدون App Group) وبتحدّث الويدجت.
class CodeWidget extends ChangeNotifier {
  CodeWidget._();
  static final instance = CodeWidget._();

  static const _channel = MethodChannel('ramz/code_widget');
  static const androidProvider = 'com.ramz.ramz_qr.CodeWidgetProvider';
  static const _prefKey = 'code_widget_item';

  /// للاختبارات: بدل المنصة.
  @visibleForTesting
  static bool? debugSupported;

  static bool get supported =>
      debugSupported ??
      (!kIsWeb && (Platform.isIOS || Platform.isAndroid));

  String? _itemId;
  bool _loaded = false;

  /// الرمز اللي على الويدجت هلأ.
  String? get itemId => _itemId;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      _itemId = p.getString(_prefKey);
    } catch (_) {}
    notifyListeners();
  }

  /// يحط الرمز عالويدجت. بيرجّع false إذا ما زبط.
  Future<bool> show(QrItem item, {String? title}) async {
    if (!supported) return false;
    final png = await renderItemPng(item, size: 600);
    if (png == null) return false;
    final t = (title ?? item.title).trim();
    try {
      if (!kIsWeb && Platform.isIOS) {
        final ok = await _channel.invokeMethod<bool>('save', {
          'png': png,
          'title': t,
          'id': item.id,
        });
        if (ok != true) return false;
      } else {
        final dir = await getApplicationSupportDirectory();
        // اسم جديد بكل مرة، حتى الويدجت ما يعرض نسخة قديمة من الكاش.
        for (final f in dir.listSync().whereType<File>()) {
          if (f.path.split(Platform.pathSeparator).last.startsWith('code_widget_')) {
            try {
              f.deleteSync();
            } catch (_) {}
          }
        }
        final file = File(
            '${dir.path}/code_widget_${DateTime.now().millisecondsSinceEpoch}.png');
        await file.writeAsBytes(png, flush: true);
        await HomeWidget.saveWidgetData<String>('code_widget_path', file.path);
        await HomeWidget.saveWidgetData<String>('code_widget_title', t);
        await HomeWidget.saveWidgetData<String>('code_widget_id', item.id);
        await HomeWidget.updateWidget(qualifiedAndroidName: androidProvider);
      }
    } catch (e) {
      debugPrint('CodeWidget: $e');
      return false;
    }
    _itemId = item.id;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_prefKey, item.id);
    } catch (_) {}
    notifyListeners();
    return true;
  }

  /// أندرويد: بيطلب من الشاشة الرئيسية تضيف الويدجت (إذا بتدعم هالشي).
  Future<bool> requestPin() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      if (await HomeWidget.isRequestPinWidgetSupported() != true) return false;
      await HomeWidget.requestPinWidget(qualifiedAndroidName: androidProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  @visibleForTesting
  void resetForTest() {
    _itemId = null;
    _loaded = true;
  }
}
