import 'package:flutter_test/flutter_test.dart';
import 'package:ramz_qr/data/emv_qr.dart';
import 'package:ramz_qr/data/invoice_qr.dart';
import 'package:ramz_qr/data/link_check.dart';
import 'package:ramz_qr/data/qr_content.dart';
import 'package:ramz_qr/data/qr_item.dart';
import 'package:ramz_qr/data/secret_message.dart';

void main() {
  group('EMV payment', () {
    // CRC-16/CCITT-FALSE المعروف لـ "123456789" هو 29B1.
    test('crc matches the standard check value', () {
      expect(emvCrc('123456789').toUpperCase(), '29B1');
    });

    final payload = buildEmvPayload(const [
      ('00', '01'),
      ('01', '12'),
      ('26', '0010JO.CLIQ.QR0109RAMZCAFE'),
      ('52', '5812'),
      ('53', '400'),
      ('54', '3.500'),
      ('58', 'JO'),
      ('59', 'RAMZ CAFE'),
      ('60', 'AMMAN'),
      ('62', '0105INV42'),
      ('64', '0002AR0108مقهى رمز'),
    ]);

    test('reads merchant, amount and currency', () {
      final p = EmvPayment.parse(payload)!;
      expect(p.crcValid, isTrue);
      expect(p.merchantName, 'RAMZ CAFE');
      expect(p.merchantNameAlt, 'مقهى رمز');
      expect(p.amount, '3.500');
      expect(p.currencyCode, '400');
      expect(p.isStatic, isFalse);
      expect(p.billNumber, 'INV42');
      expect(p.accounts, isNotEmpty);
      expect(QrContent.parse(payload).type, QrType.payment);
    });

    test('tampered amount fails the check', () {
      final bad = payload.replaceFirst('3.500', '9.500');
      final p = EmvPayment.parse(bad);
      expect(p == null || !p.crcValid, isTrue);
    });

    test('ordinary text is not a payment', () {
      expect(EmvPayment.parse('hello'), isNull);
    });
  });

  group('Invoice', () {
    test('reads a TLV invoice code', () {
      final raw = buildZatcaQr(
          seller: 'متجر رمز',
          taxNumber: '300000000000003',
          timestamp: '2026-12-15T10:30:00Z',
          total: '115.00',
          tax: '15.00');
      final inv = InvoiceQr.parse(raw)!;
      expect(inv.seller, 'متجر رمز');
      expect(inv.taxNumber, '300000000000003');
      expect(inv.total, '115.00');
      expect(inv.tax, '15.00');
      expect(QrContent.parse(raw).type, QrType.invoice);
    });

    test('plain links are not invoices', () {
      expect(InvoiceQr.parse('https://example.com'), isNull);
      expect(InvoiceQr.parse('aGVsbG8gd29ybGQ='), isNull);
    });
  });

  group('Secret message', () {
    test('round trip, wrong password and tampering', () async {
      final raw = await SecretMessage.encrypt('سر صغير', 'pass1234');
      expect(raw.startsWith(SecretMessage.prefix), isTrue);
      expect(raw.contains('سر'), isFalse);
      expect(await SecretMessage.decrypt(raw, 'pass1234'), 'سر صغير');
      await expectLater(SecretMessage.decrypt(raw, 'wrong'),
          throwsA(isA<SecretMessageException>()));
      final last = raw[raw.length - 3];
      final tampered = raw.substring(0, raw.length - 3) +
          (last == 'A' ? 'B' : 'A') +
          raw.substring(raw.length - 2);
      await expectLater(SecretMessage.decrypt(tampered, 'pass1234'),
          throwsA(isA<SecretMessageException>()));
      expect(QrContent.parse(raw).type, QrType.secret);
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  group('Fraud shield', () {
    LinkRisk level(String u) => checkLink(u)!.level;

    test('official sites are fine', () {
      expect(level('https://arabbank.jo'), LinkRisk.safe);
      expect(checkLink('https://www.arabbank.jo/login')!.official, isNotNull);
      expect(level('https://portal.jordan.gov.jo'), LinkRisk.safe);
    });

    test('common sites raise no alarm', () {
      for (final u in [
        'https://google.com',
        'https://www.youtube.com/watch?v=1',
        'https://instagram.com/ramz',
        'https://wa.me/962790000000',
        'https://example.com',
      ]) {
        expect(level(u), LinkRisk.safe, reason: u);
      }
    });

    test('look-alikes are dangerous', () {
      for (final u in [
        'https://arabbank-login.com',
        'https://arabbank.secure-xyz.com',
        'https://arabbamk.jo',
        'https://gov-jo.com/pay',
        'https://xn--rabbank-6ve.com',
      ]) {
        expect(level(u), LinkRisk.danger, reason: u);
      }
      expect(checkLink('https://arabbank-login.com')!.imitates, isNotNull);
    });

    test('app downloads are dangerous', () {
      expect(level('https://files.example.com/update.apk'), LinkRisk.danger);
      expect(level('https://x.example.com/app.apk?v=2'), LinkRisk.danger);
    });
  });
}
