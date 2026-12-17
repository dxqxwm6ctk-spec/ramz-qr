import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/card_image.dart';
import '../data/sheet_pdf.dart';
import '../data/treasure_hunt.dart';
import '../data/pro.dart';
import 'paywall_screen.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/event_kit.dart';

void _push(BuildContext context, Widget page) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => page));

String _stations(int n) => tr(
    '${arDigits(n)} ${n >= 3 && n <= 10 ? 'محطات' : 'محطة'}',
    '$n ${n == 1 ? 'station' : 'stations'}');

String _huntTitle(TreasureHunt h) =>
    h.title.trim().isEmpty ? tr('لعبة كنز', 'Treasure hunt') : h.title;

/// لعبة الكنز: قائمة الألعاب والقوالب.
class TreasureHuntScreen extends StatefulWidget {
  const TreasureHuntScreen({super.key});

  @override
  State<TreasureHuntScreen> createState() => _TreasureHuntScreenState();
}

class _TreasureHuntScreenState extends State<TreasureHuntScreen> {
  final _store = HuntStore.instance;

  @override
  void initState() {
    super.initState();
    unawaited(_store.ensureLoaded());
  }

  Future<void> _new([HuntTemplate? t]) async {
    await _store.ensureLoaded();
    final h = await _store.create(
      title: t?.title ?? '',
      startClue: t?.startClue ?? '',
      stations: t?.stations ?? const [],
    );
    if (mounted) _push(context, HuntEditorScreen(huntId: h.id));
  }

  Future<void> _delete(TreasureHunt h) async {
    final ok = await confirmAction(
      context,
      title: tr('نحذف اللعبة؟', 'Delete this hunt?'),
      body: tr('«${_huntTitle(h)}» ومحطاتها رح ينحذفوا.',
          '"${_huntTitle(h)}" and its stations will be deleted.'),
      confirm: tr('احذف', 'Delete'),
    );
    if (ok) await _store.delete(h.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: tr('لعبة الكنز', 'Treasure hunt'),
              subtitle: tr('ألغاز ورموز مخبّاة بالبيت أو الصف',
                  'Riddles and codes hidden around the house or class'),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: _store,
                builder: (context, _) {
                  if (!_store.loaded) {
                    return Center(
                        child: CircularProgressIndicator(
                            color: AppColors.accent));
                  }
                  final hunts = _store.hunts;
                  return ListView(
                    padding: EdgeInsets.only(top: 6, bottom: 16),
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
                        child: SectionLabel(
                            tr('ابدأ من قالب جاهز', 'Start from a template')),
                      ),
                      SizedBox(
                        height: 132,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          children: [
                            for (final t in huntTemplates)
                              _TemplateCard(
                                emoji: t.emoji,
                                title: t.title,
                                sub: _stations(t.stations.length),
                                onTap: () => _new(t),
                              ),
                            _TemplateCard(
                              emoji: '✏️',
                              title: tr('لعبة فاضية', 'Blank hunt'),
                              sub: tr('اكتب ألغازك', 'Write your own'),
                              onTap: _new,
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(20, 22, 20, 10),
                        child: SectionLabel(tr('ألعابك', 'Your hunts')),
                      ),
                      if (hunts.isEmpty)
                        EmptyState(
                          icon: Icons.emoji_events_outlined,
                          title: tr('ما عندك ألعاب لسا', 'No hunts yet'),
                          body: tr(
                              'اختار قالب، اطبع البطاقات وخبّيها بأماكنها. الأولاد بيمسحوا كل بطاقة بالجوال ليطلعلهم اللغز اللي بيوديهم عالجاية.',
                              'Pick a template, print the cards and hide them. Kids scan each card to reveal the riddle that leads to the next one.'),
                        )
                      else
                        for (final h in hunts) _huntTile(h),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _huntTile(TreasureHunt h) {
    final p = _store.progress(h.id);
    final found = p?.found.length ?? 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Tap(
        onTap: () => _push(context, HuntEditorScreen(huntId: h.id)),
        onLongPress: () => _delete(h),
        semanticLabel: _huntTitle(h),
        child: Container(
          padding: EdgeInsetsDirectional.fromSTEB(14, 12, 6, 12),
          decoration: BoxDecoration(
            color: AppColors.s1,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.limeSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.map_outlined, color: AppColors.accent),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_huntTitle(h),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.tx)),
                  SizedBox(height: 2),
                  Text(
                      [
                        _stations(h.total),
                        if (found > 0)
                          p!.finished
                              ? tr('انلقى الكنز 🏆', 'Treasure found 🏆')
                              : tr('التقدّم: ${arDigits(found)} من ${arDigits(h.total)}',
                                  '$found of ${h.total} found'),
                      ].join(' · '),
                      style: TextStyle(fontSize: 12.5, color: AppColors.mut)),
                ],
              ),
            ),
            IconButton(
              tooltip: tr('احذف', 'Delete'),
              icon: Icon(Icons.delete_outline_rounded, color: AppColors.mut),
              onPressed: () => _delete(h),
            ),
          ]),
        ),
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard(
      {required this.emoji,
      required this.title,
      required this.sub,
      required this.onTap});
  final String emoji, title, sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsetsDirectional.only(end: 10),
        child: Tap(
          onTap: onTap,
          semanticLabel: title,
          child: Container(
            width: 136,
            padding: EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.s1,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(emoji, style: TextStyle(fontSize: 30)),
                Spacer(),
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.tx)),
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: AppColors.mut)),
              ],
            ),
          ),
        ),
      );
}

