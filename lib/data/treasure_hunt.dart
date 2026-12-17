import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n.dart';
import 'attendance_store.dart' show shortId;

/// بادئة رموز لعبة الكنز.
const kHuntPrefix = 'RAMZ-HUNT';

/// أقصى عدد محطات.
const kMaxStations = 30;

/// أقصى طول للغز والتلميح (حتى يضل الرمز سهل المسح).
const kMaxRiddle = 220;
const kMaxHint = 120;

/// علامة سطر التلميح داخل الرمز (التطبيقات الثانية بتعرضه كنص عادي).
const _hintMark = '💡 ';

/// محطة واحدة: اللغز اللي بيظهر لما تنمسح (وبيدل على المحطة اللي بعدها).
@immutable
class HuntStation {
  final String riddle;
  final String hint;
  const HuntStation({this.riddle = '', this.hint = ''});

  HuntStation copyWith({String? riddle, String? hint}) =>
      HuntStation(riddle: riddle ?? this.riddle, hint: hint ?? this.hint);

  Map<String, dynamic> toJson() =>
      {'r': riddle, if (hint.isNotEmpty) 'h': hint};

  factory HuntStation.fromJson(Map<String, dynamic> j) => HuntStation(
      riddle: (j['r'] as String?) ?? '', hint: (j['h'] as String?) ?? '');
}

/// لعبة كنز كاملة.
@immutable
class TreasureHunt {
  final String id;
  final String title;

  /// أول دليل: بيقوله المنظّم للاعبين حتى يلاقوا المحطة ١ (اختياري).
  final String startClue;
  final List<HuntStation> stations;

  /// لازم يلاقوا المحطات بالترتيب؟
  final bool strict;
  final DateTime createdAt;

  const TreasureHunt({
    required this.id,
    required this.title,
    required this.createdAt,
    this.startClue = '',
    this.stations = const [],
    this.strict = true,
  });

  int get total => stations.length;

  /// نص الرمز للمحطة رقم [n] (من ١).
  String codeFor(int n) {
    final s = stations[n - 1];
    return encodeHuntCode(id, n, total, s.riddle, hint: s.hint);
  }

  TreasureHunt copyWith({
    String? title,
    String? startClue,
    List<HuntStation>? stations,
    bool? strict,
  }) =>
      TreasureHunt(
        id: id,
        title: title ?? this.title,
        createdAt: createdAt,
        startClue: startClue ?? this.startClue,
        stations: stations ?? this.stations,
        strict: strict ?? this.strict,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'created': createdAt.toIso8601String(),
        if (startClue.isNotEmpty) 'start': startClue,
        'strict': strict,
        'stations': [for (final s in stations) s.toJson()],
      };

  factory TreasureHunt.fromJson(Map<String, dynamic> j) => TreasureHunt(
        id: j['id'] as String,
        title: (j['title'] as String?) ?? '',
        createdAt:
            DateTime.tryParse((j['created'] as String?) ?? '') ?? DateTime.now(),
        startClue: (j['start'] as String?) ?? '',
        strict: j['strict'] != false,
        stations: [
          for (final s in (j['stations'] as List?) ?? const [])
            if (s is Map) HuntStation.fromJson(Map<String, dynamic>.from(s)),
        ],
      );
}

// ───────────────────────── الرمز ─────────────────────────

/// محتوى رمز محطة بعد القراءة.
@immutable
class HuntCode {
  final String huntId;
  final int n;
  final int total;
  final String riddle;
  final String hint;
  const HuntCode(this.huntId, this.n, this.total, this.riddle,
      [this.hint = '']);
}

/// `RAMZ-HUNT|<huntId>|<n>|<total>\n<riddle>` (+ سطر تلميح اختياري).
String encodeHuntCode(String huntId, int n, int total, String riddle,
    {String hint = ''}) {
  final b = StringBuffer('$kHuntPrefix|$huntId|$n|$total\n${riddle.trim()}');
  final h = hint.trim().replaceAll('\n', ' ');
  if (h.isNotEmpty) b.write('\n\n$_hintMark$h');
  return b.toString();
}

