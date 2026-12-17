import 'package:flutter/material.dart';

import '../l10n.dart';

/// شكل نقاط الرمز.
enum QrShape { square, round, dot, diamond }

extension QrShapeInfo on QrShape {
  String get label => switch (this) {
        QrShape.square => tr('مربّع', 'Square'),
        QrShape.round => tr('ناعم', 'Soft'),
        QrShape.dot => tr('نقاط', 'Dots'),
        QrShape.diamond => tr('ماسي', 'Diamond'),
      };
}

/// شكل مربعات الزوايا الثلاثة (العيون).
enum EyeShape { square, rounded, circle, leaf }

extension EyeShapeInfo on EyeShape {
  /// الدائري والورقة من رَمز برو.
  bool get isPro => this == EyeShape.circle || this == EyeShape.leaf;

  String get label => switch (this) {
        EyeShape.square => tr('حاد', 'Sharp'),
        EyeShape.rounded => tr('مدوّر', 'Rounded'),
        EyeShape.circle => tr('دائري', 'Circle'),
        EyeShape.leaf => tr('ورقة', 'Leaf'),
      };
}

/// الإطار حول الرمز.
enum FrameStyle { none, label, banner, bubble }

extension FrameStyleInfo on FrameStyle {
  String get label => switch (this) {
        FrameStyle.none => tr('بدون', 'None'),
        FrameStyle.label => tr('نص تحت', 'Caption'),
        FrameStyle.banner => tr('شريط', 'Banner'),
        FrameStyle.bubble => tr('بطاقة', 'Badge'),
      };
}

/// حجم الشعار بنص الرمز. كل الأحجام آمنة مع تصحيح الأخطاء العالي (H)
/// اللي بيتحمّل تغطية حوالي ٣٠٪ من الرمز.
enum LogoSize { small, medium, large }

extension LogoSizeInfo on LogoSize {
  /// نسبة عرض الشعار من عرض الرمز.
  double get fraction => switch (this) {
        LogoSize.small => 0.18,
        LogoSize.medium => 0.24,
        LogoSize.large => 0.29,
      };

  String get label => switch (this) {
        LogoSize.small => tr('صغير', 'Small'),
        LogoSize.medium => tr('وسط', 'Medium'),
        LogoSize.large => tr('كبير', 'Large'),
      };
}

/// أيقونات جاهزة توضع وسط الرمز (أيقونات عامة، بدون شعارات شركات).
const logoIcons = <IconData>[
  Icons.link_rounded,
  Icons.wifi_rounded,
  Icons.restaurant_rounded,
  Icons.local_cafe_rounded,
  Icons.shopping_bag_rounded,
  Icons.call_rounded,
  Icons.mail_rounded,
  Icons.place_rounded,
  Icons.favorite_rounded,
  Icons.star_rounded,
  Icons.payments_rounded,
  Icons.event_rounded,
  Icons.chat_bubble_rounded,
  Icons.camera_alt_rounded,
  Icons.music_note_rounded,
  Icons.school_rounded,
];

/// تصميم الرمز: الألوان والأشكال والشعار والإطار.
@immutable
class QrStyle {
  final Color fg;

  /// لون ثاني للتدرّج (null = لون واحد).
  final Color? fg2;
  final Color bg;

  /// لون العيون (null = نفس لون النقاط).
  final Color? eye;
  final QrShape shape;
  final EyeShape eyeShape;

  /// '' بدون شعار، `icon:<codepoint>` أيقونة، `file:<name>` صورة من الجهاز.
  final String logo;
  final LogoSize logoSize;
  final String caption;
  final FrameStyle frame;

  /// لون الإطار (null = لون النقاط).
  final Color? frameColor;

  const QrStyle({
    this.fg = const Color(0xFFC8F23C),
    this.fg2,
    this.bg = const Color(0xFF0D1014),
    this.eye,
    this.shape = QrShape.round,
    this.eyeShape = EyeShape.rounded,
    this.logo = '',
    this.logoSize = LogoSize.medium,
    this.caption = '',
    this.frame = FrameStyle.none,
    this.frameColor,
  });

  bool get hasLogo => logo.isNotEmpty;
  Color get eyeColor => eye ?? fg;
  Color get frameTint => frameColor ?? fg;

  /// الشعار يحتاج تصحيح أخطاء أعلى (H) حتى يضل الرمز ينقرا.
  bool get needsHighEc => hasLogo;

  IconData? get logoIcon {
    if (!logo.startsWith('icon:')) return null;
    final cp = int.tryParse(logo.substring(5));
    if (cp == null) return null;
    for (final i in logoIcons) {
      if (i.codePoint == cp) return i;
    }
    return null;
  }

