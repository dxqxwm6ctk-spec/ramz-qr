import '../data/brand_kit.dart';
import '../data/pro.dart';
import 'package:flutter/material.dart';

import '../data/qr_item.dart';
import '../l10n.dart';
import 'doodles.dart';

/// النص اللي طلبه المستخدم بالحرف: أول اقتراح ونص قوالب الفضول.
const kFeaturedCaption = 'بعرف فضولك ما بيسمح لك ما تمسحه';

/// النص الإنجليزي المقابل لنص المستخدم.
const kFeaturedCaptionEn = "Your curiosity won't let you walk past this";

/// اقتراحات النص (المستخدم يقدر يختار أو يكتب نصه).
const kCaptionPresets = <String>[
  kFeaturedCaption,
  'امسحه إذا بتجرأ',
  'في مفاجأة إلك هون',
  'لا تمسحه... جد لا تمسحه',
  'امسحني وشوف',
  'امسحني هسه',
  'شو بتستنى؟ امسح!',
  'امسح للدفع',
  'امسح وشوف المنيو',
  'امسح للواي فاي',
  'المحفظة فاضية… امسح وادفع',
  'عادي، مش لازم تمسحه…',
  'لا تمسحه!!',
  'بوو! امسحني إذا بتجرأ',
  'امسحني يا إنسان',
  'يلا… امسحه بسرعة',
  'شو مخبّى هون؟',
  'مفاجأة! امسحها',
  'امسحه… تعبنا واحنا شايلينه',
  'عندي سر… بس لا تحكي لحدا',
  'خطوة صغيرة… امسحها',
  'البطل وصل… امسح!',
  'اصطدت إشي حلو… امسحه',
  'امسحه قبل ما يطير',
  'لا تصحّيها… بس امسحه',
  'شوي شوي… بس امسحه',
  'امسحه بحب',
  'امسحه قبل ما يذوب',
  'قهوتك جاهزة… امسحها',
  'صورة للذكرى… امسحها',
  'وصلك مكتوب… افتحه',
  'لقيت الكنز؟ امسحه',
  'امسحه وانطلق!',
  'الدرس اليوم: امسح الرمز',
  'لا تلمسني… بس امسحني',
  'جبتلك إشي… امسحه',
  'اخدش… وشوف شو ربحت',
  'الكاميرا جاهزة… وإنت؟',
  'إذا قريت آخر سطر… نظرك ممتاز',
  'لاقي الطريق… أو اختصر وامسح',
  'تحفة فنية… امسحها لتفهمها',
  'طلعتلك الجائزة! امسحها',
  'تحميل الفضول ٩٩٪… الباقي عليك',
  'لا تطوّل فيه… بس امسحه',
  'تابعنا',
  'شكرًا لك',
];

/// اقتراحات إنجليزية مكتوبة بروح النص العربي، مش ترجمة حرفية.
const kCaptionPresetsEn = <String>[
  kFeaturedCaptionEn,
  'Scan it. You know you want to.',
  'Something is waiting for you here',
  "Don't scan this. Seriously.",
  'Scan me and see',
  'Scan me now',
  'What are you waiting for? Scan!',
  'Scan to pay',
  'Scan for the menu',
  'Scan for Wi-Fi',
  'Wallet empty? Scan and pay',
  "It's fine, you don't have to scan it…",
  'Boo! Scan me if you dare',
  'Scan me, human',
  'Quick, scan it',
  "What's hidden here?",
  'Surprise! Scan it',
  'I have a secret… keep it between us',
  'One small step… scan it',
  'Scan it before it flies away',
  "Don't wake it… just scan it",
  'Scan it with love',
  'Scan it before it melts',
  'Your coffee is ready… scan it',
  'You\'ve got mail… open it',
  'Found the treasure? Scan it',
  'Scan and go!',
  "Today's lesson: scan the code",
  'Scratch… and see what you won',
  'Camera ready… are you?',
  'Read the last line? Great eyesight',
  'Find the way… or just scan',
  'A masterpiece. Scan to understand it',
  'Curiosity loading 99%… the rest is up to you',
  'Follow us',
  'Thank you!',
];

/// الاقتراحات حسب لغة التطبيق.
List<String> get captionPresets => isEn ? kCaptionPresetsEn : kCaptionPresets;

/// اقتراحات عملية لقوالب الشغل والمحلات، حسب الفئة.
const _bizCaptions = <PosterCategory, (List<String>, List<String>)>{
  PosterCategory.business: (
    [
      'امسح وشوف المنيو',
      'امسح واطلب من جوالك',
      'امسح وادفع بسرعة',
      'امسح واحجز موعدك',
      'امسح وقيّمنا بثواني',
      'امسح وتابعنا',
      'امسح واتصل بالواي فاي',
      'امسح واستخدم الخصم'
    ],
    [
      'Scan for the menu',
      'Scan to order from your phone',
      'Scan to pay quickly',
      'Scan to book a visit',
      'Scan to rate us in seconds',
      'Scan to follow us',
      'Scan to join the Wi-Fi',
      'Scan to use your discount'
    ],
  ),
  PosterCategory.work: (
    [
      'امسح وقدّم طلبك',
      'امسح وشوف سيرتي الذاتية',
      'امسح وشوف أعمالي',
      'امسح واحفظ رقمي',
      'امسح وانضم للاجتماع',
      'امسح وتواصل معي'
    ],
    [
      'Scan to apply',
      'Scan to see my CV',
      'Scan to see my work',
      'Scan to save my details',
      'Scan to join the meeting',
      'Scan to get in touch'
    ],
  ),
  PosterCategory.property: (
    [
      'امسح وشوف الصور والموقع',
      'امسح وشوف السعر والتفاصيل',
      'امسح واتصل بالمالك',
      'امسح واحجز موعد معاينة'
    ],
    [
      'Scan for photos and the location',
      'Scan for the price and details',
      'Scan to call the owner',
      'Scan to book a viewing'
    ],
  ),
  PosterCategory.events: (
    [
      'امسح لتأكيد الحضور',
      'امسح وشوف الموقع',
      'امسح وسجّل اسمك',
      'امسح وارفع صورك',
      'امسح وشوف البرنامج'
    ],
    [
      'Scan to RSVP',
      'Scan for directions',
      'Scan to register',
      'Scan to upload your photos',
      'Scan for the schedule'
    ],
  ),
  PosterCategory.community: (
    [
      'امسح وتبرّع',
      'امسح وسجّل اسمك',
      'امسح وشوف الواجب',
      'امسح وجاوب على الاستبيان',
      'إذا شفته امسح وتواصل معنا',
      'امسح وبتوصلني رسالة'
    ],
    [
      'Scan to donate',
      'Scan to sign up',
      'Scan for the homework',
      'Scan to answer the survey',
      'If you see it, scan and contact us',
      "Scan and I'll get your message"
    ],
  ),
};

/// الاقتراحات المناسبة للقالب: الشغل بياخد جمل عملية، والباقي جمل الفضول.
List<String> captionPresetsFor(PosterTemplate t) {
  final b = _bizCaptions[t.category];
  if (b == null) return captionPresets;
  final list = isEn ? b.$2 : b.$1;
  final own = t.defaultCaption;
  return [own, ...list.where((s) => s != own)];
}

enum PosterCategory {
  business,
  work,
  property,
  events,
  community,
  characters,
  ideas,
  curiosity,
  sticker,
  wallpaper,
  print
}

extension PosterCategoryInfo on PosterCategory {
  String get label => switch (this) {
        PosterCategory.business => tr('محلات', 'Shops'),
        PosterCategory.work => tr('شغل ووظائف', 'Work & jobs'),
        PosterCategory.property => tr('بيع وإيجار', 'Sell & rent'),
        PosterCategory.events => tr('مناسبات', 'Events'),
        PosterCategory.community => tr('تعليم وخير', 'Community'),
        PosterCategory.characters => tr('شخصيات', 'Characters'),
        PosterCategory.ideas => tr('أفكار مجنونة', 'Wild ideas'),
        PosterCategory.curiosity => tr('فضول', 'Curiosity'),
        PosterCategory.sticker => tr('ملصقات', 'Stickers'),
        PosterCategory.wallpaper => tr('خلفيات', 'Wallpapers'),
        PosterCategory.print => tr('للطباعة', 'Print'),
      };

  /// قوالب احترافية نظيفة (بدون شخصيات).
  bool get isBusiness =>
      this == PosterCategory.business ||
      this == PosterCategory.work ||
      this == PosterCategory.property ||
      this == PosterCategory.events ||
      this == PosterCategory.community;

  /// فئات قوالبها برو (إلا القليل المجاني).
  bool get isProCategory =>
      isBusiness ||
      this == PosterCategory.characters ||
      this == PosterCategory.ideas;

  IconData get icon => switch (this) {
        PosterCategory.characters => Icons.mood_rounded,
        PosterCategory.ideas => Icons.lightbulb_outline_rounded,
        PosterCategory.business => Icons.storefront_outlined,
        PosterCategory.work => Icons.work_outline_rounded,
        PosterCategory.property => Icons.sell_outlined,
        PosterCategory.events => Icons.celebration_outlined,
        PosterCategory.community => Icons.volunteer_activism_outlined,
        PosterCategory.curiosity => Icons.visibility_rounded,
        PosterCategory.sticker => Icons.emoji_emotions_outlined,
        PosterCategory.wallpaper => Icons.smartphone_rounded,
        PosterCategory.print => Icons.print_outlined,
      };
}

/// مقاس الصورة النهائية.
enum PosterSize { square, portrait, story, a4, card }

extension PosterSizeInfo on PosterSize {
  /// المقاس بالبكسل عند التصدير.
  Size get pixels => switch (this) {
        PosterSize.square => const Size(1080, 1080),
        PosterSize.portrait => const Size(1080, 1350),
        PosterSize.story => const Size(1080, 1920),
        PosterSize.a4 => const Size(2480, 3508),
        // كرت شخصي ٨٫٩×٥٫١ سم على ٣٠٠ نقطة.
        PosterSize.card => const Size(1050, 600),
      };

  /// الارتفاع ÷ العرض.
  double get aspect => pixels.height / pixels.width;

  String get label => switch (this) {
        PosterSize.square => '1:1',
        PosterSize.portrait => '4:5',
        PosterSize.story => '9:16',
        PosterSize.a4 => 'A4',
        PosterSize.card => '7:4',
      };

  String get longLabel => switch (this) {
        PosterSize.square => tr('مربع', 'Square'),
        PosterSize.portrait => tr('بوست', 'Post'),
        PosterSize.story => tr('ستوري', 'Story'),
        PosterSize.a4 => tr('ورقة A4', 'A4 page'),
        PosterSize.card => tr('كرت', 'Card'),
      };
}

/// طريقة ترتيب القالب.
enum PosterScene {
  /// نص فوق ورمز تحت وسهم بينهم.
  teaserTop,

  /// رمز فوق ونص تحت.
  teaserBottom,

  /// شخصية بتطل من جنب الصورة.
  teaserPeekSide,

  /// شخصية كبيرة بتطل من تحت.
  teaserPeekBottom,

  /// رمز بجهة ونص وشخصية بالجهة الثانية.
  teaserSide,

  /// ملصق: الرمز على بطن الشخصية.
  stickerBelly,

  /// ملصق: الشخصية ماسكة لوحة فيها الرمز.
  stickerSign,

  /// خلفية جوال: بطاقة الرمز وشخصية ماسكة غرض.
  wallpaper,

  /// ورقة للطباعة: عنوان وبطاقة وشخصية بتطل فوقها.
  printCard,

