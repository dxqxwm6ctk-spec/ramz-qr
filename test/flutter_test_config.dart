import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

/// الفحوصات مكتوبة على جهاز لغته عربي (اللغة الافتراضية "حسب الجهاز").
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized()
      .platformDispatcher
      .localesTestValue = const [Locale('ar')];
  await testMain();
}
