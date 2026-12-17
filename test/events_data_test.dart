import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramz_qr/data/attendance_store.dart';
import 'package:ramz_qr/data/card_image.dart';
import 'package:ramz_qr/data/settings.dart';
import 'package:ramz_qr/data/sheet_import.dart';
import 'package:ramz_qr/data/sheet_pdf.dart';
import 'package:ramz_qr/data/treasure_hunt.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List _xlsx(List<List<String>> rows) {
  final a = Archive();
  void add(String name, String text) =>
      a.add(ArchiveFile.bytes(name, utf8.encode(text)));
  final strings = <String>[];
  final sheet = StringBuffer(
      '<?xml version="1.0" encoding="UTF-8"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>');
  for (var r = 0; r < rows.length; r++) {
    sheet.write('<row r="${r + 1}">');
    for (var c = 0; c < rows[r].length; c++) {
      final ref = '${String.fromCharCode(65 + c)}${r + 1}';
      final v = rows[r][c];
      if (RegExp(r'^\d+$').hasMatch(v)) {
        sheet.write('<c r="$ref"><v>$v</v></c>');
      } else {
        strings.add(v);
        sheet.write('<c r="$ref" t="s"><v>${strings.length - 1}</v></c>');
      }
    }
    sheet.write('</row>');
  }
  sheet.write('</sheetData></worksheet>');
  add('xl/sharedStrings.xml',
      '<?xml version="1.0" encoding="UTF-8"?><sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '${strings.map((s) => '<si><t>${const HtmlEscape().convert(s)}</t></si>').join()}</sst>');
  add('xl/worksheets/sheet1.xml', sheet.toString());
  return ZipEncoder().encodeBytes(a);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSettings.instance.resetForTest();
    AttendanceStore.instance.resetForTest();
    HuntStore.instance.resetForTest();
  });

  group('استيراد الجداول', () {
    test('CSV فيه BOM وفاصلة منقوطة وتنصيص وعربي بدون سطر أخير', () {
      final bytes = Uint8List.fromList([
        0xEF, 0xBB, 0xBF,
        ...utf8.encode('الاسم;ملاحظة\r\n"علي; أبو محمد";"قال ""أهلًا"""\r\n'
            'سارة;'),
      ]);
      final t = importSheet(bytes, 'list.CSV');
      expect(t.rows.length, 3);
      expect(t.rows[0], ['الاسم', 'ملاحظة']);
      expect(t.rows[1], ['علي; أبو محمد', 'قال "أهلًا"']);
      expect(t.rows[2], ['سارة', '']);
      expect(t.looksLikeHeader, isTrue);
      expect(t.guessColumn(['name', 'الاسم'], header: true), 0);
    });

    test('فاصلة داخل التنصيص بأول سطر ما بتلخبط تخمين الفاصل', () {
      final t = parseCsv('"a, b, c";x\n1;2');
      expect(t.rows.first, ['a, b, c', 'x']);
    });

    test('ملف xlsx صغير', () {
      final bytes = _xlsx([
        ['الاسم', 'الرقم'],
        ['أحمد & أخوه', '42'],
        ['ليلى', '7'],
      ]);
      final t = importSheet(bytes, 'guests.xlsx');
      expect(t.rows[1], ['أحمد & أخوه', '42']);
      expect(t.dataRows(header: true).length, 2);
    });

    test('ملف بامتداد غريب بس محتواه zip بيتقرأ كإكسل', () {
      final t = importSheet(
          _xlsx([
            ['x'],
            ['y']
          ]),
          'download');
      expect(t.rows.length, 2);
    });
  });

  group('تذاكر الحضور', () {
    final event = AttendanceEvent(
      id: 'EV1234',
      name: 'حفلة التخرج',
      date: DateTime(2026, 12, 20),
      createdAt: DateTime(2026, 12, 1),
      guests: const [
        Guest(ticketId: 'AAA111', name: 'سارة | أحمد'),
        Guest(ticketId: 'BBB222', name: 'Omar'),
      ],
    );

    test('ترميز وقراءة التذكرة', () {
      final raw = event.ticketData(event.guests.first);
      expect(raw, 'RAMZ-TICKET|EV1234|AAA111|سارة / أحمد');
      final t = parseTicket('  $raw\n')!;
      expect(t.eventId, 'EV1234');
      expect(t.ticketId, 'AAA111');
      expect(t.name, 'سارة / أحمد');
      expect(parseTicket('RAMZ-TICKET|EV1234|'), isNull);
      expect(parseTicket('https://example.com'), isNull);
      expect(parseTicket('RAMZ-TICKET|E|T')!.name, '');
    });

    test('أول مرة، تكرار، تذكرة غريبة، فعالية ثانية', () {
      final t0 = DateTime(2026, 12, 20, 18, 5);
      final (r1, e1) = applyCheckIn(event, event.ticketData(event.guests[1]), t0);
      expect(r1.status, CheckInStatus.welcome);
      expect(r1.guest!.name, 'Omar');
      expect(e1.attendedCount, 1);
      expect(e1.guest('BBB222')!.checkedInAt, t0);

      final (r2, e2) = applyCheckIn(e1, e1.ticketData(e1.guests[1]),
          t0.add(const Duration(minutes: 30)));
      expect(r2.status, CheckInStatus.already);
      expect(r2.since, t0);
      expect(identical(e2, e1), isTrue);

      final (r3, _) =
          applyCheckIn(e1, encodeTicket('EV1234', 'ZZZ999', 'مين'), t0);
      expect(r3.status, CheckInStatus.unknown);
      expect(r3.ticketName, 'مين');

      final (r4, _) =
          applyCheckIn(e1, encodeTicket('OTHER1', 'AAA111', 'سارة'), t0);
      expect(r4.status, CheckInStatus.otherEvent);

      final (r5, _) = applyCheckIn(e1, 'hello', t0);
      expect(r5.status, CheckInStatus.notTicket);
    });

    test('ضيوف من أسطر وجدول وملف CSV للحضور', () {
      final g = guestsFromLines('أحمد علي، 0791234567\n\n  ليلى  \nسامي,+962 79 111 2222\nمنى، ٠٧٩١٢٣٤٥٦٧');
      expect(g.map((x) => x.name), ['أحمد علي', 'ليلى', 'سامي', 'منى']);
      expect(g[0].phone, '0791234567');
      expect(g[2].phone, '+962 79 111 2222');
      expect(g[3].phone, '٠٧٩١٢٣٤٥٦٧');
      expect(g.map((x) => x.ticketId).toSet().length, 4);

      final t = parseCsv('الاسم,الهاتف\nأحمد,079\n,000\nليلى,');
      final g2 = guestsFromTable(t, header: true, nameCol: 0, phoneCol: 1);
      expect(g2.map((x) => x.name), ['أحمد', 'ليلى']);
      expect(g2.first.phone, '079');

      final csv = attendanceCsv(event.copyWith(guests: [
        event.guests.first
            .copyWith(checkedInAt: () => DateTime(2026, 12, 20, 9, 7)),
        event.guests.last,
      ]));
      final back = parseCsv(csv);
      expect(back.rows.first.first, 'الاسم');
      expect(back.rows[1], ['سارة | أحمد', '', 'AAA111', 'نعم', '2026-12-20 09:07', 'مسح']);
      expect(back.rows[2][3], 'لا');
    });

    test('المخزن: إنشاء، ضيوف، مسح، حفظ وتحميل', () async {
      final s = AttendanceStore.instance;
      await s.ensureLoaded();
      expect(s.events, isEmpty);
      final e = await s.create('  عرس سامي ', DateTime(2027, 1, 2, 18, 30));
      expect(e.name, 'عرس سامي');
      expect(e.date, DateTime(2027, 1, 2));
      expect(await s.addGuests(e.id, guestsFromLines('أحمد\nليلى')), 2);
      final ev = s.byId(e.id)!;
      final r = await s.checkIn(e.id, ev.ticketData(ev.guests.first));
      expect(r.status, CheckInStatus.welcome);
      await s.setAttended(e.id, ev.guests.last.ticketId, true);
      expect(s.byId(e.id)!.attendedCount, 2);
      expect(s.byId(e.id)!.guests.last.manual, isTrue);
      await s.setAttended(e.id, ev.guests.last.ticketId, false);

      s.resetForTest();
      await s.load();
      final again = s.byId(e.id)!;
      expect(again.guests.length, 2);
      expect(again.attendedCount, 1);
      final r2 = await s.checkIn(e.id, again.ticketData(again.guests.first));
      expect(r2.status, CheckInStatus.already);

      await s.removeGuest(e.id, again.guests.first.ticketId);
      expect(s.byId(e.id)!.guests.length, 1);
      await s.delete(e.id);
      expect(s.events, isEmpty);
    });

    test('الحد الأقصى للضيوف', () async {
      final s = AttendanceStore.instance;
      await s.ensureLoaded();
      final e = await s.create('كبير', DateTime(2027));
      final many = guestsFromLines(List.generate(kMaxGuests + 5, (i) => 'ضيف $i').join('\n'));
      expect(await s.addGuests(e.id, many), kMaxGuests);
      expect(await s.addGuests(e.id, guestsFromLines('واحد كمان')), 0);
    });
  });

  group('لعبة الكنز', () {
    final hunt = TreasureHunt(
      id: 'HUNT01',
      title: 'كنز البيت',
      createdAt: DateTime(2026),
      stations: const [
        HuntStation(riddle: 'أنا بارد من جوّا', hint: 'بالمطبخ'),
        HuntStation(riddle: 'سطر أول\nسطر ثاني'),
        HuntStation(riddle: '🎉 لقيت الكنز!'),
      ],
    );

    test('ترميز وقراءة المحطة مع التلميح', () {
      final c1 = parseHuntCode(hunt.codeFor(1))!;
      expect(c1.huntId, 'HUNT01');
      expect(c1.n, 1);
      expect(c1.total, 3);
      expect(c1.riddle, 'أنا بارد من جوّا');
      expect(c1.hint, 'بالمطبخ');
      final c2 = parseHuntCode(hunt.codeFor(2))!;
      expect(c2.riddle, 'سطر أول\nسطر ثاني');
      expect(c2.hint, '');
      expect(parseHuntCode('RAMZ-HUNT|X|4|3\nx'), isNull);
      expect(parseHuntCode('RAMZ-HUNT|X|0|3'), isNull);
      expect(parseHuntCode('مرحبا'), isNull);
    });

    test('الترتيب الإجباري: بدري، جديد، مكرر، آخر محطة', () {
      final start = HuntProgress(hunt.id, hunt.total);
      var (r, p) = applyHuntScan(start, hunt.codeFor(2));
      expect(r.status, HuntScanStatus.tooEarly);
      expect(r.need, 1);
      (r, p) = applyHuntScan(p, hunt.codeFor(1));
      expect(r.status, HuntScanStatus.found);
      expect(p!.found, {1});
      expect(p.lastN, 1);
      (r, p) = applyHuntScan(p, hunt.codeFor(1));
      expect(r.status, HuntScanStatus.again);
      (r, p) = applyHuntScan(p, hunt.codeFor(3));
      expect(r.status, HuntScanStatus.tooEarly);
      expect(r.need, 2);
      (r, p) = applyHuntScan(p, hunt.codeFor(2));
      expect(r.status, HuntScanStatus.found);
      (r, p) = applyHuntScan(p, hunt.codeFor(3));
      expect(r.status, HuntScanStatus.finished);
      expect(p!.finished, isTrue);
      expect(p.next, 4);
    });

    test('بدون ترتيب، ولعبة ثانية، ومش رمز كنز', () {
      final start = HuntProgress(hunt.id, hunt.total);
      var (r, p) = applyHuntScan(start, hunt.codeFor(3), strict: false);
      expect(r.status, HuntScanStatus.found);
      (r, p) = applyHuntScan(p, hunt.codeFor(1), strict: false);
      expect(r.status, HuntScanStatus.found);
      (r, p) = applyHuntScan(p, hunt.codeFor(2), strict: false);
      expect(r.status, HuntScanStatus.finished);

      final other = encodeHuntCode('OTHER', 1, 2, 'x');
      final (r2, p2) = applyHuntScan(start, other);
      expect(r2.status, HuntScanStatus.otherHunt);
      expect(identical(p2, start), isTrue);
      final (r3, _) = applyHuntScan(start, 'https://x.com');
      expect(r3.status, HuntScanStatus.notHunt);
    });

    test('القوالب والأفكار', () {
      for (final t in huntTemplates) {
        expect(t.stations.length, t.riddles.length + 1);
        for (final s in t.stations) {
          expect(s.riddle.length, lessThanOrEqualTo(kMaxRiddle));
          expect(s.hint.length, lessThanOrEqualTo(kMaxHint));
        }
      }
      expect(riddleIdeas.length, greaterThan(10));
    });

    test('المخزن: إنشاء وتقدّم وحذف', () async {
      final s = HuntStore.instance;
      await s.ensureLoaded();
      final h = await s.create(
          title: 'كنز', stations: huntTemplates.first.stations);
      await s.update(h.copyWith(strict: false));
      await s.setProgress(HuntProgress(h.id, h.total, {1, 2}, 'لغز', 2));
      s.resetForTest();
      await s.load();
      expect(s.byId(h.id)!.strict, isFalse);
      expect(s.byId(h.id)!.total, 5);
      expect(s.progress(h.id)!.found, {1, 2});
      expect(s.progress(h.id)!.lastRiddle, 'لغز');
      await s.resetProgress(h.id);
      expect(s.progress(h.id), isNull);
      await s.delete(h.id);
      expect(s.hunts, isEmpty);
    });
  });

  testWidgets('PDF التذاكر وبطاقات الكنز وصور PNG', (tester) async {
    final event = AttendanceEvent(
      id: 'EV1234',
      name: 'حفلة التخرج',
      date: DateTime(2026, 12, 20),
      createdAt: DateTime(2026, 12, 1),
      guests: [
        for (var i = 0; i < 9; i++)
          Guest(ticketId: 'T${i}XXXX', name: 'ضيف رقم $i'),
      ],
    );
    final hunt = TreasureHunt(
        id: 'H1',
        title: 'كنز',
        createdAt: DateTime(2026),
        stations: huntTemplates.first.stations);
    await tester.runAsync(() async {
      final kit = PdfTextKit(scale: 1);
      final t = await buildTicketsPdf(event, event.guests, kit: kit);
      expect(String.fromCharCodes(t.take(5)), '%PDF-');
      for (final n in [1, 2, 4]) {
        final c = await buildHuntCardsPdf(hunt, perPage: n, kit: kit);
        expect(String.fromCharCodes(c.take(5)), '%PDF-');
      }
      final png = await renderTicketPng(event, event.guests.first);
      expect(png, isNotNull);
      expect(png!.sublist(1, 4), utf8.encode('PNG'));
      final card = await renderHuntCardPng(hunt, hunt.total);
      expect(card!.sublist(1, 4), utf8.encode('PNG'));
    });
  });
}
