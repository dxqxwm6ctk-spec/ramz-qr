import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n.dart';
import '../theme.dart';
import 'sheet_import.dart';
import 'xlsx_writer.dart';

/// بادئة تذاكر الحضور داخل الرمز.
const kTicketPrefix = 'RAMZ-TICKET';

/// أقصى عدد ضيوف بالفعالية الواحدة.
const kMaxGuests = 1000;

final _rand = Random.secure();

/// معرّف قصير عشوائي (بدون حروف بتتلخبط مثل 0/O و 1/I).
String shortId([int length = 6]) {
  const abc = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  return String.fromCharCodes(
      List.generate(length, (_) => abc.codeUnitAt(_rand.nextInt(abc.length))));
}

/// ضيف واحد وتذكرته.
@immutable
class Guest {
  final String ticketId;
  final String name;
  final String phone;

  /// وقت الدخول (null = لسا ما دخل).
  final DateTime? checkedInAt;

  /// true إذا انسجّل يدويًا مش بالمسح.
  final bool manual;

  const Guest({
    required this.ticketId,
    required this.name,
    this.phone = '',
    this.checkedInAt,
    this.manual = false,
  });

  bool get attended => checkedInAt != null;

  Guest copyWith({
    String? name,
    String? phone,
    DateTime? Function()? checkedInAt,
    bool? manual,
  }) =>
      Guest(
        ticketId: ticketId,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        checkedInAt: checkedInAt != null ? checkedInAt() : this.checkedInAt,
        manual: manual ?? this.manual,
      );

  Map<String, dynamic> toJson() => {
        't': ticketId,
        'n': name,
        if (phone.isNotEmpty) 'p': phone,
        if (checkedInAt != null) 'in': checkedInAt!.toIso8601String(),
        if (manual) 'm': true,
      };

  factory Guest.fromJson(Map<String, dynamic> j) => Guest(
        ticketId: j['t'] as String,
        name: (j['n'] as String?) ?? '',
        phone: (j['p'] as String?) ?? '',
        checkedInAt: DateTime.tryParse((j['in'] as String?) ?? ''),
        manual: j['m'] == true,
      );
}

/// فعالية فيها قائمة ضيوف.
@immutable
class AttendanceEvent {
  final String id;
  final String name;
  final DateTime date;
  final DateTime createdAt;
  final List<Guest> guests;

  const AttendanceEvent({
    required this.id,
    required this.name,
    required this.date,
    required this.createdAt,
    this.guests = const [],
  });

  int get attendedCount => guests.where((g) => g.attended).length;

  Guest? guest(String ticketId) {
    for (final g in guests) {
      if (g.ticketId == ticketId) return g;
    }
    return null;
  }

  /// نص الرمز اللي بينطبع على تذكرة [g].
  String ticketData(Guest g) => encodeTicket(id, g.ticketId, g.name);

  AttendanceEvent copyWith({
    String? name,
    DateTime? date,
    List<Guest>? guests,
  }) =>
      AttendanceEvent(
        id: id,
        name: name ?? this.name,
        date: date ?? this.date,
        createdAt: createdAt,
        guests: guests ?? this.guests,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'date': date.toIso8601String(),
        'created': createdAt.toIso8601String(),
        'guests': [for (final g in guests) g.toJson()],
      };

  factory AttendanceEvent.fromJson(Map<String, dynamic> j) => AttendanceEvent(
        id: j['id'] as String,
        name: (j['name'] as String?) ?? '',
        date: DateTime.tryParse((j['date'] as String?) ?? '') ?? DateTime.now(),
        createdAt:
            DateTime.tryParse((j['created'] as String?) ?? '') ?? DateTime.now(),
        guests: [
          for (final g in (j['guests'] as List?) ?? const [])
            if (g is Map) Guest.fromJson(Map<String, dynamic>.from(g)),
        ],
      );
}

// ───────────────────────── التذكرة ─────────────────────────

/// محتوى التذكرة بعد القراءة.
@immutable
class TicketData {
  final String eventId;
  final String ticketId;
  final String name;
  const TicketData(this.eventId, this.ticketId, this.name);
}

/// `RAMZ-TICKET|<eventId>|<ticketId>|<name>`
/// (العلامة | بالاسم بتصير / حتى ما تخرب التقسيم.)
String encodeTicket(String eventId, String ticketId, String name) =>
    '$kTicketPrefix|$eventId|$ticketId|${name.replaceAll('|', '/').replaceAll('\n', ' ').trim()}';

/// يرجّع null إذا النص مش تذكرة من رَمز.
TicketData? parseTicket(String raw) {
  final s = raw.trim();
  if (!s.startsWith('$kTicketPrefix|')) return null;
  final parts = s.split('|');
  if (parts.length < 3) return null;
  final eventId = parts[1].trim();
  final ticketId = parts[2].trim();
  if (eventId.isEmpty || ticketId.isEmpty) return null;
  final name = parts.length > 3 ? parts.sublist(3).join('|').trim() : '';
  return TicketData(eventId, ticketId, name);
}

// ───────────────────────── تسجيل الدخول ─────────────────────────

