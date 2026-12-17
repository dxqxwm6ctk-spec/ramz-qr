import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n.dart';
import 'attendance_store.dart' show shortId;
import 'pro.dart' show kFreeLoyaltyCustomers;
import 'xlsx_writer.dart';

/// أقصى عدد زباين ببطاقة الولاء.
const kMaxLoyaltyCustomers = 5000;

/// عدد الأختام المسموح للبطاقة.
const kLoyaltyMinGoal = 3;
const kLoyaltyMaxGoal = 20;

/// ما بنختم نفس الزبون مرتين بأقل من هيك (المسح المكرر بالغلط).
const kLoyaltyRepeatGap = Duration(seconds: 45);

/// بداية النص اللي جوّا رمز بطاقة الزبون.
const _cardPrefix = 'RAMZLOYAL:1:';

/// برنامج الولاء تبع المحل.
class LoyaltyProgram {
  LoyaltyProgram({
    String? shopId,
    required this.shopName,
    this.goal = 6,
    this.reward = '',
  }) : shopId = shopId ?? shortId(8);

  /// رقم المحل (بيميّز بطاقات محلك عن بطاقات محل ثاني).
  final String shopId;
  String shopName;

  /// كم ختم للهدية.
  int goal;

  /// شو الهدية (مثلًا: قهوة مجانًا).
  String reward;

  Map<String, dynamic> toJson() =>
      {'id': shopId, 'name': shopName, 'goal': goal, 'reward': reward};

  static LoyaltyProgram fromJson(Map<String, dynamic> j) => LoyaltyProgram(
        shopId: j['id'] as String?,
        shopName: j['name'] as String? ?? '',
        goal: ((j['goal'] as num?)?.toInt() ?? 6)
            .clamp(kLoyaltyMinGoal, kLoyaltyMaxGoal),
        reward: j['reward'] as String? ?? '',
      );
}

/// زبون واحد وأختامه.
class LoyaltyCustomer {
  LoyaltyCustomer({
    String? id,
    required this.name,
    this.phone = '',
    this.stamps = 0,
    this.rewards = 0,
    this.total = 0,
    DateTime? createdAt,
    this.lastAt,
  })  : id = id ?? shortId(8),
        createdAt = createdAt ?? DateTime.now();

  final String id;
  String name;
  String phone;

  /// الأختام بالبطاقة الحالية.
  int stamps;

  /// كم هدية أخذ.
  int rewards;