  // ---- شخصيات كبيرة ----
  /// حبة فول بطاقية بتعمل سلام، والرمز فوق مع سهم.
  charPeace,

  /// كتلة ستيكر والرمز على بطنها.
  charBlob,

  /// رافعة الرمز فوق راسها زي اليافطة.
  charSign,

  /// قطة زعلانة بجزدان فاضي وماسكة الرمز.
  charWallet,

  /// دب بيطل من ورا بطاقة الدفع.
  charBear,

  /// بنظارة شمسية متكية على الرمز.
  charCool,

  /// مصدومة بتأشر على الرمز.
  charShock,

  /// شبح بيطل من ورا الرمز.
  charGhost,

  /// روبوت شاشته هي الرمز.
  charRobot,

  /// بتصوّر الرمز بالجوال.
  charPhone,

  /// محقق بعدسة مكبرة.
  charDetective,

  /// شيف ماسك لوح المنيو.
  charChef,

  /// علبة هدية عليها الرمز.
  charGift,

  /// اثنين شايلين الرمز.
  charDuo,

  /// الرمز داخل فقاعة سر.
  charWhisper,

  /// رائد فضاء والرمز هو العلم.
  charSpace,

  /// بطل خارق رافع الرمز.
  charHero,

  /// صياد طلّع الرمز بالصنارة.
  charFishing,

  /// الرمز طاير ببالونات.
  charBalloons,

  /// قطة نايمة فوق الرمز.
  charSleepy,

  /// سلحفاة شايلة الرمز.
  charTurtle,

  /// قلب بيحضن الرمز.
  charHeart,

  /// بطريق بالثلج.
  charPenguin,

  /// كاسة قهوة عليها الرمز.
  charCoffee,

  /// صورة بولارويد.
  charPolaroid,

  /// مكتوب طالع من ظرف.
  charEnvelope,

  /// صندوق كنز.
  charTreasure,

  /// صاروخ.
  charRocket,

  /// أستاذ ولوح.
  charTeacher,

  /// صبّارة ويافطة.
  charCactus,

  /// كلب جايب الرمز.
  charDog,

  /// بطاقة اخدش واربح.
  ideaScratch,

  /// شاشة كاميرا.
  ideaCamera,

  /// لوحة فحص النظر.
  ideaEyeChart,

  /// متاهة.
  ideaMaze,

  /// تحفة بمتحف.
  ideaMuseum,

  /// ماكينة الملقط.
  ideaClaw,

  /// نافذة كمبيوتر.
  ideaPopup,

  /// دوامة تنويم.
  ideaHypno,

  // ---- احترافي ----
  /// منيو أو طاولة: اسم المحل وخط زخرفة والرمز ببطاقة.
  bizMenu,

  /// كرت شخصي أفقي.
  bizCard,

  /// لوحة واي فاي نظيفة.
  bizWifi,

  /// قيّمنا مع نجوم.
  bizReview,

  /// تابعنا مع شارات المنصات.
  bizSocial,

  /// روابطي: رمز رئيسي وصف لكل حساب برمزه.
  bizLinks,

  /// دعوة بإطار مزدوج وخط أنيق.
  bizInvite,

  /// امسح للدفع.
  bizPay,

  /// للبيع أو للإيجار.
  bizSale,

  /// تذكرة فعالية.
  bizTicket,

  /// عنوان ملوّن صغير، اسم كبير، تفاصيل كبطاقات، والرمز (وظيفة، سيرة، موعد).
  bizChips,

  /// شريط ملوّن فوق فيه العنوان، وتحته التفاصيل والرمز (للبيع، مفقود).
  bizListing,
}

/// ألوان قالب.
@immutable
class PosterPalette {
  final String id;
  final Color bg;
  final Color? bg2;
  final Color text;
  final Color ink;
  final Color accent;
  final Color accent2;
  final Color charFill;
  final Color card;

  /// لون نقاط الرمز (غامق دائمًا حتى ينقرا).
  final Color code;
  final Color code2;

  /// خلفية شفافة (للملصقات).
  final bool transparent;

  const PosterPalette({
    required this.id,
    required this.bg,
    this.bg2,
    required this.text,
    this.ink = const Color(0xFF15171A),
    required this.accent,
    required this.accent2,
    this.charFill = Colors.white,
    this.card = Colors.white,
    this.code = const Color(0xFF111418),
    this.code2 = const Color(0xFF111418),
    this.transparent = false,
  });

  bool get isDark => bg.computeLuminance() < 0.25 && !transparent;

  DoodleInk get doodleInk => DoodleInk(
        line: ink,
        fill: charFill,
        accent: accent,
        accent2: accent2,
      );
}

/// القوالب الجاهزة.
abstract final class PosterPalettes {
  static const cream = PosterPalette(
    id: 'cream',
    bg: Color(0xFFFFF6E5),
    bg2: Color(0xFFFFE9C7),
    text: Color(0xFF1A1714),
    accent: Color(0xFFFF6B4A),
    accent2: Color(0xFFFFC53D),
  );
  static const sky = PosterPalette(
    id: 'sky',
    bg: Color(0xFFE4F2FF),
    bg2: Color(0xFFC9E4FF),
    text: Color(0xFF0E2440),
    accent: Color(0xFF2F6BFF),
    accent2: Color(0xFFFFC53D),
    code: Color(0xFF0E2440),
    code2: Color(0xFF1C3F7A),
  );
  static const pink = PosterPalette(
    id: 'pink',
    bg: Color(0xFFFFE6F0),
    bg2: Color(0xFFFFCFE2),
    text: Color(0xFF3A0B22),
    accent: Color(0xFFFF3F84),
    accent2: Color(0xFF7C4DFF),
    charFill: Color(0xFFFFF8FB),
    code: Color(0xFF3A0B22),
    code2: Color(0xFF5B1640),
  );
  static const lime = PosterPalette(
    id: 'lime',
    bg: Color(0xFFF0FBCB),
    bg2: Color(0xFFD9F57E),
    text: Color(0xFF0D1014),
    accent: Color(0xFF0D1014),
    accent2: Color(0xFFFF6B4A),
  );
  static const lavender = PosterPalette(
    id: 'lavender',
    bg: Color(0xFFEFE9FF),
    bg2: Color(0xFFDCD0FF),
    text: Color(0xFF221248),
    accent: Color(0xFF6A4CFF),
    accent2: Color(0xFFFF9F1C),
    code: Color(0xFF221248),
    code2: Color(0xFF3B1E85),
  );
  static const mint = PosterPalette(
    id: 'mint',
    bg: Color(0xFFE1F8EE),
    bg2: Color(0xFFC3EFDB),
    text: Color(0xFF07382A),
    accent: Color(0xFF0E9F6E),
    accent2: Color(0xFFFFC53D),
    code: Color(0xFF07382A),
    code2: Color(0xFF0B4F3B),
  );
  static const lemon = PosterPalette(
    id: 'lemon',
    bg: Color(0xFFFFE45C),
    bg2: Color(0xFFFFD21F),
    text: Color(0xFF15171A),
    accent: Color(0xFF15171A),
    accent2: Color(0xFFFF5A5F),
  );
  static const sunset = PosterPalette(
    id: 'sunset',
    bg: Color(0xFFFF9466),
    bg2: Color(0xFFFFC977),
    text: Color(0xFF2A1205),
    accent: Color(0xFF2A1205),
    accent2: Color(0xFFFFF1C9),
    code: Color(0xFF2A1205),
    code2: Color(0xFF5A260D),
  );
  static const night = PosterPalette(
    id: 'night',
    bg: Color(0xFF0E1116),
    bg2: Color(0xFF1C2430),
    text: Color(0xFFF3F5F0),
    accent: Color(0xFFC8F23C),
    accent2: Color(0xFFFF7AA8),
  );
  static const navy = PosterPalette(
    id: 'navy',
    bg: Color(0xFF0F1B3D),
    bg2: Color(0xFF203A7A),
    text: Color(0xFFFFF4D6),
    accent: Color(0xFFFFC53D),
    accent2: Color(0xFF7FD1FF),
    code: Color(0xFF0F1B3D),
    code2: Color(0xFF203A7A),
  );
  static const grape = PosterPalette(
    id: 'grape',
    bg: Color(0xFF2A1240),
    bg2: Color(0xFF52226F),
    text: Color(0xFFFFFFFF),
    accent: Color(0xFFFF7AC6),
    accent2: Color(0xFFFFD84D),
    code: Color(0xFF2A1240),
    code2: Color(0xFF52226F),
  );
  static const forest = PosterPalette(
    id: 'forest',
    bg: Color(0xFF0F2E25),
    bg2: Color(0xFF1C4D3D),
    text: Color(0xFFEFFBC9),
    accent: Color(0xFFC8F23C),
    accent2: Color(0xFFFFB36B),
    code: Color(0xFF0F2E25),
    code2: Color(0xFF1C4D3D),
  );
  static const clear = PosterPalette(
    id: 'clear',
    bg: Color(0x00FFFFFF),
    text: Color(0xFF15171A),
    accent: Color(0xFFFF3F84),
    accent2: Color(0xFFFFC53D),
    code: Color(0xFF2B1260),
    code2: Color(0xFF0B5E8C),
    transparent: true,
  );
  static const clearMint = PosterPalette(
    id: 'clear_mint',
    bg: Color(0x00FFFFFF),
    text: Color(0xFF07382A),
    accent: Color(0xFF0E9F6E),
    accent2: Color(0xFFFFC53D),
    charFill: Color(0xFFE6FFF3),
    code: Color(0xFF07382A),
    code2: Color(0xFF0E6E8C),
    transparent: true,
  );
  static const clearPeach = PosterPalette(
    id: 'clear_peach',
    bg: Color(0x00FFFFFF),
    text: Color(0xFF3A0B22),
    accent: Color(0xFFFF6B4A),
    accent2: Color(0xFF7C4DFF),
    charFill: Color(0xFFFFE7D6),
    code: Color(0xFF3A0B22),
    code2: Color(0xFF6A1B4D),
    transparent: true,
  );

  static const paper = PosterPalette(
    id: 'paper',
    bg: Color(0xFFF1F1EF),
    bg2: Color(0xFFE6E6E3),
    text: Color(0xFF15171A),
    accent: Color(0xFFFF6B4A),
    accent2: Color(0xFFFFC53D),
  );

  static const light = [cream, sky, pink, lime, lavender, mint];
  static const toon = [paper, cream, lemon, sky, pink, lime, night];
  static const dark = [night, navy, grape, forest];

