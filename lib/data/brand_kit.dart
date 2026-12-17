import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../posters/poster_templates.dart';

/// هوية العلامة: شعار وألوان وخط بتنحفظ مرة وحدة، وكل قالب أو تصميم
/// جديد بيطلع فيها لحاله. كلها على الجوال، بدون نت.
class BrandKit extends ChangeNotifier {
  BrandKit._();
  static final instance = BrandKit._();

  static const _key = 'brand_kit_v1';

  /// اسم المحل أو العلامة.
  String name = '';

  /// اسم صورة الشعار في LogoStore (null = بدون شعار).
  String? logo;

  /// اللون الأساسي واللون الثاني.
  Color primary = const Color(0xFF1F3A5F);
  Color secondary = const Color(0xFFF2A93B);

  /// خط العناوين بالمحرر (من kDesignFonts).
  String font = 'Readex';

  /// تطبيقها لحالها على القوالب والتصاميم الجديدة.
  bool auto = true;

  bool _loaded = false;

  /// في هوية محفوظة؟
  bool get isSet => name.trim().isNotEmpty || logo != null || _colorsSet;
  bool _colorsSet = false;

  /// بصمة صغيرة بتتغيّر مع أي تعديل (عشان الرسّامين يعيدوا الرسم).
  int get signature => Object.hash(name, logo, primary, secondary, font);

  /// ينطبق تلقائيًا؟
  bool get active => isSet && auto;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw == null) return;
      final m = jsonDecode(raw) as Map<String, dynamic>;
      name = m['name'] as String? ?? '';
      logo = m['logo'] as String?;
      primary = Color(m['c1'] as int? ?? primary.toARGB32());
      secondary = Color(m['c2'] as int? ?? secondary.toARGB32());
      font = m['font'] as String? ?? 'Readex';
      auto = m['auto'] as bool? ?? true;
      _colorsSet = m['colors'] as bool? ?? false;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> save({
    String? name,
    String? Function()? logo,
    Color? primary,
    Color? secondary,
    String? font,
    bool? auto,
  }) async {
    if (name != null) this.name = name;
    if (logo != null) this.logo = logo();
    if (primary != null) this.primary = primary;
    if (secondary != null) this.secondary = secondary;
    if (primary != null || secondary != null) _colorsSet = true;
    if (font != null) this.font = font;
    if (auto != null) this.auto = auto;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(
        _key,
        jsonEncode({
          'name': this.name,
          'logo': this.logo,
          'c1': this.primary.toARGB32(),
          'c2': this.secondary.toARGB32(),
          'font': this.font,
          'auto': this.auto,
          'colors': _colorsSet,
        }));
  }

  Future<void> clear() async {
    name = '';
    logo = null;
    primary = const Color(0xFF1F3A5F);
    secondary = const Color(0xFFF2A93B);
    font = 'Readex';
    auto = true;
    _colorsSet = false;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.remove(_key);
  }

  @visibleForTesting
  void resetForTest() {
    name = '';
    logo = null;
    primary = const Color(0xFF1F3A5F);
    secondary = const Color(0xFFF2A93B);
    font = 'Readex';
    auto = true;
    _colorsSet = false;
    _loaded = true;
  }

  /// ألوان القالب المحسوبة من ألوان العلامة. الرمز دايمًا غامق على أبيض
  /// عشان ينقرا، والنص لونه حسب فتاحة الخلفية.
  PosterPalette get palette => brandPalette(primary, secondary);
}

/// رقم لوحة الألوان اللي معناها "ألوان هويتي" بخيارات القالب.
const kBrandPalette = -1;

double _lum(Color c) => c.computeLuminance();

Color _shade(Color c, double amount) {
  final h = HSLColor.fromColor(c);
  return h.withLightness((h.lightness + amount).clamp(0.0, 1.0)).toColor();
}

PosterPalette brandPalette(Color primary, Color secondary) {
  final dark = _lum(primary) < .4;
  final text = dark ? Colors.white : const Color(0xFF15171A);
  // اللون الثاني لازم يبيّن على الخلفية، وإلا منغمّقه أو منفتّحه.
  var accent = secondary;
  if ((_lum(accent) - _lum(primary)).abs() < .18) {
    accent = dark ? _shade(secondary, .3) : _shade(secondary, -.3);
  }
  var code = primary;
  if (_lum(code) > .35) code = _shade(primary, -.35);
  if (_lum(code) > .35) code = const Color(0xFF111418);
  return PosterPalette(
    id: 'brand',
    bg: primary,
    bg2: _shade(primary, dark ? -.08 : -.06),
    text: text,
    ink: text,
    accent: accent,
    accent2: _shade(accent, dark ? .15 : -.12),
    charFill: Colors.white,
    card: Colors.white,
    code: code,
    code2: code,
  );
}
