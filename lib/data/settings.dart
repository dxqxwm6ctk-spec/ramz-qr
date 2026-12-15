import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// إعدادات التطبيق المحفوظة على الجهاز.
class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final instance = AppSettings._();

  SharedPreferences? _prefs;

  /// dark / light / system
  ThemeMode themeMode = ThemeMode.dark;

  /// ar / en
  String language = 'ar';

  bool vibrate = true;
  bool sound = true;

  /// قراءة باركود المنتجات وباقي الأنواع، مش بس QR.
  bool allBarcodes = true;

  /// تنبيه قبل فتح رابط مشبوه.
  bool linkCheck = true;

  /// مسح متعدد: يكمّل المسح بدون ما يوقف عند كل رمز.
  bool batchScan = false;

  Future<void> load() async {
    final p = _prefs ??= await SharedPreferences.getInstance();
    themeMode = ThemeMode.values.asNameMap()[p.getString('ramz_theme')] ??
        ThemeMode.dark;
    language = p.getString('ramz_lang') ?? 'ar';
    // نفس المفتاح القديم حتى يضل اختيار المستخدم من نسخة ١٫٠.
    vibrate = p.getBool('ramz_vibrate') ?? true;
    sound = p.getBool('ramz_sound') ?? true;
    allBarcodes = p.getBool('ramz_all_barcodes') ?? true;
    linkCheck = p.getBool('ramz_link_check') ?? true;
    batchScan = p.getBool('ramz_batch') ?? false;
  }

  @visibleForTesting
  void resetForTest() {
    themeMode = ThemeMode.dark;
    language = 'ar';
    vibrate = true;
    sound = true;
    allBarcodes = true;
    linkCheck = true;
    batchScan = false;
  }

  /// الوضع الفعلي (فاتح أو داكن) بعد حساب "حسب الجهاز".
  bool get isDark {
    if (themeMode == ThemeMode.system) {
      return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark;
    }
    return themeMode == ThemeMode.dark;
  }

  Future<void> setThemeMode(ThemeMode m) async {
    themeMode = m;
    notifyListeners();
    await _prefs?.setString('ramz_theme', m.name);
  }

  Future<void> setLanguage(String l) async {
    language = l;
    notifyListeners();
    await _prefs?.setString('ramz_lang', l);
  }

  Future<void> setVibrate(bool v) async {
    vibrate = v;
    notifyListeners();
    await _prefs?.setBool('ramz_vibrate', v);
  }

  Future<void> setSound(bool v) async {
    sound = v;
    notifyListeners();
    await _prefs?.setBool('ramz_sound', v);
  }

  Future<void> setAllBarcodes(bool v) async {
    allBarcodes = v;
    notifyListeners();
    await _prefs?.setBool('ramz_all_barcodes', v);
  }

  Future<void> setLinkCheck(bool v) async {
    linkCheck = v;
    notifyListeners();
    await _prefs?.setBool('ramz_link_check', v);
  }

  Future<void> setBatchScan(bool v) async {
    batchScan = v;
    notifyListeners();
    await _prefs?.setBool('ramz_batch', v);
  }
}
