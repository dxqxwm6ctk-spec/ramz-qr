import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/pro.dart';
import '../l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// روابط الشروط والخصوصية (مطلوبة جنب الاشتراك).
const kPrivacyUrl = 'https://dxqxwm6ctk-spec.github.io/ramz-pages/privacy.html';
const kTermsUrl = 'https://dxqxwm6ctk-spec.github.io/ramz-pages/terms.html';

/// شروط Apple العامة للتطبيقات (EULA) لنسخة iOS.
const kAppleEulaUrl =
    'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/';

String get termsUrl =>
    !kIsWeb && (Platform.isIOS || Platform.isMacOS) ? kAppleEulaUrl : kTermsUrl;

/// إذا المستخدم مش برو بيفتح شاشة الاشتراك، وبيرجع true إذا صار برو.
Future<bool> requirePro(BuildContext context, ProFeature feature) async {
  if (Pro.instance.isPro) return true;
  await showPaywall(context, feature: feature);
  return Pro.instance.isPro;
}

Future<void> showPaywall(BuildContext context, {ProFeature? feature}) =>
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => PaywallScreen(feature: feature),
    ));

/// شارة "برو" صغيرة.
class ProBadge extends StatelessWidget {
  const ProBadge({super.key, this.small = false});
  final bool small;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(
            horizontal: small ? 5 : 7, vertical: small ? 1 : 2),
        decoration: BoxDecoration(
          color: AppColors.lime,
          borderRadius: BorderRadius.circular(small ? 6 : 8),
        ),
        child: Text(
          tr('برو', 'PRO'),
          style: TextStyle(
            fontSize: small ? 9.5 : 11,
            height: 1.3,
            fontWeight: FontWeight.w700,
            color: AppColors.onLime,
          ),
        ),
      );
}