// ───────────────────────── المحرّر ─────────────────────────

/// تعديل لعبة: العنوان، المحطات وترتيبها، الطباعة، واللعب.
class HuntEditorScreen extends StatefulWidget {
  const HuntEditorScreen({super.key, required this.huntId});
  final String huntId;

  @override
  State<HuntEditorScreen> createState() => _HuntEditorScreenState();
}

class _HuntEditorScreenState extends State<HuntEditorScreen> {
  final _store = HuntStore.instance;
  TreasureHunt? _h;
  final _title = TextEditingController();
  final _clue = TextEditingController();
  Timer? _saveTimer;
  bool _busy = false;
  bool _missing = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _store.ensureLoaded();
    if (!mounted) return;
    final h = _store.byId(widget.huntId);
    setState(() {
      _h = h;
      _missing = h == null;
      _title.text = h?.title ?? '';
      _clue.text = h?.startClue ?? '';
    });
  }

  @override
  void dispose() {
    _flush();
    _title.dispose();
    _clue.dispose();
    super.dispose();
  }

  void _flush() {
    if (_saveTimer?.isActive ?? false) {
      _saveTimer!.cancel();
      final h = _h;
      if (h != null) unawaited(_store.update(h));
    }
  }

  /// يغيّر اللعبة ويحفظها (النصوص بعد لحظة، الباقي فورًا).
  void _change(TreasureHunt h, {bool soon = false}) {
    setState(() => _h = h);
    _saveTimer?.cancel();
    if (soon) {
      _saveTimer = Timer(Duration(milliseconds: 400), () {
        unawaited(_store.update(h));
      });
    } else {
      unawaited(_store.update(h));
    }
  }

  List<HuntStation> get _st => _h!.stations;

  /// المجاني لحد ٣ محطات، والأكثر من برو.
  Future<bool> _canAddStation() async {
    if (_h!.total < kFreeHuntStations || Pro.instance.isPro) return true;
    final ok = await requirePro(context, ProFeature.treasure);
    return ok && mounted;
  }

  Future<void> _editStation(int? index) async {
    final h = _h!;
    if (index == null && h.total >= kMaxStations) {
      showToast(context,
          tr('الحد ${arDigits(kMaxStations)} محطة', 'The limit is $kMaxStations stations'));
      return;
    }
    if (index == null && !await _canAddStation()) return;
    if (!mounted) return;
    final s = await showModalBottomSheet<HuntStation>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => _StationSheet(
        n: index == null ? h.total + 1 : index + 1,
        station: index == null ? null : _st[index],
      ),
    );
    if (s == null || !mounted) return;
    final list = [..._h!.stations];
    if (index == null) {
      list.add(s);
    } else {
      list[index] = s;
    }
    _change(_h!.copyWith(stations: list));
  }

  Future<void> _addIdea() async {
    if (_h!.total >= kMaxStations) {
      showToast(context,
          tr('الحد ${arDigits(kMaxStations)} محطة', 'The limit is $kMaxStations stations'));
      return;
    }
    if (!await _canAddStation() || !mounted) return;
    final idea = await showModalBottomSheet<RiddleIdea>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => _IdeasSheet(),
    );
    if (idea == null || !mounted) return;
    _change(_h!.copyWith(stations: [
      ..._h!.stations,
      HuntStation(riddle: idea.riddle, hint: idea.hint),
    ]));
    showToast(
        context,
        tr('انضافت المحطة ${arDigits(_h!.total)}. الجواب: ${idea.place}',
            'Added station ${_h!.total}. Answer: ${idea.place}'));
  }

  Future<void> _deleteStation(int i) async {
    final ok = await confirmAction(
      context,
      title: tr('نحذف المحطة ${arDigits(i + 1)}؟', 'Delete station ${i + 1}?'),
      body: tr('أرقام المحطات اللي بعدها رح تتغير، فاطبع البطاقات من جديد.',
          'The stations after it will be renumbered, so print the cards again.'),
      confirm: tr('احذف', 'Delete'),
    );
    if (!ok || !mounted) return;
    _change(_h!.copyWith(stations: [..._st]..removeAt(i)));
  }

  void _reorder(int from, int to) {
    final list = [..._st];
    if (to > from) to--;
    final s = list.removeAt(from);
    list.insert(to, s);
    _change(_h!.copyWith(stations: list));
  }

  /// أول محطة لغزها فاضي (أو -1).
  int get _emptyStation => _st.indexWhere((s) => s.riddle.trim().isEmpty);

  bool _ready() {
    if (_h!.total == 0) {
      showToast(context, tr('ضيف محطة وحدة على الأقل', 'Add at least one station'));
      return false;
    }
    final e = _emptyStation;
    if (e >= 0) {
      showToast(context,
          tr('اكتب لغز للمحطة ${arDigits(e + 1)} أول', 'Write a riddle for station ${e + 1} first'));
      return false;
    }
    return true;
  }

  Future<void> _print() async {
    if (_busy || !_ready()) return;
    _flush();
    final choice = await showModalBottomSheet<(int, bool)>(
      context: context,
      useRootNavigator: true,
      builder: (_) => _PrintSheet(),
    );
    if (choice == null || !mounted) return;
    final h = _h!;
    final origin = originOf(context);
    setState(() => _busy = true);
    try {
      final pdf = await buildHuntCardsPdf(h, perPage: choice.$1);
      if (!mounted) return;
      final name = safeFileName('${tr('كنز', 'hunt')} ${_huntTitle(h)}', 'hunt');
      if (choice.$2) {
        await sharePdf(context, pdf, '$name.pdf', origin: origin);
      } else {
        await printPdf(context, pdf, name);
      }
    } catch (_) {
      if (mounted) {
        showToast(context,
            tr('ما قدرنا نجهّز البطاقات', "Couldn't build the cards"));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareCard(BuildContext btn) async {
    if (_busy || !_ready()) return;
    final origin = originOf(btn);
    final n = await showModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('أي بطاقة بدك تشارك؟', 'Which card to share?'),
                  style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tx)),
              SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (var i = 1; i <= _h!.total; i++)
                  PickChip(
                    label: arDigits(i),
                    selected: false,
                    onTap: () => Navigator.pop(c, i),
                  ),
              ]),
            ],
          ),
        ),
      ),
    );
    if (n == null || !mounted) return;
    final h = _h!;
    setState(() => _busy = true);
    try {
      final png = await renderHuntCardPng(h, n);
      if (png != null && mounted) {
        await shareBytes(context, png,
            fileName: '${safeFileName(_huntTitle(h), 'hunt')}_$n.png',
            mimeType: 'image/png',
            origin: origin);
      }
    } catch (_) {
      if (mounted) showToast(context, tr('ما قدرنا نشارك', "Couldn't share"));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _play() {
    if (!_ready()) return;
    _flush();
    _push(context, HuntPlayScreen(huntId: _h!.id));
  }

  Future<void> _more() async {
    final h = _h;
    if (h == null) return;
    final hasProgress = _store.progress(h.id) != null;
    final action = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (hasProgress)
            ListTile(
              leading: Icon(Icons.restart_alt_rounded),
              title: Text(tr('صفّر التقدّم', 'Reset progress')),
              onTap: () => Navigator.pop(c, 'reset'),
            ),
          ListTile(
            leading:
                Icon(Icons.delete_outline_rounded, color: AppColors.danger),
            title: Text(tr('احذف اللعبة', 'Delete hunt'),
                style: TextStyle(color: AppColors.danger)),
            onTap: () => Navigator.pop(c, 'delete'),
          ),
        ]),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'reset') {
      await _store.resetProgress(h.id);
      if (mounted) showToast(context, tr('رجعنا من الأول', 'Progress reset'));
    } else if (action == 'delete') {
      final ok = await confirmAction(
        context,
        title: tr('نحذف اللعبة؟', 'Delete this hunt?'),
        body: tr('«${_huntTitle(h)}» ومحطاتها رح ينحذفوا.',
            '"${_huntTitle(h)}" and its stations will be deleted.'),
        confirm: tr('احذف', 'Delete'),
      );
      if (ok && mounted) {
        _saveTimer?.cancel();
        _h = null;
        Navigator.of(context).pop();
        await _store.delete(h.id);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = _h;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: h == null ? tr('لعبة الكنز', 'Treasure hunt') : _huntTitle(h),
              subtitle: h == null ? null : _stations(h.total),
              busy: _busy,
              trailing: [
                if (h != null)
                  IconBtn(
                    icon: Icons.more_horiz_rounded,
                    label: tr('خيارات', 'Options'),
                    onTap: _more,
                  ),
              ],
            ),
            Expanded(
              child: h == null
                  ? Center(
                      child: _missing
                          ? Text(tr('اللعبة مش موجودة', 'Hunt not found'),
                              style: TextStyle(color: AppColors.mut))
                          : CircularProgressIndicator(color: AppColors.accent))
                  : _editor(h),
            ),
            if (h != null) _bottomBar(h),
          ],
        ),
      ),
    );
  }

  Widget _editor(TreasureHunt h) => ReorderableListView.builder(
        padding: EdgeInsets.only(top: 6, bottom: 12),
        buildDefaultDragHandles: false,
        header: _fields(h),
        footer: _footer(h),
        itemCount: h.total,
        onReorder: _reorder,
        proxyDecorator: (child, _, __) =>
            Material(color: Colors.transparent, child: child),
        itemBuilder: (context, i) => _StationCard(
          key: ValueKey('st-$i-${h.stations[i].riddle.hashCode}'),
          index: i,
          total: h.total,
          station: h.stations[i],
          onTap: () => _editStation(i),
          onDelete: () => _deleteStation(i),
        ),
      );

  Widget _fields(TreasureHunt h) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _title,
                  maxLength: 50,
                  buildCounter: arCounter,
                  onChanged: (v) => _change(_h!.copyWith(title: v), soon: true),
                  style: TextStyle(
                      color: AppColors.tx,
                      fontSize: 16,
                      fontWeight: FontWeight.w600),
                  decoration: fieldDecoration(
                      hint: tr('اسم اللعبة، مثلًا: كنز عيد ميلاد سلمى',
                          "Hunt name, e.g. Salma's birthday hunt")),
                ),
                SizedBox(height: 4),
                TextField(
                  controller: _clue,
                  maxLength: kMaxRiddle,
                  buildCounter: arCounter,
                  minLines: 1,
                  maxLines: 3,
                  onChanged: (v) =>
                      _change(_h!.copyWith(startClue: v), soon: true),
                  style: TextStyle(color: AppColors.tx, fontSize: 14.5),
                  decoration: fieldDecoration(
                      hint: tr('أول دليل (بتحكيه للأولاد حتى يلاقوا المحطة ١)',
                          'First clue (tell the kids, to find station 1)')),
                ),
                SwitchRow(
                  label: tr('لازم بالترتيب', 'In order only'),
                  sub: tr('ما بتفتح محطة قبل اللي قبلها',
                      'A station opens only after the one before it'),
                  value: h.strict,
                  onChanged: (v) => _change(_h!.copyWith(strict: v)),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 6, 20, 4),
            child: SectionLabel(tr('المحطات', 'Stations'),
                bold: arDigits(h.total)),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Text(
                tr('كل بطاقة بتتخبّى بمكان. لما تنمسح بيطلع لغزها، وجواب اللغز هو مكان البطاقة الجاية. آخر محطة هي الكنز. لتغيير الترتيب اسحب المحطة من المقبض جنب الرقم.',
                    'Each card hides somewhere. Scanning it shows its riddle, whose answer is where the next card is. The last station is the treasure. Drag a station by its handle to reorder.'),
                style: TextStyle(fontSize: 12.5, height: 1.5, color: AppColors.mut)),
          ),
        ],
      );

  Widget _footer(TreasureHunt h) => Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (h.total == 0)
              Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                    tr('ما في محطات لسا. ضيف وحدة أو اختار من الأفكار.',
                        'No stations yet. Add one or pick from ideas.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.mut)),
              ),
            Row(children: [
              Expanded(
                child: SecondaryButton(
                  label: tr('محطة جديدة', 'New station'),
                  icon: Icons.add_rounded,
                  height: 50,
                  onTap: () => _editStation(null),
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: SecondaryButton(
                  label: tr('من الأفكار', 'From ideas'),
                  icon: Icons.lightbulb_outline_rounded,
                  height: 50,
                  onTap: _addIdea,
                ),
              ),
            ]),
          ],
        ),
      );

  Widget _bottomBar(TreasureHunt h) => Container(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(
          color: AppColors.bg,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Row(children: [
          Expanded(
            child: PrimaryButton(
              label: tr('العب', 'Play'),
              icon: Icons.qr_code_scanner_rounded,
              iconFirst: true,
              onTap: h.total == 0 ? null : _play,
            ),
          ),
          SizedBox(width: 10),
          IconBtn(
            icon: Icons.print_rounded,
            label: tr('اطبع البطاقات', 'Print cards'),
            size: 58,
            onTap: h.total == 0 ? null : _print,
          ),
          SizedBox(width: 10),
          Builder(
            builder: (btn) => IconBtn(
              icon: Icons.ios_share_rounded,
              label: tr('شارك بطاقة كصورة', 'Share a card image'),
              size: 58,
              onTap: h.total == 0 ? null : () => _shareCard(btn),
            ),
          ),
        ]),
      );
}

