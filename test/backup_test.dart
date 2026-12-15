import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramz_qr/data/backup.dart';
import 'package:ramz_qr/data/history_store.dart';
import 'package:ramz_qr/data/qr_item.dart';
import 'package:ramz_qr/data/settings.dart';
import 'package:ramz_qr/native/wifi_join.dart';
import 'package:shared_preferences/shared_preferences.dart';

QrItem _item(String id,
        {String data = 'https://example.com',
        String note = '',
        String folder = '',
        QrType type = QrType.url,
        QrKind kind = QrKind.scan,
        DateTime? at}) =>
    QrItem(
      id: id,
      kind: kind,
      type: type,
      title: 'عنصر $id',
      data: data,
      display: data,
      createdAt: at ?? DateTime(2026, 12, 1, 10),
      note: note,
      folderId: folder,
    );

Future<void> _emptyStore() async {
  final st = HistoryStore.instance;
  await st.clear();
  for (final f in List.of(st.folders)) {
    await st.removeFolder(f.id);
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppSettings.instance.resetForTest();
    await AppSettings.instance.load();
    await HistoryStore.instance.load();
    await _emptyStore();
  });

  test('اسم ملف النسخة', () {
    expect(
        Backup.fileName(DateTime(2026, 3, 7)), 'ramz-backup-2026-03-07.json');
  });

  test('النسخة ترجع كاملة لسجل فاضي (مع المجلدات والملاحظات والإعدادات)',
      () async {
    final st = HistoryStore.instance;
    final work = await st.addFolder('شغل', 0xFFBFE3FF);
    await st.add(_item('a', note: 'ملاحظة مهمة', folder: work.id));
    await st.add(_item('b',
        type: QrType.wifi,
        data: 'WIFI:T:WPA;S:Home;P:12345678;;',
        kind: QrKind.create,
        at: DateTime(2026, 12, 2)));
    await st.toggleFavorite('b');
    await AppSettings.instance.setLanguage('en');
    await AppSettings.instance.setSound(false);

    final raw = Backup.encode();
    final json = jsonDecode(raw) as Map;
    expect(json['app'], 'ramz-backup');
    expect(json['version'], Backup.formatVersion);
    expect((json['items'] as List), hasLength(2));

    // جهاز جديد: سجل فاضي وإعدادات افتراضية.
    await _emptyStore();
    AppSettings.instance.resetForTest();
    expect(st.items, isEmpty);
    expect(st.folders, isEmpty);

    final data = Backup.parse(raw);
    final report = await Backup.apply(data, replace: true);
    expect(report.added, 2);
    expect(report.alreadyThere, 0);
    expect(report.invalid, 0);
    expect(report.foldersAdded, 1);

    expect(st.items.map((e) => e.id), ['b', 'a']);
    final a = st.byId('a')!;
    expect(a.note, 'ملاحظة مهمة');
    expect(st.folderById(a.folderId)?.name, 'شغل');
    expect(st.folders.single.color, 0xFFBFE3FF);
    final b = st.byId('b')!;
    expect(b.favorite, isTrue);
    expect(b.kind, QrKind.create);
    expect(b.data, 'WIFI:T:WPA;S:Home;P:12345678;;');
    expect(AppSettings.instance.language, 'en');
    expect(AppSettings.instance.sound, isFalse);

    // انحفظ فعلًا: بعد إعادة التحميل بيضل موجود.
    await st.load();
    expect(st.items, hasLength(2));
  });

  test('الدمج بيضيف الجديد بس وبيدمج المجلد بنفس الاسم', () async {
    final st = HistoryStore.instance;
    final f = await st.addFolder('سفر', 0xFFFFE6A3);
    await st.add(_item('x', folder: f.id));
    final raw = Backup.encode();

    await _emptyStore();
    final mine = await st.addFolder('سفر', 0xFFC8F23C);
    await st.add(_item('x', folder: mine.id)); // نفس العنصر موجود
    await st.add(_item('y', data: 'نص', type: QrType.text));
    await AppSettings.instance.setLanguage('ar');

    final report = await Backup.apply(Backup.parse(raw), replace: false);
    expect(report.added, 0);
    expect(report.alreadyThere, 1);
    expect(report.foldersAdded, 0);
    expect(st.items, hasLength(2));
    expect(st.folders, hasLength(1));
    // الدمج ما بيغيّر الإعدادات.
    expect(AppSettings.instance.language, 'ar');
  });

  test('ملف غلط بينرفض', () {
    Matcher problem(BackupProblem p) =>
        isA<BackupFormatException>().having((e) => e.problem, 'problem', p);

    expect(
        () => Backup.parse('مش json'), throwsA(problem(BackupProblem.notJson)));
    expect(
        () => Backup.parse('[1,2,3]'), throwsA(problem(BackupProblem.notRamz)));
    expect(() => Backup.parse(jsonEncode({'items': []})),
        throwsA(problem(BackupProblem.notRamz)));
    expect(
        () => Backup.parse(
            jsonEncode({'app': 'ramz-backup', 'version': 1, 'items': 'x'})),
        throwsA(problem(BackupProblem.notRamz)));
    expect(
        () => Backup.parse(
            jsonEncode({'app': 'ramz-backup', 'version': 'one', 'items': []})),
        throwsA(problem(BackupProblem.notRamz)));
    expect(
        () => Backup.parse(jsonEncode({
              'app': 'ramz-backup',
              'version': Backup.formatVersion + 1,
              'items': [],
            })),
        throwsA(problem(BackupProblem.tooNew)));
  });

  test('عناصر تالفة داخل نسخة صالحة بتنعد وبتتجاهل', () {
    final data = Backup.parse(jsonEncode({
      'app': 'ramz-backup',
      'version': 1,
      'items': [
        _item('ok').toJson(),
        {'id': 'bad'},
        {'id': 'bad2', 'kind': 'غلط'},
        'نص',
      ],
    }));
    expect(data.items.map((e) => e.id), ['ok']);
    expect(data.invalidItems, 3);
    expect(data.folders, isEmpty);
  });

  test('إعداد قفل السجل بينحفظ', () async {
    expect(AppSettings.instance.lockHistory, isFalse);
    await AppSettings.instance.setLockHistory(true);
    AppSettings.instance.resetForTest();
    expect(AppSettings.instance.lockHistory, isFalse);
    await AppSettings.instance.load();
    expect(AppSettings.instance.lockHistory, isTrue);
    // قفل السجل مش جزء من النسخة.
    expect(AppSettings.instance.toBackup().containsKey('lockHistory'), isFalse);
  });

  test('قراءة بيانات الواي فاي من الرمز', () {
    final c = WifiCredentials.parse(r'WIFI:T:WPA;S:My\;Net;P:pa\:ss;H:true;;')!;
    expect(c.ssid, 'My;Net');
    expect(c.password, 'pa:ss');
    expect(c.security, 'WPA');
    expect(c.hidden, isTrue);

    final open = WifiCredentials.parse('WIFI:S:مقهى;T:nopass;;')!;
    expect(open.ssid, 'مقهى');
    expect(open.security, 'nopass');
    expect(
        WifiCredentials.parse('WIFI:T:WEP;S:Old;P:12345;;')!.security, 'WEP');
    expect(WifiCredentials.parse('https://example.com'), isNull);
    expect(WifiCredentials.parse('WIFI:T:WPA;P:x;;'), isNull);
  });

  test('الانضمام بدون قناة أصلية بيرجع للبديل', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      final r = await WifiJoin.join(ssid: 'Home', password: '12345678');
      expect(r.status, WifiJoinStatus.fallback);
      final bad = await WifiJoin.join(ssid: ' ', password: '12345678');
      expect(bad.status, WifiJoinStatus.invalid);
      expect(WifiJoin.parseResult({'status': 'saved'}).status,
          WifiJoinStatus.saved);
      expect(WifiJoin.parseResult('?').status, WifiJoinStatus.fallback);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
