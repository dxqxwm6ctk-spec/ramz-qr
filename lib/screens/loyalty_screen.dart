import 'dart:async';

import 'package:flutter/material.dart';

import '../data/loyalty_card.dart';
import '../data/loyalty_store.dart';
import '../data/pro.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/event_kit.dart';
import 'paywall_screen.dart';

/// بطاقة الولاء للمحلات: الزبون بياخذ بطاقة فيها رمز، وجوال المحل بيمسحها
/// مع كل شراء ويحط ختم، وبآخر ختم الهدية. كل الزباين محفوظين على جوال المحل.
/// المجاني بيجرّبها كاملة لحد [kFreeLoyaltyCustomers] زباين، والباقي والتصدير من برو.
class LoyaltyScreen extends StatefulWidget {
  const LoyaltyScreen({super.key});

  @override
  State<LoyaltyScreen> createState() => _LoyaltyScreenState();
}

class _LoyaltyScreenState extends State<LoyaltyScreen> {
  final _store = LoyaltyStore.instance;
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

  Future<void> _editProgram() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ProgramSheet(),
    );
  }

  Future<void> _newCustomer() async {
    if (!_store.canAdd(pro: Pro.instance.isPro)) {
      if (!await requirePro(context, ProFeature.loyalty) || !mounted) return;
    }
    final c = await showModalBottomSheet<LoyaltyCustomer>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _CustomerFormSheet(),
    );
    if (c != null && mounted) await openLoyaltyCustomer(context, c, justAdded: true);
  }

  Future<void> _scan() async {
    await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute(builder: (_) => const LoyaltyScanScreen()));
  }

  Future<void> _export(BuildContext btn, {required bool excel}) async {
    if (_store.customers.isEmpty) {
      showToast(context, tr('ما في زباين لسا', 'No customers yet'));
      return;
    }
    final origin = originOf(btn);
    if (!await requirePro(context, ProFeature.loyalty) || !mounted) return;
    final base = safeFileName(_store.program?.shopName ?? '', 'loyalty');
    await shareBytes(
      context,
      excel ? loyaltyXlsx(_store) : loyaltyCsv(_store),
      fileName: '$base.${excel ? 'xlsx' : 'csv'}',
      mimeType: excel
          ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
          : 'text/csv',
      origin: origin,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _store,
          builder: (context, _) {
            if (!_store.loaded) {
              return Column(children: [
                ScreenHeader(title: tr('بطاقة الولاء', 'Loyalty card')),
              ]);
            }
            final prog = _store.program;
            if (prog == null) {
              return Column(children: [
                ScreenHeader(
                  title: tr('بطاقة الولاء', 'Loyalty card'),
                  subtitle: tr('ختم مع كل شراء، وهدية بالآخر',
                      'A stamp with every purchase, a reward at the end'),
                  trailing: [if (!Pro.instance.isPro) const ProBadge()],
                ),
                const Expanded(child: SingleChildScrollView(child: _ProgramForm())),
              ]);
            }
            final pro = Pro.instance.isPro;
            final q = _q.trim().toLowerCase();
            final list = q.isEmpty
                ? _store.customers
                : _store.customers
                    .where((c) =>
                        c.name.toLowerCase().contains(q) || c.phone.contains(q))
                    .toList();
            return Column(children: [
              ScreenHeader(
                title: prog.shopName.isEmpty
                    ? tr('بطاقة الولاء', 'Loyalty card')
                    : prog.shopName,
                subtitle: loyaltyRewardLine(prog),
                trailing: [
                  IconBtn(
                      icon: Icons.tune_rounded,
                      label: tr('إعدادات البطاقة', 'Card settings'),
                      onTap: _editProgram),
                ],
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.only(bottom: 24),
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Row(children: [
                        Expanded(
                          child: PrimaryButton(
                            label: tr('اختم لزبون', 'Stamp a card'),
                            icon: Icons.qr_code_scanner_rounded,
                            iconFirst: true,
                            onTap: _scan,
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: SecondaryButton(
                            label: tr('زبون جديد', 'New customer'),
                            icon: Icons.person_add_alt_1_rounded,
                            onTap: _newCustomer,
                          ),
                        ),
                      ]),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Row(children: [
                        Expanded(
                            child: _stat(tr('زباين', 'Customers'),
                                _store.customers.length)),
                        SizedBox(width: 10),
                        Expanded(
                            child: _stat(
                                tr('هدايا جاهزة', 'Rewards ready'), _store.readyCount)),
                        SizedBox(width: 10),
                        Expanded(
                            child: _stat(tr('هدايا انعطت', 'Rewards given'),
                                _store.rewardsGiven)),
                      ]),
                    ),
                    if (!pro)
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Text(
                            tr(
                                'المجاني لحد ${arDigits('$kFreeLoyaltyCustomers')} زباين (عندك ${arDigits('${_store.customers.length}')}). برو بدون حد ومع تصدير إكسل.',
                                'Free covers up to $kFreeLoyaltyCustomers customers (you have ${_store.customers.length}). Pro has no limit and Excel export.'),
                            style: TextStyle(
                                color: AppColors.mut, fontSize: 12.5, height: 1.5)),
                      ),
                    if (_store.customers.length > 6)
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: TextField(
                          controller: _search,
                          onChanged: (v) => setState(() => _q = v),
                          style: TextStyle(color: AppColors.tx),
                          decoration: InputDecoration(
                            prefixIcon:
                                Icon(Icons.search_rounded, color: AppColors.mut),
                            hintText: tr('دوّر بالاسم أو الجوال',
                                'Search name or phone'),
                          ),
                        ),
                      ),
                    Panel(
                      title: tr('الزباين', 'Customers'),
                      child: _store.customers.isEmpty
                          ? EmptyState(
                              icon: Icons.loyalty_outlined,
                              title: tr('أول زبون', 'First customer'),
                              body: tr(
                                  'اعمل بطاقة للزبون وابعتها إله على واتساب، أو اطبعها. مع كل شراء امسحها من «اختم لزبون».',
                                  'Make a card for the customer and send it on WhatsApp, or print it. Scan it from "Stamp a card" with every purchase.'),
                            )
                          : Column(children: [
                              for (final c in list)
                                _CustomerRow(
                                  customer: c,
                                  goal: prog.goal,
                                  onTap: () => openLoyaltyCustomer(context, c),
                                ),
                            ]),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Row(children: [
                        Expanded(
                          child: Builder(
                            builder: (b) => SecondaryButton(
                              label: tr('إكسل', 'Excel'),
                              icon: Icons.table_chart_outlined,
                              onTap: () => _export(b, excel: true),
                            ),
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Builder(
                            builder: (b) => SecondaryButton(
                              label: 'CSV',
                              icon: Icons.description_outlined,
                              onTap: () => _export(b, excel: false),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ],
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _stat(String label, int n) => Container(
        padding: EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(children: [
          Text(arDigits('$n'),
              style: TextStyle(
                  color: AppColors.tx,
                  fontSize: 22,
                  fontWeight: FontWeight.w700)),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.mut, fontSize: 12)),
        ]),
      );
}

class _CustomerRow extends StatelessWidget {
  const _CustomerRow(
      {required this.customer, required this.goal, required this.onTap});
  final LoyaltyCustomer customer;
  final int goal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = customer;
    final ready = c.stamps >= goal;
    return Tap(
      onTap: onTap,
      semanticLabel: c.name,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppColors.tx,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
                SizedBox(height: 6),
                StampDots(stamps: c.stamps, goal: goal),
              ],
            ),
          ),
          SizedBox(width: 10),
          if (ready)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                  color: AppColors.lime, borderRadius: BorderRadius.circular(99)),
              child: Text(tr('الهدية جاهزة', 'Reward ready'),
                  style: TextStyle(
                      color: AppColors.onLime,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
            )
          else
            Text('${arDigits('${c.stamps}')}/${arDigits('$goal')}',
                style: TextStyle(color: AppColors.mut, fontSize: 13)),
        ]),
      ),
    );
  }
}

