import 'data/settings.dart';

/// هل اللغة الحالية إنجليزي؟
bool get isEn => AppSettings.instance.language == 'en';

/// يرجّع النص حسب لغة التطبيق (العربي هو الأساس).
String tr(String ar, String en) => isEn ? en : ar;
