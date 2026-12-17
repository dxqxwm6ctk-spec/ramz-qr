import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// إعدادات التطبيق المحفوظة على الجهاز.
class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final instance = AppSettings._();

  SharedPreferences? _prefs;

  /// dark / light / system
  ThemeMode themeMode = ThemeMode.dark;

  /// اختيار المستخدم: system (حسب لغة الجهاز) / ar / en
  String languagePref = 'system';

  /// اللغة الفعلية بعد حساب "حسب الجهاز": أي جهاز لغته مش عربي بياخذ إنجليزي.
  String get language {
    if (languagePref == 'ar' || languagePref == 'en') return languagePref;
    return deviceLanguage;
  }

  static String get deviceLanguage {
    final locales = WidgetsBinding.instance.platformDispatcher.locales;
    final code = locales.isEmpty ? 'ar' : locales.first.languageCode;
    return code == 'ar' ? 'ar' : 'en';
  }

  bool vibrate = true;
  bool sound = true;

  /// قراءة باركود المنتجات وباقي الأنواع، مش بس QR.
  bool allBarcodes = true;

  /// تنبيه قبل فتح رابط مشبوه.
  bool linkCheck = true;

  /// مسح متعدد: يكمّل المسح بدون ما يوقف عند كل رمز.
  bool batchScan = false;

  /// قفل السجل ببصمة الوجه أو الإصبع (أو رمز الجهاز).
  bool lockHistory = false;

  Future<void> load() async {
    final p = _prefs ??= await SharedPreferences.getInstance();
    themeMode = ThemeMode.values.asNameMap()[p.getString('ramz_theme')] ??
        ThemeMode.dark;
    languagePref = p.getString('ramz_lang') ?? 'system';
    // نفس المفتاح القديم حتى يضل اختيار المستخدم من نسخة ١٫٠.
    vibrate = p.getBool('ramz_vibrate') ?? true;
    sound = p.getBool('ramz_sound') ?? true;
    allBarcodes = p.getBool('ramz_all_barcodes') ?? true;
    linkCheck = p.getBool('ramz_link_check') ?? true;
    batchScan = p.getBool('ramz_batch') ?? false;
    lockHistory = p.getBool('ramz_lock_history') ?? false;
  }

  @visibleForTesting
  void resetForTest() {
    themeMode = ThemeMode.dark;
    languagePref = 'ar';
    vibrate = true;
    sound = true;
    allBarcodes = true;
    linkCheck = true;
    batchScan = false;
    lockHistory = false;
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

  /// system / ar / en
  Future<void> setLanguage(String l) async {
    languagePref = l;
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

  Future<void> setLockHistory(bool v) async {
    lockHistory = v;
    notifyListeners();
    await _prefs?.setBool('ramz_lock_history', v);
  }

  /// الإعدادات اللي بتنحفظ بالنسخة الاحتياطية. قفل السجل مش منها:
  /// بيضل حسب الجهاز، لأن جهاز ثاني ممكن ما يكون عليه بصمة.
  Map<String, dynamic> toBackup() => {
        'theme': themeMode.name,
        'lang': languagePref,
        'vibrate': vibrate,
        'sound': sound,
        'allBarcodes': allBarcodes,
        'linkCheck': linkCheck,
        'batchScan': batchScan,
      };

  /// يطبّق إعدادات من نسخة احتياطية. القيم الغلط أو الناقصة بنتجاهلها.
  Future<void> applyBackup(Map<String, dynamic> m) async {
    final theme = ThemeMode.values.asNameMap()[m['theme']];
    if (theme != null) await setThemeMode(theme);
    final lang = m['lang'];
    if (lang == 'ar' || lang == 'en' || lang == 'system') {
      await setLanguage(lang as String);
    }
    Future<void> b(String key, Future<void> Function(bool) set) async {
      final v = m[key];
      if (v is bool) await set(v);
    }

    await b('vibrate', setVibrate);
    await b('sound', setSound);
    await b('allBarcodes', setAllBarcodes);
    await b('linkCheck', setLinkCheck);
    await b('batchScan', setBatchScan);
  }
}