/// نقاط الأختام الصغيرة.
class StampDots extends StatelessWidget {
  const StampDots({super.key, required this.stamps, required this.goal});
  final int stamps, goal;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 4, runSpacing: 4, children: [
        for (var i = 0; i < goal; i++)
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < stamps ? AppColors.lime : Colors.transparent,
              border: Border.all(
                  color: i < stamps ? AppColors.lime : AppColors.dim, width: 1.5),
            ),
          ),
      ]);
}

// ───────────────────────── إعداد البطاقة ─────────────────────────

class _ProgramForm extends StatefulWidget {
  const _ProgramForm({this.onSaved});
  final VoidCallback? onSaved;

  @override
  State<_ProgramForm> createState() => _ProgramFormState();
}

class _ProgramFormState extends State<_ProgramForm> {
  final _store = LoyaltyStore.instance;
  late final _name = TextEditingController(text: _store.program?.shopName ?? '');
  late final _reward = TextEditingController(text: _store.program?.reward ?? '');
  late int _goal = _store.program?.goal ?? 6;

  @override
  void dispose() {
    _name.dispose();
    _reward.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      showToast(context, tr('اكتب اسم المحل', 'Type the shop name'));
      return;
    }
    await _store.saveProgram(
        shopName: _name.text, goal: _goal, reward: _reward.text);
    widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final preview = LoyaltyProgram(
        shopId: _store.program?.shopId ?? 'preview',
        shopName: _name.text.trim(),
        goal: _goal,
        reward: _reward.text.trim());
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            maxLength: 30,
            onChanged: (_) => setState(() {}),
            style: TextStyle(color: AppColors.tx),
            decoration: fieldDecoration(hint: tr('اسم المحل', 'Shop name'))
                .copyWith(counterText: ''),
          ),
          SizedBox(height: 10),
          TextField(
            controller: _reward,
            maxLength: 30,
            onChanged: (_) => setState(() {}),
            style: TextStyle(color: AppColors.tx),
            decoration: fieldDecoration(
                    hint: tr('الهدية، مثلًا: قهوة مجانًا', 'Reward, e.g. a free coffee'))
                .copyWith(counterText: ''),
          ),
          SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: Text(tr('كم ختم للهدية؟', 'Stamps for the reward'),
                  style: TextStyle(color: AppColors.tx, fontSize: 15)),
            ),
            for (final g in const [5, 6, 8, 10])
              Padding(
                padding: EdgeInsetsDirectional.only(start: 6),
                child: PickChip(
                  label: arDigits('$g'),
                  selected: _goal == g,
                  onTap: () => setState(() => _goal = g),
                ),
              ),
          ]),
          SizedBox(height: 8),
          Slider(
            value: _goal.toDouble(),
            min: kLoyaltyMinGoal.toDouble(),
            max: kLoyaltyMaxGoal.toDouble(),
            divisions: kLoyaltyMaxGoal - kLoyaltyMinGoal,
            label: arDigits('$_goal'),
            onChanged: (v) => setState(() => _goal = v.round()),
          ),
          SizedBox(height: 6),
          Center(
            child: SizedBox(
              width: 200,
              child: LoyaltyCardView(
                program: preview,
                customer: LoyaltyCustomer(
                    id: 'preview', name: tr('اسم الزبون', 'Customer name'), stamps: 2),
              ),
            ),
          ),
          SizedBox(height: 16),
          PrimaryButton(
            label: tr('احفظ', 'Save'),
            icon: Icons.check_rounded,
            iconFirst: true,
            onTap: _save,
          ),
        ],
      ),
    );
  }
}

