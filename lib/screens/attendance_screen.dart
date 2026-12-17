import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../data/attendance_store.dart';
import '../data/card_image.dart';
import '../data/sheet_import.dart';
import '../data/sheet_pdf.dart';
import '../data/pro.dart';
import 'paywall_screen.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/event_kit.dart';

String _date(DateTime d) => arDigits('${d.day}/${d.month}/${d.year}');

/// "حضر ١٢ من ٤٠"
String attendedOf(AttendanceEvent e) => tr(
    'حضر ${arDigits(e.attendedCount)} من ${arDigits(e.guests.length)}',
    '${e.attendedCount} of ${e.guests.length} arrived');

void _push(BuildContext context, Widget page) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => page));

/// الحضور: قائمة الفعاليات.
class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final _store = AttendanceStore.instance;

  @override
  void initState() {
    super.initState();
    unawaited(_store.ensureLoaded());
  }

  Future<void> _create() async {
    final r = await showEventSheet(context);
    if (r == null || !mounted) return;
    final e = await _store.create(r.$1, r.$2);
    if (mounted) _push(context, EventScreen(eventId: e.id));
  }

  Future<void> _delete(AttendanceEvent e) async {
    final ok = await confirmAction(
      context,
      title: tr('نحذف الفعالية؟', 'Delete this event?'),
      body: tr(
          '«${e.name}» وكل ضيوفها (${arDigits(e.guests.length)}) رح ينحذفوا، والتذاكر المطبوعة ما رح تشتغل بعدها.',
          '"${e.name}" and its ${e.guests.length} guests will be deleted, and printed tickets will stop working.'),
      confirm: tr('احذف', 'Delete'),
    );
    if (ok) await _store.delete(e.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: tr('الحضور', 'Attendance'),
              subtitle: tr('تذاكر QR واستقبال الضيوف عالباب',
                  'QR tickets and check-in at the door'),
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
                  final events = _store.events;
                  if (events.isEmpty) {
                    return SingleChildScrollView(
                      child: EmptyState(
                        icon: Icons.how_to_reg_outlined,
                        title: tr('ما في فعاليات لسا', 'No events yet'),
                        body: tr(
                            'أنشئ فعالية، ضيف أسماء الضيوف (أو من ملف إكسل)، اطبع التذاكر، وعالباب امسح كل تذكرة وشوف مين وصل.',
                            'Create an event, add guests (or import from Excel), print the tickets, then scan each one at the door.'),
                      ),
                    );
                  }
                  return ListView(
                    padding: EdgeInsets.fromLTRB(16, 6, 16, 16),
                    children: [
                      for (final e in events)
                        _EventCard(
                          event: e,
                          onTap: () =>
                              _push(context, EventScreen(eventId: e.id)),
                          onDelete: () => _delete(e),
                        ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: PrimaryButton(
                label: tr('فعالية جديدة', 'New event'),
                icon: Icons.add_rounded,
                iconFirst: true,
                onTap: _create,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard(
      {required this.event, required this.onTap, required this.onDelete});
  final AttendanceEvent event;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final total = e.guests.length;
    return Padding(
      padding: EdgeInsets.only(bottom: 10),
      child: Tap(
        onTap: onTap,
        onLongPress: onDelete,
        semanticLabel: e.name,
        child: Container(
          padding: EdgeInsetsDirectional.fromSTEB(14, 12, 6, 14),
          decoration: BoxDecoration(
            color: AppColors.s1,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.limeSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.event_available_rounded,
                    color: AppColors.accent),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.name.isEmpty ? tr('فعالية', 'Event') : e.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.tx)),
                    SizedBox(height: 2),
                    Text('${_date(e.date)} · ${attendedOf(e)}',
                        style: TextStyle(fontSize: 12.5, color: AppColors.mut)),
                    SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: total == 0 ? 0 : e.attendedCount / total,
                        minHeight: 6,
                        backgroundColor: AppColors.s3,
                        color: AppColors.lime,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: tr('احذف', 'Delete'),
                icon: Icon(Icons.delete_outline_rounded, color: AppColors.mut),
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// نافذة اسم الفعالية وتاريخها. بترجع (الاسم، التاريخ) أو null.
Future<(String, DateTime)?> showEventSheet(BuildContext context,
    {AttendanceEvent? edit}) {
  return showModalBottomSheet<(String, DateTime)>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (_) => _EventSheet(edit: edit),
  );
}

class _EventSheet extends StatefulWidget {
  const _EventSheet({this.edit});
  final AttendanceEvent? edit;

  @override
  State<_EventSheet> createState() => _EventSheetState();
}

class _EventSheetState extends State<_EventSheet> {
  late final _name = TextEditingController(text: widget.edit?.name ?? '');
  late DateTime _day = widget.edit?.date ?? DateTime.now();
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 5),
    );
    if (d != null) setState(() => _day = d);
  }

  void _done() {
    final n = _name.text.trim();
    if (n.isEmpty) {
      setState(() => _tried = true);
      return;
    }
    Navigator.pop(context, (n, _day));
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                  widget.edit == null
                      ? tr('فعالية جديدة', 'New event')
                      : tr('تعديل الفعالية', 'Edit event'),
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tx)),
              SizedBox(height: 14),
              TextField(
                controller: _name,
                autofocus: widget.edit == null,
                maxLength: 60,
                buildCounter: arCounter,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _done(),
                onChanged: (_) {
                  if (_tried) setState(() {});
                },
                style: TextStyle(color: AppColors.tx, fontSize: 16),
                decoration: fieldDecoration(
                        hint: tr('اسم الفعالية، مثلًا: حفلة التخرّج',
                            'Event name, e.g. Graduation party'))
                    .copyWith(
                  errorText: _tried && _name.text.trim().isEmpty
                      ? tr('اكتب اسم للفعالية', 'Type a name for the event')
                      : null,
                ),
              ),
              SizedBox(height: 6),
              Tap(
                onTap: _pickDate,
                semanticLabel: tr('التاريخ', 'Date'),
                child: Container(
                  height: 54,
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: AppColors.s1,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.line2),
                  ),
                  child: Row(children: [
                    Icon(Icons.calendar_month_outlined,
                        color: AppColors.mut, size: 20),
                    SizedBox(width: 10),
                    Text(tr('التاريخ', 'Date'),
                        style: TextStyle(color: AppColors.mut, fontSize: 14)),
                    Spacer(),
                    Text(_date(_day),
                        style: TextStyle(
                            color: AppColors.tx,
                            fontSize: 15,
                            fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
              SizedBox(height: 18),
              PrimaryButton(
                label: widget.edit == null
                    ? tr('أنشئ الفعالية', 'Create event')
                    : tr('احفظ', 'Save'),
                onTap: _done,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── صفحة الفعالية ─────────────────────────

enum _Filter { all, came, waiting }

/// صفحة فعالية وحدة: الضيوف، العدّاد، الطباعة، والمسح عالباب.
class EventScreen extends StatefulWidget {
  const EventScreen({super.key, required this.eventId});
  final String eventId;

  @override
  State<EventScreen> createState() => _EventScreenState();
}

class _EventScreenState extends State<EventScreen> {
  final _store = AttendanceStore.instance;
  final _search = TextEditingController();
  _Filter _filter = _Filter.all;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_store.ensureLoaded());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  AttendanceEvent? get _event => _store.byId(widget.eventId);

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } catch (_) {
      if (mounted) {
        showToast(context,
            tr('صار خطأ، جرّب مرة ثانية', 'Something went wrong, try again'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _added(int parsed, int added) {
    if (!mounted) return;
    if (parsed == 0) {
      showToast(context, tr('ما لقينا أسماء', 'No names found'));
    } else if (added < parsed) {
      showToast(
          context,
          tr('انضاف ${arDigits(added)} بس، الحد ${arDigits(kMaxGuests)} ضيف بالفعالية',
              'Only $added added; the limit is $kMaxGuests guests per event'));
    } else {
      showToast(context,
          tr('انضاف ${arDigits(added)} ضيف', '$added guests added'));
    }
  }

  Future<void> _typeNames() async {
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => _NamesSheet(),
    );
    if (text == null || !mounted) return;
    final e = _event;
    if (e == null) return;
    final guests = guestsFromLines(text,
        usedIds: {for (final g in e.guests) g.ticketId});
    final added = await _store.addGuests(e.id, guests);
    _added(guests.length, added);
  }

  Future<void> _importFile() async {
    if (!await requirePro(context, ProFeature.attendance) || !mounted) return;
    final picked = await pickSheet(context);
    if (picked == null || !mounted) return;
    final guests = await showModalBottomSheet<List<Guest>>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => _ImportGuestsSheet(picked: picked),
    );
    if (guests == null || !mounted) return;
    final added = await _store.addGuests(widget.eventId, guests);
    _added(guests.length, added);
  }

  Future<void> _tickets(BuildContext btn, {required bool share}) async {
    final e = _event;
    if (e == null) return;
    if (e.guests.isEmpty) {
      showToast(context, tr('ضيف أسماء أول', 'Add guests first'));
      return;
    }
    final origin = originOf(btn);
    await _run(() async {
      final pdf = await buildTicketsPdf(e, e.guests,
          kit: PdfTextKit(scale: e.guests.length > 200 ? 3 : 4));
      if (!mounted) return;
      final name = safeFileName('${tr('تذاكر', 'tickets')} ${e.name}', 'tickets');
      if (share) {
        await sharePdf(context, pdf, '$name.pdf', origin: origin);
      } else {
        await printPdf(context, pdf, name);
      }
    });
  }

  Future<void> _exportCsv(BuildContext btn) => _export(btn, excel: false);

  Future<void> _export(BuildContext btn, {required bool excel}) async {
    final e = _event;
    if (e == null) return;
    if (e.guests.isEmpty) {
      showToast(context, tr('ما في ضيوف لسا', 'No guests yet'));
      return;
    }
    final origin = originOf(btn);
    if (!await requirePro(context, ProFeature.attendance) || !mounted) return;
    final base = safeFileName('${tr('حضور', 'attendance')} ${e.name}', 'attendance');
    if (excel) {
      await shareBytes(context, attendanceXlsx(e),
          fileName: '$base.xlsx',
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          origin: origin);
      return;
    }
    final bytes = utf8.encode(attendanceCsv(e));
    await shareBytes(context, bytes,
        fileName: '$base.csv', mimeType: 'text/csv', origin: origin);
  }

  /// تذاكر مرقّمة بالعدد (بدون أسماء). المجاني لحد kFreeNumberedTickets.
  Future<void> _byCount() async {
    final e = _event;
    if (e == null) return;
    final r = await showModalBottomSheet<(int, String)>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => _CountSheet(room: kMaxGuests - e.guests.length),
    );
    if (r == null || !mounted) return;
    final (n, label) = r;
    if (n > kFreeNumberedTickets &&
        !await requirePro(context, ProFeature.attendance)) {
      return;
    }
    final now = _event;
    if (now == null || !mounted) return;
    final guests = numberedGuests(n,
        label: label,
        start: now.guests.length + 1,
        usedIds: {for (final g in now.guests) g.ticketId});
    final added = await _store.addGuests(now.id, guests);
    _added(guests.length, added);
  }

  Future<void> _shareTicket(Guest g, Rect? origin) async {
    final e = _event;
    if (e == null) return;
    await _run(() async {
      final png = await renderTicketPng(e, g);
      if (png == null || !mounted) return;
      await shareBytes(context, png,
          fileName: '${safeFileName(g.name, 'ticket')}_${g.ticketId}.png',
          mimeType: 'image/png',
          text: tr('تذكرتك لـ«${e.name}». ورجيها عالباب.',
              'Your ticket for "${e.name}". Show it at the door.'),
          origin: origin);
    });
  }

  Future<void> _toggle(Guest g) async {
    if (g.attended) {
      final ok = await confirmAction(
        context,
        title: tr('نلغي حضور ${g.name}؟', 'Undo check-in for ${g.name}?'),
        body: tr('رح يرجع «لسا ما وصل» وبتقدر تمسح تذكرته من جديد.',
            "They'll be marked as not arrived, and the ticket can be scanned again."),
        confirm: tr('ألغي الحضور', 'Undo'),
      );
      if (!ok) return;
    }
    await _store.setAttended(widget.eventId, g.ticketId, !g.attended);
  }

  Future<void> _guestMenu(Guest g) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(g.name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: AppColors.tx)),
              SizedBox(height: 4),
              Text(
                [
                  if (g.phone.isNotEmpty) g.phone,
                  g.ticketId,
                  g.attended
                      ? tr('وصل الساعة ${timeLabel(g.checkedInAt!)}',
                          'Arrived at ${timeLabel(g.checkedInAt!)}')
                      : tr('لسا ما وصل', 'Not arrived yet'),
                ].join(' · '),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.mut),
              ),
              SizedBox(height: 16),
              PrimaryButton(
                label: tr('شارك التذكرة كصورة', 'Share ticket image'),
                icon: Icons.ios_share_rounded,
                iconFirst: true,
                onTap: () => Navigator.pop(c, 'share'),
              ),
              SizedBox(height: 10),
              SecondaryButton(
                label: g.attended
                    ? tr('ألغي الحضور', 'Undo check-in')
                    : tr('سجّل حضوره يدويًا', 'Check in manually'),
                icon: g.attended
                    ? Icons.undo_rounded
                    : Icons.check_circle_outline_rounded,
                onTap: () => Navigator.pop(c, 'toggle'),
              ),
              SizedBox(height: 10),
              SecondaryButton(
                label: tr('احذف الضيف', 'Remove guest'),
                icon: Icons.delete_outline_rounded,
                onTap: () => Navigator.pop(c, 'delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'share':
        await _shareTicket(g, originOf(context));
      case 'toggle':
        await _toggle(g);
      case 'delete':
        final ok = await confirmAction(
          context,
          title: tr('نحذف ${g.name}؟', 'Remove ${g.name}?'),
          body: tr('تذكرته رح توقف تشتغل عالباب.',
              'Their ticket will stop working at the door.'),
          confirm: tr('احذف', 'Remove'),
        );
        if (ok) await _store.removeGuest(widget.eventId, g.ticketId);
    }
  }

  Future<void> _more() async {
    final e = _event;
    if (e == null) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.edit_outlined),
              title: Text(tr('غيّر الاسم أو التاريخ', 'Edit name or date')),
              onTap: () => Navigator.pop(c, 'edit'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline_rounded,
                  color: AppColors.danger),
              title: Text(tr('احذف الفعالية', 'Delete event'),
                  style: TextStyle(color: AppColors.danger)),
              onTap: () => Navigator.pop(c, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'edit') {
      final r = await showEventSheet(context, edit: e);
      if (r != null) await _store.update(e.copyWith(name: r.$1, date: r.$2));
    } else if (action == 'delete') {
      final ok = await confirmAction(
        context,
        title: tr('نحذف الفعالية؟', 'Delete this event?'),
        body: tr(
            '«${e.name}» وكل ضيوفها (${arDigits(e.guests.length)}) رح ينحذفوا، والتذاكر المطبوعة ما رح تشتغل بعدها.',
            '"${e.name}" and its ${e.guests.length} guests will be deleted, and printed tickets will stop working.'),
        confirm: tr('احذف', 'Delete'),
      );
      if (ok && mounted) {
        Navigator.of(context).pop();
        await _store.delete(e.id);
      }
    }
  }

  void _openCheckIn() {
    final e = _event;
    if (e == null) return;
    if (e.guests.isEmpty) {
      showToast(context, tr('ضيف أسماء أول', 'Add guests first'));
      return;
    }
    _push(context, CheckInScreen(eventId: e.id));
  }

  List<Guest> _visible(AttendanceEvent e) {
    final q = _search.text.trim().toLowerCase();
    return [
      for (final g in e.guests)
        if ((_filter == _Filter.all ||
                (_filter == _Filter.came) == g.attended) &&
            (q.isEmpty ||
                g.name.toLowerCase().contains(q) ||
                g.phone.contains(q) ||
                g.ticketId.toLowerCase().contains(q)))
          g,
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _store,
          builder: (context, _) {
            final e = _event;
            if (e == null) {
              return Column(children: [
                ScreenHeader(title: tr('الفعالية', 'Event')),
                Expanded(
                  child: Center(
                    child: _store.loaded
                        ? Text(tr('الفعالية مش موجودة', 'Event not found'),
                            style: TextStyle(color: AppColors.mut))
                        : CircularProgressIndicator(color: AppColors.accent),
                  ),
                ),
              ]);
            }
            final guests = _visible(e);
            return Column(
              children: [
                ScreenHeader(
                  title: e.name,
                  subtitle: _date(e.date),
                  busy: _busy,
                  trailing: [
                    IconBtn(
                      icon: Icons.more_horiz_rounded,
                      label: tr('خيارات', 'Options'),
                      onTap: _more,
                    ),
                  ],
                ),
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(child: _hero(e)),
                      SliverToBoxAdapter(child: _actions()),
                      if (e.guests.isNotEmpty)
                        SliverToBoxAdapter(child: _searchBar(e)),
                      if (e.guests.isEmpty)
                        SliverToBoxAdapter(
                          child: EmptyState(
                            icon: Icons.group_add_outlined,
                            title: tr('ما في ضيوف لسا', 'No guests yet'),
                            body: tr(
                                'اكتب الأسماء بإيدك أو جيبها من ملف إكسل. كل ضيف إله تذكرة برمز خاص فيه.',
                                'Type names or import them from Excel. Each guest gets a ticket with its own code.'),
                          ),
                        )
                      else if (guests.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(28),
                            child: Text(tr('ما في نتائج', 'No results'),
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.mut)),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                          sliver: SliverList.builder(
                            itemCount: guests.length,
                            itemBuilder: (context, i) => _GuestRow(
                              guest: guests[i],
                              onTap: () => _guestMenu(guests[i]),
                              onToggle: () => _toggle(guests[i]),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _hero(AttendanceEvent e) {
    final total = e.guests.length;
    final left = total - e.attendedCount;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(attendedOf(e),
              style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: AppColors.tx,
                  height: 1.3)),
          SizedBox(height: 4),
          Text(
              total == 0
                  ? tr('ضيف الأسماء وبعدين اطبع التذاكر',
                      'Add names, then print the tickets')
                  : left == 0
                      ? tr('وصل الكل 🎉', 'Everyone is here 🎉')
                      : tr('لسا ${arDigits(left)} ما وصلوا',
                          '$left still to arrive'),
              style: TextStyle(fontSize: 14, color: AppColors.mut)),
          SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : e.attendedCount / total,
              minHeight: 10,
              backgroundColor: AppColors.s3,
              color: AppColors.lime,
            ),
          ),
          SizedBox(height: 16),
          PrimaryButton(
            label: tr('ابدأ استقبال الضيوف', 'Start check-in'),
            icon: Icons.qr_code_scanner_rounded,
            iconFirst: true,
            onTap: _openCheckIn,
          ),
        ],
      ),
    );
  }

  Widget _actions() {
    Widget btn(String label, IconData icon, void Function(BuildContext) f) =>
        Expanded(
          child: Builder(
            builder: (b) => SecondaryButton(
              label: label,
              icon: icon,
              height: 50,
              onTap: _busy ? null : () => f(b),
            ),
          ),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(children: [
        Row(children: [
          btn(tr('اكتب أسماء', 'Type names'), Icons.edit_note_rounded,
              (_) => _typeNames()),
          SizedBox(width: 10),
          btn(tr('من ملف إكسل', 'From Excel'), Icons.upload_file_rounded,
              (_) => _importFile()),
        ]),
        SizedBox(height: 10),
        Row(children: [
          btn(tr('اطبع التذاكر', 'Print tickets'), Icons.print_rounded,
              (b) => _tickets(b, share: false)),
          SizedBox(width: 10),
          btn(tr('شارك التذاكر', 'Share tickets'), Icons.picture_as_pdf_outlined,
              (b) => _tickets(b, share: true)),
        ]),
        SizedBox(height: 10),
        Row(children: [
          btn(tr('تذاكر بالعدد', 'Tickets by count'),
              Icons.confirmation_number_outlined, (_) => _byCount()),
        ]),
        SizedBox(height: 10),
        Row(children: [
          btn(tr('الحضور إكسل', 'Attendance Excel'), Icons.table_view_outlined,
              (b) => _export(b, excel: true)),
          SizedBox(width: 10),
          btn(tr('الحضور CSV', 'Attendance CSV'), Icons.description_outlined,
              _exportCsv),
        ]),
      ]),
    );
  }

  Widget _searchBar(AttendanceEvent e) => Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              style: TextStyle(color: AppColors.tx, fontSize: 15),
              decoration: fieldDecoration(
                hint: tr('دوّر على اسم أو رقم', 'Search a name or number'),
                prefix: Icon(Icons.search_rounded, color: AppColors.mut),
              ),
            ),
            SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              PickChip(
                label: tr('الكل ${arDigits(e.guests.length)}',
                    'All ${e.guests.length}'),
                selected: _filter == _Filter.all,
                onTap: () => setState(() => _filter = _Filter.all),
              ),
              PickChip(
                label: tr('وصلوا ${arDigits(e.attendedCount)}',
                    'Arrived ${e.attendedCount}'),
                selected: _filter == _Filter.came,
                onTap: () => setState(() => _filter = _Filter.came),
              ),
              PickChip(
                label: tr('لسا ${arDigits(e.guests.length - e.attendedCount)}',
                    'Waiting ${e.guests.length - e.attendedCount}'),
                selected: _filter == _Filter.waiting,
                onTap: () => setState(() => _filter = _Filter.waiting),
              ),
            ]),
          ],
        ),
      );
}

