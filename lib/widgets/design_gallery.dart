import 'package:flutter/material.dart';

import '../data/pro.dart';
import '../data/qr_style.dart';
import '../screens/paywall_screen.dart';
import '../l10n.dart';
import '../theme.dart';
import 'common.dart';
import 'qr_view.dart';

/// النص المستخدم في معاينات القوالب الصغيرة (قصير حتى يكون الرمز واضح).
const _galleryData = 'https://ramz.app';

/// شريط أفقي فيه معاينات حيّة للتصاميم الجاهزة، وزر "عرض الكل".
class DesignGallery extends StatelessWidget {
  /// معرّف القالب المختار (QrDesign.id) أو null.
  final String? selected;
  final ValueChanged<QrDesign> onPick;

  /// نص الرمز في المعاينات (اختياري، الأفضل يكون قصير).
  final String? data;

  const DesignGallery({
    super.key,
    required this.selected,
    required this.onPick,
    this.data,
  });

  @override
  Widget build(BuildContext context) {
    final designs = QrDesign.all;
    final d = data ?? _galleryData;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                tr('اضغط على أي قالب لتطبيقه فورًا', 'Tap any template to apply it'),
                style: TextStyle(fontSize: 13, color: AppColors.mut),
              ),
            ),
            Tap(
              onTap: () async {
                final picked = await showDesignGallerySheet(context,
                    selected: selected, data: d);
                if (picked != null) onPick(picked);
              },
              semanticLabel: tr('عرض كل القوالب', 'Show all templates'),
              child: Container(
                height: 36,
                padding: EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.limeSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(tr('عرض الكل', 'See all'),
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accent)),
                    SizedBox(width: 4),
                    Icon(Icons.grid_view_rounded,
                        size: 16, color: AppColors.accent),
                  ],
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 12),
        SizedBox(
          height: 156,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: designs.length,
            separatorBuilder: (_, __) => SizedBox(width: 10),
            itemBuilder: (_, i) => SizedBox(
              width: 104,
              child: DesignTile(
                design: designs[i],
                data: d,
                selected: designs[i].id == selected,
                onTap: () => onPick(designs[i]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// بطاقة قالب واحدة: معاينة حيّة واسم.
class DesignTile extends StatelessWidget {
  final QrDesign design;
  final String data;
  final bool selected;
  final VoidCallback onTap;

  const DesignTile({
    super.key,
    required this.design,
    required this.data,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      semanticLabel: design.name,
      selected: selected,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 180),
        padding: EdgeInsets.fromLTRB(8, 8, 8, 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.limeSoft : AppColors.s1,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected ? AppColors.limeLine : AppColors.line,
              width: selected ? 1.6 : 1),
        ),
        child: Column(
          children: [
            Expanded(
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.s2,
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: EdgeInsets.all(6),
                child: ExcludeSemantics(
                  child: QrDesignView(
                      data: data,
                      style: design.style,
                      guard: !Pro.instance.isPro && design.style.usesPro),
                ),
              ),
            ),
            SizedBox(height: 6),
            SizedBox(
              height: 20,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected) ...[
                    Icon(Icons.check_circle_rounded,
                        size: 14, color: AppColors.accent),
                    SizedBox(width: 4),
                  ],
                  if (!Pro.instance.isPro && design.style.usesPro) ...[
                    ProBadge(small: true),
                    SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      design.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: selected ? AppColors.tx : AppColors.tx2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// صفحة كاملة فيها كل القوالب بشبكة. ترجع القالب المختار.
Future<QrDesign?> showDesignGallerySheet(BuildContext context,
    {String? selected, String? data}) {
  return showModalBottomSheet<QrDesign>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (c) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.92,
      minChildSize: 0.5,
      maxChildSize: 1,
      builder: (c, scroll) {
        final designs = QrDesign.all;
        return Container(
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            children: [
              SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.line2,
                    borderRadius: BorderRadius.circular(4)),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('قوالب جاهزة', 'Ready-made templates'),
                              style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w600,
                                  height: 1.35)),
                          SizedBox(height: 2),
                          Text(
                              tr('اختار تصميم وعدّل عليه براحتك بعدين',
                                  'Pick a look, then tweak it as you like'),
                              style: TextStyle(
                                  fontSize: 13, color: AppColors.mut)),
                        ],
                      ),
                    ),
                    IconBtn(
                      icon: Icons.close_rounded,
                      label: tr('إغلاق', 'Close'),
                      onTap: () => Navigator.of(c).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: GridView.builder(
                  controller: scroll,
                  padding: EdgeInsets.fromLTRB(
                      20, 12, 20, 24 + MediaQuery.paddingOf(c).bottom),
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 180,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.74,
                  ),
                  itemCount: designs.length,
                  itemBuilder: (_, i) => DesignTile(
                    design: designs[i],
                    data: data ?? _galleryData,
                    selected: designs[i].id == selected,
                    onTap: () => Navigator.of(c).pop(designs[i]),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