class _ProgramSheet extends StatelessWidget {
  const _ProgramSheet();

  @override
  Widget build(BuildContext context) => _Sheet(
        title: tr('إعدادات البطاقة', 'Card settings'),
        child: _ProgramForm(onSaved: () => Navigator.of(context).pop()),
      );
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Container(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.9),
          decoration: BoxDecoration(
            color: AppColors.s1,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.only(top: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(18, 0, 18, 14),
                    child: Text(title,
                        style: TextStyle(
                            color: AppColors.tx,
                            fontSize: 18,
                            fontWeight: FontWeight.w700)),
                  ),
                  child,
                ],
              ),
            ),
          ),
        ),
      );
}

// ───────────────────────── زبون ─────────────────────────

class _CustomerFormSheet extends StatefulWidget {
  const _CustomerFormSheet({this.customer});
  final LoyaltyCustomer? customer;

  @override
  State<_CustomerFormSheet> createState() => _CustomerFormSheetState();
}

class _CustomerFormSheetState extends State<_CustomerFormSheet> {
  late final _name = TextEditingController(text: widget.customer?.name ?? '');
  late final _phone = TextEditingController(text: widget.customer?.phone ?? '');

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      showToast(context, tr('اكتب اسم الزبون', "Type the customer's name"));
      return;
    }
    final store = LoyaltyStore.instance;
    final c = widget.customer;
    if (c != null) {
      await store.updateCustomer(c, name: name, phone: _phone.text);
      if (mounted) Navigator.of(context).pop(c);
      return;
    }
    final added =
        await store.addCustomer(name, phone: _phone.text, pro: Pro.instance.isPro);
    if (mounted) Navigator.of(context).pop(added);
  }

  @override
  Widget build(BuildContext context) => _Sheet(
        title: widget.customer == null
            ? tr('زبون جديد', 'New customer')
            : tr('عدّل الزبون', 'Edit customer'),
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                maxLength: 30,
                style: TextStyle(color: AppColors.tx),
                decoration: fieldDecoration(hint: tr('اسم الزبون', "Customer's name"))
                    .copyWith(counterText: ''),
              ),
              SizedBox(height: 10),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                maxLength: 20,
                textDirection: TextDirection.ltr,
                style: TextStyle(color: AppColors.tx),
                decoration: fieldDecoration(
                        hint: tr('رقم الجوال (اختياري)', 'Phone (optional)'))
                    .copyWith(counterText: ''),
              ),
              SizedBox(height: 16),
              PrimaryButton(
                label: widget.customer == null
                    ? tr('اعمل البطاقة', 'Make the card')
                    : tr('احفظ', 'Save'),
                icon: Icons.check_rounded,
                iconFirst: true,
                onTap: _save,
              ),
            ],
          ),
        ),
      );
}