class _StationCard extends StatelessWidget {
  const _StationCard({
    super.key,
    required this.index,
    required this.total,
    required this.station,
    required this.onTap,
    required this.onDelete,
  });

  final int index, total;
  final HuntStation station;
  final VoidCallback onTap, onDelete;

  @override
  Widget build(BuildContext context) {
    final last = index == total - 1 && total > 1;
    final empty = station.riddle.trim().isEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Tap(
        onTap: onTap,
        semanticLabel: stationOf(index + 1, total),
        child: Container(
          padding: EdgeInsetsDirectional.fromSTEB(4, 10, 4, 10),
          decoration: BoxDecoration(
            color: AppColors.s1,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: empty ? AppColors.danger : AppColors.line),
          ),
          child: Row(children: [
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Icon(Icons.drag_indicator_rounded,
                    color: AppColors.dim,
                    semanticLabel: tr('اسحب للترتيب', 'Drag to reorder')),
              ),
            ),
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: last ? AppColors.lime : AppColors.limeSoft,
                shape: BoxShape.circle,
              ),
              child: Text(arDigits(index + 1),
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: last ? AppColors.onLime : AppColors.accent)),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (last)
                    Text(tr('الكنز 🏆 (آخر محطة)', 'Treasure 🏆 (last)'),
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accent)),
                  Text(
                    empty ? tr('اكتب اللغز…', 'Write the riddle…') : station.riddle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14.5,
                        height: 1.4,
                        color: empty ? AppColors.danger : AppColors.tx),
                  ),
                  if (station.hint.isNotEmpty)
                    Text('💡 ${station.hint}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: AppColors.mut)),
                ],
              ),
            ),
            IconButton(
              tooltip: tr('احذف المحطة', 'Delete station'),
              icon: Icon(Icons.close_rounded, color: AppColors.mut, size: 20),
              onPressed: onDelete,
            ),
          ]),
        ),
      ),
    );
  }
}

