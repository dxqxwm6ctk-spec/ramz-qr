import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/history_store.dart';
import '../data/pro.dart';
import '../data/qr_item.dart';
import '../l10n.dart';
import '../native/code_widget.dart';
import '../screens/paywall_screen.dart';
import '../theme.dart';
import 'common.dart';
import 'event_kit.dart' show arCounter;
import 'qr_view.dart';

bool get _android =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// شيت "رمزي عالشاشة الرئيسية": شكل الويدجت على رمزك (للتجربة)، والخطوات،
/// وزر "حطه" (برو).
Future<void> showCodeWidgetSheet(BuildContext context, QrItem item) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      builder: (_) => _CodeWidgetSheet(item: item),
    );

/// يختار رمز من السجل (للأدوات) وبعدين بيفتح الشيت.
Future<void> pickCodeForWidget(BuildContext context) async {
  final items = HistoryStore.instance.items.where((i) => !i.isLinear).toList()
    ..sort((a, b) {
      // المنشأة والمفضلة أول.
      int score(QrItem i) =>
          (i.kind == QrKind.create ? 2 : 0) + (i.favorite ? 1 : 0);
      final s = score(b).compareTo(score(a));
      return s != 0 ? s : b.createdAt.compareTo(a.createdAt);
    });
  if (items.isEmpty) {
    showToast(context,
        tr('اعمل رمز أول (منيو، واي فاي، روابطك)', 'Make a code first (menu, Wi-Fi, links)'));
    return;
  }
  final picked = await showModalBottomSheet<QrItem>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    builder: (c) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .7,
      maxChildSize: .92,
      builder: (c, scroll) => ListView(
        controller: scroll,
        padding: EdgeInsets.fromLTRB(16, 4, 16, 20),
        children: [
          Text(tr('أي رمز بدك عالشاشة الرئيسية؟', 'Which code on your home screen?'),
              style: TextStyle(
                  fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.tx)),
          SizedBox(height: 12),
          for (final i in items.take(60))
            Tap(
              onTap: () => Navigator.pop(c, i),
              semanticLabel: i.title,
              child: Container(
                margin: EdgeInsets.only(bottom: 8),
                padding: EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.s1,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(children: [
                  Container(
                    width: 48,
                    height: 48,
                    padding: EdgeInsets.all(4),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10)),
                    child: ItemCodeView(item: i),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(i.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.tx)),
                        Text(i.display,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: AppColors.mut)),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
        ],
      ),
    ),
  );
  if (picked != null && context.mounted) {
    await showCodeWidgetSheet(context, picked);
  }
}

class _CodeWidgetSheet extends StatefulWidget {
  const _CodeWidgetSheet({required this.item});
  final QrItem item;

  @override
  State<_CodeWidgetSheet> createState() => _CodeWidgetSheetState();
}

