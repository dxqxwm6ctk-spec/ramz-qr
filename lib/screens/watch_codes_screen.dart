import 'package:flutter/material.dart';

import '../data/history_store.dart';
import '../data/pro.dart';
import '../data/qr_item.dart';
import '../l10n.dart';
import '../native/watch_sync.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/event_kit.dart';
import '../widgets/qr_view.dart';
import 'paywall_screen.dart';

/// رموزك على Apple Watch: بتختار رموز من السجل وبتطلع عالساعة، حتى لو
/// الآيفون مش معك. المجاني رمز واحد، وبرو لحد ٨.
class WatchCodesScreen extends StatefulWidget {
  const WatchCodesScreen({super.key});

  @override
  State<WatchCodesScreen> createState() => _WatchCodesScreenState();
}

class _WatchCodesScreenState extends State<WatchCodesScreen> {
  List<String> _ids = [];
  WatchState _watch = const WatchState();
  bool _loaded = false;
  bool _busy = false;

  bool get _pro => Pro.instance.isPro;
  int get _limit => _pro ? kWatchMax : kFreeWatchCodes;

  @override
  void initState() {
    super.initState();
    Pro.instance.addListener(_onPro);
    _load();
  }

  void _onPro() => setState(() {});

  @override
  void dispose() {
    Pro.instance.removeListener(_onPro);
    super.dispose();
  }

  Future<void> _load() async {
    await HistoryStore.instance.load();
    final ids = await WatchSync.selected();
    final w = await WatchSync.state();
    if (!mounted) return;
    setState(() {
      _ids = ids.where((id) => HistoryStore.instance.byId(id) != null).toList();
      _watch = w;
      _loaded = true;
    });
  }

  Future<void> _toggle(QrItem it) async {
    final ids = [..._ids];
    if (ids.contains(it.id)) {
      ids.remove(it.id);
    } else {
      if (ids.length >= kWatchMax) {
        showToast(context, tr('أقصى إشي ${arDigits('$kWatchMax')} رموز عالساعة',
            'Up to $kWatchMax codes on the watch'));
        return;
      }
      if (ids.length >= _limit && !await requirePro(context, ProFeature.watch)) {
        return;
      }
      ids.add(it.id);
    }
    if (!mounted) return;
    setState(() => _ids = ids);
    await WatchSync.saveSelection(ids);
  }

  Future<void> _send() async {
    if (_busy) return;
    final items = [
      for (final id in _ids) HistoryStore.instance.byId(id),
    ].whereType<QrItem>().toList();
    if (items.length > _limit) {
      if (!await requirePro(context, ProFeature.watch)) return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    final ok = await WatchSync.send(items.take(_pro ? kWatchMax : kFreeWatchCodes).toList());
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(
        context,
        ok
            ? tr('انبعتوا! افتح رَمز عالساعة', 'Sent! Open Ramz on your watch')
            : tr('ما قدرنا نوصل للساعة، تأكد إنها قريبة ومفتوحة',
                "Couldn't reach the watch. Make sure it's nearby and unlocked"));
  }

  @override
  Widget build(BuildContext context) {
    final items = HistoryStore.instance.items;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(children: [
          ScreenHeader(
            title: tr('رموزك على الساعة', 'Codes on your watch'),
            subtitle: tr('افتحهم من Apple Watch بدون الجوال',
                'Show them from Apple Watch, no phone needed'),
            busy: _busy,
            trailing: [if (!_pro) ProBadge()],
          ),
          if (_loaded) _watchNote(),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(children: [
              Text(tr('اختار الرموز', 'Pick codes'),
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.tx)),
              Spacer(),
              Text(
                  tr('${arDigits('${_ids.length}')} من ${arDigits('$_limit')}',
                      '${_ids.length} of $_limit'),
                  style: TextStyle(fontSize: 13, color: AppColors.mut)),
            ]),
          ),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                          tr('لسا ما عندك رموز بالسجل. اعمل رمز أو امسح واحد.',
                              'No codes yet. Create or scan one first.'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.mut)),
                    ),
                  )
                : ListView.separated(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => SizedBox(height: 8),
                    itemBuilder: (_, i) => _row(items[i]),
                  ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: PrimaryButton(
              label: tr('ابعتهم للساعة', 'Send to watch'),
              icon: Icons.watch_outlined,
              iconFirst: true,
              onTap: _ids.isEmpty || _busy ? null : _send,
            ),
          ),
        ]),
      ),
    );
  }

  Widget _watchNote() {
    final w = _watch;
    final String? text = !w.supported || !w.paired
        ? tr('ما في Apple Watch مربوطة بهالآيفون', 'No Apple Watch is paired with this iPhone')
        : !w.installed
            ? tr('نزّل رَمز عالساعة: تطبيق Watch على الآيفون ← رَمز ← ثبّت',
                'Install Ramz on your watch: Watch app on iPhone → Ramz → Install')
            : null;
    if (text == null) return SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(children: [
        Icon(Icons.info_outline, size: 17, color: Color(0xFFF2A93B)),
        SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style: TextStyle(fontSize: 13, color: Color(0xFFF2A93B), height: 1.35)),
        ),
      ]),
    );
  }

  Widget _row(QrItem it) {
    final on = _ids.contains(it.id);
    return Tap(
      onTap: () => _toggle(it),
      semanticLabel: it.title,
      child: Container(
        padding: EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: on ? AppColors.accent : AppColors.line, width: on ? 2 : 1),
        ),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            padding: EdgeInsets.all(4),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(10)),
            child: ItemCodeView(item: it),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(it.title.isNotEmpty ? it.title : it.display,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.tx)),
              SizedBox(height: 2),
              Text(it.display,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: AppColors.mut)),
            ]),
          ),
          Icon(on ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
              color: on ? AppColors.accent : AppColors.line2),
        ]),
      ),
    );
  }
}