/// كتابة لغز محطة وتلميحها.
class _StationSheet extends StatefulWidget {
  const _StationSheet({required this.n, this.station});
  final int n;
  final HuntStation? station;

  @override
  State<_StationSheet> createState() => _StationSheetState();
}

class _StationSheetState extends State<_StationSheet> {
  late final _riddle = TextEditingController(text: widget.station?.riddle);
  late final _hint = TextEditingController(text: widget.station?.hint);

  @override
  void dispose() {
    _riddle.dispose();
    _hint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final ok = _riddle.text.trim().isNotEmpty;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('المحطة ${arDigits(widget.n)}', 'Station ${widget.n}'),
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tx)),
              SizedBox(height: 4),
              Text(
                  tr('اللغز بيطلع لما تنمسح هالبطاقة، وجوابه مكان البطاقة الجاية.',
                      'The riddle shows when this card is scanned; its answer is where the next card is.'),
                  style: TextStyle(fontSize: 13, color: AppColors.mut)),
              SizedBox(height: 12),
              TextField(
                controller: _riddle,
                autofocus: true,
                minLines: 3,
                maxLines: 5,
                maxLength: kMaxRiddle,
                buildCounter: arCounter,
                onChanged: (_) => setState(() {}),
                style:
                    TextStyle(color: AppColors.tx, fontSize: 15, height: 1.5),
                decoration: fieldDecoration(
                    hint: tr('مثلًا: أنا بارد من جوّا وفيّ أكل كثير… دوّر عندي!',
                        "e.g. I'm cold inside and full of food… look near me!")),
              ),
              TextField(
                controller: _hint,
                maxLength: kMaxHint,
                buildCounter: arCounter,
                style: TextStyle(color: AppColors.tx, fontSize: 14.5),
                decoration: fieldDecoration(
                    hint: tr('تلميح (اختياري)، مثلًا: بالمطبخ',
                        'Hint (optional), e.g. In the kitchen')),
              ),
              SizedBox(height: 12),
              PrimaryButton(
                label: tr('احفظ المحطة', 'Save station'),
                onTap: ok
                    ? () => Navigator.pop(
                        context,
                        HuntStation(
                            riddle: _riddle.text.trim(),
                            hint: _hint.text.trim()))
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// أفكار ألغاز جاهزة للأطفال.
class _IdeasSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ideas = riddleIdeas;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text(tr('أفكار ألغاز', 'Riddle ideas'),
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tx)),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: ideas.length,
                itemBuilder: (context, i) {
                  final r = ideas[i];
                  return Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Tap(
                      onTap: () => Navigator.pop(context, r),
                      semanticLabel: r.riddle,
                      child: Container(
                        padding: EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.s2,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.riddle,
                                style: TextStyle(
                                    fontSize: 14.5,
                                    height: 1.45,
                                    color: AppColors.tx)),
                            SizedBox(height: 4),
                            Text(
                                tr('الجواب: ${r.place} · 💡 ${r.hint}',
                                    'Answer: ${r.place} · 💡 ${r.hint}'),
                                style: TextStyle(
                                    fontSize: 12.5, color: AppColors.accent)),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// كم بطاقة بالصفحة، وطباعة أو مشاركة.
class _PrintSheet extends StatefulWidget {
  @override
  State<_PrintSheet> createState() => _PrintSheetState();
}

class _PrintSheetState extends State<_PrintSheet> {
  int _per = 2;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('اطبع البطاقات', 'Print the cards'),
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tx)),
              SizedBox(height: 12),
              SectionLabel(tr('كم بطاقة بالصفحة؟', 'Cards per page')),
              SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (final (n, l) in [
                  (1, tr('وحدة · كبيرة', 'One · large')),
                  (2, tr('ثنتين', 'Two')),
                  (4, tr('أربعة · صغار', 'Four · small')),
                ])
                  PickChip(
                      label: l,
                      selected: _per == n,
                      onTap: () => setState(() => _per = n)),
              ]),
              SizedBox(height: 18),
              PrimaryButton(
                label: tr('اطبع', 'Print'),
                icon: Icons.print_rounded,
                iconFirst: true,
                onTap: () => Navigator.pop(context, (_per, false)),
              ),
              SizedBox(height: 10),
              SecondaryButton(
                label: tr('شارك ملف PDF', 'Share PDF'),
                icon: Icons.picture_as_pdf_outlined,
                onTap: () => Navigator.pop(context, (_per, true)),
              ),
            ],
          ),
        ),
      );
}

