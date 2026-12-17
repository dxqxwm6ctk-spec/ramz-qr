import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramz_qr/data/settings.dart';
import 'package:ramz_qr/native/app_lock.dart';
import 'package:ramz_qr/widgets/history_lock.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth implements Authenticator {
  AuthOutcome next = AuthOutcome.success;
  bool available = true;
  int calls = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<AuthOutcome> authenticate(String reason) async {
    calls++;
    return next;
  }
}

Widget _wrap(Widget child) => MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: Directionality(
          textDirection: TextDirection.rtl, child: Scaffold(body: child)),
    );

void main() {
  late _FakeAuth auth;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppSettings.instance.resetForTest();
    await AppSettings.instance.load();
    AppLock.instance.resetForTest();
    auth = _FakeAuth();
    AppLock.authenticator = auth;
  });

  testWidgets('القفل مطفي: السجل بيبين عادي', (tester) async {
    await tester
        .pumpWidget(_wrap(const HistoryLockGate(child: Text('محتوى السجل'))));
    expect(find.text('محتوى السجل'), findsOneWidget);
    expect(find.text('السجل مقفول'), findsNothing);
  });

  testWidgets('القفل شغّال: شاشة القفل، والبصمة بتفتحه، والخلفية بترجع تقفله',
      (tester) async {
    await AppSettings.instance.setLockHistory(true);
    await tester
        .pumpWidget(_wrap(const HistoryLockGate(child: Text('محتوى السجل'))));

    expect(find.text('السجل مقفول'), findsOneWidget);
    expect(find.text('محتوى السجل'), findsNothing);

    // بصمة فاشلة: بيضل مقفول.
    auth.next = AuthOutcome.failed;
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
    expect(auth.calls, 1);
    expect(find.text('محتوى السجل'), findsNothing);

    // بصمة ناجحة: بينفتح.
    auth.next = AuthOutcome.success;
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
    expect(auth.calls, 2);
    expect(find.text('محتوى السجل'), findsOneWidget);
    expect(find.text('السجل مقفول'), findsNothing);

    // التطبيق راح للخلفية (home_shell بينادي lock).
    AppLock.instance.lock();
    await tester.pump();
    expect(find.text('السجل مقفول'), findsOneWidget);
    expect(find.text('محتوى السجل'), findsNothing);
  });

  testWidgets('جهاز بدون بصمة ولا رمز: رسالة وبيضل مقفول', (tester) async {
    await AppSettings.instance.setLockHistory(true);
    auth.next = AuthOutcome.unavailable;
    await tester
        .pumpWidget(_wrap(const HistoryLockGate(child: Text('محتوى السجل'))));
    await tester.tap(find.text('افتح'));
    await tester.pump();
    expect(find.textContaining('ما عليه بصمة'), findsOneWidget);
    expect(find.text('محتوى السجل'), findsNothing);
  });
}