/// يفتح صفحة زبون (بطاقته وأختامه).
Future<void> openLoyaltyCustomer(BuildContext context, LoyaltyCustomer c,
    {bool justAdded = false}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _CustomerSheet(customerId: c.id, justAdded: justAdded),
  );
}

class _CustomerSheet extends StatefulWidget {
  const _CustomerSheet({required this.customerId, this.justAdded = false});
  final String customerId;
  final bool justAdded;

  @override
  State<_CustomerSheet> createState() => _CustomerSheetState();
}

class _CustomerSheetState extends State<_CustomerSheet> {
  final _store = LoyaltyStore.instance;
  bool _busy = false;

  Future<void> _share(BuildContext btn, LoyaltyCustomer c) async {
    final prog = _store.program;
    if (prog == null) return;
    final origin = originOf(btn);
    setState(() => _busy = true);
    try {
      final png = await renderLoyaltyCardPng(prog, c);
      if (png == null || !mounted) return;
      await shareBytes(context, png,
          fileName: '${safeFileName(c.name, 'card')}.png',
          mimeType: 'image/png',
          text: tr('بطاقة الولاء تبعتك من ${prog.shopName}. فرجيها عند الكاشير مع كل شراء.',
              'Your loyalty card from ${prog.shopName}. Show it at the till with every purchase.'),
          origin: origin);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stamp(LoyaltyCustomer c) async {
    final r = await _store.stamp(c, force: true);
    if (!mounted) return;
    if (r.outcome == StampOutcome.completed) {
      showToast(context, tr('كملت البطاقة! الهدية جاهزة', 'Card complete! Reward ready'));
    } else if (r.outcome == StampOutcome.rewardWaiting) {
      showToast(context, tr('البطاقة كاملة، سلّم الهدية أول', 'The card is full, give the reward first'));
    }
  }

  Future<void> _delete(LoyaltyCustomer c) async {
    final ok = await confirmAction(
      context,
      title: tr('نحذف الزبون؟', 'Delete this customer?'),
      body: tr('«${c.name}» وأختامه رح ينحذفوا، وبطاقته ما رح تشتغل.',
          '"${c.name}" and their stamps will be deleted, and their card will stop working.'),
      confirm: tr('احذف', 'Delete'),
    );
    if (!ok) return;
    await _store.deleteCustomer(c.id);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _edit(LoyaltyCustomer c) async {
    await showModalBottomSheet<LoyaltyCustomer>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CustomerFormSheet(customer: c),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final c = _store.byId(widget.customerId);
        final prog = _store.program;
        if (c == null || prog == null) return const SizedBox.shrink();
        final ready = c.stamps >= prog.goal;
        return _Sheet(
          title: c.name,
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.justAdded)
                  Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                        tr('البطاقة جاهزة. ابعتها للزبون، أو خلّيه يصوّرها.',
                            'The card is ready. Send it to the customer, or let them take a photo.'),
                        style: TextStyle(color: AppColors.mut, height: 1.5)),
                  ),
                Center(
                  child: SizedBox(
                    width: 230,
                    child: LoyaltyCardView(program: prog, customer: c),
                  ),
                ),
                SizedBox(height: 12),
                Text(
                    tr(
                        'هدايا أخذها: ${arDigits('${c.rewards}')}، وكل أختامه: ${arDigits('${c.total}')}',
                        '${c.rewards} rewards · ${c.total} stamps in total'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.mut, fontSize: 12.5)),
                SizedBox(height: 14),
                if (ready)
                  PrimaryButton(
                    label: tr('سلّمت الهدية: ابدأ بطاقة جديدة',
                        'Reward given: start a new card'),
                    icon: Icons.card_giftcard_rounded,
                    iconFirst: true,
                    onTap: () => _store.redeem(c),
                  )
                else
                  PrimaryButton(
                    label: tr('حط ختم', 'Add a stamp'),
                    icon: Icons.verified_rounded,
                    iconFirst: true,
                    onTap: () => _stamp(c),
                  ),
                SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: Builder(
                      builder: (b) => SecondaryButton(
                        label: _busy ? tr('لحظة…', 'One moment…') : tr('ابعت البطاقة', 'Send the card'),
                        icon: Icons.ios_share_rounded,
                        onTap: _busy ? null : () => _share(b, c),
                      ),
                    ),
                  ),
                  if (_store.canUndo(c)) ...[
                    SizedBox(width: 10),
                    Expanded(
                      child: SecondaryButton(
                        label: tr('تراجع عن الختم', 'Undo stamp'),
                        icon: Icons.undo_rounded,
                        onTap: () => _store.undo(c),
                      ),
                    ),
                  ],
                ]),
                SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: SecondaryButton(
                      label: tr('عدّل', 'Edit'),
                      icon: Icons.edit_outlined,
                      onTap: () => _edit(c),
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: SecondaryButton(
                      label: tr('احذف', 'Delete'),
                      icon: Icons.delete_outline_rounded,
                      onTap: () => _delete(c),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ───────────────────────── المسح ─────────────────────────

/// كاميرا المحل: كل مسحة لبطاقة زبون بتحط ختم.
class LoyaltyScanScreen extends StatefulWidget {
  const LoyaltyScanScreen({super.key});

  @override
  State<LoyaltyScanScreen> createState() => _LoyaltyScanScreenState();
}

class _LoyaltyScanScreenState extends State<LoyaltyScanScreen> {
  final _store = LoyaltyStore.instance;
  ScanBanner? _banner;
  LoyaltyCustomer? _last;
  int _gen = 0;
  Timer? _hide;

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  ScanBanner _bannerFor(StampResult r) {
    final prog = _store.program;
    final c = r.customer;
    final goal = prog?.goal ?? 0;
    final n = c?.name ?? '';
    final st = c?.stamps ?? 0;
    return switch (r.outcome) {
      StampOutcome.stamped => ScanBanner(
          BannerTone.ok,
          tr('ختم لـ $n', 'Stamped for $n'),
          subtitle: tr('${arDigits('$st')} من ${arDigits('$goal')}',
              '$st of $goal'),
          icon: Icons.verified_rounded),
      StampOutcome.completed => ScanBanner(
          BannerTone.ok,
          tr('كملت بطاقة $n!', "$n's card is complete!"),
          subtitle: tr('الهدية: ${prog?.reward.isNotEmpty == true ? prog!.reward : 'جاهزة'}',
              'Reward: ${prog?.reward.isNotEmpty == true ? prog!.reward : 'ready'}'),
          icon: Icons.card_giftcard_rounded),
      StampOutcome.rewardWaiting => ScanBanner(
          BannerTone.warn,
          tr('بطاقة $n كاملة', "$n's card is full"),
          subtitle: tr('سلّم الهدية وبتبدأ بطاقة جديدة', 'Give the reward to start a new card'),
          icon: Icons.card_giftcard_rounded),
      StampOutcome.tooSoon => ScanBanner(
          BannerTone.warn,
          tr('انختمت قبل شوي', 'Stamped a moment ago'),
          subtitle: tr('لختم ثاني افتح صفحة $n', "For another stamp open $n's page"),
          icon: Icons.timer_outlined),
      StampOutcome.notCard => ScanBanner(
          BannerTone.bad, tr('هاي مش بطاقة ولاء', 'Not a loyalty card'),
          icon: Icons.block_rounded),
      StampOutcome.otherShop => ScanBanner(
          BannerTone.bad, tr('بطاقة محل ثاني', "Another shop's card"),
          icon: Icons.storefront_outlined),
      StampOutcome.unknown => ScanBanner(
          BannerTone.bad, tr('الزبون مش موجود', 'Customer not found'),
          subtitle: tr('يمكن انحذف أو انعملت بطاقته على جوال ثاني',
              'They may have been deleted, or the card was made on another phone'),
          icon: Icons.person_off_outlined),
    };
  }

  Future<void> _onCode(String raw) async {
    final r = await _store.stampFromScan(raw);
    if (!mounted) return;
    final b = _bannerFor(r);
    bannerHaptic(b.tone);
    _hide?.cancel();
    setState(() {
      _banner = b;
      _last = r.customer;
      _gen++;
    });
    _hide = Timer(Duration(seconds: 4), () {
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
          final last = _last == null ? null : _store.byId(_last!.id);
          final goal = _store.program?.goal ?? 0;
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
                    child: Text(tr('امسح بطاقة الزبون', "Scan the customer's card"),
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
                  if (last != null) ...[
                    SizedBox(height: 10),
                    Container(
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: .6),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(last.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700)),
                              SizedBox(height: 6),
                              StampDots(stamps: last.stamps, goal: goal),
                            ],
                          ),
                        ),
                        if (last.stamps >= goal && goal > 0)
                          TextButton(
                            onPressed: () => _store.redeem(last),
                            child: Text(tr('سلّمت الهدية', 'Reward given'),
                                style: TextStyle(
                                    color: AppColors.lime,
                                    fontWeight: FontWeight.w700)),
                          )
                        else if (_store.canUndo(last))
                          TextButton(
                            onPressed: () => _store.undo(last),
                            child: Text(tr('تراجع', 'Undo'),
                                style: TextStyle(color: Colors.white70)),
                          ),
                      ]),
                    ),
                  ],
                  SizedBox(height: 14),
                ]),
              ),
            ),
          ]);
        },
        child: CodeScanner(onCode: _onCode, repeatGap: Duration(seconds: 3)),
      ),
    );
  }
}