/// يرجّع null إذا الرمز مش محطة من لعبة كنز.
HuntCode? parseHuntCode(String raw) {
  final s = raw.replaceAll('\r\n', '\n').trimLeft();
  if (!s.startsWith('$kHuntPrefix|')) return null;
  final nl = s.indexOf('\n');
  final head = nl < 0 ? s : s.substring(0, nl);
  var body = nl < 0 ? '' : s.substring(nl + 1);
  final p = head.trim().split('|');
  if (p.length < 4) return null;
  final id = p[1].trim();
  final n = int.tryParse(p[2].trim());
  final total = int.tryParse(p[3].trim());
  if (id.isEmpty || n == null || total == null) return null;
  if (total < 1 || n < 1 || n > total) return null;
  var hint = '';
  final hi = body.lastIndexOf('\n$_hintMark');
  if (hi >= 0) {
    hint = body.substring(hi + 1 + _hintMark.length).trim();
    body = body.substring(0, hi);
  }
  return HuntCode(id, n, total, body.trim(), hint);
}

// ───────────────────────── اللعب ─────────────────────────

/// تقدّم اللاعب بلعبة معيّنة (بيشتغل حتى لو اللعبة مش محفوظة على جهازه،
/// لأن الرمز نفسه فيه الرقم والعدد واللغز).
@immutable
class HuntProgress {
  final String huntId;
  final int total;
  final Set<int> found;

  /// آخر لغز انكشف (حتى يرجع يبين لما يفتح اللعبة مرة ثانية).
  final String lastRiddle;
  final int lastN;

  const HuntProgress(this.huntId, this.total,
      [this.found = const {}, this.lastRiddle = '', this.lastN = 0]);

  bool get finished => total > 0 && found.length >= total;

  /// أصغر محطة لسا ما انلقت (للترتيب الإجباري).
  int get next {
    for (var i = 1; i <= total; i++) {
      if (!found.contains(i)) return i;
    }
    return total + 1;
  }

  Map<String, dynamic> toJson() => {
        'id': huntId,
        'total': total,
        'found': found.toList()..sort(),
        if (lastRiddle.isNotEmpty) 'last': lastRiddle,
        if (lastN > 0) 'lastN': lastN,
      };

  factory HuntProgress.fromJson(Map<String, dynamic> j) => HuntProgress(
        j['id'] as String,
        (j['total'] as num?)?.toInt() ?? 0,
        {for (final x in (j['found'] as List?) ?? const []) (x as num).toInt()},
        (j['last'] as String?) ?? '',
        (j['lastN'] as num?)?.toInt() ?? 0,
      );
}

enum HuntScanStatus {
  /// محطة جديدة انلقت.
  found,

  /// آخر محطة: انلقى الكنز!
  finished,

  /// محطة انلقت قبل (بنرجع نعرض لغزها).
  again,

  /// لسا بدري: لازم يلاقي محطة قبلها.
  tooEarly,

  /// رمز من لعبة كنز ثانية.
  otherHunt,

  /// مش رمز لعبة كنز.
  notHunt,
}

@immutable
class HuntScanResult {
  final HuntScanStatus status;
  final HuntCode? code;

  /// المحطة المطلوبة أولًا (لحالة tooEarly).
  final int need;
  const HuntScanResult(this.status, {this.code, this.need = 0});
}

/// منطق المسح بدون تخزين. [progress] null = ما في لعبة شغّالة: أول رمز
/// كنز بيبدأ لعبته.
(HuntScanResult, HuntProgress?) applyHuntScan(
  HuntProgress? progress,
  String raw, {
  bool strict = true,
}) {
  final code = parseHuntCode(raw);
  if (code == null) return (HuntScanResult(HuntScanStatus.notHunt), progress);
  var p = progress ?? HuntProgress(code.huntId, code.total);
  if (p.huntId != code.huntId) {
    return (HuntScanResult(HuntScanStatus.otherHunt, code: code), progress);
  }
  if (p.total != code.total) {
    // اللعبة انعدّلت بعد ما انطبعت بعض الرموز: نعتمد العدد الأحدث بالرمز.
    p = HuntProgress(p.huntId, code.total,
        {for (final f in p.found) if (f <= code.total) f}, p.lastRiddle,
        p.lastN);
  }
  if (p.found.contains(code.n)) {
    return (HuntScanResult(HuntScanStatus.again, code: code), p);
  }
  if (strict && code.n > p.next) {
    return (HuntScanResult(HuntScanStatus.tooEarly, code: code, need: p.next), p);
  }
  final np = HuntProgress(
      p.huntId, p.total, {...p.found, code.n}, code.riddle, code.n);
  return (
    HuntScanResult(
        np.finished ? HuntScanStatus.finished : HuntScanStatus.found,
        code: code),
    np
  );
}

// ───────────────────────── أفكار جاهزة ─────────────────────────

/// فكرة لغز: اللغز وتلميح (الجواب هو مكان المحطة اللي بعدها).
@immutable
class RiddleIdea {
  final String riddle;
  final String hint;
  final String place;
  const RiddleIdea(this.riddle, this.hint, this.place);
}