class _GuestRow extends StatelessWidget {
  const _GuestRow(
      {required this.guest, required this.onTap, required this.onToggle});
  final Guest guest;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final g = guest;
    return Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Tap(
        onTap: onTap,
        semanticLabel: g.name,
        child: Container(
          padding: EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
          decoration: BoxDecoration(
            color: AppColors.s1,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: g.attended ? AppColors.limeLine : AppColors.line),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.tx)),
                    SizedBox(height: 2),
                    Text(
                      g.attended
                          ? '${tr('وصل', 'Arrived')} ${timeLabel(g.checkedInAt!)}${g.manual ? tr(' · يدوي', ' · manual') : ''}'
                          : [
                              if (g.phone.isNotEmpty) g.phone,
                              tr('لسا ما وصل', 'Not arrived'),
                            ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12.5,
                          color: g.attended ? AppColors.accent : AppColors.mut),
                    ),
                  ],
                ),
              ),
              Semantics(
                button: true,
                checked: g.attended,
                label: g.attended
                    ? tr('وصل، اضغط لإلغاء الحضور', 'Arrived, tap to undo')
                    : tr('سجّل الحضور', 'Check in'),
                child: IconButton(
                  onPressed: onToggle,
                  icon: Icon(
                    g.attended
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 30,
                    color: g.attended ? AppColors.accent : AppColors.dim,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// كتابة الأسماء: سطر لكل ضيف.
class _NamesSheet extends StatefulWidget {
  @override
  State<_NamesSheet> createState() => _NamesSheetState();
}

class _NamesSheetState extends State<_NamesSheet> {
  final _ctl = TextEditingController();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  int get _count => _ctl.text
      .split(RegExp(r'[\r\n]+'))
      .where((l) => l.trim().isNotEmpty)
      .length;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('اكتب أسماء الضيوف', 'Type guest names'),
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tx)),
              SizedBox(height: 4),
              Text(
                  tr('سطر لكل ضيف. الرقم اختياري بعد فاصلة.',
                      'One guest per line. Phone is optional after a comma.'),
                  style: TextStyle(fontSize: 13, color: AppColors.mut)),
              SizedBox(height: 12),
              TextField(
                controller: _ctl,
                autofocus: true,
                minLines: 6,
                maxLines: 12,
                onChanged: (_) => setState(() {}),
                style:
                    TextStyle(color: AppColors.tx, fontSize: 15, height: 1.5),
                decoration: fieldDecoration(
                    hint: tr('أحمد علي، 0791234567\nسارة محمود\nعمر',
                        'Ahmad Ali, 0791234567\nSara\nOmar')),
              ),
              SizedBox(height: 16),
              PrimaryButton(
                label: _count == 0
                    ? tr('ضيف', 'Add')
                    : tr('ضيف ${arDigits(_count)}', 'Add $_count'),
                onTap: _count == 0 ? null : () => Navigator.pop(context, _ctl.text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// كم تذكرة بدنا (بدون أسماء).
const kFreeNumberedTickets = 10;

class _CountSheet extends StatefulWidget {
  const _CountSheet({required this.room});
  final int room;

  @override
  State<_CountSheet> createState() => _CountSheetState();
}

class _CountSheetState extends State<_CountSheet> {
  final _n = TextEditingController(text: '50');
  final _label = TextEditingController(text: tr('تذكرة', 'Ticket'));

  @override
  void dispose() {
    _n.dispose();
    _label.dispose();
    super.dispose();
  }

  int get _count =>
      (int.tryParse(westernDigits(_n.text.trim())) ?? 0).clamp(0, widget.room);

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final pro = Pro.instance.isPro;
    final n = _count;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('تذاكر بالعدد', 'Tickets by count'),
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tx)),
              SizedBox(height: 4),
              Text(
                  tr('كل تذكرة إلها رمز خاص فيها ورقم. عالباب كل رمز بيدخل مرة وحدة بس.',
                      'Each ticket gets its own code and number. At the door every code gets in once.'),
                  style: TextStyle(fontSize: 13, color: AppColors.mut)),
              SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final v in [20, 50, 100, 200, 500])
                  if (v <= widget.room)
                    PickChip(
                      label: arDigits('$v'),
                      selected: n == v,
                      onTap: () => setState(() => _n.text = '$v'),
                    ),
              ]),
              SizedBox(height: 12),
              TextField(
                controller: _n,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                style: TextStyle(color: AppColors.tx, fontSize: 18),
                decoration: fieldDecoration(hint: tr('العدد', 'How many')),
              ),
              SizedBox(height: 10),
              TextField(
                controller: _label,
                style: TextStyle(color: AppColors.tx, fontSize: 15),
                decoration: fieldDecoration(
                    hint: tr('الكلمة قبل الرقم: تذكرة، مقعد، VIP',
                        'Word before the number: Ticket, Seat, VIP')),
              ),
              if (!pro) ...[
                SizedBox(height: 10),
                Row(children: [
                  ProBadge(small: true),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                        tr('لحد ${arDigits(kFreeNumberedTickets)} تذاكر ببلاش، وأكثر من هيك مع برو',
                            'Up to $kFreeNumberedTickets tickets free, more with Pro'),
                        style: TextStyle(fontSize: 12.5, color: AppColors.mut)),
                  ),
                ]),
              ],
              SizedBox(height: 16),
              PrimaryButton(
                label: n == 0
                    ? tr('اعمل التذاكر', 'Make tickets')
                    : tr('اعمل ${arDigits(n)} تذكرة', 'Make $n tickets'),
                onTap: n == 0
                    ? null
                    : () => Navigator.pop(context, (n, _label.text)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// اختيار عمود الأسماء (والهاتف) من ملف.
class _ImportGuestsSheet extends StatefulWidget {
  const _ImportGuestsSheet({required this.picked});
  final PickedSheet picked;

  @override
  State<_ImportGuestsSheet> createState() => _ImportGuestsSheetState();
}

class _ImportGuestsSheetState extends State<_ImportGuestsSheet> {
  late final SheetTable _t = widget.picked.table;
  late bool _header = _t.looksLikeHeader;
  late int _nameCol;
  late int _phoneCol;

  @override
  void initState() {
    super.initState();
    _guess();
  }

  void _guess() {
    final n = _t.guessColumn(['name', 'الاسم', 'اسم', 'الضيف'], header: _header);
    _nameCol = n < 0 ? 0 : n;
    final p = _t.guessColumn(
        ['phone', 'mobile', 'الهاتف', 'هاتف', 'موبايل', 'جوال', 'رقم'],
        header: _header);
    _phoneCol = p == _nameCol ? -1 : p;
  }

  List<Guest> get _guests => guestsFromTable(_t,
      header: _header, nameCol: _nameCol, phoneCol: _phoneCol);

  @override
  Widget build(BuildContext context) {
    final names = _t.columnNames(
        header: _header, fallback: (n) => tr('عمود ${arDigits(n)}', 'Column $n'));
    final count = _guests.length;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('ضيوف من ملف', 'Guests from a file'),
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.tx)),
            Text(widget.picked.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: AppColors.mut)),
            SizedBox(height: 10),
            SwitchRow(
              label: tr('أول سطر عناوين', 'First row is headers'),
              value: _header,
              onChanged: (v) => setState(() => _header = v),
            ),
            SizedBox(height: 8),
            Text(tr('عمود الأسماء', 'Name column'),
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.tx2)),
            SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var c = 0; c < names.length; c++)
                PickChip(
                  label: names[c],
                  selected: c == _nameCol,
                  onTap: () => setState(() {
                    _nameCol = c;
                    if (_phoneCol == c) _phoneCol = -1;
                  }),
                ),
            ]),
            if (names.length > 1) ...[
              SizedBox(height: 12),
              Text(tr('عمود الهاتف (اختياري)', 'Phone column (optional)'),
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.tx2)),
              SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                PickChip(
                  label: tr('بدون', 'None'),
                  selected: _phoneCol < 0,
                  onTap: () => setState(() => _phoneCol = -1),
                ),
                for (var c = 0; c < names.length; c++)
                  if (c != _nameCol)
                    PickChip(
                      label: names[c],
                      selected: c == _phoneCol,
                      onTap: () => setState(() => _phoneCol = c),
                    ),
              ]),
            ],
            SizedBox(height: 12),
            SheetPreview(
              table: _t,
              header: _header,
              highlight: {_nameCol, if (_phoneCol >= 0) _phoneCol},
              maxRows: 5,
            ),
            if (count > kMaxGuests)
              NoteLine(tr(
                  'الحد ${arDigits(kMaxGuests)} ضيف بالفعالية، فرح ينضاف أول ${arDigits(kMaxGuests)} بس.',
                  'The limit is $kMaxGuests guests per event; only the first $kMaxGuests will be added.')),
            if (count == 0)
              NoteLine(
                  tr('العمود اللي اخترته فاضي.', 'The chosen column is empty.'),
                  danger: true),
            SizedBox(height: 16),
            PrimaryButton(
              label: tr('ضيف ${arDigits(count)} اسم', 'Add $count names'),
              onTap: count == 0 ? null : () => Navigator.pop(context, _guests),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── المسح عالباب ─────────────────────────

/// شاشة استقبال الضيوف: كاميرا بملء الشاشة، ورسالة كبيرة بعد كل تذكرة.
class CheckInScreen extends StatefulWidget {
  const CheckInScreen({super.key, required this.eventId});
  final String eventId;

  @override
  State<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends State<CheckInScreen> {
  final _store = AttendanceStore.instance;
  ScanBanner? _banner;
  int _bannerGen = 0;
  Timer? _hide;

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  Future<void> _onCode(String raw) async {
    final r = await _store.checkIn(widget.eventId, raw);
    if (!mounted) return;
    final e = _store.byId(widget.eventId);
    final name = r.guest?.name ?? r.ticketName;
    final banner = switch (r.status) {
      CheckInStatus.welcome => ScanBanner(
          BannerTone.ok,
          tr('أهلاً $name', 'Welcome $name'),
          subtitle: e == null ? '' : attendedOf(e),
          icon: Icons.check_circle_rounded,
        ),
      CheckInStatus.already => ScanBanner(
          BannerTone.warn,
          name,
          subtitle: r.since == null
              ? tr('دخل قبل بهالتذكرة', 'Already checked in')
              : tr('دخل قبل، الساعة ${timeLabel(r.since!)}',
                  'Already checked in at ${timeLabel(r.since!)}'),
          icon: Icons.history_rounded,
        ),
      CheckInStatus.otherEvent => ScanBanner(
          BannerTone.bad,
          tr('التذكرة مش من هالفعالية', 'Ticket is for another event'),
          subtitle: name,
          icon: Icons.block_rounded,
        ),
      CheckInStatus.unknown => ScanBanner(
          BannerTone.bad,
          tr('التذكرة مش بالقائمة', 'Ticket not on the list'),
          subtitle: name.isEmpty
              ? tr('يمكن انحذف الضيف', 'The guest may have been removed')
              : tr('$name · يمكن انحذف من القائمة',
                  '$name · may have been removed'),
          icon: Icons.person_off_outlined,
        ),
      CheckInStatus.notTicket => ScanBanner(
          BannerTone.bad,
          tr('هاد مش تذكرة', "That's not a ticket"),
          subtitle: tr('امسح تذكرة مطبوعة من رَمز',
              'Scan a ticket printed from Ramz'),
          icon: Icons.qr_code_2_rounded,
        ),
    };
    bannerHaptic(banner.tone);
    _hide?.cancel();
    setState(() {
      _banner = banner;
      _bannerGen++;
    });
    _hide = Timer(Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _banner = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.camBg,
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, child) {
          final e = _store.byId(widget.eventId);
          return Stack(
            fit: StackFit.expand,
            children: [
              child!,
              SafeArea(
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
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(e?.name ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: Duration(milliseconds: 220),
                        transitionBuilder: (c, a) => FadeTransition(
                          opacity: a,
                          child: ScaleTransition(
                              scale: Tween(begin: .92, end: 1.0).animate(a),
                              child: c),
                        ),
                        child: _banner == null
                            ? SizedBox(
                                key: ValueKey('none'),
                                width: double.infinity)
                            : ScanBannerCard(
                                key: ValueKey(_bannerGen),
                                banner: _banner!),
                      ),
                      SizedBox(height: 12),
                      if (e != null)
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 18, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .55),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(attendedOf(e),
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700)),
                        ),
                      SizedBox(height: 14),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
        child: CodeScanner(onCode: _onCode),
      ),
    );
  }
}
