import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/brand_kit.dart';
import '../data/pro.dart';
import '../data/qr_item.dart';
import '../design/design_doc.dart';
import '../l10n.dart';
import '../native/capture_guard.dart';
import '../posters/poster_painter.dart';
import '../posters/poster_templates.dart';
import '../theme.dart';
import '../widgets/color_picker.dart';
import '../widgets/common.dart';
import '../widgets/event_kit.dart';
import '../widgets/pro_preview.dart';
import '../widgets/qr_view.dart';
import 'paywall_screen.dart';

/// هوية علامتك: الشعار والألوان والخط مرة وحدة، وكل قالب بيطلع فيها.
class BrandKitScreen extends StatefulWidget {
  const BrandKitScreen({super.key});

  @override
  State<BrandKitScreen> createState() => _BrandKitScreenState();
}

class _BrandKitScreenState extends State<BrandKitScreen> {
  final _b = BrandKit.instance;
  late final _name = TextEditingController(text: _b.name);

  static const _previewIds = ['biz_menu', 'biz_social', 'biz_sale'];

  @override
  void initState() {
    super.initState();
    _b.load().then((_) {
      if (mounted && _name.text.isEmpty) _name.text = _b.name;
    });
    Pro.instance.addListener(_onPro);
  }

  void _onPro() => setState(() {});

  @override
  void dispose() {
    Pro.instance.removeListener(_onPro);
    _name.dispose();
    super.dispose();
  }

  bool get _pro => Pro.instance.isPro;

