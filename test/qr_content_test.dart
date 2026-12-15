import 'package:flutter_test/flutter_test.dart';
import 'package:ramz_qr/data/qr_content.dart';
import 'package:ramz_qr/data/qr_item.dart';
import 'package:ramz_qr/widgets/qr_view.dart';

void main() {
  group('بناء نص الرمز', () {
    test('رابط بدون https', () {
      expect(QrContent.build(QrType.url, {'main': 'example.com/menu'}),
          'https://example.com/menu');
    });

    test('واي فاي مع رموز خاصة', () {
      final s = QrContent.build(QrType.wifi,
          {'main': 'Home;1', 'password': 'a:b', 'security': 'WPA'});
      expect(s, r'WIFI:T:WPA;S:Home\;1;P:a\:b;;');
      final p = QrContent.parse(s!);
      expect(p.type, QrType.wifi);
      expect(p.title, 'Home;1');
      expect(p.copyText, 'a:b');
    });

    test('موقع بالإحداثيات', () {
      expect(QrContent.build(QrType.place, {'main': '31.95, 35.91'}),
          'geo:31.95,35.91');
    });

    test('حقل فاضي', () {
      expect(QrContent.build(QrType.text, {'main': '  '}), isNull);
    });
  });

  group('تحليل الرموز الممسوحة', () {
    test('رابط', () {
      final p = QrContent.parse('https://www.example.com/menu/');
      expect(p.type, QrType.url);
      expect(p.display, 'example.com/menu');
      expect(p.openUri, isNotNull);
    });

    test('جهة اتصال', () {
      final p = QrContent.parse(
          'BEGIN:VCARD\nVERSION:3.0\nFN:طارق\nTEL:+962790000000\nEND:VCARD');
      expect(p.type, QrType.contact);
      expect(p.title, 'طارق');
      expect(p.display, '+962790000000');
    });

    test('بريد', () {
      final p = QrContent.parse('mailto:name@example.com?subject=hi');
      expect(p.type, QrType.email);
      expect(p.display, 'name@example.com');
    });

    test('نص عادي', () {
      expect(QrContent.parse('مرحبا').type, QrType.text);
    });
  });

  test('توليد مصفوفة الرمز لنص عربي', () {
    final m = QrMatrix.tryCreate('مرحبا من رَمز');
    expect(m, isNotNull);
    expect(m!.size, greaterThanOrEqualTo(21));
  });

  test('حفظ واسترجاع عنصر من السجل', () {
    final item = QrItem(
      id: 'x',
      kind: QrKind.create,
      type: QrType.url,
      title: 'قائمة المقهى',
      data: 'https://example.com/menu',
      display: 'example.com/menu',
      createdAt: DateTime(2026, 12, 13, 13, 20),
      favorite: true,
      style: const QrStyle(shape: QrShape.dot),
      fields: const {'main': 'example.com/menu'},
    );
    final back = QrItem.decodeList(QrItem.encodeList([item])).single;
    expect(back.title, item.title);
    expect(back.favorite, isTrue);
    expect(back.style.shape, QrShape.dot);
    expect(back.fields['main'], 'example.com/menu');
  });
}
