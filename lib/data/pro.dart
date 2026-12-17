import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n.dart';
import '../theme.dart';

/// خطط رَمز برو. نفس المعرّفات بمتجر Apple و Google Play.
enum ProPlan { yearly, monthly, lifetime }

extension ProPlanInfo on ProPlan {
  String get productId => switch (this) {
        ProPlan.monthly => 'com.alhasan.ramz.pro.monthly',
        ProPlan.yearly => 'com.alhasan.ramz.pro.yearly',
        ProPlan.lifetime => 'com.alhasan.ramz.pro.lifetime',
      };

  bool get isSubscription => this != ProPlan.lifetime;

  String get label => switch (this) {
        ProPlan.yearly => tr('سنوي', 'Yearly'),
        ProPlan.monthly => tr('شهري', 'Monthly'),
        ProPlan.lifetime => tr('مدى الحياة', 'Lifetime'),
      };

  /// "بالسنة" / "بالشهر" / "دفعة وحدة".
  String get per => switch (this) {
        ProPlan.yearly => tr('بالسنة', 'per year'),
        ProPlan.monthly => tr('بالشهر', 'per month'),
        ProPlan.lifetime => tr('دفعة وحدة', 'one time'),
      };

  static ProPlan? fromId(String id) {
    for (final p in ProPlan.values) {
      if (p.productId == id) return p;
    }
    return null;
  }
}

/// الأشياء اللي بتفتحها برو (لعنوان شاشة الاشتراك).
enum ProFeature {
  templates,
  watermark,
  styling,
  print,
  bulk,
  attendance,
  treasure,
  lock,
  backup,
  folders,
  design,
  brand,
  inventory,
  widget,
  animate,
  art,
  nfc,
  ocr,
  watch,
  loyalty,
  labels,
}

extension ProFeatureInfo on ProFeature {
  String get reason => switch (this) {
        ProFeature.templates =>
          tr('هذا القالب من قوالب برو', 'This template is part of Pro'),
        ProFeature.watermark => tr('احفظ تصاميمك بدون علامة رَمز',
            'Save your designs without the Ramz mark'),
        ProFeature.styling => tr('الشعار والتدرّج وألوان العيون وأشكالها من برو',
            'Logos, gradients and eye colours and shapes are part of Pro'),
        ProFeature.print => tr('الطباعة بجودة عالية و PDF من برو',
            'High-quality print and PDF are part of Pro'),
        ProFeature.bulk => tr('الإنشاء بالجملة من برو',
            'Bulk create is part of Pro'),
        ProFeature.attendance => tr('استيراد الضيوف وتصدير الحضور من برو',
            'Guest import and attendance export are part of Pro'),
        ProFeature.treasure => tr(
            'أكثر من ${arDigits('$kFreeHuntStations')} محطات بلعبة الكنز من برو',
            'More than $kFreeHuntStations treasure-hunt stations is part of Pro'),
        ProFeature.lock => tr('قفل السجل من برو', 'History lock is part of Pro'),
        ProFeature.backup =>
          tr('النسخ الاحتياطي من برو', 'Backups are part of Pro'),
        ProFeature.folders => tr(
            'أكثر من ${arDigits('$kFreeFolders')} مجلدات من برو',
            'More than $kFreeFolders folders is part of Pro'),
        ProFeature.design => tr('حفظ ومشاركة التصميم من الصفر من برو',
            'Saving and sharing your own designs is part of Pro'),
        ProFeature.brand => tr('هوية علامتك على كل القوالب من برو',
            'Your brand on every template is part of Pro'),
        ProFeature.inventory => tr('الجرد وتصدير الكميات من برو',
            'Stock counts and export are part of Pro'),
        ProFeature.widget => tr('رمزك على الشاشة الرئيسية من برو',
            'Your code on the Home Screen is part of Pro'),
        ProFeature.animate => tr('الرمز المتحرك للستوري من برو',
            'Animated codes for stories are part of Pro'),
        ProFeature.art => tr('حفظ ومشاركة الرمز الفني من برو',
            'Saving and sharing artistic codes is part of Pro'),
        ProFeature.nfc => tr('الكتابة على ستيكرات NFC من برو',
            'Writing NFC stickers is part of Pro'),
        ProFeature.ocr => tr('نسخ النص من الصور من برو',
            'Copying text from photos is part of Pro'),
        ProFeature.watch => tr('رموزك على Apple Watch من برو',
            'Your codes on Apple Watch are part of Pro'),
        ProFeature.loyalty => tr(
            'أكثر من ${arDigits('$kFreeLoyaltyCustomers')} زباين ببطاقة الولاء والتصدير من برو',
            'More than $kFreeLoyaltyCustomers loyalty customers and export are part of Pro'),
        ProFeature.labels => tr('طباعة ملصقات الأسعار و PDF من برو',
            'Printing price labels and PDF are part of Pro'),
      };
}

