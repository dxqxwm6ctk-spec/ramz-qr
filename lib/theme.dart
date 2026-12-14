import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ألوان التطبيق (نفس ألوان التصميم).
class AppColors {
  static const bg = Color(0xFF0B0E12);
  static const s1 = Color(0xFF14191F);
  static const s2 = Color(0xFF1B2128);
  static const s3 = Color(0xFF242B34);
  static const line = Color(0xFF252C35);
  static const line2 = Color(0xFF353D48);
  static const tx = Color(0xFFF3F5F0);
  static const tx2 = Color(0xFFD3D9D0);
  static const mut = Color(0xFFA3ACB7);
  static const dim = Color(0xFF7E8792);
  static const lime = Color(0xFFC8F23C);
  static const limeHi = Color(0xFFD9FA6E);
  static const onLime = Color(0xFF0B0E12);
  static const limeSoft = Color(0x1FC8F23C); // 12%
  static const limeLine = Color(0x52C8F23C); // 32%
  static const star = Color(0xFFF5C451);
  static const danger = Color(0xFFFF8A80);
}

ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.lime,
      onPrimary: AppColors.onLime,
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
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.lime,
      selectionColor: AppColors.limeLine,
      selectionHandleColor: AppColors.lime,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.s3,
      contentTextStyle:
          GoogleFonts.readexPro(color: AppColors.tx, fontSize: 14),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: AppColors.s1),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.s1,
      showDragHandle: true,
    ),
  );
}

/// تحويل الأرقام إلى أرقام عربية (٠١٢٣…).
String arDigits(Object value) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  return value.toString().replaceAllMapped(
        RegExp(r'[0-9]'),
        (m) => ar[int.parse(m[0]!)],
      );
}
