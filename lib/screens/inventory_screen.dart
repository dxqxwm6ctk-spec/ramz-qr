import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../data/inventory_store.dart';
import '../data/pro.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/event_kit.dart';
import 'paywall_screen.dart';

Future<T?> _push<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

String _units(int n) => tr('${arDigits('$n')} قطعة', '$n units');
String _itemsOf(int n) => tr('${arDigits('$n')} صنف', '$n items');

/// وضع الجرد: كل الجرود.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _store = InventoryStore.instance;

  @override
  void initState() {
    super.initState();
    unawaited(_store.ensureLoaded());
  }

  Future<void> _create() async {
    final name = await _askName(context,
        title: tr('جرد جديد', 'New stock count'),
        initial: tr('جرد ${_today()}', 'Count ${_today()}'));
    if (name == null || !mounted) return;
    final c = await _store.create(name);
    if (mounted) unawaited(_push(context, StockCountScreen(countId: c.id)));
  }

  String _today() {
    final d = DateTime.now();
    return arDigits('${d.day}/${d.month}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(children: [
          ScreenHeader(
            title: tr('الجرد', 'Stock count'),
            subtitle: tr('امسح البضاعة وعدّ الكميات، وصدّرها إكسل',
                'Scan stock, count it, export to Excel'),
            trailing: [if (!Pro.instance.isPro) ProBadge()],
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: _store,
              builder: (context, _) {
                if (!_store.loaded) {
                  return Center(
                      child: CircularProgressIndicator(color: AppColors.accent));
                }
                if (_store.counts.isEmpty) {
                  return SingleChildScrollView(
                    child: EmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: tr('ما في جرد لسا', 'No stock counts yet'),
                      body: tr(
                          'ابدأ جرد، وامسح باركود كل قطعة. كل مسحة بتزيد الكمية واحد، وبتقدر تعدّلها بإيدك. بالآخر صدّر القائمة إكسل.',
                          'Start a count and scan each item. Every scan adds one, and you can edit counts by hand. Export the list to Excel when you finish.'),
                    ),
                  );
                }
                return ListView(
                  padding: EdgeInsets.fromLTRB(16, 6, 16, 16),
                  children: [
                    for (final c in _store.counts)
                      _CountCard(
                        count: c,
                        onTap: () =>
                            _push(context, StockCountScreen(countId: c.id)),
                      ),
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: PrimaryButton(
              label: tr('جرد جديد', 'New count'),
              icon: Icons.add_rounded,
              iconFirst: true,
              onTap: _create,
            ),
          ),
        ]),
      ),
    );
  }
}

class _CountCard extends StatelessWidget {
  const _CountCard({required this.count, required this.onTap});
  final StockCount count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        semanticLabel: count.name,
        child: Container(
          margin: EdgeInsets.only(bottom: 10),
          padding: EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.s1,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Color(0xFFF2A93B).withValues(alpha: .16),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.inventory_2_outlined, color: Color(0xFFF2A93B)),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(count.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.tx)),
                  SizedBox(height: 3),
                  Text('${_itemsOf(count.lines.length)} · ${_units(count.units)}',
                      style: TextStyle(fontSize: 13, color: AppColors.mut)),
                ],
              ),
            ),
            Icon(isEn ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
                color: AppColors.mut),
          ]),
        ),
      );
}

/// جرد واحد: القائمة والكميات والتصدير.
class StockCountScreen extends StatefulWidget {
  const StockCountScreen({super.key, required this.countId});
  final String countId;

  @override
  State<StockCountScreen> createState() => _StockCountScreenState();
}

class _StockCountScreenState extends State<StockCountScreen> {
  final _store = InventoryStore.instance;
  final _search = TextEditingController();
  String _q = '';

  @override
  void initState() {
    super.initState();
    unawaited(_store.ensureLoaded());
    Pro.instance.addListener(_onPro);
  }

  void _onPro() => setState(() {});

  @override
  void dispose() {
    Pro.instance.removeListener(_onPro);
    _search.dispose();
    super.dispose();
  }

  StockCount? get _c => _store.byId(widget.countId);

  Future<void> _manual() async {
    final c = _c;
    if (c == null) return;
    final code = await _askName(context,
        title: tr('اكتب الكود', 'Type the code'),
        hint: tr('رقم الباركود أو اسم الصنف', 'Barcode number or item name'),
        initial: '');
    if (code == null || code.isEmpty || !mounted) return;
    await addStock(context, c, code, format: 'manual');
  }