/// حدود النسخة المجانية.
const kFreeFolders = 3;
const kFreeHuntStations = 3;

/// بطاقة الولاء: المجاني بيجرّبها لحد هالعدد من الزباين.
const kFreeLoyaltyCustomers = 5;

/// قوالب الشخصيات والأفكار المجانية (الباقي برو).
const kFreeTemplateIds = {
  'work_apply',
  'prop_rent',
  'ev_birthday',
  'com_lost',
  'char_peace',
  'char_blob',
  'char_wallet',
  'char_bear',
  'idea_scratch',
  'biz_wifi',
  'biz_social',
};

/// حالة الاشتراك. الشراء كله عن طريق Apple أو Google Play مباشرة،
/// وما في أي سيرفر لرَمز: الفحص بيصير على الجوال.
class Pro extends ChangeNotifier {
  Pro._();
  static final instance = Pro._();

  static const _kActive = 'ramz_pro_active';
  static const _kPlan = 'ramz_pro_plan';
  static const _kExpires = 'ramz_pro_expires';

  SharedPreferences? _prefs;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  bool _started = false;

  bool _active = false;
  ProPlan? _plan;
  DateTime? _expires;

  /// للتجارب فقط.
  @visibleForTesting
  bool? debugOverride;

  bool get isPro => debugOverride ?? _active;
  ProPlan? get plan => _plan;
  DateTime? get expires => _expires;

  /// المنتجات من المتجر (السعر بعملة المستخدم).
  final Map<ProPlan, ProductDetails> products = {};
  bool storeAvailable = false;
  bool loadingProducts = false;
  bool productsFailed = false;

  /// مؤهل للتجربة المجانية للسنوي (Apple بتقرر).
  bool trialEligible = true;

  /// شراء شغّال هلأ.
  bool buying = false;

  /// آخر رسالة للمستخدم بعد شراء أو استرجاع.
  final messages = StreamController<String>.broadcast();

  bool get _supported =>
      !kIsWeb && (Platform.isIOS || Platform.isAndroid || Platform.isMacOS);

  /// بيقرا الحالة المحفوظة، وبعدين يتأكد من المتجر بالخلفية.
  Future<void> init() async {
    if (_started) return;
    _started = true;
    final p = _prefs ??= await SharedPreferences.getInstance();
    _active = p.getBool(_kActive) ?? false;
    _plan = ProPlanInfo.fromId(p.getString(_kPlan) ?? '');
    final e = p.getInt(_kExpires);
    _expires = e == null ? null : DateTime.fromMillisecondsSinceEpoch(e);
    // اشتراك منتهي حسب آخر فحص: نوقفه لحد ما المتجر يقول غير هيك.
    if (_active &&
        _expires != null &&
        _expires!.isBefore(DateTime.now().subtract(Duration(days: 3)))) {
      _active = false;
    }
    if (!_supported) return;
    try {
      _sub = InAppPurchase.instance.purchaseStream.listen(
        _onPurchases,
        onError: (_) {},
      );
      unawaited(_refresh());
    } catch (_) {}
  }

  Future<void> _refresh() async {
    try {
      storeAvailable = await InAppPurchase.instance.isAvailable();
      if (!storeAvailable) return;
      await checkEntitlements();
    } catch (_) {}
  }