  /// كل الأختام من أول يوم.
  int total;
  final DateTime createdAt;
  DateTime? lastAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'n': name,
        if (phone.isNotEmpty) 'p': phone,
        's': stamps,
        'r': rewards,
        't': total,
        'c': createdAt.millisecondsSinceEpoch,
        if (lastAt != null) 'l': lastAt!.millisecondsSinceEpoch,
      };

  static LoyaltyCustomer fromJson(Map<String, dynamic> j) => LoyaltyCustomer(
        id: j['id'] as String?,
        name: j['n'] as String? ?? '',
        phone: j['p'] as String? ?? '',
        stamps: (j['s'] as num?)?.toInt() ?? 0,
        rewards: (j['r'] as num?)?.toInt() ?? 0,
        total: (j['t'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
            (j['c'] as num?)?.toInt() ?? 0),
        lastAt: j['l'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch((j['l'] as num).toInt()),
      );
}

/// النص اللي بينحط برمز بطاقة الزبون.
String loyaltyCardData(LoyaltyProgram p, LoyaltyCustomer c) =>
    '$_cardPrefix${p.shopId}:${c.id}';

/// بيقرا رمز بطاقة: (رقم المحل، رقم الزبون) أو null إذا مش بطاقة ولاء.
(String, String)? parseLoyaltyCard(String raw) {
  final s = raw.trim();
  if (!s.startsWith(_cardPrefix)) return null;
  final parts = s.substring(_cardPrefix.length).split(':');
  if (parts.length != 2 || parts[0].isEmpty || parts[1].isEmpty) return null;
  return (parts[0], parts[1]);
}

/// نتيجة مسح بطاقة عند المحل.
enum StampOutcome {
  /// انضاف ختم.
  stamped,

  /// انضاف ختم وكملت البطاقة: الهدية جاهزة.
  completed,

  /// البطاقة كاملة أصلًا: لازم تسلّم الهدية أول.
  rewardWaiting,

  /// انختم قبل ثواني (مسح مكرر).
  tooSoon,

  /// رمز مش بطاقة ولاء.
  notCard,

  /// بطاقة محل ثاني.
  otherShop,

  /// بطاقة محلك بس الزبون مش موجود (انحذف أو من جوال ثاني).
  unknown,
}

class StampResult {
  final StampOutcome outcome;
  final LoyaltyCustomer? customer;
  const StampResult(this.outcome, [this.customer]);
}

/// برنامج الولاء وزباينه، محفوظين على جوال المحل.
class LoyaltyStore extends ChangeNotifier {
  LoyaltyStore._();
  static final instance = LoyaltyStore._();

  static const _key = 'loyalty_v1';

  LoyaltyProgram? program;
  final List<LoyaltyCustomer> customers = [];
  bool loaded = false;

  /// آخر ختم (للتراجع).
  String? _lastStampedId;

  Future<void> ensureLoaded() async {
    if (loaded) return;
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw != null) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        final prog = j['program'];
        program = prog is Map
            ? LoyaltyProgram.fromJson(prog.cast<String, dynamic>())
            : null;
        customers
          ..clear()
          ..addAll([
            for (final c in (j['customers'] as List? ?? const []))
              if (c is Map) LoyaltyCustomer.fromJson(c.cast<String, dynamic>()),
          ]);
      }
    } catch (_) {}
    loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(
        _key,
        jsonEncode({
          'program': program?.toJson(),
          'customers': [for (final c in customers) c.toJson()],
        }));
  }

  Future<void> saveProgram(
      {required String shopName, required int goal, required String reward}) async {
    final g = goal.clamp(kLoyaltyMinGoal, kLoyaltyMaxGoal);
    if (program == null) {
      program = LoyaltyProgram(shopName: shopName.trim(), goal: g, reward: reward.trim());
    } else {
      program!
        ..shopName = shopName.trim()
        ..goal = g
        ..reward = reward.trim();
    }
    await _save();
  }

  LoyaltyCustomer? byId(String id) {
    for (final c in customers) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// هل في مكان لزبون جديد؟ (المجاني لحد [kFreeLoyaltyCustomers]).
  bool canAdd({required bool pro}) =>
      customers.length < (pro ? kMaxLoyaltyCustomers : kFreeLoyaltyCustomers);

  Future<LoyaltyCustomer?> addCustomer(String name,
      {String phone = '', required bool pro, String? id}) async {
    if (!canAdd(pro: pro)) return null;
    final c = LoyaltyCustomer(id: id, name: name.trim(), phone: phone.trim());
    customers.insert(0, c);
    await _save();
    return c;
  }

  Future<void> updateCustomer(LoyaltyCustomer c,
      {required String name, String phone = ''}) async {
    c
      ..name = name.trim()
      ..phone = phone.trim();
    await _save();
  }

  Future<void> deleteCustomer(String id) async {
    customers.removeWhere((c) => c.id == id);
    if (_lastStampedId == id) _lastStampedId = null;
    await _save();
  }

  /// يقرا رمز من الكاميرا ويختم.
  Future<StampResult> stampFromScan(String raw, {DateTime? now}) async {
    final prog = program;
    final card = parseLoyaltyCard(raw);
    if (prog == null || card == null) return const StampResult(StampOutcome.notCard);
    if (card.$1 != prog.shopId) return const StampResult(StampOutcome.otherShop);
    final c = byId(card.$2);
    if (c == null) return const StampResult(StampOutcome.unknown);
    return stamp(c, now: now);
  }

  /// ختم لزبون. [force] بيتجاهل فحص المسح المكرر (من زر الختم اليدوي).
  Future<StampResult> stamp(LoyaltyCustomer c,
      {bool force = false, DateTime? now}) async {
    final prog = program;
    if (prog == null) return StampResult(StampOutcome.notCard, c);
    final t = now ?? DateTime.now();
    if (c.stamps >= prog.goal) return StampResult(StampOutcome.rewardWaiting, c);
    if (!force && c.lastAt != null && t.difference(c.lastAt!) < kLoyaltyRepeatGap) {
      return StampResult(StampOutcome.tooSoon, c);
    }
    c
      ..stamps += 1
      ..total += 1
      ..lastAt = t;
    _lastStampedId = c.id;
    // الأحدث فوق.
    customers
      ..remove(c)
      ..insert(0, c);
    await _save();
    return StampResult(
        c.stamps >= prog.goal ? StampOutcome.completed : StampOutcome.stamped, c);
  }

  /// بنقدر نتراجع عن آخر ختم بس.
  bool canUndo(LoyaltyCustomer c) => _lastStampedId == c.id && c.stamps > 0;

  Future<void> undo(LoyaltyCustomer c) async {
    if (!canUndo(c)) return;
    c
      ..stamps -= 1
      ..total = (c.total - 1).clamp(0, 1 << 30);
    _lastStampedId = null;
    await _save();
  }

  /// سلّمنا الهدية: البطاقة بتبدأ من جديد.
  Future<void> redeem(LoyaltyCustomer c) async {
    final prog = program;
    if (prog == null || c.stamps < prog.goal) return;
    c
      ..stamps = 0
      ..rewards += 1;
    _lastStampedId = null;
    await _save();
  }

  int get rewardsGiven => customers.fold(0, (a, c) => a + c.rewards);
  int get readyCount =>
      program == null ? 0 : customers.where((c) => c.stamps >= program!.goal).length;

  @visibleForTesting
  void resetForTest() {
    program = null;
    customers.clear();
    _lastStampedId = null;
    loaded = true;
  }
}

/// صفوف الجدول للتصدير.
List<List<Object?>> loyaltyRows(LoyaltyStore s) {
  String two(int n) => n.toString().padLeft(2, '0');
  String at(DateTime? d) => d == null
      ? ''
      : '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  final goal = s.program?.goal ?? 0;
  return [
    [
      tr('الزبون', 'Customer'),
      tr('الجوال', 'Phone'),
      tr('الأختام', 'Stamps'),
      tr('من', 'Out of'),
      tr('هدايا أخذها', 'Rewards'),
      tr('كل الأختام', 'All stamps'),
      tr('آخر زيارة', 'Last visit'),
      tr('رقم البطاقة', 'Card ID'),
    ],
    for (final c in s.customers)
      [c.name, c.phone, c.stamps, goal, c.rewards, c.total, at(c.lastAt), c.id],
  ];
}

Uint8List loyaltyXlsx(LoyaltyStore s) => buildXlsx(loyaltyRows(s),
    sheetName: tr('الزباين', 'Customers'),
    rtl: !isEn,
    widths: const [24, 16, 10, 8, 12, 12, 18, 12]);

Uint8List loyaltyCsv(LoyaltyStore s) => buildCsvBytes(loyaltyRows(s));