  // ---- ألوان القوالب الاحترافية ----
  static const ivory = PosterPalette(
      id: 'ivory',
      bg: Color(0xFFF7F2E8),
      text: Color(0xFF1F1A14),
      accent: Color(0xFFB08D57),
      accent2: Color(0xFF8A6A3A),
      card: Colors.white);
  static const noir = PosterPalette(
      id: 'noir',
      bg: Color(0xFF111112),
      bg2: Color(0xFF1C1B19),
      text: Color(0xFFF3EAD7),
      accent: Color(0xFFC9A45C),
      accent2: Color(0xFFE6CF9A),
      card: Color(0xFFFBF7EE));
  static const emerald = PosterPalette(
      id: 'emerald',
      bg: Color(0xFF0E3B2E),
      bg2: Color(0xFF0A2E24),
      text: Color(0xFFF1EBDD),
      accent: Color(0xFFD4B26A),
      accent2: Color(0xFFE9D7A4),
      card: Color(0xFFFBF8F0));
  static const midnight = PosterPalette(
      id: 'midnight',
      bg: Color(0xFF0F1F3D),
      bg2: Color(0xFF0A1630),
      text: Color(0xFFF4F1EA),
      accent: Color(0xFFE0B15C),
      accent2: Color(0xFFF2D49B),
      card: Colors.white);
  static const blush = PosterPalette(
      id: 'blush',
      bg: Color(0xFFF8E9E4),
      text: Color(0xFF3A2626),
      accent: Color(0xFFC27C6E),
      accent2: Color(0xFFE0A899),
      card: Colors.white);
  static const paperWhite = PosterPalette(
      id: 'paper_white',
      bg: Color(0xFFFFFFFF),
      text: Color(0xFF14171C),
      accent: Color(0xFF14171C),
      accent2: Color(0xFF5B6270),
      card: Color(0xFFF4F5F7));
  static const terracotta = PosterPalette(
      id: 'terracotta',
      bg: Color(0xFFEEDFCF),
      text: Color(0xFF3B2416),
      accent: Color(0xFFC2562B),
      accent2: Color(0xFFE08A5B),
      card: Colors.white);
  static const ocean = PosterPalette(
      id: 'ocean',
      bg: Color(0xFFEAF3FF),
      text: Color(0xFF0B2545),
      accent: Color(0xFF1E6FD9),
      accent2: Color(0xFF7FB3F5),
      card: Colors.white);
  static const limeBiz = PosterPalette(
      id: 'lime_biz',
      bg: Color(0xFF0D1014),
      bg2: Color(0xFF151A20),
      text: Color(0xFFF3F5F0),
      accent: Color(0xFFC8F23C),
      accent2: Color(0xFFE4FA9E),
      card: Colors.white);
  static const coralBiz = PosterPalette(
      id: 'coral_biz',
      bg: Color(0xFFFFF1EB),
      text: Color(0xFF2B1712),
      accent: Color(0xFFFF5A36),
      accent2: Color(0xFFFF9A7A),
      card: Colors.white);
  static const violetBiz = PosterPalette(
      id: 'violet_biz',
      bg: Color(0xFF1B1233),
      bg2: Color(0xFF2A1B4F),
      text: Color(0xFFF3EEFF),
      accent: Color(0xFFB79CFF),
      accent2: Color(0xFFD9CCFF),
      card: Colors.white);

  static const elegant = [noir, ivory, emerald, midnight, blush, terracotta];
  static const modern = [paperWhite, limeBiz, ocean, coralBiz, violetBiz, noir];
  static const sticker = [
    clear,
    clearMint,
    clearPeach,
    cream,
    sky,
    pink,
    night
  ];
  static const bold = [lemon, sunset, night, navy, pink, lime];
  static const print = [cream, sky, pink, lime, mint, lavender, lemon, night];
}

/// قالب واحد.
@immutable
class PosterTemplate {
  final String id;
  final String nameAr, nameEn;
  final PosterCategory category;
  final PosterScene scene;

  /// المقاسات المتاحة (الأول هو الافتراضي).
  final List<PosterSize> sizes;
  final Doodle character;
  final DoodlePose pose;
  final DoodleHat hat;
  final DoodleProp? prop;
  final ArrowStyle arrow;
  final List<PosterPalette> palettes;

  /// النصوص الافتراضية (فاضي = القالب ما فيه هذا الحقل).
  final String headerAr, headerEn;
  final String captionAr, captionEn;
  final String footerAr, footerEn;

  /// فيه سطر لاسم المحل/الشبكة.
  final bool hasShopName;

  /// نص افتراضي لسطر الاسم (فاضي = اسم الرمز نفسه).
  final String shopAr, shopEn;

  /// يقبل شعار المستخدم.
  final bool supportsLogo;

  /// قلب التصميم أفقيًا.
  final bool mirror;

  const PosterTemplate({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.category,
    required this.scene,
    required this.sizes,
    required this.character,
    this.pose = DoodlePose.happy,
    this.hat = DoodleHat.none,
    this.prop,
    this.arrow = ArrowStyle.swoosh,
    required this.palettes,
    this.headerAr = '',
    this.headerEn = '',
    required this.captionAr,
    required this.captionEn,
    this.footerAr = '',
    this.footerEn = '',
    this.hasShopName = false,
    this.shopAr = '',
    this.shopEn = '',
    this.supportsLogo = false,
    this.mirror = false,
  });

  String get name => tr(nameAr, nameEn);
  bool get hasHeader => headerAr.isNotEmpty;
  bool get hasFooter => footerAr.isNotEmpty;
  PosterSize get defaultSize => sizes.first;
  bool get isPrint => category == PosterCategory.print;

  String get defaultHeader => tr(headerAr, headerEn);
  String get defaultCaption => tr(captionAr, captionEn);
  String get defaultFooter => tr(footerAr, footerEn);
}

/// اختيارات المستخدم على القالب.
@immutable
class PosterOptions {
  final String header;
  final String caption;
  final String footer;
  final String shopName;
  final int palette;
  final PosterSize size;

  /// اسم صورة الشعار في LogoStore.
  final String? logo;
  final bool showLogo;

  const PosterOptions({
    this.header = '',
    this.caption = '',
    this.footer = '',
    this.shopName = '',
    this.palette = 0,
    this.size = PosterSize.square,
    this.logo,
    this.showLogo = false,
  });

  factory PosterOptions.defaultsFor(PosterTemplate t, {QrItem? item}) {
    var shop = '';
    if (t.shopAr.isNotEmpty) {
      shop = tr(t.shopAr, t.shopEn);
    } else if (t.hasShopName && item != null) {
      shop = wifiName(item.data) ?? item.title;
    }
    final file = item?.style.logoFile;
    // هوية العلامة بتنطبق لحالها (لمشتركين برو، والمجاني بيجرّبها من الألوان).
    final b = BrandKit.instance;
    final brand = b.active && Pro.instance.isPro && t.supportsBrand;
    if (brand && t.hasShopName && t.shopAr.isEmpty && b.name.trim().isNotEmpty) {
      shop = b.name.trim();
    }
    final logo = brand && b.logo != null ? b.logo : file;
    return PosterOptions(
      header: t.defaultHeader,
      caption: t.defaultCaption,
      footer: t.defaultFooter,
      shopName: shop,
      palette: brand ? kBrandPalette : 0,
      size: t.defaultSize,
      logo: t.supportsLogo ? logo : null,
      showLogo: t.supportsLogo && logo != null,
    );
  }

  PosterOptions copyWith({
    String? header,
    String? caption,
    String? footer,
    String? shopName,
    int? palette,
    PosterSize? size,
    String? Function()? logo,
    bool? showLogo,
  }) =>
      PosterOptions(
        header: header ?? this.header,
        caption: caption ?? this.caption,
        footer: footer ?? this.footer,
        shopName: shopName ?? this.shopName,
        palette: palette ?? this.palette,
        size: size ?? this.size,
        logo: logo != null ? logo() : this.logo,
        showLogo: showLogo ?? this.showLogo,
      );

  @override
  bool operator ==(Object other) =>
      other is PosterOptions &&
      other.header == header &&
      other.caption == caption &&
      other.footer == footer &&
      other.shopName == shopName &&
      other.palette == palette &&
      other.size == size &&
      other.logo == logo &&
      other.showLogo == showLogo;

  @override
  int get hashCode => Object.hash(
      header, caption, footer, shopName, palette, size, logo, showLogo);
}

/// اسم شبكة الواي فاي من نص الرمز (WIFI:S:name;...).
String? wifiName(String data) {
  if (!data.toUpperCase().startsWith('WIFI:')) return null;
  final m = RegExp(r'(?:^WIFI:|;)S:((?:\\.|[^;])*)', caseSensitive: false)
      .firstMatch(data);
  final s = m?.group(1)?.replaceAllMapped(RegExp(r'\\(.)'), (x) => x[1]!);
  return (s == null || s.isEmpty) ? null : s;
}

const _teaserSizes3 = [
  PosterSize.story,
  PosterSize.portrait,
  PosterSize.square
];