  Future<void> _export(BuildContext btn, {required bool excel}) async {
    final c = _c;
    if (c == null) return;
    if (c.lines.isEmpty) {
      showToast(context, tr('الجرد فاضي', 'The count is empty'));
      return;
    }
    final origin = originOf(btn);
    if (!await requirePro(context, ProFeature.inventory) || !mounted) return;
    final base = safeFileName(c.name, 'stock');
    await shareBytes(
      context,
      excel ? stockXlsx(c) : stockCsv(c),
      fileName: '$base.${excel ? 'xlsx' : 'csv'}',
      mimeType: excel
          ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
          : 'text/csv',
      origin: origin,
    );
  }

  Future<void> _edit(StockCount c, StockLine l) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _LineSheet(count: c, line: l),
    );
  }

  Future<void> _rename(StockCount c) async {
    final n = await _askName(context,
        title: tr('اسم الجرد', 'Count name'), initial: c.name);
    if (n != null && n.isNotEmpty) await _store.rename(c, n);
  }

  Future<void> _delete(StockCount c) async {
    final ok = await confirmAction(
      context,
      title: tr('نحذف الجرد؟', 'Delete this count?'),
      body: tr('«${c.name}» وكل أصنافه (${arDigits('${c.lines.length}')}) رح ينحذفوا.',
          '"${c.name}" and its ${c.lines.length} items will be deleted.'),
      confirm: tr('احذف', 'Delete'),
    );
    if (!ok) return;
    await _store.delete(c.id);
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _store,
          builder: (context, _) {
            final c = _c;
            if (c == null) {
              return Column(children: [
                ScreenHeader(title: tr('الجرد', 'Stock count')),
                if (_store.loaded)
                  Expanded(
                      child: Center(
                          child: Text(tr('الجرد مش موجود', 'Count not found'),
                              style: TextStyle(color: AppColors.mut)))),
              ]);
            }
            final q = _q.trim().toLowerCase();
            final lines = q.isEmpty
                ? c.lines
                : c.lines
                    .where((l) =>
                        l.code.toLowerCase().contains(q) ||
                        l.name.toLowerCase().contains(q))
                    .toList();
            final pro = Pro.instance.isPro;
            return Column(children: [
              ScreenHeader(
                title: c.name,
                subtitle: '${_itemsOf(c.lines.length)} · ${_units(c.units)}',
                trailing: [
                  IconBtn(
                      icon: Icons.edit_outlined,
                      label: tr('غيّر الاسم', 'Rename'),
                      onTap: () => _rename(c)),
                  SizedBox(width: 8),
                  IconBtn(
                      icon: Icons.delete_outline_rounded,
                      label: tr('احذف الجرد', 'Delete count'),
                      onTap: () => _delete(c)),
                ],
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(children: [
                  Expanded(child: _stat(tr('أصناف', 'Items'), c.lines.length)),
                  SizedBox(width: 10),
                  Expanded(child: _stat(tr('قطع', 'Units'), c.units)),
                ]),
              ),
              if (c.lines.length > 6)
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    controller: _search,
                    onChanged: (v) => setState(() => _q = v),
                    style: TextStyle(color: AppColors.tx),
                    decoration: InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded, color: AppColors.mut),
                      hintText: tr('دوّر بالكود أو الاسم', 'Search code or name'),
                    ),
                  ),
                ),
              Expanded(
                child: c.lines.isEmpty
                    ? SingleChildScrollView(
                        child: EmptyState(
                          icon: Icons.qr_code_scanner_rounded,
                          title: tr('ابدأ المسح', 'Start scanning'),
                          body: tr(
                              'كل مسحة لنفس الباركود بتزيد الكمية واحد. اضغط على أي صنف لتكتب اسمه أو تعدّل كميته.',
                              'Each scan of the same barcode adds one. Tap an item to name it or change its count.'),
                        ),
                      )
                    : ListView.builder(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                        itemCount: lines.length,
                        itemBuilder: (context, i) => _LineRow(
                          line: lines[i],
                          onTap: () => _edit(c, lines[i]),
                          onPlus: () => _store.setQty(c, lines[i], lines[i].qty + 1),
                          onMinus: () => _store.setQty(c, lines[i], lines[i].qty - 1),
                        ),
                      ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  border: Border(top: BorderSide(color: AppColors.line)),
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (!pro)
                    Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: Row(children: [
                        ProBadge(small: true),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr('جرّبه ببلاش لحد ${arDigits('$kFreeStockItems')} صنف. التصدير وبلا حدود مع برو',
                                'Try it free up to $kFreeStockItems items. Export and unlimited items with Pro'),
                            style: TextStyle(fontSize: 12.5, color: AppColors.mut),
                          ),
                        ),
                      ]),
                    ),
                  Row(children: [
                    Expanded(
                      flex: 3,
                      child: PrimaryButton(
                        label: tr('امسح', 'Scan'),
                        icon: Icons.qr_code_scanner_rounded,
                        iconFirst: true,
                        onTap: () =>
                            _push(context, StockScanScreen(countId: c.id)),
                      ),
                    ),
                    SizedBox(width: 10),
                    IconBtn(
                        icon: Icons.keyboard_outlined,
                        label: tr('اكتب الكود', 'Type a code'),
                        size: 58,
                        onTap: _manual),
                  ]),
                  SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: Builder(
                        builder: (btn) => SecondaryButton(
                          label: tr('صدّر إكسل', 'Export Excel'),
                          icon: pro ? Icons.table_view_outlined : Icons.lock_outline_rounded,
                          height: 46,
                          onTap: () => _export(btn, excel: true),
                        ),
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Builder(
                        builder: (btn) => SecondaryButton(
                          label: 'CSV',
                          icon: pro ? Icons.description_outlined : Icons.lock_outline_rounded,
                          height: 46,
                          onTap: () => _export(btn, excel: false),
                        ),
                      ),
                    ),
                  ]),
                ]),
              ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _stat(String label, int n) => Container(
        padding: EdgeInsets.symmetric(vertical: 12, horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(children: [
          Text(arDigits('$n'),
              style: TextStyle(
                  fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.accent)),
          SizedBox(width: 8),
          Text(label, style: TextStyle(fontSize: 14, color: AppColors.tx2)),
        ]),
      );
}