enum CheckInStatus {
  /// أهلًا! أول مرة.
  welcome,

  /// دخل قبل.
  already,

  /// تذكرة من فعالية ثانية.
  otherEvent,

  /// نفس الفعالية بس التذكرة مش بالقائمة (انحذفت مثلًا).
  unknown,

  /// الرمز مش تذكرة أصلًا.
  notTicket,
}

@immutable
class CheckInResult {
  final CheckInStatus status;
  final Guest? guest;

  /// وقت الدخول الأول (لحالة already).
  final DateTime? since;

  /// الاسم المكتوب على التذكرة (حتى لو مش من هالفعالية).
  final String ticketName;

  const CheckInResult(this.status,
      {this.guest, this.since, this.ticketName = ''});

  bool get ok => status == CheckInStatus.welcome;
}

/// منطق المسح بدون تخزين: يرجّع النتيجة والفعالية بعد التعديل.
(CheckInResult, AttendanceEvent) applyCheckIn(
    AttendanceEvent e, String raw, DateTime now) {
  final t = parseTicket(raw);
  if (t == null) return (CheckInResult(CheckInStatus.notTicket), e);
  if (t.eventId != e.id) {
    return (CheckInResult(CheckInStatus.otherEvent, ticketName: t.name), e);
  }
  final g = e.guest(t.ticketId);
  if (g == null) {
    return (CheckInResult(CheckInStatus.unknown, ticketName: t.name), e);
  }
  if (g.attended) {
    return (
      CheckInResult(CheckInStatus.already,
          guest: g, since: g.checkedInAt, ticketName: t.name),
      e
    );
  }
  final updated = g.copyWith(checkedInAt: () => now, manual: false);
  return (
    CheckInResult(CheckInStatus.welcome, guest: updated, ticketName: t.name),
    e.copyWith(guests: [
      for (final x in e.guests) x.ticketId == g.ticketId ? updated : x
    ]),
  );
}

/// يحوّل جدول مستورد لضيوف: [nameCol] إجباري و [phoneCol] اختياري (-1).
List<Guest> guestsFromTable(
  SheetTable table, {
  required bool header,
  required int nameCol,
  int phoneCol = -1,
  Set<String> usedIds = const {},
}) {
  final used = {...usedIds};
  final out = <Guest>[];
  for (final r in table.dataRows(header: header)) {
    final name = SheetTable.cell(r, nameCol).trim();
    if (name.isEmpty) continue;
    out.add(Guest(
      ticketId: _uniqueId(used),
      name: name,
      phone: phoneCol >= 0 ? SheetTable.cell(r, phoneCol).trim() : '',
    ));
  }
  return out;
}

/// ضيوف من أسماء مكتوبة (سطر لكل اسم، وبعد الفاصلة رقم الهاتف إذا في).
List<Guest> guestsFromLines(String text, {Set<String> usedIds = const {}}) {
  final used = {...usedIds};
  final out = <Guest>[];
  for (final line in text.split(RegExp(r'[\r\n]+'))) {
    final l = line.trim();
    if (l.isEmpty) continue;
    // الرقم ممكن يكون بأرقام إنجليزية أو عربية (٠٧٩…).
    final m =
        RegExp(r'^(.*?)[,،;\t]\s*([+\d٠-٩][\d٠-٩\s\-]{5,})$').firstMatch(l);
    out.add(Guest(
      ticketId: _uniqueId(used),
      name: (m?.group(1) ?? l).trim(),
      phone: (m?.group(2) ?? '').trim(),
    ));
  }
  return out;
}

String _uniqueId(Set<String> used) {
  var id = shortId();
  while (!used.add(id)) {
    id = shortId();
  }
  return id;
}

/// تذاكر مرقّمة بدون أسماء (للحفلات والدخول العام): «تذكرة ١»، «تذكرة ٢»…
List<Guest> numberedGuests(int count,
    {String label = '', int start = 1, Set<String> usedIds = const {}}) {
  final used = {...usedIds};
  final width = '${start + count - 1}'.length.clamp(3, 6);
  final l = label.trim().isEmpty ? tr('تذكرة', 'Ticket') : label.trim();
  return [
    for (var i = 0; i < count; i++)
      Guest(
        ticketId: _uniqueId(used),
        name: '$l ${arDigits('${start + i}'.padLeft(width, '0'))}',
      ),
  ];
}

/// صفوف ملف الحضور (الاسم، الهاتف، التذكرة، حضر؟، الوقت، الطريقة).
List<List<Object?>> attendanceRows(AttendanceEvent e) {
  String two(int n) => n.toString().padLeft(2, '0');
  String stamp(DateTime d) =>
      '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  final came = e.guests.where((g) => g.attended).length;
  return [
    [
      tr('الاسم', 'Name'),
      tr('الهاتف', 'Phone'),
      tr('التذكرة', 'Ticket'),
      tr('حضر', 'Attended'),
      tr('وقت الدخول', 'Check-in time'),
      tr('طريقة التسجيل', 'Method'),
    ],
    for (final g in e.guests)
      [
        g.name,
        g.phone,
        g.ticketId,
        g.attended ? tr('نعم', 'Yes') : tr('لا', 'No'),
        g.checkedInAt == null ? '' : stamp(g.checkedInAt!),
        g.checkedInAt == null
            ? ''
            : g.manual
                ? tr('يدوي', 'Manual')
                : tr('مسح', 'Scan'),
      ],
    [],
    [tr('حضر', 'Attended'), came, tr('من', 'of'), e.guests.length],
  ];
}

