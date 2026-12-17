import 'package:flutter/material.dart';

import '../data/history_store.dart';
import '../data/pro.dart';
import '../data/qr_item.dart';
import '../l10n.dart';
import '../posters/poster_painter.dart';
import '../posters/poster_templates.dart';
import '../theme.dart';

/// رمز المستخدم نفسه (آخر رمز QR أنشأه)، وإذا ما في، مثال.
/// المعاينة على رمزه بتخلّيه يشوف شو رح يطلعله فعلًا.
QrItem previewItem() {
  for (final i in HistoryStore.instance.items) {
    if (i.kind == QrKind.create && i.isQr) return i;
  }
  for (final i in HistoryStore.instance.items) {
    if (i.isQr) return i;
  }
  return QrItem(
    id: 'pro-preview',
    kind: QrKind.create,
    type: QrType.url,
    title: tr('مقهى رَمز', 'Ramz Cafe'),
    data: 'https://ramz.app/menu',
    display: 'ramz.app/menu',
    createdAt: DateTime(2026),
  );
}

/// تصميم برو للمقارنة: ذهبي فاخر مع أيقونة بالنص.
QrStyle proSampleStyle(QrItem item) {
  final gold = QrDesign.all
      .firstWhere((d) => d.id == 'gold', orElse: () => QrDesign.all.first);
  final icon = switch (item.type) {
    QrType.wifi => Icons.wifi_rounded,
    QrType.payment => Icons.payments_rounded,
    _ => Icons.restaurant_rounded,
  };
  return gold.style.copyWith(logo: 'icon:${icon.codePoint}');
}

/// بوستر صغير مرسوم بنفس رسّام التصدير (مش صورة جاهزة).
class PosterThumb extends StatelessWidget {
  const PosterThumb({
    super.key,
    required this.template,
    required this.item,
    this.watermark = false,
    this.guard = false,
    this.palette = 0,
    this.radius = 14,
  });

  final PosterTemplate template;
  final QrItem item;
  final bool watermark;

  /// علامة "رَمز برو" ورمز ما بينقرا (معاينة برو للمجاني).
  final bool guard;
  final int palette;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final o = PosterOptions.defaultsFor(template, item: item)
        .copyWith(palette: palette);
    final s = o.size.pixels;
    return AspectRatio(
      aspectRatio: s.width / s.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          painter: PosterPainter(
            template: template,
            item: item,
            options: o,
            watermark: watermark,
            guard: guard,
          ),
        ),
      ),
    );
  }
}

/// قبل وبعد: نفس الرمز، مرة بالمجاني ومرة ببرو.
class ProCompare extends StatelessWidget {
  const ProCompare({super.key});

  @override
  Widget build(BuildContext context) {
    final item = previewItem();
    final free = item.copyWith(style: item.style.withoutPro());
    final pro = item.copyWith(
        style: item.style.usesPro ? item.style : proSampleStyle(item));
    final freeT =
        templateById(item.type == QrType.wifi ? 'biz_wifi' : 'char_peace')!;
    final proT =
        templateById(item.type == QrType.wifi ? 'biz_menu' : 'biz_menu')!;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        tr('نفس رمزك، شوف الفرق', 'Same code, see the difference'),
        style: TextStyle(
            fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.tx),
      ),
      SizedBox(height: 4),
      Text(
        tr('هاي معاينة حقيقية على ${item.kind == QrKind.create && item.id != 'pro-preview' ? 'آخر رمز عملته' : 'رمز تجريبي'}.',
            'A real preview on ${item.kind == QrKind.create && item.id != 'pro-preview' ? 'your latest code' : 'a sample code'}.'),
        style: TextStyle(fontSize: 13, color: AppColors.mut),
      ),
      SizedBox(height: 12),
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: _Side(
              pro: false,
              label: tr('مجاني', 'Free'),
              note: tr('قالب بسيط وعلامة رَمز', 'Simple template, Ramz mark'),
              child: PosterThumb(template: freeT, item: free, watermark: true),
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: _Side(
              pro: true,
              label: tr('برو', 'Pro'),
              note: tr('قالب فاخر وشعارك، وبتحفظه بدون علامة',
                  'Premium template, your logo, saved with no mark'),
              child: PosterThumb(
                  template: proT, item: pro, guard: !Pro.instance.isPro),
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _Side extends StatelessWidget {
  const _Side(
      {required this.pro,
      required this.label,
      required this.note,
      required this.child});
  final bool pro;
  final String label;
  final String note;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.s1,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: pro ? AppColors.lime : AppColors.line, width: pro ? 1.6 : 1),
      ),
      child: Column(children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: pro ? AppColors.lime : AppColors.s2,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: pro ? AppColors.onLime : AppColors.tx2)),
        ),
        SizedBox(height: 8),
        Expanded(child: Center(child: child)),
        SizedBox(height: 8),
        Text(note,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyle(fontSize: 12, color: AppColors.tx2, height: 1.35)),
      ]),
    );
  }
}

/// قوالب برو مرسومة على رمز المستخدم.
class ProGallery extends StatelessWidget {
  const ProGallery({super.key});