@immutable
class HuntTemplate {
  final String id;
  final String title;
  final String emoji;
  final String startClue;
  final List<RiddleIdea> riddles;

  /// رسالة آخر محطة (الكنز).
  final String finale;
  const HuntTemplate(this.id, this.title, this.emoji, this.startClue,
      this.riddles, this.finale);

  List<HuntStation> get stations => [
        for (final r in riddles) HuntStation(riddle: r.riddle, hint: r.hint),
        HuntStation(riddle: finale),
      ];
}

/// قوالب لعبة كنز مناسبة للأطفال (تتغير حسب اللغة).
List<HuntTemplate> get huntTemplates => [
      HuntTemplate(
        'home',
        tr('كنز بالبيت', 'Home hunt'),
        '🏠',
        tr('أول محطة مستخبية عند الباب اللي بتطلع منه كل يوم!',
            'The first station hides by the door you leave from every day!'),
        [
          RiddleIdea(
              tr('أنا بارد من جوّا وفيّ أكل كثير… دوّر عندي!',
                  "I'm cold inside and full of food… look near me!"),
              tr('بالمطبخ', 'In the kitchen'),
              tr('الثلاجة', 'Fridge')),
          RiddleIdea(
              tr('بتشوف وجهك فيّ كل صبح وانت بتغسل.',
                  'You see your face in me every morning.'),
              tr('بالحمّام', 'In the bathroom'),
              tr('المراية', 'Mirror')),
          RiddleIdea(
              tr('بتنام عليّ كل ليلة، وعندي مخدة ناعمة.',
                  'You sleep on me every night, with a soft pillow.'),
              tr('بغرفة النوم', 'In the bedroom'),
              tr('السرير', 'Bed')),
          RiddleIdea(
              tr('عندي شاشة كبيرة وريموت، والعيلة بتتفرج عليّ.',
                  'I have a big screen and a remote; the family watches me.'),
              tr('بالصالون', 'In the living room'),
              tr('التلفزيون', 'TV')),
        ],
        tr('🎉 لقيت الكنز! انت بطل البيت!',
            '🎉 You found the treasure! Home hero!'),
      ),
      HuntTemplate(
        'school',
        tr('كنز بالصف', 'Classroom hunt'),
        '🏫',
        tr('أول محطة عند المكان اللي بتكتب عليه المعلمة.',
            'The first station is where the teacher writes.'),
        [
          RiddleIdea(
              tr('كلّي صفحات وحكايات، بس ما بحكي إلا إذا فتحتني.',
                  "I'm full of pages and stories, but only talk when opened."),
              tr('رفّ الكتب', 'The bookshelf'),
              tr('المكتبة', 'Bookshelf')),
          RiddleIdea(
              tr('عندي وجه وعقربين، بس ما عندي إيدين.',
                  'I have a face and two hands, but no arms.'),
              tr('عالحيط', 'On the wall'),
              tr('الساعة', 'Clock')),
          RiddleIdea(
              tr('بتحط فيّ الأوراق اللي ما بدك إياها.',
                  "You put the papers you don't need in me."),
              tr('جنب الباب', 'By the door'),
              tr('سلة المهملات', 'Bin')),
          RiddleIdea(
              tr('بفتح وبسكّر، والكل بيمرّ من خلالي.',
                  'I open and close, and everyone passes through me.'),
              tr('مدخل الصف', 'The way in'),
              tr('الباب', 'Door')),
        ],
        tr('🏆 مبروك! لقيتوا كنز الصف!',
            '🏆 Well done! You found the class treasure!'),
      ),
      HuntTemplate(
        'garden',
        tr('كنز بالحديقة', 'Garden hunt'),
        '🌳',
        tr('أول محطة عند أطول شجرة بالحديقة.',
            'The first station is at the tallest tree in the garden.'),
        [
          RiddleIdea(
              tr('أنا أخضر وبحب المي والشمس، وعندي أوراق.',
                  "I'm green, I love water and sun, and I have leaves."),
              tr('بالأصيص', 'In a pot'),
              tr('النبتة', 'Plant')),
          RiddleIdea(
              tr('بتقعد عليّ لما تتعب من اللعب.',
                  'You sit on me when you are tired of playing.'),
              tr('تحت الظل', 'In the shade'),
              tr('الكرسي', 'Bench')),
          RiddleIdea(
              tr('بطلع وبنزل وبتضحك وانت عليّ.',
                  'I go up and down and you laugh on me.'),
              tr('ساحة اللعب', 'The play area'),
              tr('المرجيحة', 'Swing')),
          RiddleIdea(
              tr('بسقي الورد وفيّ مي كثير.',
                  'I water the flowers and hold lots of water.'),
              tr('جنب الحنفية', 'By the tap'),
              tr('الرشّاش', 'Watering can')),
        ],
        tr('🌟 لقيت الكنز! يا سلام عليك!',
            '🌟 You found the treasure! Amazing!'),
      ),
    ];