/// ملف CSV للحضور.
String attendanceCsv(AttendanceEvent e) => buildCsv([
      for (final r in attendanceRows(e)) [for (final c in r) c == null ? '' : '$c']
    ]);

/// ملف إكسل للحضور.
Uint8List attendanceXlsx(AttendanceEvent e) => buildXlsx(attendanceRows(e),
    sheetName: e.name.isEmpty ? tr('الحضور', 'Attendance') : e.name,
    rtl: !isEn,
    widths: const [24, 16, 12, 8, 18, 10]);

// ───────────────────────── التخزين ─────────────────────────

/// الفعاليات محفوظة على الجهاز (shared_preferences كـ JSON).
class AttendanceStore extends ChangeNotifier {
  AttendanceStore._();
  static final instance = AttendanceStore._();

  static const _key = 'ramz_events_v1';
  SharedPreferences? _prefs;
  final List<AttendanceEvent> _events = [];
  bool _loaded = false;

  /// الأحدث أولًا.
  List<AttendanceEvent> get events => List.unmodifiable(_events);
  bool get loaded => _loaded;

  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    _events.clear();
    final raw = _prefs!.getString(_key);
    if (raw != null) {
      try {
        _events.addAll((jsonDecode(raw) as List)
            .whereType<Map>()
            .map((m) => AttendanceEvent.fromJson(Map<String, dynamic>.from(m))));
      } catch (_) {
        // بيانات تالفة: نبدأ من جديد.
      }
    }
    _events.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _loaded = true;
    notifyListeners();
  }

  Future<void> ensureLoaded() async {
    if (!_loaded) await load();
  }

  @visibleForTesting
  void resetForTest() {
    _events.clear();
    _prefs = null;
    _loaded = false;
  }

  Future<void> _save() async {
    notifyListeners();
    await _prefs?.setString(
        _key, jsonEncode([for (final e in _events) e.toJson()]));
  }

  AttendanceEvent? byId(String id) {
    for (final e in _events) {
      if (e.id == id) return e;
    }
    return null;
  }

  Future<AttendanceEvent> create(String name, DateTime date) async {
    final used = {for (final e in _events) e.id};
    final e = AttendanceEvent(
      id: _uniqueId(used),
      name: name.trim(),
      date: DateTime(date.year, date.month, date.day),
      createdAt: DateTime.now(),
    );
    _events.insert(0, e);
    await _save();
    return e;
  }

  Future<void> update(AttendanceEvent e) async {
    final i = _events.indexWhere((x) => x.id == e.id);
    if (i < 0) return;
    _events[i] = e;
    await _save();
  }

  Future<void> delete(String id) async {
    _events.removeWhere((e) => e.id == id);
    await _save();
  }

  /// يضيف ضيوف (ويرجّع كم انضاف فعليًا بسبب الحد الأقصى).
  Future<int> addGuests(String eventId, List<Guest> guests) async {
    final e = byId(eventId);
    if (e == null) return 0;
    final room = kMaxGuests - e.guests.length;
    if (room <= 0) return 0;
    final used = {for (final g in e.guests) g.ticketId};
    final fresh = <Guest>[];
    for (final g in guests.take(room)) {
      if (used.add(g.ticketId)) {
        fresh.add(g);
      } else {
        fresh.add(
            Guest(ticketId: _uniqueId(used), name: g.name, phone: g.phone));
      }
    }
    await update(e.copyWith(guests: [...e.guests, ...fresh]));
    return fresh.length;
  }

  Future<void> removeGuest(String eventId, String ticketId) async {
    final e = byId(eventId);
    if (e == null) return;
    await update(e.copyWith(
        guests: [for (final g in e.guests) if (g.ticketId != ticketId) g]));
  }

  Future<void> updateGuest(String eventId, Guest guest) async {
    final e = byId(eventId);
    if (e == null) return;
    await update(e.copyWith(guests: [
      for (final g in e.guests) g.ticketId == guest.ticketId ? guest : g
    ]));
  }

  /// تسجيل يدوي (أو إلغاؤه).
  Future<void> setAttended(String eventId, String ticketId, bool on) async {
    final e = byId(eventId);
    final g = e?.guest(ticketId);
    if (e == null || g == null || g.attended == on) return;
    await updateGuest(
        eventId,
        g.copyWith(
            checkedInAt: () => on ? DateTime.now() : null, manual: on));
  }

  /// مسح تذكرة لفعالية [eventId].
  Future<CheckInResult> checkIn(String eventId, String raw,
      {DateTime? now}) async {
    final e = byId(eventId);
    if (e == null) return CheckInResult(CheckInStatus.unknown);
    final (result, updated) = applyCheckIn(e, raw, now ?? DateTime.now());
    if (!identical(updated, e)) await update(updated);
    return result;
  }
}