class _CodeWidgetSheetState extends State<_CodeWidgetSheet> {
  late final _title = TextEditingController(text: widget.item.title);
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _put() async {
    if (_busy) return;
    if (!await requirePro(context, ProFeature.widget) || !mounted) return;
    setState(() => _busy = true);
    final ok = await CodeWidget.instance.show(widget.item, title: _title.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      showToast(context, tr('ما زبط، جرّب مرة ثانية', "Didn't work, try again"));
      return;
    }
    var pinned = false;
    if (_android) pinned = await CodeWidget.instance.requestPin();
    if (!mounted) return;
    showToast(
        context,
        pinned
            ? tr('وافق عالإضافة وبيطلع رمزك', 'Confirm and your code shows up')
            : tr('تمام! الويدجت صار عليه رمزك', 'Done! The widget now shows your code'));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final pro = Pro.instance.isPro;
    final steps = defaultTargetPlatform == TargetPlatform.iOS
        ? [
            tr('اضغط مطوّل على فراغ بالشاشة الرئيسية', 'Long-press an empty spot on the home screen'),
            tr('اضغط «تعديل» ثم «إضافة أداة»', 'Tap Edit, then Add Widget'),
            tr('دوّر على رَمز واختار «رمزي»', 'Find Ramz and pick “My code”'),
          ]
        : [
            tr('اضغط مطوّل على فراغ بالشاشة الرئيسية', 'Long-press an empty spot on the home screen'),
            tr('اختار «أدوات» (Widgets)', 'Choose Widgets'),
            tr('دوّر على رَمز واسحب «رمزي»', 'Find Ramz and drag “My code”'),
          ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: Text(tr('رمزك عالشاشة الرئيسية', 'Your code on the home screen'),
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.tx)),
              ),
              if (!pro) ProBadge(),
            ]),
            SizedBox(height: 4),
            Text(
                tr('الزبون بيمسحه من شاشتك فورًا، بدون ما تفتح التطبيق.',
                    'Customers scan it right off your screen, no app opening.'),
                style: TextStyle(fontSize: 13.5, color: AppColors.mut)),
            SizedBox(height: 14),
            ListenableBuilder(
              listenable: _title,
              builder: (context, _) =>
                  WidgetMock(item: widget.item, title: _title.text),
            ),
            SizedBox(height: 14),
            TextField(
              controller: _title,
              maxLength: 30,
              buildCounter: arCounter,
              style: TextStyle(color: AppColors.tx, fontSize: 15),
              decoration: fieldDecoration(
                  hint: tr('الاسم تحت الرمز (اختياري)', 'Name under the code (optional)')),
            ),
            for (final (i, s) in steps.indexed)
              Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Row(children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: AppColors.limeSoft,
                        borderRadius: BorderRadius.circular(7)),
                    child: Text(arDigits(i + 1),
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accent)),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(s,
                        style: TextStyle(fontSize: 13.5, color: AppColors.tx2)),
                  ),
                ]),
              ),
            SizedBox(height: 12),
            PrimaryButton(
              label: pro
                  ? tr('حطه عالويدجت', 'Put it on the widget')
                  : tr('افتح برو وحطه', 'Unlock Pro to add it'),
              icon: pro ? Icons.widgets_outlined : Icons.lock_outline_rounded,
              iconFirst: true,
              onTap: _busy ? null : _put,
            ),
          ],
        ),
      ),
    );
  }
}

/// شكل الويدجت على شاشة رئيسية وهمية (للمعاينة).
class WidgetMock extends StatelessWidget {
  const WidgetMock({super.key, required this.item, this.title = ''});
  final QrItem item;
  final String title;

  @override
  Widget build(BuildContext context) {
    Widget app(Color c, IconData i) => Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
              color: c, borderRadius: BorderRadius.circular(14)),
          child: Icon(i, color: Colors.white, size: 26),
        );
    return Container(
      height: 230,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3B4C7A), Color(0xFF9A5B8E), Color(0xFFE8A25B)],
        ),
      ),
      padding: EdgeInsets.all(20),
      child: FittedBox(
       fit: BoxFit.scaleDown,
       child: SizedBox(
        width: 310,
        height: 190,
        child: Row(
        children: [
          Container(
            width: 170,
            height: 170,
            padding: EdgeInsets.fromLTRB(12, 12, 12, 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: .18),
                    blurRadius: 18,
                    offset: Offset(0, 6)),
              ],
            ),
            child: Column(children: [
              Expanded(child: Center(child: ItemCodeView(item: item))),
              if (title.trim().isNotEmpty) ...[
                SizedBox(height: 4),
                Text(title.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF15171A))),
              ],
            ]),
          ),
          Spacer(),
          Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Row(children: [
                app(Color(0xFF34C759), Icons.phone_rounded),
                SizedBox(width: 14),
                app(Color(0xFF0A84FF), Icons.chat_bubble_rounded),
              ]),
              Row(children: [
                app(Color(0xFFFF9F0A), Icons.photo_rounded),
                SizedBox(width: 14),
                app(Color(0xFF0B0E12), Icons.qr_code_scanner_rounded),
              ]),
            ],
          ),
        ],
      ),
       ),
      ),
    );
  }
}
