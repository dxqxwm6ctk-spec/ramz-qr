import 'package:flutter/foundation.dart';

/// التبويب الحالي بالشاشة الرئيسية: ٠ مسح، ١ إنشاء، ٢ الأدوات، ٣ السجل.
/// أي شاشة بتقدر تغيّره (مثلاً الويدجت أو شاشة الأدوات).
final homeTab = ValueNotifier<int>(0);

class Tabs {
  static const scan = 0;
  static const create = 1;
  static const tools = 2;
  static const history = 3;
}