// ───────────────────────── اللعب ─────────────────────────

/// اللعب: امسح البطاقات وشوف الألغاز.
class HuntPlayScreen extends StatefulWidget {
  const HuntPlayScreen({super.key, required this.huntId});
  final String huntId;

  @override
  State<HuntPlayScreen> createState() => _HuntPlayScreenState();
}

class _HuntPlayScreenState extends State<HuntPlayScreen> {
  final _store = HuntStore.instance;
  ScanBanner? _banner;
  int _bannerGen = 0;
  Timer? _hide;

  /// اللغز المعروض (آخر محطة انمسحت).
  HuntCode? _shown;
  bool _showHint = false;
  bool _party = false;

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  void _flash(ScanBanner b) {
    bannerHaptic(b.tone);
    _hide?.cancel();
    setState(() {
      _banner = b;
      _bannerGen++;
    });
    _hide = Timer(Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _banner = null);
    });
  }

  Future<void> _onCode(String raw) async {
    final h = _store.byId(widget.huntId);
    if (h == null) return;
    final before = _store.progress(h.id) ?? HuntProgress(h.id, h.total);
    final (r, p) = applyHuntScan(before, raw, strict: h.strict);
    if (p != null && p.huntId == h.id && !identical(p, before)) {
      await _store.setProgress(p);
    }
    if (!mounted) return;
    switch (r.status) {
      case HuntScanStatus.found:
        setState(() {
          _shown = r.code;
          _showHint = false;
        });
        _flash(ScanBanner(
          BannerTone.ok,
          tr('لقيت المحطة ${arDigits(r.code!.n)}!',
              'You found station ${r.code!.n}!'),
          subtitle: tr('اقرأ اللغز تحت', 'Read the riddle below'),
          icon: Icons.celebration_rounded,
        ));
      case HuntScanStatus.finished:
        bannerHaptic(BannerTone.ok);
        setState(() {
          _shown = r.code;
          _showHint = false;
          _party = true;
          _banner = null;
        });
      case HuntScanStatus.again:
        setState(() {
          _shown = r.code;
          _showHint = false;
        });
        _flash(ScanBanner(
          BannerTone.warn,
          tr('المحطة ${arDigits(r.code!.n)} لقيتها من قبل',
              'You already found station ${r.code!.n}'),
          subtitle: tr('هاد لغزها مرة ثانية', "Here's its riddle again"),
          icon: Icons.replay_rounded,
        ));
      case HuntScanStatus.tooEarly:
        _flash(ScanBanner(
          BannerTone.warn,
          tr('لسا! لازم تلاقي المحطة ${arDigits(r.need)} أول',
              'Not yet! Find station ${r.need} first'),
          subtitle: tr('هاي المحطة ${arDigits(r.code!.n)}، رجّعها مكانها',
              'This is station ${r.code!.n}, put it back'),
          icon: Icons.hourglass_top_rounded,
        ));
      case HuntScanStatus.otherHunt:
        _flash(ScanBanner(
          BannerTone.bad,
          tr('هاد الرمز من لعبة ثانية', 'This code is from another hunt'),
          icon: Icons.block_rounded,
        ));
      case HuntScanStatus.notHunt:
        _flash(ScanBanner(
          BannerTone.bad,
          tr('هاد مش رمز من لعبة الكنز', "That's not a treasure hunt code"),
          icon: Icons.qr_code_2_rounded,
        ));
    }
  }

  Future<void> _reset() async {
    final ok = await confirmAction(
      context,
      title: tr('نبدأ من الأول؟', 'Start over?'),
      body: tr('رح ننسى المحطات اللي لقيتها.', 'Found stations will be cleared.'),
      confirm: tr('ابدأ من الأول', 'Start over'),
    );
    if (!ok || !mounted) return;
    await _store.resetProgress(widget.huntId);
    if (mounted) {
      setState(() {
        _shown = null;
        _party = false;
        _banner = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, scanner) {
          final h = _store.byId(widget.huntId);
          if (h == null) {
            return SafeArea(
                child: ScreenHeader(title: tr('لعبة الكنز', 'Treasure hunt')));
          }
          final p = _store.progress(h.id);
          return Stack(
            children: [
              Column(
                children: [
                  Expanded(
                    flex: 11,
                    child: Stack(fit: StackFit.expand, children: [
                      scanner!,
                      SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(16, 8, 76, 0),
                          child: Row(children: [
                            IconBtn(
                              icon: isEn
                                  ? Icons.arrow_back_rounded
                                  : Icons.arrow_forward_rounded,
                              label: tr('رجوع', 'Back'),
                              onTap: () => Navigator.of(context).maybePop(),
                            ),
                            SizedBox(width: 8),
                            IconBtn(
                              icon: Icons.restart_alt_rounded,
                              label: tr('ابدأ من الأول', 'Start over'),
                              onTap: _reset,
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(_huntTitle(h),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ]),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 14,
                        child: AnimatedSwitcher(
                          duration: Duration(milliseconds: 220),
                          child: _banner == null
                              ? SizedBox(
                                  key: ValueKey('none'),
                                  width: double.infinity)
                              : ScanBannerCard(
                                  key: ValueKey(_bannerGen),
                                  banner: _banner!),
                        ),
                      ),
                    ]),
                  ),
                  Expanded(flex: 9, child: _panel(h, p)),
                ],
              ),
              if (_party)
                Positioned.fill(
                  child: _Celebration(
                    message: _shown?.riddle ?? '',
                    onClose: () => setState(() => _party = false),
                  ),
                ),
            ],
          );
        },
        child: CodeScanner(onCode: _onCode),
      ),
    );
  }

  Widget _panel(TreasureHunt h, HuntProgress? p) {
    final found = p?.found ?? const <int>{};
    final shownN = _shown?.n ?? (p?.lastN ?? 0);
    final riddle = _shown?.riddle ?? p?.lastRiddle ?? '';
    final hint = _shown?.hint ??
        (shownN > 0 && shownN <= h.total ? h.stations[shownN - 1].hint : '');
    final finished = p?.finished ?? false;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.s1,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 16),
          children: [
            _Dots(total: h.total, found: found, current: shownN),
            SizedBox(height: 8),
            Text(
              finished
                  ? tr('لقيت الكنز! 🏆', 'Treasure found! 🏆')
                  : tr('لقيت ${arDigits(found.length)} من ${arDigits(h.total)}',
                      'Found ${found.length} of ${h.total}'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.mut),
            ),
            SizedBox(height: 14),
            if (riddle.isEmpty && shownN == 0)
              _riddleCard(
                label: tr('أول دليل', 'First clue'),
                text: h.startClue.trim().isEmpty
                    ? tr('دوّر على المحطة ١ وامسحها!',
                        'Find station 1 and scan it!')
                    : h.startClue,
                hint: '',
              )
            else
              _riddleCard(
                label: shownN == h.total
                    ? tr('الكنز 🏆', 'The treasure 🏆')
                    : tr('لغز المحطة ${arDigits(shownN)}',
                        'Riddle of station $shownN'),
                text: riddle,
                hint: hint,
              ),
          ],
        ),
      ),
    );
  }

  Widget _riddleCard(
          {required String label, required String text, required String hint}) =>
      Container(
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.limeSoft,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.limeLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accent)),
            SizedBox(height: 6),
            Text(text,
                style: TextStyle(
                    fontSize: 19,
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.tx)),
            if (hint.isNotEmpty) ...[
              SizedBox(height: 8),
              _showHint
                  ? Text('💡 $hint',
                      style: TextStyle(fontSize: 15, color: AppColors.tx2))
                  : TextButton.icon(
                      onPressed: () => setState(() => _showHint = true),
                      icon: Icon(Icons.lightbulb_outline_rounded, size: 18),
                      label: Text(tr('بدك تلميح؟', 'Need a hint?')),
                    ),
            ],
          ],
        ),
      );
}