/// كل أفكار الألغاز من كل القوالب (للإدراج بمحطة).
List<RiddleIdea> get riddleIdeas => [
      for (final t in huntTemplates) ...t.riddles,
      RiddleIdea(
          tr('بحمي رجليك لما تطلع برّا.', 'I protect your feet outside.'),
          tr('عند الباب', 'By the door'),
          tr('الحذاء', 'Shoes')),
      RiddleIdea(
          tr('بتغسل إيديك عندي قبل الأكل.', 'You wash your hands at me.'),
          tr('فيّ حنفية', 'I have a tap'),
          tr('المغسلة', 'Sink')),
      RiddleIdea(
          tr('بضوّي لما يصير الليل، وبتكبسني بإصبعك.',
              'I light up at night when you press me.'),
          tr('عالحيط', 'On the wall'),
          tr('مفتاح الضو', 'Light switch')),
    ];

// ───────────────────────── التخزين ─────────────────────────

class HuntStore extends ChangeNotifier {
  HuntStore._();
  static final instance = HuntStore._();

  static const _key = 'ramz_hunts_v1';
  static const _progressKey = 'ramz_hunt_progress_v1';
  SharedPreferences? _prefs;
  final List<TreasureHunt> _hunts = [];
  final Map<String, HuntProgress> _progress = {};
  bool _loaded = false;

  List<TreasureHunt> get hunts => List.unmodifiable(_hunts);
  bool get loaded => _loaded;

  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    _hunts.clear();
    _progress.clear();
    try {
      final raw = _prefs!.getString(_key);
      if (raw != null) {
        _hunts.addAll((jsonDecode(raw) as List)
            .whereType<Map>()
            .map((m) => TreasureHunt.fromJson(Map<String, dynamic>.from(m))));
      }
    } catch (_) {}
    try {
      final raw = _prefs!.getString(_progressKey);
      if (raw != null) {
        for (final m in (jsonDecode(raw) as List).whereType<Map>()) {
          final p = HuntProgress.fromJson(Map<String, dynamic>.from(m));
          _progress[p.huntId] = p;
        }
      }
    } catch (_) {}
    _hunts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _loaded = true;
    notifyListeners();
  }

  Future<void> ensureLoaded() async {
    if (!_loaded) await load();
  }

  @visibleForTesting
  void resetForTest() {
    _hunts.clear();
    _progress.clear();
    _prefs = null;
    _loaded = false;
  }

  Future<void> _save() async {
    notifyListeners();
    await _prefs?.setString(
        _key, jsonEncode([for (final h in _hunts) h.toJson()]));
  }

  Future<void> _saveProgress() async {
    notifyListeners();
    await _prefs?.setString(_progressKey,
        jsonEncode([for (final p in _progress.values) p.toJson()]));
  }

  TreasureHunt? byId(String id) {
    for (final h in _hunts) {
      if (h.id == id) return h;
    }
    return null;
  }

  Future<TreasureHunt> create({
    String title = '',
    String startClue = '',
    List<HuntStation> stations = const [],
  }) async {
    final used = {for (final h in _hunts) h.id};
    var id = shortId();
    while (used.contains(id)) {
      id = shortId();
    }
    final h = TreasureHunt(
      id: id,
      title: title,
      startClue: startClue,
      stations: stations.take(kMaxStations).toList(),
      createdAt: DateTime.now(),
    );
    _hunts.insert(0, h);
    await _save();
    return h;
  }

  Future<void> update(TreasureHunt h) async {
    final i = _hunts.indexWhere((x) => x.id == h.id);
    if (i < 0) return;
    _hunts[i] = h;
    await _save();
  }

  Future<void> delete(String id) async {
    _hunts.removeWhere((h) => h.id == id);
    _progress.remove(id);
    await _save();
    await _saveProgress();
  }

  HuntProgress? progress(String huntId) => _progress[huntId];

  Future<void> setProgress(HuntProgress p) async {
    _progress[p.huntId] = p;
    await _saveProgress();
  }

  Future<void> resetProgress(String huntId) async {
    _progress.remove(huntId);
    await _saveProgress();
  }
}