class _LineRow extends StatelessWidget {
  const _LineRow({
    required this.line,
    required this.onTap,
    required this.onPlus,
    required this.onMinus,
  });
  final StockLine line;
  final VoidCallback onTap, onPlus, onMinus;

  @override
  Widget build(BuildContext context) {
    final named = line.name.isNotEmpty;
    return Tap(
      onTap: onTap,
      semanticLabel: named ? line.name : line.code,
      child: Container(
        margin: EdgeInsets.only(bottom: 8),
        padding: EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(named ? line.name : line.code,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: named ? null : TextDirection.ltr,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.tx)),
                SizedBox(height: 2),
                Text(
                    named
                        ? line.code
                        : tr('اضغط لتكتب اسم الصنف', 'Tap to name it'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: AppColors.mut)),
              ],
            ),
          ),
          _round(Icons.remove_rounded, tr('نقّص واحد', 'Minus one'), onMinus),
          SizedBox(
            width: 52,
            child: Text(arDigits('${line.qty}'),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: line.qty == 0 ? AppColors.mut : AppColors.tx)),
          ),
          _round(Icons.add_rounded, tr('زيد واحد', 'Plus one'), onPlus),
        ]),
      ),
    );
  }

  Widget _round(IconData i, String label, VoidCallback onTap) => Tap(
        onTap: onTap,
        semanticLabel: label,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.s2,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.line),
          ),
          child: Icon(i, size: 20, color: AppColors.tx),
        ),
      );
}

/// تعديل صنف: الاسم والكمية والحذف.
class _LineSheet extends StatefulWidget {
  const _LineSheet({required this.count, required this.line});
  final StockCount count;
  final StockLine line;

  @override
  State<_LineSheet> createState() => _LineSheetState();
}

class _LineSheetState extends State<_LineSheet> {
  late final _name = TextEditingController(text: widget.line.name);
  late final _qty = TextEditingController(text: '${widget.line.qty}');

