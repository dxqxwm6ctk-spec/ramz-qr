import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'data/settings.dart';
import 'l10n.dart';

/// مجموعة ألوان لوضع واحد (داكن أو فاتح).
class _Pal {
  final Color bg, s1, s2, s3, line, line2, tx, tx2, mut, dim;
  final Color accent, limeSoft, limeLine, star, danger, warn, ok, chip;
  const _Pal({
    required this.bg,
    required this.s1,
    required this.s2,
    required this.s3,
    required this.line,
    required this.line2,
    required this.tx,
    required this.tx2,
    required this.mut,
    required this.dim,
    required this.accent,
    required this.limeSoft,
    required this.limeLine,
    required this.star,
    required this.danger,
    required this.warn,
    required this.ok,
    required this.chip,
  });
}

const _dark = _Pal(
  bg: Color(0xFF0B0E12),
  s1: Color(0xFF14191F),
  s2: Color(0xFF1B2128),
  s3: Color(0xFF242B34),
  line: Color(0xFF252C35),
  line2: Color(0xFF353D48),
  tx: Color(0xFFF3F5F0),
  tx2: Color(0xFFD3D9D0),
  mut: Color(0xFFA3ACB7),
  dim: Color(0xFF7E8792),
  accent: Color(0xFFC8F23C),
  limeSoft: Color(0x1FC8F23C),
  limeLine: Color(0x52C8F23C),
  star: Color(0xFFF5C451),
  danger: Color(0xFFFF8A80),
  warn: Color(0xFFFFC266),
  ok: Color(0xFF8BE28B),
  chip: Color(0xFF2A313B),
);

const _light = _Pal(
  bg: Color(0xFFF4F6EF),
  s1: Color(0xFFFFFFFF),
  s2: Color(0xFFEDF0E6),
  s3: Color(0xFFE4E8DC),
  line: Color(0xFFE1E5D9),
  line2: Color(0xFFCDD3C4),
  tx: Color(0xFF0D1014),
  tx2: Color(0xFF2A313B),
  mut: Color(0xFF5C6570),
  dim: Color(0xFF858D97),
  accent: Color(0xFF4B6A00),
  limeSoft: Color(0x40C8F23C),
  limeLine: Color(0xFF9EC21E),
  star: Color(0xFFD99A00),
  danger: Color(0xFFC62828),
  warn: Color(0xFFB26A00),
  ok: Color(0xFF2E7D32),
  chip: Color(0xFFDDE2D4),
);

/// ألوان التطبيق. تتغير حسب الوضع الفاتح أو الداكن.
class AppColors {
  static _Pal get _p => AppSettings.instance.isDark ? _dark : _light;

  static Color get bg => _p.bg;
  static Color get s1 => _p.s1;
  static Color get s2 => _p.s2;
  static Color get s3 => _p.s3;
  static Color get line => _p.line;
  static Color get line2 => _p.line2;
  static Color get tx => _p.tx;
  static Color get tx2 => _p.tx2;
  static Color get mut => _p.mut;
  static Color get dim => _p.dim;

  /// لون مميّز للنصوص والأيقونات (ليموني بالداكن، زيتوني غامق بالفاتح).
  static Color get accent => _p.accent;
  static Color get limeSoft => _p.limeSoft;
  static Color get limeLine => _p.limeLine;
  static Color get star => _p.star;
  static Color get danger => _p.danger;
  static Color get warn => _p.warn;
  static Color get ok => _p.ok;

  /// خلفية الخيار المختار في أزرار الاختيار.
  static Color get chip => _p.chip;

  /// الليموني الأساسي (للأزرار والخلفيات المليانة). ثابت بالوضعين.
  static const lime = Color(0xFFC8F23C);
  static const limeHi = Color(0xFFD9FA6E);
  static const onLime = Color(0xFF0B0E12);

  /// منطقة الكاميرا تضل غامقة بالوضعين.
  static const camBg = Color(0xFF11151B);
}

ThemeData buildTheme() {
  final dark = AppSettings.instance.isDark;
  final base = ThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: dark
        ? ColorScheme.dark(
            primary: AppColors.lime,
            onPrimary: AppColors.onLime,
            surface: AppColors.s1,
            onSurface: AppColors.tx,
            error: AppColors.danger,
          )
        : ColorScheme.light(
            primary: AppColors.accent,
            onPrimary: Colors.white,
            surface: AppColors.s1,
            onSurface: AppColors.tx,
            error: AppColors.danger,
          ),
  );
  return base.copyWith(
    textTheme: GoogleFonts.readexProTextTheme(base.textTheme).apply(
      bodyColor: AppColors.tx,
      displayColor: AppColors.tx,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: AppColors.accent,
      selectionColor: AppColors.limeLine,
      selectionHandleColor: AppColors.accent,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: dark ? AppColors.s3 : AppColors.tx,
      contentTextStyle: GoogleFonts.readexPro(
          color: dark ? AppColors.tx : AppColors.bg, fontSize: 14),
      actionTextColor: AppColors.lime,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.s1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.s1,
      showDragHandle: true,
      dragHandleColor: AppColors.line2,
    ),
    dividerTheme: DividerThemeData(color: AppColors.line, space: 1),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? AppColors.onLime : AppColors.mut),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? AppColors.lime : AppColors.s3),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: AppColors.tx2,
      textColor: AppColors.tx,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.accent),
    ),
  );
}

/// تحويل الأرقام إلى أرقام عربية (٠١٢٣…). بالإنجليزي تضل كما هي.
String arDigits(Object value) {
  if (isEn) return value.toString();
  const ar = '٠١٢٣٤٥٦٧٨٩';
  return value.toString().replaceAllMapped(
        RegExp(r'[0-9]'),
        (m) => ar[int.parse(m[0]!)],
      );
}

/// عكس arDigits: الأرقام العربية والفارسية لأرقام عادية.
String westernDigits(String s) => s.replaceAllMapped(
      RegExp(r'[٠-٩۰-۹]'),
      (m) {
        final c = m[0]!.codeUnitAt(0);
        return '${c >= 0x06F0 ? c - 0x06F0 : c - 0x0660}';
      },
    );