  /// يسأل المتجر شو الاشتراكات الفعّالة، بدون أي نافذة للمستخدم.
  Future<void> checkEntitlements() async {
    if (!_supported) return;
    try {
      if (Platform.isIOS || Platform.isMacOS) {
        if (!InAppPurchaseStoreKitPlatform.isStoreKit2Enabled) return;
        final list = await SK2Transaction.currentEntitlements();
        ProPlan? best;
        DateTime? exp;
        for (final t in list) {
          final plan = ProPlanInfo.fromId(t.productId);
          if (plan == null) continue;
          final e = t.expirationDate == null
              ? null
              : DateTime.tryParse(t.expirationDate!);
          if (best == null || _rank(plan) > _rank(best)) {
            best = plan;
            exp = e;
          }
        }
        await _set(best != null, best, best == ProPlan.lifetime ? null : exp);
      } else if (Platform.isAndroid) {
        final add = InAppPurchase.instance
            .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
        final res = await add.queryPastPurchases();
        if (res.error != null) return;
        ProPlan? best;
        for (final pd in res.pastPurchases) {
          final plan = ProPlanInfo.fromId(pd.productID);
          if (plan == null) continue;
          if (pd.status != PurchaseStatus.purchased &&
              pd.status != PurchaseStatus.restored) {
            continue;
          }
          if (pd.pendingCompletePurchase) {
            await InAppPurchase.instance.completePurchase(pd);
          }
          if (best == null || _rank(plan) > _rank(best)) best = plan;
        }
        await _set(best != null, best, null);
      }
    } catch (_) {
      // بدون نت أو المتجر مش جاهز: بنضل على آخر حالة محفوظة.
    }
  }

  int _rank(ProPlan p) => switch (p) {
        ProPlan.lifetime => 3,
        ProPlan.yearly => 2,
        ProPlan.monthly => 1,
      };

  Future<void> _set(bool active, ProPlan? plan, DateTime? expires) async {
    final changed = active != _active || plan != _plan || expires != _expires;
    _active = active;
    _plan = active ? plan : null;
    _expires = active ? expires : null;
    final p = _prefs ??= await SharedPreferences.getInstance();
    await p.setBool(_kActive, _active);
    if (_plan == null) {
      await p.remove(_kPlan);
    } else {
      await p.setString(_kPlan, _plan!.productId);
    }
    if (_expires == null) {
      await p.remove(_kExpires);
    } else {
      await p.setInt(_kExpires, _expires!.millisecondsSinceEpoch);
    }
    if (changed) notifyListeners();
  }

  /// يجيب الأسعار من المتجر.
  Future<void> loadProducts() async {
    if (!_supported || loadingProducts) return;
    loadingProducts = true;
    productsFailed = false;
    notifyListeners();
    try {
      storeAvailable = await InAppPurchase.instance.isAvailable();
      if (!storeAvailable) {
        productsFailed = true;
        return;
      }
      final res = await InAppPurchase.instance.queryProductDetails(
          ProPlan.values.map((p) => p.productId).toSet());
      products.clear();
      for (final d in res.productDetails) {
        final plan = ProPlanInfo.fromId(d.id);
        if (plan == null) continue;
        final prev = products[plan];
        // بأندرويد كل عرض (تجربة مجانية أو بدون) بيجي لحال: نفضّل اللي فيه تجربة.
        if (prev == null || (_hasTrial(d) && !_hasTrial(prev))) {
          products[plan] = d;
        }
      }
      productsFailed = products.isEmpty;
      if (Platform.isIOS || Platform.isMacOS) {
        try {
          trialEligible = await SK2Product.isIntroductoryOfferEligible(
              ProPlan.yearly.productId);
        } catch (_) {}
      } else {
        final y = products[ProPlan.yearly];
        trialEligible = y != null && _hasTrial(y);
      }
    } catch (_) {
      productsFailed = true;
    } finally {
      loadingProducts = false;
      notifyListeners();
    }
  }

  bool _hasTrial(ProductDetails d) {
    if (d is GooglePlayProductDetails) {
      final i = d.subscriptionIndex;
      final offers = d.productDetails.subscriptionOfferDetails;
      if (i == null || offers == null) return false;
      return offers[i].pricingPhases.any((ph) => ph.priceAmountMicros == 0);
    }
    return false;
  }