/// كل القوالب.
const List<PosterTemplate> kPosterTemplates = [
  // ---------- احترافي ----------
  PosterTemplate(
    id: 'biz_menu',
    nameAr: 'منيو أنيق',
    nameEn: 'Elegant menu',
    category: PosterCategory.business,
    scene: PosterScene.bizMenu,
    sizes: [PosterSize.a4, PosterSize.portrait],
    character: Doodle.blob,
    arrow: ArrowStyle.swoosh,
    palettes: PosterPalettes.elegant,
    headerAr: 'قائمة الطعام',
    headerEn: 'Menu',
    captionAr: 'امسح الرمز وتصفّح القائمة من جوالك',
    captionEn: 'Scan to browse the menu on your phone',
    footerAr: 'أهلًا وسهلًا',
    footerEn: 'Welcome',
    hasShopName: true,
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'biz_table',
    nameAr: 'رقم الطاولة',
    nameEn: 'Table number',
    category: PosterCategory.business,
    scene: PosterScene.bizMenu,
    sizes: [PosterSize.portrait, PosterSize.a4, PosterSize.square],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.terracotta,
      PosterPalettes.noir,
      PosterPalettes.ivory,
      PosterPalettes.emerald,
      PosterPalettes.paperWhite,
    ],
    headerAr: 'طاولة ٥',
    headerEn: 'Table 5',
    captionAr: 'امسح واطلب من جوالك',
    captionEn: 'Scan to order from your phone',
    footerAr: '',
    footerEn: '',
    hasShopName: true,
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'biz_card',
    nameAr: 'كرت شخصي',
    nameEn: 'Business card',
    category: PosterCategory.work,
    scene: PosterScene.bizCard,
    sizes: [PosterSize.card],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.paperWhite,
      PosterPalettes.noir,
      PosterPalettes.midnight,
      PosterPalettes.ivory,
      PosterPalettes.emerald,
      PosterPalettes.limeBiz,
    ],
    headerAr: 'المسمّى الوظيفي',
    headerEn: 'Job title',
    captionAr: 'امسح واحفظ رقمي',
    captionEn: 'Scan to save my details',
    footerAr: '+962 7X XXX XXXX\nname@example.com\nعمّان، الأردن',
    footerEn: '+962 7X XXX XXXX\nname@example.com\nAmman, Jordan',
    hasShopName: true,
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'biz_wifi',
    nameAr: 'واي فاي احترافي',
    nameEn: 'Wi-Fi sign',
    category: PosterCategory.business,
    scene: PosterScene.bizWifi,
    sizes: [PosterSize.a4, PosterSize.portrait, PosterSize.square],
    character: Doodle.blob,
    palettes: PosterPalettes.modern,
    headerAr: 'واي فاي مجاني',
    headerEn: 'Free Wi-Fi',
    captionAr: 'وجّه كاميرا جوالك على الرمز وبتتصل فورًا',
    captionEn: "Point your phone's camera at the code to connect",
    footerAr: 'بدون ما تكتب كلمة السر',
    footerEn: 'No password typing needed',
    hasShopName: true,
  ),
  PosterTemplate(
    id: 'biz_review',
    nameAr: 'قيّمنا',
    nameEn: 'Rate us',
    category: PosterCategory.business,
    scene: PosterScene.bizReview,
    sizes: [PosterSize.a4, PosterSize.portrait, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.ivory,
      PosterPalettes.paperWhite,
      PosterPalettes.noir,
      PosterPalettes.ocean,
      PosterPalettes.coralBiz,
      PosterPalettes.emerald,
    ],
    headerAr: 'رأيك بهمّنا',
    headerEn: 'Loved your visit?',
    captionAr: 'امسح وقيّم تجربتك بأقل من دقيقة',
    captionEn: 'Scan and leave us a review in under a minute',
    footerAr: 'شكرًا لزيارتك',
    footerEn: 'Thank you for visiting',
    hasShopName: true,
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'biz_social',
    nameAr: 'تابعنا',
    nameEn: 'Follow us',
    category: PosterCategory.business,
    scene: PosterScene.bizSocial,
    sizes: [
      PosterSize.story,
      PosterSize.portrait,
      PosterSize.square,
      PosterSize.a4
    ],
    character: Doodle.blob,
    palettes: PosterPalettes.modern,
    headerAr: 'تابعنا',
    headerEn: 'Follow us',
    captionAr: 'امسح وصير من عيلتنا',
    captionEn: 'Scan and join the family',
    hasShopName: true,
  ),
  PosterTemplate(
    id: 'biz_links',
    nameAr: 'روابطي',
    nameEn: 'My links',
    category: PosterCategory.work,
    scene: PosterScene.bizLinks,
    sizes: [PosterSize.story, PosterSize.a4, PosterSize.portrait],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.limeBiz,
      PosterPalettes.paperWhite,
      PosterPalettes.violetBiz,
      PosterPalettes.ivory,
      PosterPalettes.ocean,
      PosterPalettes.noir,
    ],
    headerAr: 'كل حساباتي بمكان واحد',
    headerEn: 'All my accounts in one place',
    captionAr: 'امسح واحفظ كل روابطي',
    captionEn: 'Scan to save all my links',
    hasShopName: true,
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'biz_invite',
    nameAr: 'دعوة فاخرة',
    nameEn: 'Elegant invitation',
    category: PosterCategory.events,
    scene: PosterScene.bizInvite,
    sizes: [PosterSize.portrait, PosterSize.a4, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.ivory,
      PosterPalettes.noir,
      PosterPalettes.emerald,
      PosterPalettes.blush,
      PosterPalettes.midnight,
    ],
    headerAr: 'يسعدنا حضوركم',
    headerEn: 'You are warmly invited',
    captionAr: 'امسح لتأكيد الحضور والموقع',
    captionEn: 'Scan to RSVP and get directions',
    footerAr: 'الجمعة ١٢ حزيران، الساعة ٧ مساءً\nقاعة الياسمين، عمّان',
    footerEn: 'Friday, June 12 at 7 PM\nJasmine Hall, Amman',
    hasShopName: true,
  ),
  PosterTemplate(
    id: 'biz_pay',
    nameAr: 'ادفع هنا',
    nameEn: 'Pay here',
    category: PosterCategory.business,
    scene: PosterScene.bizPay,
    sizes: [PosterSize.a4, PosterSize.portrait, PosterSize.square],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.paperWhite,
      PosterPalettes.limeBiz,
      PosterPalettes.ocean,
      PosterPalettes.noir,
      PosterPalettes.coralBiz,
      PosterPalettes.emerald,
    ],
    headerAr: 'امسح وادفع',
    headerEn: 'Scan to pay',
    captionAr: 'امسح الرمز بتطبيق البنك أو المحفظة',
    captionEn: 'Scan with your banking or wallet app',
    footerAr: 'شكرًا لتعاملكم معنا',
    footerEn: 'Thank you for your business',
    hasShopName: true,
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'biz_sale',
    nameAr: 'للبيع',
    nameEn: 'For sale',
    category: PosterCategory.property,
    scene: PosterScene.bizSale,
    sizes: [PosterSize.a4, PosterSize.portrait, PosterSize.square],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.coralBiz,
      PosterPalettes.paperWhite,
      PosterPalettes.ocean,
      PosterPalettes.limeBiz,
      PosterPalettes.midnight,
    ],
    headerAr: 'للبيع',
    headerEn: 'For sale',
    captionAr: 'امسح وشوف الصور والسعر',
    captionEn: 'Scan for photos and price',
    footerAr: '079 000 0000',
    footerEn: '079 000 0000',
    hasShopName: true,
  ),
  PosterTemplate(
    id: 'biz_ticket',
    nameAr: 'تذكرة',
    nameEn: 'Event ticket',
    category: PosterCategory.events,
    scene: PosterScene.bizTicket,
    sizes: [PosterSize.story, PosterSize.portrait],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.violetBiz,
      PosterPalettes.midnight,
      PosterPalettes.coralBiz,
      PosterPalettes.limeBiz,
      PosterPalettes.ocean,
    ],
    headerAr: 'تذكرة دخول',
    headerEn: 'Admit one',
    captionAr: 'اعرض الرمز على الباب',
    captionEn: 'Show this code at the door',
    footerAr: 'السبت ٢٠ حزيران\nالساعة ٨ مساءً',
    footerEn: 'Saturday, June 20\n8 PM',
    hasShopName: true,
  ),
  // ---------- شغل، بيع وإيجار، مناسبات، محلات، تعليم وخير ----------
  PosterTemplate(
    id: 'work_apply',
    nameAr: 'قدّم على وظيفة',
    nameEn: 'Apply for a job',
    category: PosterCategory.work,
    scene: PosterScene.bizChips,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.paperWhite,
      PosterPalettes.ocean,
      PosterPalettes.limeBiz,
      PosterPalettes.noir,
      PosterPalettes.violetBiz
    ],
    headerAr: 'فرصة عمل',
    headerEn: 'Job opening',
    captionAr: 'امسح الرمز وقدّم طلبك بدقيقة',
    captionEn: 'Scan to apply in a minute',
    footerAr: 'دوام كامل\nعمّان\nخبرة سنة',
    footerEn: 'Full time\nAmman\n1 year experience',
    hasShopName: true,
    shopAr: 'مطلوب موظف مبيعات',
    shopEn: 'Sales associate wanted',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'work_hiring',
    nameAr: 'نوظّف',
    nameEn: "We're hiring",
    category: PosterCategory.work,
    scene: PosterScene.bizListing,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.limeBiz,
      PosterPalettes.coralBiz,
      PosterPalettes.ocean,
      PosterPalettes.violetBiz,
      PosterPalettes.noir
    ],
    headerAr: 'نوظّف!',
    headerEn: "We're hiring!",
    captionAr: 'امسح وقدّم على الوظيفة اللي بتناسبك',
    captionEn: 'Scan and apply for the role that suits you',
    footerAr: 'كاشير\nباريستا\nتوصيل',
    footerEn: 'Cashier\nBarista\nDelivery',
    hasShopName: true,
    shopAr: '',
    shopEn: '',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'work_cv',
    nameAr: 'سيرتي الذاتية',
    nameEn: 'My CV',
    category: PosterCategory.work,
    scene: PosterScene.bizChips,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.noir,
      PosterPalettes.paperWhite,
      PosterPalettes.midnight,
      PosterPalettes.emerald,
      PosterPalettes.ivory
    ],
    headerAr: 'سيرتي الذاتية',
    headerEn: 'My CV',
    captionAr: 'امسح وشوف سيرتي وأعمالي',
    captionEn: 'Scan to see my CV and work',
    footerAr: 'مصمم جرافيك\n٥ سنين خبرة\nعربي • إنجليزي',
    footerEn: 'Graphic designer\n5 years experience\nArabic • English',
    hasShopName: true,
    shopAr: 'اسمك هنا',
    shopEn: 'Your name',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'work_portfolio',
    nameAr: 'معرض أعمالي',
    nameEn: 'Portfolio',
    category: PosterCategory.work,
    scene: PosterScene.bizMenu,
    sizes: [
      PosterSize.portrait,
      PosterSize.a4,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.noir,
      PosterPalettes.midnight,
      PosterPalettes.ivory,
      PosterPalettes.emerald,
      PosterPalettes.blush
    ],
    headerAr: 'معرض أعمالي',
    headerEn: 'My portfolio',
    captionAr: 'امسح وشوف آخر مشاريعي',
    captionEn: 'Scan to see my latest projects',
    footerAr: 'تصوير • تصميم • مونتاج',
    footerEn: 'Photo • Design • Video',
    hasShopName: true,
    shopAr: 'اسمك هنا',
    shopEn: 'Your name',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'work_meeting',
    nameAr: 'انضم للاجتماع',
    nameEn: 'Join the meeting',
    category: PosterCategory.work,
    scene: PosterScene.bizChips,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.midnight,
      PosterPalettes.paperWhite,
      PosterPalettes.ocean,
      PosterPalettes.noir,
      PosterPalettes.emerald
    ],
    headerAr: 'اجتماع الفريق',
    headerEn: 'Team meeting',
    captionAr: 'امسح وانضم مباشرة',
    captionEn: 'Scan to join right away',
    footerAr: 'الأحد ١٠ الصبح\nأونلاين',
    footerEn: 'Sunday 10 AM\nOnline',
    hasShopName: true,
    shopAr: 'مراجعة المشروع',
    shopEn: 'Project review',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'prop_rent',
    nameAr: 'شقة للإيجار',
    nameEn: 'Flat for rent',
    category: PosterCategory.property,
    scene: PosterScene.bizListing,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.ocean,
      PosterPalettes.emerald,
      PosterPalettes.terracotta,
      PosterPalettes.noir,
      PosterPalettes.limeBiz
    ],
    headerAr: 'للإيجار',
    headerEn: 'For rent',
    captionAr: 'امسح وشوف الصور والموقع',
    captionEn: 'Scan for photos and the location',
    footerAr: '٣ غرف\n٢ حمام\n١٢٠ م²\n٤٥٠ دينار بالشهر',
    footerEn: '3 bedrooms\n2 baths\n120 m²\n450 JD a month',
    hasShopName: true,
    shopAr: 'شقة مفروشة، عبدون',
    shopEn: 'Furnished flat, Abdoun',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'prop_house',
    nameAr: 'بيت للبيع',
    nameEn: 'Home for sale',
    category: PosterCategory.property,
    scene: PosterScene.bizListing,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.emerald,
      PosterPalettes.terracotta,
      PosterPalettes.midnight,
      PosterPalettes.coralBiz,
      PosterPalettes.noir
    ],
    headerAr: 'للبيع',
    headerEn: 'For sale',
    captionAr: 'امسح وشوف الصور والسعر',
    captionEn: 'Scan for photos and the price',
    footerAr: '٤ غرف\n٣٥٠ م²\nكراج',
    footerEn: '4 bedrooms\n350 m²\nGarage',
    hasShopName: true,
    shopAr: 'فيلا بحديقة، دابوق',
    shopEn: 'Villa with a garden, Dabouq',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'prop_car',
    nameAr: 'سيارة للبيع',
    nameEn: 'Car for sale',
    category: PosterCategory.property,
    scene: PosterScene.bizListing,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.coralBiz,
      PosterPalettes.noir,
      PosterPalettes.ocean,
      PosterPalettes.limeBiz,
      PosterPalettes.violetBiz
    ],
    headerAr: 'سيارة للبيع',
    headerEn: 'Car for sale',
    captionAr: 'امسح وشوف الصور والسعر',
    captionEn: 'Scan for photos and the price',
    footerAr: '٨٥ ألف كم\nأوتوماتيك\nفحص كامل',
    footerEn: '85,000 km\nAutomatic\nFully inspected',
    hasShopName: true,
    shopAr: 'تويوتا كامري ٢٠٢٠',
    shopEn: 'Toyota Camry 2020',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'prop_lease',
    nameAr: 'محل للتقبيل',
    nameEn: 'Shop for lease',
    category: PosterCategory.property,
    scene: PosterScene.bizListing,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.terracotta,
      PosterPalettes.ocean,
      PosterPalettes.noir,
      PosterPalettes.emerald,
      PosterPalettes.paperWhite
    ],
    headerAr: 'للتقبيل',
    headerEn: 'For lease',
    captionAr: 'امسح وشوف التفاصيل والموقع',
    captionEn: 'Scan for details and the location',
    footerAr: '٦٠ م²\nواجهة زجاج\nجاهز للشغل',
    footerEn: '60 m²\nGlass front\nReady to use',
    hasShopName: true,
    shopAr: 'محل على شارع رئيسي',
    shopEn: 'Shop on a main street',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'prop_item',
    nameAr: 'غرض للبيع',
    nameEn: 'Item for sale',
    category: PosterCategory.property,
    scene: PosterScene.bizChips,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.paperWhite,
      PosterPalettes.limeBiz,
      PosterPalettes.coralBiz,
      PosterPalettes.noir,
      PosterPalettes.ocean
    ],
    headerAr: 'للبيع',
    headerEn: 'For sale',
    captionAr: 'امسح وشوف الصور وتواصل معي',
    captionEn: 'Scan for photos and to reach me',
    footerAr: 'حالة ممتازة\n٧٠ دينار',
    footerEn: 'Great condition\n70 JD',
    hasShopName: true,
    shopAr: 'دراجة هوائية',
    shopEn: 'Road bike',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'ev_wedding',
    nameAr: 'دعوة عرس',
    nameEn: 'Wedding invite',
    category: PosterCategory.events,
    scene: PosterScene.bizInvite,
    sizes: [PosterSize.portrait, PosterSize.a4, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.ivory,
      PosterPalettes.blush,
      PosterPalettes.noir,
      PosterPalettes.emerald,
      PosterPalettes.midnight
    ],
    headerAr: 'بكل الحب ندعوكم لحفل زفاف',
    headerEn: 'Together with their families',
    captionAr: 'امسح لتأكيد الحضور والموقع',
    captionEn: 'Scan to RSVP and get directions',
    footerAr: 'الخميس ٢٠ آب • ٨ مساءً\nقاعة الياسمين، عمّان',
    footerEn: 'Thursday 20 August • 8 PM\nJasmine Hall, Amman',
    hasShopName: true,
    shopAr: 'أحمد وسارة',
    shopEn: 'Ahmad & Sara',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'ev_birthday',
    nameAr: 'عيد ميلاد',
    nameEn: 'Birthday party',
    category: PosterCategory.events,
    scene: PosterScene.bizInvite,
    sizes: [PosterSize.portrait, PosterSize.story, PosterSize.a4],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.blush,
      PosterPalettes.violetBiz,
      PosterPalettes.limeBiz,
      PosterPalettes.ocean,
      PosterPalettes.coralBiz
    ],
    headerAr: 'تعال احتفل معنا',
    headerEn: 'Come celebrate with us',
    captionAr: 'امسح وأكّد إنك جاي',
    captionEn: "Scan to let us know you're coming",
    footerAr: 'السبت ٥ العصر\nبيتنا بخلدا',
    footerEn: 'Saturday 5 PM\nOur place in Khalda',
    hasShopName: true,
    shopAr: 'عيد ميلاد ليان السابع',
    shopEn: "Layan's 7th birthday",
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'ev_graduation',
    nameAr: 'حفل تخرّج',
    nameEn: 'Graduation',
    category: PosterCategory.events,
    scene: PosterScene.bizInvite,
    sizes: [PosterSize.portrait, PosterSize.story, PosterSize.a4],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.midnight,
      PosterPalettes.noir,
      PosterPalettes.ivory,
      PosterPalettes.emerald,
      PosterPalettes.paperWhite
    ],
    headerAr: 'ندعوكم لحفل تخرّج',
    headerEn: "You're invited to the graduation of",
    captionAr: 'امسح وشوف التفاصيل',
    captionEn: 'Scan for the details',
    footerAr: 'الجمعة ٧ مساءً\nمسرح الجامعة',
    footerEn: 'Friday 7 PM\nUniversity theatre',
    hasShopName: true,
    shopAr: 'دفعة ٢٠٢٦',
    shopEn: 'Class of 2026',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'ev_rsvp',
    nameAr: 'سجّل حضورك',
    nameEn: 'Register',
    category: PosterCategory.events,
    scene: PosterScene.bizChips,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.violetBiz,
      PosterPalettes.ocean,
      PosterPalettes.limeBiz,
      PosterPalettes.noir,
      PosterPalettes.paperWhite
    ],
    headerAr: 'سجّل حضورك',
    headerEn: 'Save your seat',
    captionAr: 'امسح وسجّل اسمك',
    captionEn: 'Scan to register',
    footerAr: 'السبت ١٠ الصبح\nمجاني\nالمقاعد محدودة',
    footerEn: 'Saturday 10 AM\nFree\nLimited seats',
    hasShopName: true,
    shopAr: 'ورشة التصوير بالجوال',
    shopEn: 'Phone photography workshop',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'ev_photos',
    nameAr: 'صور المناسبة',
    nameEn: 'Event photos',
    category: PosterCategory.events,
    scene: PosterScene.bizMenu,
    sizes: [PosterSize.portrait, PosterSize.a4, PosterSize.square],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.ivory,
      PosterPalettes.blush,
      PosterPalettes.noir,
      PosterPalettes.midnight,
      PosterPalettes.paperWhite
    ],
    headerAr: 'شاركونا صوركم',
    headerEn: 'Share your photos',
    captionAr: 'امسح وارفع صورك من الحفلة',
    captionEn: 'Scan to upload your photos from tonight',
    footerAr: 'شكرًا لوجودكم',
    footerEn: 'Thank you for coming',
    hasShopName: true,
    shopAr: 'عرس أحمد وسارة',
    shopEn: "Ahmad & Sara's wedding",
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'shop_coupon',
    nameAr: 'كوبون خصم',
    nameEn: 'Coupon',
    category: PosterCategory.business,
    scene: PosterScene.bizTicket,
    sizes: [PosterSize.story, PosterSize.portrait],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.coralBiz,
      PosterPalettes.limeBiz,
      PosterPalettes.violetBiz,
      PosterPalettes.ocean,
      PosterPalettes.noir
    ],
    headerAr: 'كوبون',
    headerEn: 'Coupon',
    captionAr: 'امسح واستخدم الخصم',
    captionEn: 'Scan to use your discount',
    footerAr: 'على كل الطلبات\nلغاية آخر الشهر',
    footerEn: 'On every order\nUntil the end of the month',
    hasShopName: true,
    shopAr: 'خصم ٢٠٪',
    shopEn: '20% off',
    supportsLogo: false,
  ),
  PosterTemplate(
    id: 'shop_booking',
    nameAr: 'احجز موعد',
    nameEn: 'Book a visit',
    category: PosterCategory.business,
    scene: PosterScene.bizChips,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.paperWhite,
      PosterPalettes.emerald,
      PosterPalettes.ocean,
      PosterPalettes.blush,
      PosterPalettes.noir
    ],
    headerAr: 'احجز موعدك',
    headerEn: 'Book your visit',
    captionAr: 'امسح واحجز بدون انتظار',
    captionEn: 'Scan to book and skip the wait',
    footerAr: 'السبت - الخميس\n٩ص - ٩م',
    footerEn: 'Saturday to Thursday\n9 AM to 9 PM',
    hasShopName: true,
    shopAr: '',
    shopEn: '',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'shop_order',
    nameAr: 'اطلب أونلاين',
    nameEn: 'Order online',
    category: PosterCategory.business,
    scene: PosterScene.bizPay,
    sizes: [PosterSize.a4, PosterSize.portrait, PosterSize.square],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.limeBiz,
      PosterPalettes.coralBiz,
      PosterPalettes.paperWhite,
      PosterPalettes.noir,
      PosterPalettes.ocean
    ],
    headerAr: 'اطلب أونلاين',
    headerEn: 'Order online',
    captionAr: 'امسح واطلب، وبنوصلك لباب البيت',
    captionEn: "Scan to order and we'll bring it to your door",
    footerAr: 'توصيل مجاني فوق ١٠ دنانير',
    footerEn: 'Free delivery over 10 JD',
    hasShopName: true,
    shopAr: '',
    shopEn: '',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'shop_product',
    nameAr: 'عن المنتج',
    nameEn: 'Product info',
    category: PosterCategory.business,
    scene: PosterScene.bizChips,
    sizes: [PosterSize.square, PosterSize.portrait, PosterSize.a4],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.ivory,
      PosterPalettes.emerald,
      PosterPalettes.terracotta,
      PosterPalettes.noir,
      PosterPalettes.paperWhite
    ],
    headerAr: 'امسح وتعرّف',
    headerEn: 'Scan to learn more',
    captionAr: 'امسح وشوف القصة وطريقة الاستخدام',
    captionEn: 'Scan for the story and how to use it',
    footerAr: 'عضوي\nعصرة أولى\nمن عجلون',
    footerEn: 'Organic\nFirst press\nFrom Ajloun',
    hasShopName: true,
    shopAr: 'زيت زيتون بلدي',
    shopEn: 'Local olive oil',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'com_lost',
    nameAr: 'حيوان ضايع',
    nameEn: 'Lost pet',
    category: PosterCategory.community,
    scene: PosterScene.bizListing,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.coralBiz,
      PosterPalettes.limeBiz,
      PosterPalettes.ocean,
      PosterPalettes.noir,
      PosterPalettes.paperWhite
    ],
    headerAr: 'قطة ضايعة',
    headerEn: 'Lost cat',
    captionAr: 'إذا شفتها امسح وتواصل معنا فورًا',
    captionEn: 'If you see her, scan and call us right away',
    footerAr: 'رمادية\nطوق أحمر\nآخر مرة بالشميساني',
    footerEn: 'Grey\nRed collar\nLast seen in Shmeisani',
    hasShopName: true,
    shopAr: 'اسمها لولو',
    shopEn: 'Her name is Lulu',
    supportsLogo: false,
  ),
  PosterTemplate(
    id: 'com_donate',
    nameAr: 'تبرّع',
    nameEn: 'Donate',
    category: PosterCategory.community,
    scene: PosterScene.bizPay,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.square,
      PosterSize.story
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.emerald,
      PosterPalettes.ocean,
      PosterPalettes.terracotta,
      PosterPalettes.paperWhite,
      PosterPalettes.noir
    ],
    headerAr: 'ساهم معنا',
    headerEn: 'Lend a hand',
    captionAr: 'امسح وتبرّع، كل دينار بفرق',
    captionEn: 'Scan to donate. Every dinar counts',
    footerAr: 'شكرًا لكرمك',
    footerEn: 'Thank you for your kindness',
    hasShopName: true,
    shopAr: 'حملة الشتاء الدافي',
    shopEn: 'Warm winter campaign',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'com_class',
    nameAr: 'واجب الصف',
    nameEn: 'Homework',
    category: PosterCategory.community,
    scene: PosterScene.bizChips,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.limeBiz,
      PosterPalettes.ocean,
      PosterPalettes.violetBiz,
      PosterPalettes.paperWhite,
      PosterPalettes.coralBiz
    ],
    headerAr: 'الواجب',
    headerEn: 'Homework',
    captionAr: 'امسح وشوف الواجب والشرح',
    captionEn: 'Scan for the homework and the explanation',
    footerAr: 'التسليم يوم الأحد\nصفحة ٤٥',
    footerEn: 'Due Sunday\nPage 45',
    hasShopName: true,
    shopAr: 'رياضيات، الصف السابع',
    shopEn: 'Maths, grade 7',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'com_volunteer',
    nameAr: 'تطوّع',
    nameEn: 'Volunteer',
    category: PosterCategory.community,
    scene: PosterScene.bizListing,
    sizes: [
      PosterSize.a4,
      PosterSize.portrait,
      PosterSize.story,
      PosterSize.square
    ],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.emerald,
      PosterPalettes.limeBiz,
      PosterPalettes.ocean,
      PosterPalettes.terracotta,
      PosterPalettes.noir
    ],
    headerAr: 'تطوّع معنا',
    headerEn: 'Volunteer with us',
    captionAr: 'امسح وسجّل اسمك',
    captionEn: 'Scan to sign up',
    footerAr: 'الجمعة ٨ الصبح\nالأدوات علينا\nلكل الأعمار',
    footerEn: 'Friday 8 AM\nWe bring the tools\nAll ages welcome',
    hasShopName: true,
    shopAr: 'تنظيف غابات دبين',
    shopEn: 'Dibeen forest clean-up',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'com_survey',
    nameAr: 'استبيان',
    nameEn: 'Survey',
    category: PosterCategory.community,
    scene: PosterScene.bizReview,
    sizes: [PosterSize.a4, PosterSize.portrait, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.paperWhite,
      PosterPalettes.ivory,
      PosterPalettes.ocean,
      PosterPalettes.noir,
      PosterPalettes.emerald
    ],
    headerAr: 'رأيك بهمنا',
    headerEn: 'Your opinion matters',
    captionAr: 'امسح وجاوب ٣ أسئلة بس',
    captionEn: 'Scan and answer just 3 questions',
    footerAr: 'شكرًا لوقتك',
    footerEn: 'Thanks for your time',
    hasShopName: true,
    shopAr: '',
    shopEn: '',
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'com_parking',
    nameAr: 'سيارتي',
    nameEn: 'My car',
    category: PosterCategory.community,
    scene: PosterScene.bizMenu,
    sizes: [PosterSize.square, PosterSize.portrait],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.limeBiz,
      PosterPalettes.paperWhite,
      PosterPalettes.noir,
      PosterPalettes.coralBiz,
      PosterPalettes.ocean
    ],
    headerAr: 'مصفوف غلط؟',
    headerEn: 'Am I blocking you?',
    captionAr: 'امسح وبتوصلني رسالة فورًا',
    captionEn: "Scan and I'll get your message right away",
    footerAr: '',
    footerEn: '',
    hasShopName: true,
    shopAr: 'سيارتي',
    shopEn: 'My car',
    supportsLogo: false,
  ),

  // ---------- شخصيات ----------
  PosterTemplate(
    id: 'char_peace',
    nameAr: 'سلام يا فضولي',
    nameEn: 'Peace out',
    category: PosterCategory.characters,
    scene: PosterScene.charPeace,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: kFeaturedCaption,
    captionEn: kFeaturedCaptionEn,
  ),
  PosterTemplate(
    id: 'char_blob',
    nameAr: 'امسحني هسه',
    nameEn: 'Scan me now',
    category: PosterCategory.characters,
    scene: PosterScene.charBlob,
    sizes: [PosterSize.square, PosterSize.portrait, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.clear,
      PosterPalettes.paper,
      PosterPalettes.lemon,
      PosterPalettes.sky,
      PosterPalettes.pink,
      PosterPalettes.night,
    ],
    captionAr: 'امسحني هسه',
    captionEn: 'Scan me now',
  ),
  PosterTemplate(
    id: 'char_sign',
    nameAr: 'اليافطة',
    nameEn: 'The sign',
    category: PosterCategory.characters,
    scene: PosterScene.charSign,
    sizes: [PosterSize.portrait, PosterSize.story, PosterSize.square],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'في مفاجأة إلك هون',
    captionEn: 'Scan it for a surprise',
  ),
  PosterTemplate(
    id: 'char_wallet',
    nameAr: 'الجزدان الفاضي',
    nameEn: 'Empty wallet',
    category: PosterCategory.characters,
    scene: PosterScene.charWallet,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.cat,
    palettes: PosterPalettes.toon,
    captionAr: 'المحفظة فاضية… امسح وادفع',
    captionEn: 'My wallet is empty… scan to pay',
  ),
  PosterTemplate(
    id: 'char_bear',
    nameAr: 'الدب الدفّيع',
    nameEn: 'Pay bear',
    category: PosterCategory.characters,
    scene: PosterScene.charBear,
    sizes: [PosterSize.a4, PosterSize.portrait, PosterSize.square],
    character: Doodle.bear,
    palettes: [
      PosterPalettes.lemon,
      PosterPalettes.paper,
      PosterPalettes.sky,
      PosterPalettes.pink,
      PosterPalettes.mint,
      PosterPalettes.navy,
    ],
    captionAr: 'امسح للدفع',
    captionEn: 'Scan to pay',
    footerAr: 'شكرًا!',
    footerEn: 'Thank you!',
    hasShopName: true,
  ),
  PosterTemplate(
    id: 'char_cool',
    nameAr: 'عادي',
    nameEn: 'No pressure',
    category: PosterCategory.characters,
    scene: PosterScene.charCool,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'عادي، مش لازم تمسحه…',
    captionEn: "No pressure… you don't have to scan it",
  ),
  PosterTemplate(
    id: 'char_shock',
    nameAr: 'لا تمسحه!',
    nameEn: "Don't scan!",
    category: PosterCategory.characters,
    scene: PosterScene.charShock,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'لا تمسحه!!',
    captionEn: "Don't scan this!!",
  ),

  PosterTemplate(
    id: 'char_ghost',
    nameAr: 'بوو!',
    nameEn: 'Boo!',
    category: PosterCategory.characters,
    scene: PosterScene.charGhost,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'بوو! امسحني إذا بتجرأ',
    captionEn: 'Boo! Scan me if you dare',
  ),
  PosterTemplate(
    id: 'char_robot',
    nameAr: 'الروبوت',
    nameEn: 'Robot',
    category: PosterCategory.characters,
    scene: PosterScene.charRobot,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'امسحني يا إنسان',
    captionEn: 'Scan me, human',
  ),
  PosterTemplate(
    id: 'char_phone',
    nameAr: 'صوّره',
    nameEn: 'Snap it',
    category: PosterCategory.characters,
    scene: PosterScene.charPhone,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'يلا… امسحه بسرعة',
    captionEn: 'Go on… scan it quick',
  ),
  PosterTemplate(
    id: 'char_detective',
    nameAr: 'المحقق',
    nameEn: 'Detective',
    category: PosterCategory.characters,
    scene: PosterScene.charDetective,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'شو مخبّى هون؟',
    captionEn: "What's hiding here?",
  ),
  PosterTemplate(
    id: 'char_chef',
    nameAr: 'الشيف',
    nameEn: 'Chef',
    category: PosterCategory.characters,
    scene: PosterScene.charChef,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'امسح وشوف المنيو',
    captionEn: 'Scan for the menu',
    headerAr: 'المنيو',
    headerEn: 'MENU',
  ),
  PosterTemplate(
    id: 'char_gift',
    nameAr: 'الهدية',
    nameEn: 'Gift',
    category: PosterCategory.characters,
    scene: PosterScene.charGift,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'مفاجأة! امسحها',
    captionEn: 'Surprise! Scan it',
  ),
  PosterTemplate(
    id: 'char_duo',
    nameAr: 'شايلينه',
    nameEn: 'Heavy lifting',
    category: PosterCategory.characters,
    scene: PosterScene.charDuo,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'امسحه… تعبنا واحنا شايلينه',
    captionEn: "Scan it… it's heavy",
  ),
  PosterTemplate(
    id: 'char_whisper',
    nameAr: 'السر',
    nameEn: 'The secret',
    category: PosterCategory.characters,
    scene: PosterScene.charWhisper,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'عندي سر… بس لا تحكي لحدا',
    captionEn: "I've got a secret… don't tell",
  ),

  PosterTemplate(
    id: 'char_space',
    nameAr: 'رائد الفضاء',
    nameEn: 'Astronaut',
    category: PosterCategory.characters,
    scene: PosterScene.charSpace,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.night,
      PosterPalettes.navy,
      PosterPalettes.grape,
      PosterPalettes.paper,
      PosterPalettes.sky
    ],
    captionAr: 'خطوة صغيرة… امسحها',
    captionEn: 'One small step… scan it',
  ),
  PosterTemplate(
    id: 'char_hero',
    nameAr: 'البطل',
    nameEn: 'Hero',
    category: PosterCategory.characters,
    scene: PosterScene.charHero,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'البطل وصل… امسح!',
    captionEn: 'Hero is here… scan!',
  ),
  PosterTemplate(
    id: 'char_fishing',
    nameAr: 'الصياد',
    nameEn: 'Fishing',
    category: PosterCategory.characters,
    scene: PosterScene.charFishing,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.sky,
      PosterPalettes.paper,
      PosterPalettes.cream,
      PosterPalettes.mint,
      PosterPalettes.lemon,
      PosterPalettes.navy
    ],
    captionAr: 'اصطدت إشي حلو… امسحه',
    captionEn: 'Caught something good… scan it',
  ),
  PosterTemplate(
    id: 'char_balloons',
    nameAr: 'البالونات',
    nameEn: 'Balloons',
    category: PosterCategory.characters,
    scene: PosterScene.charBalloons,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'امسحه قبل ما يطير',
    captionEn: 'Scan it before it flies away',
  ),
  PosterTemplate(
    id: 'char_sleepy',
    nameAr: 'القطة النايمة',
    nameEn: 'Sleepy cat',
    category: PosterCategory.characters,
    scene: PosterScene.charSleepy,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'لا تصحّيها… بس امسحه',
    captionEn: 'Don\'t wake her… just scan',
  ),
  PosterTemplate(
    id: 'char_turtle',
    nameAr: 'السلحفاة',
    nameEn: 'Turtle',
    category: PosterCategory.characters,
    scene: PosterScene.charTurtle,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'شوي شوي… بس امسحه',
    captionEn: 'Slowly… but scan it',
  ),
  PosterTemplate(
    id: 'char_heart',
    nameAr: 'القلب',
    nameEn: 'Heart',
    category: PosterCategory.characters,
    scene: PosterScene.charHeart,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.pink,
      PosterPalettes.paper,
      PosterPalettes.cream,
      PosterPalettes.lavender,
      PosterPalettes.night,
      PosterPalettes.grape
    ],
    captionAr: 'امسحه بحب',
    captionEn: 'Scan it with love',
  ),
  PosterTemplate(
    id: 'char_penguin',
    nameAr: 'البطريق',
    nameEn: 'Penguin',
    category: PosterCategory.characters,
    scene: PosterScene.charPenguin,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.sky,
      PosterPalettes.paper,
      PosterPalettes.lavender,
      PosterPalettes.navy,
      PosterPalettes.mint
    ],
    captionAr: 'امسحه قبل ما يذوب',
    captionEn: 'Scan it before it melts',
  ),
  PosterTemplate(
    id: 'char_coffee',
    nameAr: 'القهوة',
    nameEn: 'Coffee',
    category: PosterCategory.characters,
    scene: PosterScene.charCoffee,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.cream,
      PosterPalettes.paper,
      PosterPalettes.pink,
      PosterPalettes.sky,
      PosterPalettes.night,
      PosterPalettes.mint
    ],
    captionAr: 'قهوتك جاهزة… امسحها',
    captionEn: 'Your coffee is ready… scan it',
  ),
  PosterTemplate(
    id: 'char_polaroid',
    nameAr: 'بولارويد',
    nameEn: 'Polaroid',
    category: PosterCategory.characters,
    scene: PosterScene.charPolaroid,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'صورة للذكرى… امسحها',
    captionEn: 'A little memory… scan it',
  ),
  PosterTemplate(
    id: 'char_envelope',
    nameAr: 'المكتوب',
    nameEn: 'Letter',
    category: PosterCategory.characters,
    scene: PosterScene.charEnvelope,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.pink,
      PosterPalettes.sky,
      PosterPalettes.cream,
      PosterPalettes.lavender,
      PosterPalettes.mint,
      PosterPalettes.night
    ],
    captionAr: 'وصلك مكتوب… افتحه',
    captionEn: 'You\'ve got a letter… open it',
  ),
  PosterTemplate(
    id: 'char_treasure',
    nameAr: 'الكنز',
    nameEn: 'Treasure',
    category: PosterCategory.characters,
    scene: PosterScene.charTreasure,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.sky,
      PosterPalettes.mint,
      PosterPalettes.lavender,
      PosterPalettes.navy,
      PosterPalettes.night,
      PosterPalettes.cream
    ],
    captionAr: 'لقيت الكنز؟ امسحه',
    captionEn: 'Found the treasure? Scan it',
  ),
  PosterTemplate(
    id: 'char_rocket',
    nameAr: 'الصاروخ',
    nameEn: 'Rocket',
    category: PosterCategory.characters,
    scene: PosterScene.charRocket,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.night,
      PosterPalettes.navy,
      PosterPalettes.grape,
      PosterPalettes.sky,
      PosterPalettes.paper,
      PosterPalettes.lemon
    ],
    captionAr: 'امسحه وانطلق!',
    captionEn: 'Scan it and blast off!',
  ),
  PosterTemplate(
    id: 'char_teacher',
    nameAr: 'الأستاذ',
    nameEn: 'Teacher',
    category: PosterCategory.characters,
    scene: PosterScene.charTeacher,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'الدرس اليوم: امسح الرمز',
    captionEn: 'Today\'s lesson: scan the code',
  ),
  PosterTemplate(
    id: 'char_cactus',
    nameAr: 'الصبّارة',
    nameEn: 'Cactus',
    category: PosterCategory.characters,
    scene: PosterScene.charCactus,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.cream,
      PosterPalettes.lemon,
      PosterPalettes.paper,
      PosterPalettes.pink,
      PosterPalettes.sky,
      PosterPalettes.night
    ],
    captionAr: 'لا تلمسني… بس امسحني',
    captionEn: 'Don\'t touch me… just scan me',
  ),
  PosterTemplate(
    id: 'char_dog',
    nameAr: 'الكلب',
    nameEn: 'Puppy',
    category: PosterCategory.characters,
    scene: PosterScene.charDog,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'جبتلك إشي… امسحه',
    captionEn: 'I fetched you something… scan it',
  ),

  // ---------- أفكار مجنونة ----------
  PosterTemplate(
    id: 'idea_scratch',
    nameAr: 'اخدش واربح',
    nameEn: 'Scratch card',
    category: PosterCategory.ideas,
    scene: PosterScene.ideaScratch,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.cream,
      PosterPalettes.paper,
      PosterPalettes.sky,
      PosterPalettes.pink,
      PosterPalettes.lime,
      PosterPalettes.night
    ],
    captionAr: 'اخدش… وشوف شو ربحت',
    captionEn: 'Scratch… and see what you won',
  ),
  PosterTemplate(
    id: 'idea_camera',
    nameAr: 'شاشة الكاميرا',
    nameEn: 'Camera screen',
    category: PosterCategory.ideas,
    scene: PosterScene.ideaCamera,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'الكاميرا جاهزة… وإنت؟',
    captionEn: 'The camera is ready… are you?',
  ),
  PosterTemplate(
    id: 'idea_eyechart',
    nameAr: 'فحص النظر',
    nameEn: 'Eye test',
    category: PosterCategory.ideas,
    scene: PosterScene.ideaEyeChart,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.paper,
      PosterPalettes.sky,
      PosterPalettes.mint,
      PosterPalettes.cream,
      PosterPalettes.lavender,
      PosterPalettes.night
    ],
    captionAr: 'إذا قريت آخر سطر… نظرك ممتاز',
    captionEn: 'Read the last line… perfect vision',
  ),
  PosterTemplate(
    id: 'idea_maze',
    nameAr: 'المتاهة',
    nameEn: 'Maze',
    category: PosterCategory.ideas,
    scene: PosterScene.ideaMaze,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'لاقي الطريق… أو اختصر وامسح',
    captionEn: 'Solve the maze… or just scan',
  ),
  PosterTemplate(
    id: 'idea_museum',
    nameAr: 'المتحف',
    nameEn: 'Museum',
    category: PosterCategory.ideas,
    scene: PosterScene.ideaMuseum,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.cream,
      PosterPalettes.paper,
      PosterPalettes.navy,
      PosterPalettes.grape,
      PosterPalettes.forest,
      PosterPalettes.pink
    ],
    captionAr: 'تحفة فنية… امسحها لتفهمها',
    captionEn: 'A masterpiece… scan to get it',
  ),
  PosterTemplate(
    id: 'idea_claw',
    nameAr: 'ماكينة الجوائز',
    nameEn: 'Claw machine',
    category: PosterCategory.ideas,
    scene: PosterScene.ideaClaw,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: PosterPalettes.toon,
    captionAr: 'طلعتلك الجائزة! امسحها',
    captionEn: 'You won the prize! Scan it',
  ),
  PosterTemplate(
    id: 'idea_popup',
    nameAr: 'نافذة مهمة',
    nameEn: 'Pop-up window',
    category: PosterCategory.ideas,
    scene: PosterScene.ideaPopup,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.sky,
      PosterPalettes.lavender,
      PosterPalettes.paper,
      PosterPalettes.mint,
      PosterPalettes.pink,
      PosterPalettes.night
    ],
    captionAr: 'تحميل الفضول ٩٩٪… الباقي عليك',
    captionEn: 'Loading curiosity 99%… the rest is up to you',
  ),
  PosterTemplate(
    id: 'idea_hypno',
    nameAr: 'دوامة',
    nameEn: 'Hypno spiral',
    category: PosterCategory.ideas,
    scene: PosterScene.ideaHypno,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.blob,
    palettes: [
      PosterPalettes.lemon,
      PosterPalettes.paper,
      PosterPalettes.pink,
      PosterPalettes.sky,
      PosterPalettes.lime,
      PosterPalettes.night
    ],
    captionAr: 'لا تطوّل فيه… بس امسحه',
    captionEn: 'Don\'t stare too long… just scan',
  ),

  // ---------- فضول ----------
  PosterTemplate(
    id: 'teaser_peace',
    nameAr: 'سلام وفضول',
    nameEn: 'Peace & curiosity',
    category: PosterCategory.curiosity,
    scene: PosterScene.teaserTop,
    sizes: _teaserSizes3,
    character: Doodle.blob,
    pose: DoodlePose.peace,
    hat: DoodleHat.cap,
    arrow: ArrowStyle.loop,
    palettes: [
      PosterPalettes.cream,
      PosterPalettes.lime,
      PosterPalettes.sky,
      PosterPalettes.pink,
      PosterPalettes.night,
      PosterPalettes.grape,
    ],
    captionAr: kFeaturedCaption,
    captionEn: kFeaturedCaptionEn,
  ),
  PosterTemplate(
    id: 'teaser_cover',
    nameAr: 'ما بدي أشوف',
    nameEn: 'No peeking',
    category: PosterCategory.curiosity,
    scene: PosterScene.teaserBottom,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.cat,
    pose: DoodlePose.coverEyes,
    arrow: ArrowStyle.zigzag,
    palettes: [
      PosterPalettes.pink,
      PosterPalettes.cream,
      PosterPalettes.lavender,
      PosterPalettes.mint,
      PosterPalettes.navy,
      PosterPalettes.night,
    ],
    captionAr: kFeaturedCaption,
    captionEn: kFeaturedCaptionEn,
  ),
  PosterTemplate(
    id: 'teaser_peek_side',
    nameAr: 'مين هناك؟',
    nameEn: "Who's there?",
    category: PosterCategory.curiosity,
    scene: PosterScene.teaserPeekSide,
    sizes: _teaserSizes3,
    character: Doodle.bear,
    pose: DoodlePose.peek,
    arrow: ArrowStyle.swoosh,
    palettes: [
      PosterPalettes.navy,
      PosterPalettes.night,
      PosterPalettes.forest,
      PosterPalettes.cream,
      PosterPalettes.sky,
      PosterPalettes.lemon,
    ],
    captionAr: kFeaturedCaption,
    captionEn: kFeaturedCaptionEn,
  ),
  PosterTemplate(
    id: 'teaser_point',
    nameAr: 'هاد هو!',
    nameEn: "That's it!",
    category: PosterCategory.curiosity,
    scene: PosterScene.teaserSide,
    sizes: [PosterSize.square, PosterSize.portrait],
    character: Doodle.robot,
    pose: DoodlePose.point,
    arrow: ArrowStyle.dotted,
    palettes: [
      PosterPalettes.lime,
      PosterPalettes.lemon,
      PosterPalettes.sky,
      PosterPalettes.cream,
      PosterPalettes.night,
      PosterPalettes.forest,
    ],
    captionAr: kFeaturedCaption,
    captionEn: kFeaturedCaptionEn,
  ),
  PosterTemplate(
    id: 'teaser_shrug',
    nameAr: 'مش عارف شو فيه',
    nameEn: 'No idea what it is',
    category: PosterCategory.curiosity,
    scene: PosterScene.teaserTop,
    sizes: [PosterSize.portrait, PosterSize.square, PosterSize.story],
    character: Doodle.frog,
    pose: DoodlePose.shrug,
    arrow: ArrowStyle.squiggle,
    palettes: [
      PosterPalettes.mint,
      PosterPalettes.pink,
      PosterPalettes.cream,
      PosterPalettes.lemon,
      PosterPalettes.forest,
      PosterPalettes.night,
    ],
    captionAr: kFeaturedCaption,
    captionEn: kFeaturedCaptionEn,
    mirror: true,
  ),
  PosterTemplate(
    id: 'teaser_ghost',
    nameAr: 'شبح فضولي',
    nameEn: 'Curious ghost',
    category: PosterCategory.curiosity,
    scene: PosterScene.teaserPeekBottom,
    sizes: _teaserSizes3,
    character: Doodle.ghost,
    pose: DoodlePose.peek,
    arrow: ArrowStyle.loop,
    palettes: [
      PosterPalettes.grape,
      PosterPalettes.night,
      PosterPalettes.navy,
      PosterPalettes.lavender,
      PosterPalettes.pink,
      PosterPalettes.sky,
    ],
    captionAr: kFeaturedCaption,
    captionEn: kFeaturedCaptionEn,
  ),
  PosterTemplate(
    id: 'teaser_bunny',
    nameAr: 'أرنب بيأشّر',
    nameEn: 'Pointing bunny',
    category: PosterCategory.curiosity,
    scene: PosterScene.teaserSide,
    sizes: [PosterSize.square, PosterSize.portrait],
    character: Doodle.bunny,
    pose: DoodlePose.point,
    hat: DoodleHat.beanie,
    arrow: ArrowStyle.swoosh,
    palettes: [
      PosterPalettes.sky,
      PosterPalettes.pink,
      PosterPalettes.lavender,
      PosterPalettes.cream,
      PosterPalettes.grape,
      PosterPalettes.navy,
    ],
    captionAr: kFeaturedCaption,
    captionEn: kFeaturedCaptionEn,
    mirror: true,
  ),
  PosterTemplate(
    id: 'teaser_owl',
    nameAr: 'بومة محققة',
    nameEn: 'Detective owl',
    category: PosterCategory.curiosity,
    scene: PosterScene.teaserBottom,
    sizes: _teaserSizes3,
    character: Doodle.owl,
    pose: DoodlePose.point,
    prop: DoodleProp.magnifier,
    arrow: ArrowStyle.dotted,
    palettes: [
      PosterPalettes.night,
      PosterPalettes.forest,
      PosterPalettes.navy,
      PosterPalettes.cream,
      PosterPalettes.lemon,
      PosterPalettes.mint,
    ],
    captionAr: kFeaturedCaption,
    captionEn: kFeaturedCaptionEn,
  ),
  PosterTemplate(
    id: 'teaser_cloud',
    nameAr: 'غيمة بتحلم',
    nameEn: 'Dreamy cloud',
    category: PosterCategory.curiosity,
    scene: PosterScene.teaserTop,
    sizes: [PosterSize.square, PosterSize.portrait, PosterSize.story],
    character: Doodle.cloud,
    pose: DoodlePose.peace,
    hat: DoodleHat.party,
    arrow: ArrowStyle.zigzag,
    palettes: [
      PosterPalettes.lavender,
      PosterPalettes.sky,
      PosterPalettes.sunset,
      PosterPalettes.navy,
      PosterPalettes.grape,
      PosterPalettes.lime,
    ],
    captionAr: kFeaturedCaption,
    captionEn: kFeaturedCaptionEn,
  ),

  // ---------- ملصقات ----------
  PosterTemplate(
    id: 'sticker_blob',
    nameAr: 'دبدوب الرمز',
    nameEn: 'Code buddy',
    category: PosterCategory.sticker,
    scene: PosterScene.stickerBelly,
    sizes: [PosterSize.square],
    character: Doodle.blob,
    palettes: PosterPalettes.sticker,
    captionAr: 'امسحني هسه',
    captionEn: 'Scan me now',
  ),
  PosterTemplate(
    id: 'sticker_ghost',
    nameAr: 'شبح لطيف',
    nameEn: 'Cute ghost',
    category: PosterCategory.sticker,
    scene: PosterScene.stickerBelly,
    sizes: [PosterSize.square],
    character: Doodle.ghost,
    palettes: [
      PosterPalettes.clearMint,
      PosterPalettes.clear,
      PosterPalettes.clearPeach,
      PosterPalettes.grape,
      PosterPalettes.night,
      PosterPalettes.lavender,
    ],
    captionAr: 'امسحني وشوف',
    captionEn: 'Scan me & see',
    mirror: true,
  ),
  PosterTemplate(
    id: 'sticker_cat',
    nameAr: 'قطة ماسكة لوحة',
    nameEn: 'Cat with a sign',
    category: PosterCategory.sticker,
    scene: PosterScene.stickerSign,
    sizes: [PosterSize.square],
    character: Doodle.cat,
    pose: DoodlePose.grip,
    palettes: PosterPalettes.sticker,
    captionAr: 'شو بتستنى؟ امسح!',
    captionEn: 'What are you waiting for?',
  ),
  PosterTemplate(
    id: 'sticker_frog',
    nameAr: 'ضفدع جريء',
    nameEn: 'Brave frog',
    category: PosterCategory.sticker,
    scene: PosterScene.stickerSign,
    sizes: [PosterSize.square],
    character: Doodle.frog,
    pose: DoodlePose.grip,
    palettes: [
      PosterPalettes.clearMint,
      PosterPalettes.clear,
      PosterPalettes.clearPeach,
      PosterPalettes.mint,
      PosterPalettes.lemon,
      PosterPalettes.forest,
    ],
    captionAr: 'امسحه إذا بتجرأ',
    captionEn: 'Scan it if you dare',
    mirror: true,
  ),

  // ---------- خلفيات ----------
  PosterTemplate(
    id: 'wall_wallet',
    nameAr: 'المحفظة فاضية',
    nameEn: 'Empty wallet',
    category: PosterCategory.wallpaper,
    scene: PosterScene.wallpaper,
    sizes: [PosterSize.story],
    character: Doodle.cat,
    pose: DoodlePose.hold,
    prop: DoodleProp.wallet,
    palettes: [
      PosterPalettes.cream,
      PosterPalettes.night,
      PosterPalettes.sky,
      PosterPalettes.pink,
      PosterPalettes.navy,
      PosterPalettes.lemon,
    ],
    headerAr: 'امسح للدفع...',
    headerEn: 'Scan to pay...',
    captionAr: 'المحفظة فاضية... ساعدني',
    captionEn: 'My wallet is empty... help',
  ),
  PosterTemplate(
    id: 'wall_owl',
    nameAr: 'البومة لقتها',
    nameEn: 'Owl found it',
    category: PosterCategory.wallpaper,
    scene: PosterScene.wallpaper,
    sizes: [PosterSize.story],
    character: Doodle.owl,
    pose: DoodlePose.point,
    prop: DoodleProp.magnifier,
    palettes: [
      PosterPalettes.forest,
      PosterPalettes.navy,
      PosterPalettes.night,
      PosterPalettes.mint,
      PosterPalettes.cream,
      PosterPalettes.lavender,
    ],
    headerAr: 'لقيتها!',
    headerEn: 'Found it!',
    captionAr: 'في مفاجأة إلك هون',
    captionEn: "There's a surprise for you here",
  ),
  PosterTemplate(
    id: 'wall_robot',
    nameAr: 'روبوت وجوال',
    nameEn: 'Robot & phone',
    category: PosterCategory.wallpaper,
    scene: PosterScene.wallpaper,
    sizes: [PosterSize.story],
    character: Doodle.robot,
    pose: DoodlePose.hold,
    prop: DoodleProp.phone,
    palettes: [
      PosterPalettes.night,
      PosterPalettes.lime,
      PosterPalettes.sky,
      PosterPalettes.grape,
      PosterPalettes.lemon,
      PosterPalettes.cream,
    ],
    headerAr: 'امسحني',
    headerEn: 'Scan me',
    captionAr: 'امسحني وشوف',
    captionEn: 'Scan me & see',
  ),
  PosterTemplate(
    id: 'wall_gift',
    nameAr: 'هدية',
    nameEn: 'Gift',
    category: PosterCategory.wallpaper,
    scene: PosterScene.wallpaper,
    sizes: [PosterSize.story],
    character: Doodle.bunny,
    pose: DoodlePose.hold,
    prop: DoodleProp.gift,
    hat: DoodleHat.party,
    palettes: [
      PosterPalettes.pink,
      PosterPalettes.lavender,
      PosterPalettes.grape,
      PosterPalettes.sunset,
      PosterPalettes.mint,
      PosterPalettes.navy,
    ],
    headerAr: 'إلك هدية',
    headerEn: 'A gift for you',
    captionAr: 'شو بتستنى؟ امسح!',
    captionEn: 'What are you waiting for? Scan!',
  ),

  // ---------- للطباعة ----------
  PosterTemplate(
    id: 'print_pay',
    nameAr: 'امسح للدفع',
    nameEn: 'Scan to pay',
    category: PosterCategory.print,
    scene: PosterScene.printCard,
    sizes: [PosterSize.a4],
    character: Doodle.bear,
    pose: DoodlePose.peek,
    prop: DoodleProp.star,
    palettes: PosterPalettes.print,
    headerAr: 'امسح للدفع',
    headerEn: 'Scan to pay',
    captionAr: 'امسح الرمز بكاميرا جوالك',
    captionEn: "Scan with your phone's camera",
    footerAr: 'شكرًا لك',
    footerEn: 'Thank you!',
    hasShopName: true,
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'print_menu',
    nameAr: 'المنيو',
    nameEn: 'Menu',
    category: PosterCategory.print,
    scene: PosterScene.printCard,
    sizes: [PosterSize.a4],
    character: Doodle.cat,
    pose: DoodlePose.peek,
    prop: DoodleProp.coffee,
    palettes: [
      PosterPalettes.cream,
      PosterPalettes.mint,
      PosterPalettes.sunset,
      PosterPalettes.lemon,
      PosterPalettes.night,
      PosterPalettes.forest,
    ],
    headerAr: 'امسح وشوف المنيو',
    headerEn: 'Scan for the menu',
    captionAr: 'المنيو كامل على جوالك',
    captionEn: 'The full menu on your phone',
    footerAr: 'صحتين وعافية',
    footerEn: 'Enjoy your meal!',
    hasShopName: true,
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'print_wifi',
    nameAr: 'الواي فاي',
    nameEn: 'Wi-Fi',
    category: PosterCategory.print,
    scene: PosterScene.printCard,
    sizes: [PosterSize.a4],
    character: Doodle.robot,
    pose: DoodlePose.peek,
    prop: DoodleProp.wifi,
    palettes: [
      PosterPalettes.sky,
      PosterPalettes.lime,
      PosterPalettes.lavender,
      PosterPalettes.cream,
      PosterPalettes.navy,
      PosterPalettes.night,
    ],
    headerAr: 'امسح للواي فاي',
    headerEn: 'Scan for Wi-Fi',
    captionAr: 'اتصل بدون ما تكتب كلمة السر',
    captionEn: 'Connect without typing a password',
    footerAr: 'أهلًا وسهلًا',
    footerEn: 'Welcome!',
    hasShopName: true,
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'print_follow',
    nameAr: 'تابعنا',
    nameEn: 'Follow us',
    category: PosterCategory.print,
    scene: PosterScene.printCard,
    sizes: [PosterSize.a4],
    character: Doodle.owl,
    pose: DoodlePose.peek,
    prop: DoodleProp.heart,
    palettes: [
      PosterPalettes.pink,
      PosterPalettes.lavender,
      PosterPalettes.cream,
      PosterPalettes.sky,
      PosterPalettes.grape,
      PosterPalettes.night,
    ],
    headerAr: 'تابعنا',
    headerEn: 'Follow us',
    captionAr: 'امسح وصير من عيلتنا',
    captionEn: 'Scan and join the family',
    footerAr: 'شكرًا لك',
    footerEn: 'Thank you!',
    hasShopName: true,
    supportsLogo: true,
  ),
  PosterTemplate(
    id: 'print_event',
    nameAr: 'دعوة',
    nameEn: 'Event',
    category: PosterCategory.print,
    scene: PosterScene.printCard,
    sizes: [PosterSize.a4],
    character: Doodle.bunny,
    pose: DoodlePose.peek,
    hat: DoodleHat.party,
    prop: DoodleProp.sparkle,
    palettes: [
      PosterPalettes.lavender,
      PosterPalettes.lemon,
      PosterPalettes.pink,
      PosterPalettes.mint,
      PosterPalettes.grape,
      PosterPalettes.navy,
    ],
    headerAr: 'إنت معزوم!',
    headerEn: "You're invited!",
    captionAr: 'امسح وشوف التفاصيل',
    captionEn: 'Scan for the details',
    footerAr: 'نشوفك هناك',
    footerEn: 'See you there',
    hasShopName: true,
    supportsLogo: true,
  ),
];

/// القوالب حسب الفئة.
List<PosterTemplate> templatesIn(PosterCategory c) =>
    kPosterTemplates.where((t) => t.category == c).toList();

PosterTemplate? templateById(String id) {
  for (final t in kPosterTemplates) {
    if (t.id == id) return t;
  }
  return null;
}

extension PosterBrand on PosterTemplate {
  /// القالب بيقبل ألوان الهوية؟ (الملصقات الشفافة لا).
  bool get supportsBrand => !palettes.every((p) => p.transparent);

  /// لوحة الألوان المختارة (رقم سالب = ألوان هويتي).
  PosterPalette paletteAt(int i) => i < 0 && supportsBrand
      ? BrandKit.instance.palette
      : palettes[i.clamp(0, palettes.length - 1)];
}