  static const ids = [
    'biz_menu',
    'biz_card',
    'biz_review',
    'biz_invite',
    'biz_pay',
    'biz_links',
    'biz_ticket',
  ];

  @override
  Widget build(BuildContext context) {
    final item = previewItem();
    final list = [
      for (final id in ids)
        if (templateById(id) case final t?) t,
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        tr('قوالب برو على رمزك', 'Pro templates on your code'),
        style: TextStyle(
            fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.tx),
      ),
      SizedBox(height: 10),
      SizedBox(
        height: 190,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: list.length,
          separatorBuilder: (_, __) => SizedBox(width: 10),
          itemBuilder: (_, i) {
            final t = list[i];
            return Column(children: [
              Expanded(
                child: PosterThumb(
                    template: t,
                    item: item,
                    radius: 12,
                    guard: !Pro.instance.isPro),
              ),
              SizedBox(height: 6),
              Text(t.name,
                  style: TextStyle(fontSize: 12, color: AppColors.tx2)),
            ]);
          },
        ),
      ),
    ]);
  }
}

/// جدول مجاني مقابل برو.
class ProTable extends StatelessWidget {
  const ProTable({super.key});

  @override
  Widget build(BuildContext context) {
    final freeTemplates = kPosterTemplates
        .where(
            (t) => !_proCategory(t.category) || kFreeTemplateIds.contains(t.id))
        .length;
    final allTemplates = kPosterTemplates.length;
    final biz = kPosterTemplates.where((t) => t.category.isBusiness);
    final allBiz = biz.length;
    final freeBiz = biz.where((t) => kFreeTemplateIds.contains(t.id)).length;
    final rows = <(String, String, String)>[
      (tr('مسح وإنشاء الرموز', 'Scan and create codes'), '✓', '✓'),
      (
        tr('درع الاحتيال والرسالة السرية', 'Fraud shield and secret message'),
        '✓',
        '✓'
      ),
      (
        tr('قوالب البوسترات', 'Poster templates'),
        tr(arDigits('$freeTemplates'), '$freeTemplates'),
        tr(arDigits('$allTemplates'), '$allTemplates'),
      ),
      (
        tr('قوالب الشغل والمحلات والمناسبات', 'Work, shop and event templates'),
        tr(arDigits('$freeBiz'), '$freeBiz'),
        tr(arDigits('$allBiz'), '$allBiz'),
      ),
      (tr('تصميم من الصفر', 'Design from scratch'), tr('تجربة', 'Try'), '✓'),
      (tr('شعار بنص الرمز', 'Logo inside the code'), '–', '✓'),
      (tr('ألوان وتدرّجات وأشكال', 'Colours, gradients, shapes'), '–', '✓'),
      (tr('بدون علامة رَمز', 'No Ramz mark'), '–', '✓'),
      (tr('طباعة A4 وPDF', 'A4 print and PDF'), '–', '✓'),
      (tr('إنشاء بالجملة', 'Bulk create'), '–', '✓'),
      (
        tr('المجلدات', 'Folders'),
        tr(arDigits('$kFreeFolders'), '$kFreeFolders'),
        tr('بلا حد', 'Unlimited')
      ),
      (tr('قفل السجل والنسخ الاحتياطي', 'History lock and backups'), '–', '✓'),
    ];
    TextStyle head(bool pro) => TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: pro ? AppColors.onLime : AppColors.tx2);
    Widget cell(String s, {bool pro = false}) => SizedBox(
          width: 62,
          child: s == '✓'
              ? Icon(Icons.check_rounded,
                  size: 20, color: pro ? AppColors.lime : AppColors.tx2)
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(s,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: pro ? FontWeight.w700 : FontWeight.w500,
                          color: s == '–'
                              ? AppColors.mut
                              : (pro ? AppColors.lime : AppColors.tx2)))),
        );
    return Container(
      decoration: BoxDecoration(
        color: AppColors.s1,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      padding: EdgeInsets.fromLTRB(14, 12, 10, 8),
      child: Column(children: [
        Row(children: [
          Expanded(
              child: Text(tr('شو بتاخذ', 'What you get'),
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.tx))),
          SizedBox(
              width: 62,
              child: Text(tr('مجاني', 'Free'),
                  textAlign: TextAlign.center, style: head(false))),
          Container(
            width: 62,
            padding: EdgeInsets.symmetric(vertical: 3),
            decoration: BoxDecoration(
                color: AppColors.lime, borderRadius: BorderRadius.circular(10)),
            child: Text(tr('برو', 'Pro'),
                textAlign: TextAlign.center, style: head(true)),
          ),
        ]),
        SizedBox(height: 6),
        for (final (i, r) in rows.indexed) ...[
          if (i > 0) Divider(height: 1, color: AppColors.line),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 9),
            child: Row(children: [
              Expanded(
                  child: Text(r.$1,
                      style: TextStyle(fontSize: 13.5, color: AppColors.tx))),
              cell(r.$2),
              cell(r.$3, pro: true),
            ]),
          ),
        ],
      ]),
    );
  }

  static bool _proCategory(PosterCategory c) => c.isProCategory;
}