  /// السعر العادي للخطة (بعد التجربة) بعملة المستخدم.
  String? priceOf(ProPlan plan) {
    final d = products[plan];
    if (d == null) return null;
    if (d is GooglePlayProductDetails) {
      final i = d.subscriptionIndex;
      final offers = d.productDetails.subscriptionOfferDetails;
      if (i != null && offers != null && offers[i].pricingPhases.isNotEmpty) {
        return offers[i].pricingPhases.last.formattedPrice;
      }
    }
    return d.price;
  }

  /// السعر كرقم (للمقارنة بين السنوي والشهري).
  double? rawPriceOf(ProPlan plan) {
    final d = products[plan];
    if (d == null) return null;
    if (d is GooglePlayProductDetails) {
      final i = d.subscriptionIndex;
      final offers = d.productDetails.subscriptionOfferDetails;
      if (i != null && offers != null && offers[i].pricingPhases.isNotEmpty) {
        return offers[i].pricingPhases.last.priceAmountMicros / 1000000;
      }
    }
    return d.rawPrice;
  }

  bool get showTrial => trialEligible && products[ProPlan.yearly] != null;

  /// يبدأ الشراء. النتيجة بتوصل عن طريق [_onPurchases].
  Future<void> buy(ProPlan plan) async {
    final d = products[plan];
    if (d == null || buying) return;
    buying = true;
    notifyListeners();
    try {
      final param = d is GooglePlayProductDetails
          ? GooglePlayPurchaseParam(productDetails: d)
          : PurchaseParam(productDetails: d);
      final ok = await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
      if (!ok) {
        buying = false;
        notifyListeners();
      }
    } catch (e) {
      buying = false;
      notifyListeners();
      messages.add(tr('ما قدرنا نبدأ الشراء، جرّب مرة ثانية',
          "Couldn't start the purchase, try again"));
    }
  }

  /// استرجاع المشتريات (لما يغيّر الجوال أو يرجع يثبّت التطبيق).
  Future<void> restore() async {
    if (!_supported) return;
    try {
      final before = isPro;
      await InAppPurchase.instance.restorePurchases();
      await checkEntitlements();
      if (isPro) {
        messages.add(before
            ? tr('اشتراكك فعّال', 'Your Pro is active')
            : tr('رجعنا اشتراكك، أهلًا فيك ببرو', 'Pro restored. Welcome back'));
      } else {
        messages.add(tr('ما لقينا اشتراك على هذا الحساب',
            'No Pro purchase found on this account'));
      }
    } catch (_) {
      messages.add(tr('ما قدرنا نسترجع، تأكد من النت وجرّب',
          "Couldn't restore, check your connection and try again"));
    }
  }

  /// صفحة إدارة الاشتراك بالمتجر.
  Future<bool> manageSubscription() async {
    if (!_supported) return false;
    try {
      if (Platform.isIOS) {
        await InAppPurchase.instance
            .getPlatformAddition<InAppPurchaseStoreKitPlatformAddition>()
            .showManageSubscriptions();
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    var gotPro = false;
    for (final pd in list) {
      final plan = ProPlanInfo.fromId(pd.productID);
      switch (pd.status) {
        case PurchaseStatus.pending:
          continue;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (plan != null) gotPro = true;
        case PurchaseStatus.error:
          if (buying) {
            messages.add(tr('ما تم الشراء، ما انخصم منك شي',
                "The purchase didn't go through, you weren't charged"));
          }
        case PurchaseStatus.canceled:
          break;
      }
      if (pd.pendingCompletePurchase) {
        try {
          await InAppPurchase.instance.completePurchase(pd);
        } catch (_) {}
      }
    }
    final wasBuying = buying;
    buying = false;
    if (gotPro) {
      await checkEntitlements();
      if (!_active) {
        // المتجر أكد الشراء بس الفحص ما لحق: منفعّلها هلأ.
        final plan = list
            .map((p) => ProPlanInfo.fromId(p.productID))
            .whereType<ProPlan>()
            .firstOrNull;
        await _set(true, plan, null);
      }
      if (wasBuying) {
        messages.add(tr('أهلًا فيك برَمز برو! كل شي مفتوح',
            'Welcome to Ramz Pro! Everything is unlocked'));
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