  String? get logoFile => logo.startsWith('file:') ? logo.substring(5) : null;

  /// شعار منصة تواصل (`social:<id>`).
  String? get logoSocial =>
      logo.startsWith('social:') ? logo.substring(7) : null;

  bool _isPaletteColors() {
    for (final p in QrPalette.all) {
      final f = p.fg.toARGB32(), b = p.bg.toARGB32();
      final sf = fg.toARGB32(), sb = bg.toARGB32();
      if ((sf == f && sb == b) || (sf == b && sb == f)) return true;
    }
    return false;
  }

  /// أجزاء التصميم اللي بتحتاج رَمز برو (فاضية = التصميم مجاني).
  List<String> get proParts => [
        if (hasLogo) tr('شعار بنص الرمز', 'Logo in the code'),
        if (fg2 != null) tr('تدرّج لوني', 'Gradient'),
        if (!_isPaletteColors() || frameColor != null)
          tr('ألوان مخصّصة', 'Custom colours'),
        if (eye != null) tr('لون العيون', 'Eye colour'),
        if (eyeShape.isPro) tr('شكل العيون', 'Eye shape'),
      ];

  bool get usesPro => proParts.isNotEmpty;

  /// نفس التصميم بدون ميزات برو (للي بدّه يحفظ مجانًا).
  QrStyle withoutPro() {
    var f = fg, b = bg;
    if (!_isPaletteColors()) {
      final p = bg.computeLuminance() > 0.5
          ? QrPalette.byId('ink')
          : QrPalette.byId('lime');
      f = p.fg;
      b = p.bg;
    }
    return QrStyle(
      fg: f,
      bg: b,
      shape: shape,
      eyeShape: eyeShape.isPro ? EyeShape.rounded : eyeShape,
      caption: caption,
      frame: frame,
    );
  }

  /// نسبة الارتفاع للعرض للتصميم كامل (مع الإطار).
  double get aspect => switch (frame) {
        FrameStyle.none => 1,
        FrameStyle.label => caption.trim().isEmpty ? 1 : 1.17,
        FrameStyle.banner => 1.24,
        FrameStyle.bubble => 1.24,
      };

  QrStyle copyWith({
    Color? fg,
    Color? Function()? fg2,
    Color? bg,
    Color? Function()? eye,
    QrShape? shape,
    EyeShape? eyeShape,
    String? logo,
    LogoSize? logoSize,
    String? caption,
    FrameStyle? frame,
    Color? Function()? frameColor,
  }) =>
      QrStyle(
        fg: fg ?? this.fg,
        fg2: fg2 != null ? fg2() : this.fg2,
        bg: bg ?? this.bg,
        eye: eye != null ? eye() : this.eye,
        shape: shape ?? this.shape,
        eyeShape: eyeShape ?? this.eyeShape,
        logo: logo ?? this.logo,
        logoSize: logoSize ?? this.logoSize,
        caption: caption ?? this.caption,
        frame: frame ?? this.frame,
        frameColor: frameColor != null ? frameColor() : this.frameColor,
      );

  /// يطبّق تصميم جاهز مع الإبقاء على الشعار والنص إذا القالب ما فيه.
  QrStyle applyTemplate(QrStyle t) => QrStyle(
        fg: t.fg,
        fg2: t.fg2,
        bg: t.bg,
        eye: t.eye,
        shape: t.shape,
        eyeShape: t.eyeShape,
        logo: t.logo.isNotEmpty ? t.logo : logo,
        logoSize: logoSize,
        caption: t.caption.isNotEmpty ? t.caption : caption,
        frame: t.frame,
        frameColor: t.frameColor,
      );

  Map<String, dynamic> toJson() => {
        'fg': fg.toARGB32(),
        if (fg2 != null) 'fg2': fg2!.toARGB32(),
        'bg': bg.toARGB32(),
        if (eye != null) 'eye': eye!.toARGB32(),
        'shape': shape.name,
        'eyeShape': eyeShape.name,
        'logo': logo,
        if (logoSize != LogoSize.medium) 'logoSize': logoSize.name,
        'caption': caption,
        'frame': frame.name,
        if (frameColor != null) 'frameColor': frameColor!.toARGB32(),
      };