/// نقاط التقدّم: وحدة لكل محطة.
class _Dots extends StatelessWidget {
  const _Dots({required this.total, required this.found, required this.current});
  final int total;
  final Set<int> found;
  final int current;

  @override
  Widget build(BuildContext context) => Semantics(
        label: tr('لقيت ${arDigits(found.length)} من ${arDigits(total)}',
            'Found ${found.length} of $total'),
        child: ExcludeSemantics(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 1; i <= total; i++)
                AnimatedContainer(
                  duration: Duration(milliseconds: 250),
                  width: total > 14 ? 20 : 28,
                  height: total > 14 ? 20 : 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: found.contains(i) ? AppColors.lime : AppColors.s3,
                    border: i == current
                        ? Border.all(color: AppColors.accent, width: 2)
                        : null,
                  ),
                  child: Text(arDigits(i),
                      style: TextStyle(
                          fontSize: total > 14 ? 9.5 : 12,
                          fontWeight: FontWeight.w700,
                          color: found.contains(i)
                              ? AppColors.onLime
                              : AppColors.mut)),
                ),
            ],
          ),
        ),
      );
}

/// احتفال صغير لما يلاقوا الكنز: قصاصات ملونة بتنزل.
class _Celebration extends StatefulWidget {
  const _Celebration({required this.message, required this.onClose});
  final String message;
  final VoidCallback onClose;

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: Duration(milliseconds: 2600))
    ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: widget.onClose,
        child: ColoredBox(
          color: Colors.black.withValues(alpha: .6),
          child: Stack(fit: StackFit.expand, children: [
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, __) =>
                    CustomPaint(painter: _ConfettiPainter(_c.value)),
              ),
            ),
            Center(
              child: ScaleTransition(
                scale: CurvedAnimation(
                    parent: _c,
                    curve: Interval(0, .35, curve: Curves.elasticOut)),
                child: Container(
                  margin: EdgeInsets.all(28),
                  padding: EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.s1,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('🏆', style: TextStyle(fontSize: 64)),
                      SizedBox(height: 8),
                      Text(tr('لقيت الكنز!', 'You found the treasure!'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: AppColors.tx)),
                      if (widget.message.trim().isNotEmpty) ...[
                        SizedBox(height: 10),
                        Text(widget.message,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 17,
                                height: 1.5,
                                color: AppColors.tx2)),
                      ],
                      SizedBox(height: 18),
                      PrimaryButton(
                          label: tr('يا سلام!', 'Yay!'),
                          onTap: widget.onClose),
                    ],
                  ),
                ),
              ),
            ),
          ]),
        ),
      );
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);
  final double t;

  static const _colors = [
    Color(0xFFC8F23C),
    Color(0xFFF5C451),
    Color(0xFF5B8DEF),
    Color(0xFFE5654B),
    Color(0xFFB06AE0),
    Color(0xFF29B6A6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7);
    final paint = Paint();
    for (var i = 0; i < 70; i++) {
      final x0 = rnd.nextDouble() * size.width;
      final delay = rnd.nextDouble() * .35;
      final speed = .7 + rnd.nextDouble() * .6;
      final p = ((t - delay) / (1 - delay)).clamp(0.0, 1.0);
      if (p <= 0) continue;
      final y = -20 + p * speed * (size.height + 40);
      final x = x0 + math.sin(p * 8 + i) * 18;
      paint.color = _colors[i % _colors.length]
          .withValues(alpha: (1 - p * .6).clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p * 10 + i);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: 10, height: 6),
              Radius.circular(2)),
          paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