/// شاشة الاشتراك.
class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key, this.feature});
  final ProFeature? feature;

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  final _pro = Pro.instance;
  ProPlan _plan = ProPlan.yearly;
  StreamSubscription<String>? _msgs;
  bool _wasPro = Pro.instance.isPro;
  bool _restoring = false;

  @override
  void initState() {
    super.initState();
    _pro.addListener(_onPro);
    _msgs = _pro.messages.stream.listen((m) {
      if (mounted) showToast(context, m);
    });
    if (_pro.products.isEmpty) _pro.loadProducts();
  }

  @override
  void dispose() {
    _pro.removeListener(_onPro);
    _msgs?.cancel();
    super.dispose();
  }

  void _onPro() {
    if (!mounted) return;
    setState(() {});
    if (!_wasPro && _pro.isPro) {
      _wasPro = true;
      // نخلي رسالة الترحيب تبيّن، وبعدين نرجع للشغل اللي كان عليه.
      Future.delayed(Duration(milliseconds: 1400), () {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
  }

  Future<void> _restore() async {
    if (_restoring) return;
    setState(() => _restoring = true);
    await _pro.restore();
    if (mounted) setState(() => _restoring = false);
  }

  Future<void> _open(String url) async {
    final ok = await launchUrl(Uri.parse(url),
        mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      showToast(context, tr('ما قدرنا نفتح الرابط', "Couldn't open the link"));
    }
  }

  Future<void> _manage() async {
    if (await _pro.manageSubscription()) return;
    final url = !kIsWeb && Platform.isAndroid
        ? 'https://play.google.com/store/account/subscriptions'
            '?package=com.ramz.ramz_qr'
            '${_pro.plan == null ? '' : '&sku=${_pro.plan!.productId}'}'
        : 'https://apps.apple.com/account/subscriptions';
    await _open(url);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  IconBtn(
                    icon: Icons.close_rounded,
                    label: tr('إغلاق', 'Close'),
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  Spacer(),
                  if (!_pro.isPro)
                    TextButton(
                      onPressed: _restoring ? null : _restore,
                      child: Text(
                        _restoring
                            ? tr('لحظة…', 'One moment…')
                            : tr('استرجاع المشتريات', 'Restore purchases'),
                        style: TextStyle(color: AppColors.tx2, fontSize: 14),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 20),
                children: [
                  _hero(),
                  SizedBox(height: 22),
                  // الأسعار أول إشي، والمزايا تحتها.
                  if (_pro.isPro) _status() else _plans(),
                  SizedBox(height: 18),
                  _features(),
                  SizedBox(height: 12),
                  _freeNote(),
                ],
              ),
            ),
            if (!_pro.isPro) _bottom(bottom),
          ],
        ),
      ),
    );
  }

  Widget _hero() => Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              RamzLogo(size: 68),
              PositionedDirectional(
                top: -8,
                end: -14,
                child: ProBadge(),
              ),
            ],
          ),
          SizedBox(height: 16),
          Text(
            tr('رَمز برو', 'Ramz Pro'),
            style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: AppColors.tx,
                height: 1.2),
          ),
          SizedBox(height: 6),
          Text(
            _pro.isPro
                ? tr('كل شي مفتوح إلك', 'Everything is unlocked for you')
                : widget.feature?.reason ??
                    tr('افتح كل أدوات رَمز للشغل الحقيقي',
                        'Unlock every Ramz tool for real work'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: AppColors.mut, height: 1.5),
          ),
        ],
      );

  Widget _features() {
    final rows = <(IconData, String, String)>[
      (
        Icons.auto_awesome_rounded,
        tr('كل القوالب', 'Every template'),
        tr('٣٩ شخصية وفكرة مجنونة للبوسترات',
            '39 characters and wild ideas for posters'),
      ),
      (
        Icons.layers_clear_outlined,
        tr('بدون علامة رَمز', 'No Ramz mark'),
        tr('على البوسترات والستيكرات', 'On posters and stickers'),
      ),
      (
        Icons.palette_outlined,
        tr('التصميم الكامل', 'Full styling'),
        tr('شعار بنص الرمز، ألوان وتدرّجات، وشكل العيون',
            'Logo in the code, colours, gradients and eye shapes'),
      ),
      (
        Icons.print_outlined,
        tr('طباعة بجودة عالية', 'High-quality print'),
        tr('PDF و A4 جاهز للمطبعة', 'Print-ready A4 and PDF'),
      ),
      (
        Icons.storefront_outlined,
        tr('أدوات المحلات', 'Business tools'),
        tr('إنشاء بالجملة من إكسل، وتصدير قائمة الحضور',
            'Bulk create from Excel, and attendance export'),
      ),
      (
        Icons.emoji_events_outlined,
        tr('لعبة الكنز بدون حد', 'Unlimited treasure hunts'),
        tr('أكثر من ٣ محطات', 'More than 3 stations'),
      ),
      (
        Icons.lock_outline_rounded,
        tr('القفل والنسخ الاحتياطي', 'Lock and backup'),
        tr('ومجلدات للسجل بدون حد', 'Plus unlimited history folders'),
      ),
    ];
    return Container(
      padding: EdgeInsets.fromLTRB(14, 6, 14, 6),
      decoration: BoxDecoration(
        color: AppColors.s1,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          for (final (icon, title, sub) in rows)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.limeSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, size: 20, color: AppColors.accent),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.tx)),
                        Text(sub,
                            style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.mut,
                                height: 1.4)),
                      ],
                    ),
                  ),
                  if (_pro.isPro)
                    Icon(Icons.check_circle_rounded,
                        size: 20, color: AppColors.accent),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _freeNote() => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.favorite_outline_rounded, size: 16, color: AppColors.mut),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              tr(
                  'المسح والإنشاء العادي والرسالة السرية ودرع الاحتيال بيضلوا مجانيين، وكل شي بيشتغل بدون نت.',
                  'Scanning, normal codes, secret messages and the fraud shield stay free, and everything works offline.'),
              style:
                  TextStyle(fontSize: 12.5, color: AppColors.mut, height: 1.5),
            ),
          ),
        ],
      );

  Widget _plans() {
    if (_pro.loadingProducts && _pro.products.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
            child: CircularProgressIndicator(color: AppColors.accent)),
      );
    }
    if (_pro.products.isEmpty) {
      return Container(
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.s1,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          children: [
            Text(
              tr('الأسعار مش ظاهرة هلأ. تأكد من النت وجرّب كمان مرة.',
                  "Prices aren't showing right now. Check your connection and try again."),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.tx2, height: 1.5),
            ),
            SizedBox(height: 8),
            TextButton(
              onPressed: _pro.loadProducts,
              child: Text(tr('جرّب كمان مرة', 'Try again'),
                  style: TextStyle(color: AppColors.accent)),
            ),
          ],
        ),
      );
    }
    final m = _pro.rawPriceOf(ProPlan.monthly);
    final y = _pro.rawPriceOf(ProPlan.yearly);
    final save = (m != null && y != null && m > 0)
        ? ((1 - y / (m * 12)) * 100).round()
        : null;
    return Column(
      children: [
        for (final p in ProPlan.values)
          if (_pro.products[p] != null)
            Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: _PlanCard(
                plan: p,
                price: _pro.priceOf(p) ?? '',
                selected: _plan == p,
                badge: p == ProPlan.yearly && save != null && save > 0
                    ? tr('وفّر ${arDigits(save)}٪', 'Save $save%')
                    : null,
                note: p == ProPlan.yearly && _pro.showTrial
                    ? tr('أول ٣ أيام مجانًا', 'First 3 days free')
                    : p == ProPlan.lifetime
                        ? tr('بدون اشتراك', 'No subscription')
                        : null,
                onTap: () => setState(() => _plan = p),
              ),
            ),
      ],
    );
  }

  String get _cta {
    if (_plan == ProPlan.yearly && _pro.showTrial) {
      return tr('جرّب ٣ أيام مجانًا', 'Try 3 days free');
    }
    if (_plan == ProPlan.lifetime) return tr('اشترِ مدى الحياة', 'Buy lifetime');
    return tr('اشترك برَمز برو', 'Subscribe to Pro');
  }

  String _terms() {
    // عزل السعر حتى ما تنقلب العملة جوّا الجملة العربية.
    final price = '\u2066${_pro.priceOf(_plan) ?? ''}\u2069';
    switch (_plan) {
      case ProPlan.lifetime:
        return tr(
            'دفعة وحدة بـ $price، بدون تجديد ولا اشتراك. بتضل إلك على نفس حساب ${_storeName()}.',
            'One payment of $price, no renewal and no subscription. It stays yours on the same ${_storeName()} account.');
      case ProPlan.yearly:
      case ProPlan.monthly:
        final period = _plan == ProPlan.yearly
            ? tr('سنة', 'year')
            : tr('شهر', 'month');
        final trial = _plan == ProPlan.yearly && _pro.showTrial
            ? tr('بعد ٣ أيام مجانية، ', 'After a 3-day free trial, ')
            : '';
        return tr(
            '$trialالاشتراك بـ $price كل $period، وبيتجدد تلقائيًا إلا إذا ألغيته قبل نهاية الفترة بـ٢٤ ساعة على الأقل. المبلغ بينخصم من حساب ${_storeName()}، وبتقدر تلغي أي وقت من إعدادات الاشتراكات بحسابك.',
            '${trial}Pro is $price per $period and renews automatically unless you cancel at least 24 hours before the period ends. Payment is charged to your ${_storeName()} account, and you can cancel any time in your account’s subscription settings.');
    }
  }

  String _storeName() => !kIsWeb && Platform.isAndroid
      ? 'Google Play'
      : 'Apple';

  Widget _bottom(double safeBottom) => Container(
        padding: EdgeInsets.fromLTRB(20, 12, 20, safeBottom + 10),
        decoration: BoxDecoration(
          color: AppColors.bg,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PrimaryButton(
              label: _pro.buying ? tr('لحظة…', 'One moment…') : _cta,
              onTap: _pro.buying || _pro.products[_plan] == null
                  ? null
                  : () => _pro.buy(_plan),
            ),
            if (_pro.products[_plan] != null) ...[
              SizedBox(height: 10),
              Text(
                _terms(),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 11.5, color: AppColors.mut, height: 1.5),
              ),
            ],
            SizedBox(height: 4),
            _links(),
          ],
        ),
      );

  Widget _links() => Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton(
            onPressed: () => _open(termsUrl),
            child: Text(tr('شروط الاستخدام', 'Terms of Use'),
                style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.tx2,
                    decoration: TextDecoration.underline,
                    decorationColor: AppColors.tx2)),
          ),
          TextButton(
            onPressed: () => _open(kPrivacyUrl),
            child: Text(tr('سياسة الخصوصية', 'Privacy Policy'),
                style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.tx2,
                    decoration: TextDecoration.underline,
                    decorationColor: AppColors.tx2)),
          ),
        ],
      );

  Widget _status() {
    final p = _pro.plan;
    final e = _pro.expires;
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.limeSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.limeLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(Icons.verified_rounded, color: AppColors.accent),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                p == null
                    ? tr('إنت مشترك برَمز برو', "You're on Ramz Pro")
                    : tr('إنت مشترك برَمز برو (${p.label})',
                        "You're on Ramz Pro (${p.label})"),
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.tx),
              ),
            ),
          ]),
          if (e != null && p != ProPlan.lifetime) ...[
            SizedBox(height: 6),
            Text(
              tr('الفترة الحالية لحد ${dayLabel(e.toLocal())}',
                  'Current period until ${dayLabel(e.toLocal())}'),
              style: TextStyle(color: AppColors.mut, fontSize: 13),
            ),
          ],
          if (p != ProPlan.lifetime) ...[
            SizedBox(height: 12),
            OutlinedButton(
              onPressed: _manage,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.tx,
                side: BorderSide(color: AppColors.line2),
                padding: EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(tr('إدارة الاشتراك', 'Manage subscription')),
            ),
          ],
          SizedBox(height: 4),
          _links(),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.price,
    required this.selected,
    required this.onTap,
    this.badge,
    this.note,
  });

  final ProPlan plan;
  final String price;
  final bool selected;
  final String? badge;
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        selected: selected,
        semanticLabel: '${plan.label} $price ${plan.per}',
        child: AnimatedContainer(
          duration: Duration(milliseconds: 160),
          padding: EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: selected ? AppColors.limeSoft : AppColors.s1,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: selected ? AppColors.lime : AppColors.line,
                width: selected ? 2 : 1),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? AppColors.accent : AppColors.dim,
                size: 22,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text(plan.label,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.tx)),
                      if (badge != null) ...[
                        SizedBox(width: 8),
                        Container(
                          padding:
                              EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.lime,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(badge!,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.onLime)),
                        ),
                      ],
                    ]),
                    if (note != null)
                      Text(note!,
                          style: TextStyle(
                              fontSize: 12.5, color: AppColors.mut)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(price,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.tx)),
                  Text(plan.per,
                      style: TextStyle(fontSize: 12, color: AppColors.mut)),
                ],
              ),
            ],
          ),
        ),
      );
}

/// بطاقة صغيرة بتفتح شاشة برو، أو بتبيّن إنه مفعّل.
class ProCard extends StatelessWidget {
  const ProCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Pro.instance,
      builder: (context, _) {
        final pro = Pro.instance.isPro;
        return Tap(
          onTap: () => showPaywall(context),
          semanticLabel: tr('رَمز برو', 'Ramz Pro'),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.limeSoft,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.limeLine),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.lime,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                      pro
                          ? Icons.verified_rounded
                          : Icons.workspace_premium_rounded,
                      color: AppColors.onLime,
                      size: 22),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('رَمز برو', 'Ramz Pro'),
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.tx)),
                      SizedBox(height: 2),
                      Text(
                          pro
                              ? tr('مفعّل، شكرًا إنك بتدعم رَمز',
                                  'Active, thanks for supporting Ramz')
                              : tr('كل القوالب، بدون علامة، وطباعة بجودة عالية',
                                  'All templates, no watermark, print quality'),
                          maxLines: 2,
                          style: TextStyle(
                              fontSize: 12.5, color: AppColors.mut)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: AppColors.mut),
              ],
            ),
          ),
        );
      },
    );
  }
}