  factory QrStyle.fromJson(Map<String, dynamic> j) {
    Color? c(String k) => j[k] is int ? Color(j[k] as int) : null;
    return QrStyle(
      fg: c('fg') ?? const Color(0xFFC8F23C),
      fg2: c('fg2'),
      bg: c('bg') ?? const Color(0xFF0D1014),
      eye: c('eye'),
      shape: QrShape.values.asNameMap()[j['shape']] ?? QrShape.round,
      eyeShape: EyeShape.values.asNameMap()[j['eyeShape']] ?? EyeShape.rounded,
      logo: j['logo'] as String? ?? '',
      logoSize: LogoSize.values.asNameMap()[j['logoSize']] ?? LogoSize.medium,
      caption: j['caption'] as String? ?? '',
      frame: FrameStyle.values.asNameMap()[j['frame']] ?? FrameStyle.none,
      frameColor: c('frameColor'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is QrStyle &&
      other.fg == fg &&
      other.fg2 == fg2 &&
      other.bg == bg &&
      other.eye == eye &&
      other.shape == shape &&
      other.eyeShape == eyeShape &&
      other.logo == logo &&
      other.logoSize == logoSize &&
      other.caption == caption &&
      other.frame == frame &&
      other.frameColor == frameColor;

  @override
  int get hashCode => Object.hash(
      fg, fg2, bg, eye, shape, eyeShape, logo, logoSize, caption, frame,
      frameColor);
}

/// ألوان جاهزة (نفس ألوان نسخة ١٫٠، ونحتاجها لقراءة السجل القديم).
class QrPalette {
  final String id;
  final String nameAr;
  final String nameEn;
  final Color fg;
  final Color bg;
  const QrPalette(this.id, this.nameAr, this.nameEn, this.fg, this.bg);

  String get name => tr(nameAr, nameEn);

  static const all = [
    QrPalette('lime', 'ليموني على أسود', 'Lime on black', Color(0xFFC8F23C),
        Color(0xFF0D1014)),
    QrPalette('ink', 'أسود على أبيض', 'Black on white', Color(0xFF0D1014),
        Color(0xFFF2F4F0)),
    QrPalette('violet', 'بنفسجي', 'Violet', Color(0xFF2B1B6B),
        Color(0xFFD9D0FF)),
    QrPalette(
        'coral', 'مرجاني', 'Coral', Color(0xFF5A1A10), Color(0xFFFFC9B8)),
    QrPalette('sky', 'سماوي', 'Sky', Color(0xFF0B2E4A), Color(0xFFBFE3FF)),
  ];

  static QrPalette byId(String id) =>
      all.firstWhere((p) => p.id == id, orElse: () => all.first);
}

/// تصميم جاهز باسم.
class QrDesign {
  final String id;
  final String nameAr;
  final String nameEn;
  final QrStyle style;
  const QrDesign(this.id, this.nameAr, this.nameEn, this.style);

  String get name => tr(nameAr, nameEn);

  /// النص الافتراضي للإطار حسب اللغة.
  static String scanMe() => tr('امسحني', 'Scan me');

  static List<QrDesign> get all => [
        const QrDesign('classic', 'رَمز الكلاسيكي', 'Ramz classic',
            QrStyle(fg: Color(0xFFC8F23C), bg: Color(0xFF0D1014))),
        const QrDesign(
            'ink',
            'حبر أنيق',
            'Clean ink',
            QrStyle(
                fg: Color(0xFF0D1014),
                bg: Color(0xFFFFFFFF),
                shape: QrShape.square,
                eyeShape: EyeShape.square)),
        QrDesign(
            'sunset',
            'غروب',
            'Sunset',
            QrStyle(
                fg: const Color(0xFFFF8A00),
                fg2: const Color(0xFFE5267B),
                bg: const Color(0xFFFFFFFF),
                shape: QrShape.dot,
                eyeShape: EyeShape.rounded,
                frame: FrameStyle.label,
                caption: scanMe())),
        const QrDesign(
            'ocean',
            'محيط',
            'Ocean',
            QrStyle(
                fg: Color(0xFF0061FF),
                fg2: Color(0xFF00C2D1),
                bg: Color(0xFFF3F8FF),
                shape: QrShape.round,
                eyeShape: EyeShape.leaf)),
        const QrDesign(
            'gold',
            'ذهبي فاخر',
            'Luxury gold',
            QrStyle(
                fg: Color(0xFFE9C46A),
                fg2: Color(0xFFB8860B),
                bg: Color(0xFF111111),
                shape: QrShape.diamond,
                eyeShape: EyeShape.circle)),
        const QrDesign(
            'mint',
            'نعناع',
            'Mint',
            QrStyle(
                fg: Color(0xFF0F5132),
                bg: Color(0xFFD8F5E3),
                eye: Color(0xFF18A058),
                shape: QrShape.round,
                eyeShape: EyeShape.circle)),
        const QrDesign(
            'grape',
            'عنب',
            'Grape',
            QrStyle(
                fg: Color(0xFF6A00F4),
                fg2: Color(0xFFDB00B6),
                bg: Color(0xFFFFFFFF),
                shape: QrShape.dot,
                eyeShape: EyeShape.circle)),
        QrDesign(
            'menu',
            'قائمة مطعم',
            'Restaurant menu',
            QrStyle(
                fg: const Color(0xFF3B1F0E),
                bg: const Color(0xFFFFF4E0),
                eye: const Color(0xFFC0571B),
                shape: QrShape.round,
                eyeShape: EyeShape.rounded,
                logo: 'icon:${Icons.restaurant_rounded.codePoint}',
                frame: FrameStyle.banner,
                frameColor: const Color(0xFFC0571B),
                caption: tr('امسح للقائمة', 'Scan for menu'))),
        QrDesign(
            'wifi',
            'واي فاي للضيوف',
            'Guest Wi-Fi',
            QrStyle(
                fg: const Color(0xFF0B2E4A),
                bg: const Color(0xFFFFFFFF),
                eye: const Color(0xFF1E88E5),
                shape: QrShape.round,
                eyeShape: EyeShape.rounded,
                logo: 'icon:${Icons.wifi_rounded.codePoint}',
                frame: FrameStyle.bubble,
                frameColor: const Color(0xFF1E88E5),
                caption: tr('اتصل بالواي فاي', 'Join our Wi-Fi'))),
        QrDesign(
            'pay',
            'امسح للدفع',
            'Scan to pay',
            QrStyle(
                fg: const Color(0xFF111827),
                bg: const Color(0xFFFFFFFF),
                eye: const Color(0xFFFF6B1A),
                shape: QrShape.square,
                eyeShape: EyeShape.rounded,
                logo: 'icon:${Icons.payments_rounded.codePoint}',
                frame: FrameStyle.banner,
                frameColor: const Color(0xFFFF6B1A),
                caption: tr('امسح للدفع', 'Scan to pay'))),
        QrDesign(
            'social',
            'تابعني',
            'Follow me',
            QrStyle(
                fg: const Color(0xFFFF7A00),
                fg2: const Color(0xFFE1306C),
                bg: const Color(0xFFFFFFFF),
                shape: QrShape.dot,
                eyeShape: EyeShape.rounded,
                logo: 'icon:${Icons.camera_alt_rounded.codePoint}',
                frame: FrameStyle.label,
                caption: tr('تابعني', 'Follow me'))),
        QrDesign(
            'night',
            'ليل',
            'Midnight',
            QrStyle(
                fg: const Color(0xFFFFFFFF),
                bg: const Color(0xFF1A1F3C),
                eye: const Color(0xFF8C9EFF),
                shape: QrShape.dot,
                eyeShape: EyeShape.circle,
                frame: FrameStyle.bubble,
                frameColor: const Color(0xFF8C9EFF),
                caption: scanMe())),
        QrDesign(
            'rose',
            'وردي',
            'Rose',
            QrStyle(
                fg: const Color(0xFF8E1847),
                bg: const Color(0xFFFFE4EC),
                eye: const Color(0xFFE5267B),
                shape: QrShape.round,
                eyeShape: EyeShape.leaf,
                logo: 'icon:${Icons.favorite_rounded.codePoint}')),
        QrDesign(
            'event',
            'دعوة',
            'Invitation',
            QrStyle(
                fg: const Color(0xFF2B1B6B),
                bg: const Color(0xFFF4F0FF),
                eye: const Color(0xFF7C4DFF),
                shape: QrShape.diamond,
                eyeShape: EyeShape.leaf,
                logo: 'icon:${Icons.event_rounded.codePoint}',
                frame: FrameStyle.label,
                caption: tr('أكّد حضورك', 'RSVP here'))),
      ];
}

/// نسبة التباين بين لونين (١ إلى ٢١).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// هل الألوان ممكن تصعّب المسح؟
String? scanWarning(QrStyle s) {
  final fgs = [s.fg, if (s.fg2 != null) s.fg2!, s.eyeColor];
  var worst = 21.0;
  for (final c in fgs) {
    final r = contrastRatio(c, s.bg);
    if (r < worst) worst = r;
  }
  if (worst < 2.2) {
    return tr('الألوان قريبة من بعض، الكاميرا ممكن ما تقرا الرمز.',
        'Colours are too close; cameras may not read this code.');
  }
  if (worst < 3.5) {
    return tr('التباين ضعيف شوي، جرّب لون أغمق للنقاط.',
        'Contrast is a bit low; try darker dots.');
  }
  final inverted = s.fg.computeLuminance() > s.bg.computeLuminance();
  if (inverted) {
    return tr('النقاط فاتحة على خلفية غامقة: أغلب الجوالات بتقراه، بس بعض الماسحات القديمة لا.',
        'Light dots on a dark background: most phones read it, some older scanners may not.');
  }
  return null;
}
