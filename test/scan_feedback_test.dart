import 'package:flutter_test/flutter_test.dart';
import 'package:ramz_qr/data/history_store.dart';
import 'package:ramz_qr/data/scan_feedback.dart';
import 'package:ramz_qr/data/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppSettings.instance.resetForTest();
    await HistoryStore.instance.load();
  });

  test('ScanFeedback ساكت بالاختبارات وما بيرمي أخطاء', () async {
    expect(ScanFeedback.muted, isTrue);
    final before = ScanFeedback.calls;
    await ScanFeedback.success();
    await ScanFeedback.success();
    expect(ScanFeedback.calls, before + 2);
  });
}