  Future<void> _pickLogo() async {
    try {
      final x = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024);
      if (x == null) return;
      final name = await LogoStore.instance.save(await x.readAsBytes());
      await LogoStore.instance.load(name);
      await _b.save(logo: () => name);
    } catch (_) {
      if (mounted) {
        showToast(context, tr('ما قدرنا نفتح الصورة', "Couldn't open the image"));
      }
    }
  }

  Future<void> _pickColor(bool first) async {
    final c = await pickColor(context,
        initial: first ? _b.primary : _b.secondary,
        title: first
            ? tr('اللون الأساسي', 'Main colour')
            : tr('اللون الثاني', 'Second colour'));
    if (c == null) return;
    await _b.save(primary: first ? c : null, secondary: first ? null : c);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_b, LogoStore.instance]),
          builder: (context, _) => Column(
            children: [
              ScreenHeader(
                title: tr('هوية علامتك', 'Your brand'),
                subtitle: tr('شعارك وألوانك وخطك، مرة وحدة',
                    'Your logo, colours and font, set once'),
                trailing: [if (!_pro) ProBadge()],
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.only(bottom: 16),
                  children: [
                    _preview(),
                    Panel(
                      title: tr('الشعار', 'Logo'),
                      trailing: _b.logo == null
                          ? null
                          : Tap(
                              onTap: () => _b.save(logo: () => null),
                              semanticLabel: tr('شيل الشعار', 'Remove logo'),
                              child: Text(tr('شيله', 'Remove'),
                                  style: TextStyle(
                                      fontSize: 13, color: AppColors.mut)),
                            ),
                      child: Row(children: [
                        _logoCircle(),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            tr('بيطلع على القوالب وبالمحرر لحاله',
                                'Shows on templates and in the editor by itself'),
                            style: TextStyle(
                                fontSize: 13.5, color: AppColors.tx2, height: 1.4),
                          ),
                        ),
                        SizedBox(width: 8),
                        // عرض ثابت: الزر جوا Row وما بياخذ Expanded.
                        SizedBox(
                          width: 140,
                          child: SecondaryButton(
                          label: _b.logo == null
                              ? tr('اختيار صورة', 'Pick image')
                              : tr('تغيير', 'Change'),
                          icon: Icons.image_outlined,
                          height: 44,
                          onTap: _pickLogo,
                        ),
                        ),
                      ]),
                    ),
                    Panel(
                      title: tr('اسم المحل أو العلامة', 'Shop or brand name'),
                      child: TextField(
                        controller: _name,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, color: AppColors.tx),
                        decoration: InputDecoration(
                          hintText: tr('مثلًا: مقهى رَمز', 'e.g. Ramz Cafe'),
                        ),
                        onChanged: (v) => _b.save(name: v),
                      ),
                    ),
                    Panel(
                      title: tr('الألوان', 'Colours'),
                      child: Row(children: [
                        Expanded(
                            child: _colorTile(
                                tr('الأساسي', 'Main'), _b.primary, () => _pickColor(true))),
                        SizedBox(width: 10),
                        Expanded(
                            child: _colorTile(tr('الثاني', 'Second'), _b.secondary,
                                () => _pickColor(false))),
                      ]),
                    ),
                    Panel(
                      title: tr('خط العناوين', 'Heading font'),
                      child: Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final f in kDesignFonts)
                          Tap(
                            onTap: () => _b.save(font: f),
                            semanticLabel: designFontLabel(f),
                            selected: _b.font == f,
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: _b.font == f ? AppColors.chip : AppColors.s2,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                    color: _b.font == f
                                        ? AppColors.limeLine
                                        : AppColors.line),
                              ),
                              child: Text(
                                _b.name.trim().isEmpty
                                    ? designFontLabel(f)
                                    : _b.name.trim(),
                                style: TextStyle(
                                    fontFamily: f,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: _b.font == f
                                        ? AppColors.accent
                                        : AppColors.tx),
                              ),
                            ),
                          ),
                      ]),
                    ),
                    Panel(
                      child: SwitchRow(
                        label: tr('طبّقها لحالها', 'Apply automatically'),
                        sub: tr('كل قالب وتصميم جديد بيطلع بهويتك',
                            'Every new template and design uses your brand'),
                        value: _b.auto,
                        onChanged: (v) => _b.save(auto: v),
                      ),
                    ),
                    if (!_pro)
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 0),
                        child: NoteLine(
                          icon: Icons.workspace_premium_outlined,
                          tr(
                              'جرّبها ببلاش من ألوان أي قالب (خانة هويتي). مع برو بتنطبق لحالها وبتحفظ بدون علامة.',
                              'Try it free from any template\'s colours ("My brand"). With Pro it applies by itself and saves without the mark.'),
                        ),
                      ),
                  ],
                ),
              ),
              if (!_pro)
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: PrimaryButton(
                    label: tr('شوف رَمز برو', 'See Ramz Pro'),
                    icon: Icons.lock_open_rounded,
                    onTap: () => showPaywall(context, feature: ProFeature.brand),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _logoCircle() {
    final img = LogoStore.instance.image(_b.logo);
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.s2,
        border: Border.all(color: AppColors.line2),
      ),
      clipBehavior: Clip.antiAlias,
      child: img == null
          ? Icon(Icons.add_photo_alternate_outlined, color: AppColors.mut)
          : RawImage(image: img, fit: BoxFit.cover),
    );
  }

  Widget _colorTile(String label, Color c, VoidCallback onTap) => Tap(
        onTap: onTap,
        semanticLabel: '$label ${colorHex(c)}',
        child: Container(
          height: 64,
          padding: EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.s2,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.line2),
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.tx)),
                  Text(colorHex(c),
                      textDirection: TextDirection.ltr,
                      style: TextStyle(fontSize: 12, color: AppColors.mut)),
                ],
              ),
            ),
          ]),
        ),
      );

  /// معاينة حقيقية: ثلاث قوالب بهويتك على رمزك.
  Widget _preview() {
    final item = previewItem();
    final templates =
        _previewIds.map(templateById).whereType<PosterTemplate>().toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: ProCaptureGuard(
        active: !_pro,
        feature: ProFeature.brand,
        child: SizedBox(
          height: 230,
          child: Row(
            children: [
              for (final (i, t) in templates.indexed) ...[
                if (i > 0) SizedBox(width: 10),
                Expanded(child: _thumb(t, item)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _thumb(PosterTemplate t, QrItem item) {
    var o = PosterOptions.defaultsFor(t, item: item)
        .copyWith(palette: kBrandPalette);
    if (t.supportsLogo && _b.logo != null) {
      o = o.copyWith(logo: () => _b.logo, showLogo: true);
    }
    if (t.hasShopName && t.shopAr.isEmpty && _b.name.trim().isNotEmpty) {
      o = o.copyWith(shopName: _b.name.trim());
    }
    return Center(
      child: AspectRatio(
        aspectRatio: 1 / o.size.aspect,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: CustomPaint(
            painter: PosterPainter(
              template: t,
              item: item,
              options: o,
              logo: o.showLogo ? LogoStore.instance.image(o.logo) : null,
              watermark: !_pro,
              guard: !_pro,
            ),
          ),
        ),
      ),
    );
  }
}
