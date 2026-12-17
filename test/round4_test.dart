import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ramz_qr/data/brand_kit.dart';
import 'package:ramz_qr/data/loyalty_store.dart';
import 'package:ramz_qr/data/price_labels.dart';
import 'package:ramz_qr/data/pro.dart';
import 'package:ramz_qr/data/settings.dart';
import 'package:ramz_qr/data/sheet_import.dart';
import 'package:ramz_qr/native/nfc_writer.dart';
import 'package:ramz_qr/screens/loyalty_screen.dart';
import 'package:ramz_qr/screens/price_labels_screen.dart';
import 'package:ramz_qr/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

Future<void> _teardown(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 3));
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() {
    Pro.instance.debugOverride = false;
    SharedPreferences.setMockInitialValues({});
    AppSettings.instance.resetForTest();
    BrandKit.instance.resetForTest();
    LoyaltyStore.instance.resetForTest();
    PriceLabelStore.instance.resetForTest();
  });

  group('EAN-13', () {
    test('check digit matches known barcodes', () {
      expect(ean13CheckDigit('400638133393'), 1); // 4006381333931
      expect(ean13CheckDigit('590123412345'), 7); // 5901234123457
      expect(ean13CheckDigit('625123456789'), 8);
    });

    test('12 digits get completed, 13 digits get checked', () {
      final a = checkEan13('400638133393');
      expect(a.check, EanCheck.completed);
      expect(a.code, '4006381333931');
      expect(checkEan13('4006381333931').check, EanCheck.ok);
      final bad = checkEan13('4006381333932');
      expect(bad.check, EanCheck.badCheck);
      expect(bad.expected, 1);
      expect(checkEan13('12345').check, EanCheck.wrongLength);
      expect(checkEan13('ABC123').check, EanCheck.notDigits);
      // أرقام عربية وفراغات.
      expect(checkEan13('٤٠٠٦٣٨١ ٣٣٣٩٣١').code, '4006381333931');
    });

    test('shop numbers start with 200 and are valid', () {
      for (final n in [1, 42, 999999999]) {
        final c = internalEan13(n);
        expect(c.length, 13);
        expect(c.startsWith('200'), isTrue);
        expect(checkEan13(c).check, EanCheck.ok);
      }
      final s = PriceLabelStore.instance;
      final a = s.nextInternalCode(), b = s.nextInternalCode();
      expect(a, isNot(b));
    });

    test('code128 and prices', () {
      expect(code128Ok('SKU-1042'), isTrue);
      expect(code128Ok('حليب'), isFalse);
      expect(code128Ok(''), isFalse);
      expect(cleanPrice('١٫٥٠'), '1.50');
      expect(cleanPrice('2,75 JD'), '2.75');
      expect(cleanPrice('.5'), '0.5');
      expect(cleanPrice('1.2.3'), '1.23');
    });

    test('sheet slots stay on the A4 page', () {
      for (final s in LabelSheet.values) {
        final last = slotOf(s, s.perPage - 1);
        expect(last.x + s.w, lessThanOrEqualTo(210));
        expect(last.y + s.h, lessThanOrEqualTo(297));
        expect(slotOf(s, 0).x, greaterThanOrEqualTo(0));
      }
    });

    test('PDF has one page per sheet of labels', () async {
      final products = [
        PriceProduct(name: 'حليب', price: '1.25', code: '4006381333931', copies: 30),
        PriceProduct(
            name: 'Bread', price: '0.5', code: 'SKU-1', type: LabelCode.code128),
        PriceProduct(name: 'غلط', code: '123'), // بيتجاهلها
      ];
      final pdf = await buildPriceLabelsPdf(products,
          sheet: LabelSheet.l24, currency: 'JOD', skip: 2);
      expect(pdf.length, greaterThan(1000));
      final text = String.fromCharCodes(pdf);
      // 2 + 31 ملصق = 33 → ورقتين.
      expect(RegExp(r'/Type\s*/Page[^s]').allMatches(text).length, 2);
    });
  });

  group('Loyalty', () {
    final t0 = DateTime(2026, 12, 17, 10);

    Future<LoyaltyStore> setup() async {
      final s = LoyaltyStore.instance;
      await s.saveProgram(shopName: 'مقهى رَمز', goal: 3, reward: 'قهوة');
      return s;
    }

    test('card data round-trips', () async {
      final s = await setup();
      final c = (await s.addCustomer('سارة', pro: true))!;
      final data = loyaltyCardData(s.program!, c);
      expect(parseLoyaltyCard(data), (s.program!.shopId, c.id));
      expect(parseLoyaltyCard('https://example.com'), isNull);
      expect(parseLoyaltyCard('RAMZLOYAL:1:abc'), isNull);
    });

    test('stamps, repeat guard, reward and new card', () async {
      final s = await setup();
      final c = (await s.addCustomer('سارة', pro: true))!;
      final data = loyaltyCardData(s.program!, c);

      var r = await s.stampFromScan(data, now: t0);
      expect(r.outcome, StampOutcome.stamped);
      expect(c.stamps, 1);

      r = await s.stampFromScan(data, now: t0.add(const Duration(seconds: 10)));
      expect(r.outcome, StampOutcome.tooSoon);
      expect(c.stamps, 1);

      r = await s.stampFromScan(data, now: t0.add(const Duration(minutes: 5)));
      expect(r.outcome, StampOutcome.stamped);
      expect(s.canUndo(c), isTrue);
      await s.undo(c);
      expect(c.stamps, 1);
      expect(s.canUndo(c), isFalse);

      await s.stamp(c, force: true);
      r = await s.stamp(c, force: true);
      expect(r.outcome, StampOutcome.completed);
      expect(c.stamps, 3);
      expect(s.readyCount, 1);

      r = await s.stamp(c, force: true);
      expect(r.outcome, StampOutcome.rewardWaiting);
      expect(c.stamps, 3);

      await s.redeem(c);
      expect(c.stamps, 0);
      expect(c.rewards, 1);
      expect(c.total, 3);
    });

    test('other shops and unknown cards', () async {
      final s = await setup();
      expect((await s.stampFromScan('hello')).outcome, StampOutcome.notCard);
      expect((await s.stampFromScan('RAMZLOYAL:1:zzzz:abcd')).outcome,
          StampOutcome.otherShop);
      expect((await s.stampFromScan('RAMZLOYAL:1:${s.program!.shopId}:nobody'))
              .outcome,
          StampOutcome.unknown);
    });

    test('free covers a few customers, Pro has no limit', () async {
      final s = await setup();
      for (var i = 0; i < kFreeLoyaltyCustomers; i++) {
        expect(await s.addCustomer('زبون $i', pro: false), isNotNull);
      }
      expect(await s.addCustomer('واحد زيادة', pro: false), isNull);
      expect(await s.addCustomer('واحد زيادة', pro: true), isNotNull);
    });

    test('saved and loaded again', () async {
      final s = await setup();
      final c = (await s.addCustomer('ليث', phone: '0790000000', pro: true))!;
      await s.stamp(c, force: true);
      s.loaded = false;
      s.customers.clear();
      s.program = null;
      await s.ensureLoaded();
      expect(s.program!.shopName, 'مقهى رَمز');
      expect(s.program!.goal, 3);
      expect(s.customers.single.name, 'ليث');
      expect(s.customers.single.stamps, 1);
    });

    test('export reads back', () async {
      final s = await setup();
      final c = (await s.addCustomer('سارة', pro: true))!;
      await s.stamp(c, force: true);
      final t = importSheet(loyaltyXlsx(s), 'loyalty.xlsx');
      expect(t.rows.length, 2);
      expect(t.rows[1][0], 'سارة');
      expect(t.rows[1][2], '1');
      expect(t.rows[1][3], '3');
    });
  });

  group('NFC payload', () {
    test('links, bare domains and text', () {
      expect(NfcPayload.from('https://ramz.app/menu').isLink, isTrue);
      final bare = NfcPayload.from('example.com/menu');
      expect(bare.uri, 'https://example.com/menu');
      expect(NfcPayload.from('tel:+962790000000').isLink, isTrue);
      expect(NfcPayload.from('مرحبا يا جماعة').isLink, isFalse);
    });

    test('sticker size follows the message size', () {
      expect(nfcStickerFor(NfcPayload.from('https://ramz.app').bytes), 'NTAG213');
      expect(nfcStickerFor(300), 'NTAG215');
      expect(nfcStickerFor(800), 'NTAG216');
      expect(nfcStickerFor(2000), '');
    });
  });

  testWidgets('loyalty: set up the shop, then the main page shows',
      (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(const LoyaltyScreen()));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('بطاقة الولاء'), findsWidgets);
    await t.enterText(find.byType(TextField).first, 'مخبز الحارة');
    await t.pump();
    await t.tap(find.text('احفظ'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('مخبز الحارة'), findsWidgets);
    expect(find.text('اختم لزبون'), findsWidgets);
    expect(find.text('زبون جديد'), findsWidgets);
    await _teardown(t);
  });

  testWidgets('price labels: free users see the sheet with the Pro mark',
      (t) async {
    final s = PriceLabelStore.instance;
    await s.upsert(PriceProduct(
        name: 'حليب', price: '1.25', code: '4006381333931', copies: 3));
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(const PriceLabelsScreen()));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('ملصقات الأسعار'), findsOneWidget);
    expect(find.text('حليب'), findsOneWidget);
    expect(find.byType(LabelSheetPreview), findsOneWidget);
    expect(find.textContaining('من برو'), findsWidgets);
    await _teardown(t);
  });
}