  @override
  void dispose() {
    _name.dispose();
    _qty.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = InventoryStore.instance;
    await s.setName(widget.count, widget.line, _name.text);
    final q = int.tryParse(westernDigits(_qty.text.trim()));
    if (q != null) await s.setQty(widget.count, widget.line, q);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 20),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.line.code,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: 14, color: AppColors.mut)),
              SizedBox(height: 14),
              TextField(
                controller: _name,
                autofocus: widget.line.name.isEmpty,
                style: TextStyle(color: AppColors.tx),
                decoration: InputDecoration(
                    labelText: tr('اسم الصنف', 'Item name'),
                    hintText: tr('مثلًا: علبة حليب ١ لتر', 'e.g. Milk 1L')),
              ),
              SizedBox(height: 12),
              TextField(
                controller: _qty,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩]'))],
                style: TextStyle(color: AppColors.tx, fontSize: 18),
                decoration: InputDecoration(labelText: tr('الكمية', 'Quantity')),
              ),
              SizedBox(height: 16),
              PrimaryButton(label: tr('احفظ', 'Save'), onTap: _save),
              SizedBox(height: 8),
              SecondaryButton(
                label: tr('شيل الصنف', 'Remove item'),
                icon: Icons.delete_outline_rounded,
                height: 46,
                onTap: () async {
                  await InventoryStore.instance.remove(widget.count, widget.line);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// يزيد صنف ويرجّع رسالة للعرض. المجاني لحد kFreeStockItems صنف.
Future<ScanBanner?> addStock(BuildContext context, StockCount c, String code,
    {String format = '', int by = 1}) async {
  final store = InventoryStore.instance;
  final pro = Pro.instance.isPro;
  var r = await store.add(c, code,
      format: format, by: by, limit: pro ? null : kFreeStockItems);
  if (r == StockAdd.full && !pro) {
    if (!context.mounted) return null;
    if (await requirePro(context, ProFeature.inventory)) {
      r = await store.add(c, code, format: format, by: by);
    }
  }
  final l = c.find(code);
  return switch (r) {
    StockAdd.added => ScanBanner(
        BannerTone.ok,
        tr('صنف جديد', 'New item'),
        subtitle: '${l?.name.isNotEmpty == true ? l!.name : code} · ${arDigits('${l?.qty ?? 1}')}',
        icon: Icons.add_circle_rounded,
      ),
    StockAdd.increased => ScanBanner(
        BannerTone.ok,
        l?.name.isNotEmpty == true ? l!.name : code,
        subtitle: tr('صار ${arDigits('${l?.qty ?? 0}')}', 'Now ${l?.qty ?? 0}'),
        icon: Icons.exposure_plus_1_rounded,
      ),
    StockAdd.full => ScanBanner(
        BannerTone.warn,
        tr('وصلت حد المجاني', 'Free limit reached'),
        subtitle: tr('افتح برو لتكمّل الجرد', 'Unlock Pro to keep counting'),
        icon: Icons.lock_outline_rounded,
      ),
  };
}

/// الكاميرا: كل مسحة = قطعة.
class StockScanScreen extends StatefulWidget {
  const StockScanScreen({super.key, required this.countId});
  final String countId;

  @override
  State<StockScanScreen> createState() => _StockScanScreenState();
}

class _StockScanScreenState extends State<StockScanScreen> {
  final _store = InventoryStore.instance;
  ScanBanner? _banner;
  int _gen = 0;
  Timer? _hide;
  String _format = '';

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  Future<void> _onCode(String raw) async {
    final c = _store.byId(widget.countId);
    if (c == null) return;
    final b = await addStock(context, c, raw.trim(), format: _format);
    if (!mounted || b == null) return;
    bannerHaptic(b.tone);
    _hide?.cancel();
    setState(() {
      _banner = b;
      _gen++;
    });
    _hide = Timer(Duration(milliseconds: 1800), () {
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
          final c = _store.byId(widget.countId);
          return Stack(fit: StackFit.expand, children: [
            child!,
            SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 76, 0),
                child: Row(children: [
                  IconBtn(
                    icon: isEn ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                    label: tr('رجوع', 'Back'),
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(c?.name ?? '',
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
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AnimatedSwitcher(
                    duration: Duration(milliseconds: 200),
                    child: _banner == null
                        ? SizedBox(key: ValueKey('none'), width: double.infinity)
                        : ScanBannerCard(key: ValueKey(_gen), banner: _banner!),
                  ),
                  SizedBox(height: 12),
                  if (c != null)
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: .55),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                          '${_itemsOf(c.lines.length)} · ${_units(c.units)}',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700)),
                    ),
                  SizedBox(height: 14),
                ]),
              ),
            ),
          ]);
        },
        child: CodeScanner(
          onCode: _onCode,
          onFormat: (f) => _format = f,
          repeatGap: Duration(milliseconds: 1500),
          formats: const [
            BarcodeFormat.ean13,
            BarcodeFormat.ean8,
            BarcodeFormat.upcA,
            BarcodeFormat.upcE,
            BarcodeFormat.code128,
            BarcodeFormat.code39,
            BarcodeFormat.code93,
            BarcodeFormat.itf14,
            BarcodeFormat.dataMatrix,
            BarcodeFormat.qrCode,
          ],
        ),
      ),
    );
  }
}

/// سؤال نص صغير.
Future<String?> _askName(BuildContext context,
    {required String title, String initial = '', String? hint}) async {
  final ctl = TextEditingController(text: initial);
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.s1,
      title: Text(title, style: TextStyle(color: AppColors.tx, fontSize: 18)),
      content: TextField(
        controller: ctl,
        autofocus: true,
        style: TextStyle(color: AppColors.tx),
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(tr('إلغاء', 'Cancel'))),
        TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctl.text.trim()),
            child: Text(tr('تمام', 'OK'))),
      ],
    ),
  );
  ctl.dispose();
  return r;
}
