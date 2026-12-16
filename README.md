# رَمز — تطبيق QR بـ Flutter

امسح رموز QR بالكاميرا، وأنشئ رموزك بألوان وأشكال مختلفة، وكل شيء ينحفظ في السجل.

## الشاشات
1. **المسح**: كاميرا مع فلاش وتكبير ١×/٢×. لما يلاقي رمز يطلع كرت "تم العثور على…" وينحفظ بالسجل.
2. **إنشاء رمز**: رابط، نص، واي فاي، جهة اتصال، بريد، موقع. معاينة مباشرة، ٥ ألوان، ٣ أشكال نقاط.
3. **رمزك جاهز**: تذكرة الرمز + حفظ صورة بالمعرض، نسخ، طباعة، مشاركة، تعديل (وللرموز الممسوحة: فتح الرابط/اتصال/بريد/خريطة).
4. **السجل**: بحث، فلاتر (الكل، ممسوحة، من إنشائي، المفضلة)، نجمة للمفضلة، اسحب للحذف مع تراجع.

## التشغيل
1. ثبّت Flutter (يُفضّل آخر إصدار): https://docs.flutter.dev/get-started/install
2. افتح الطرفية داخل هذا المجلد وشغّل:
   ```
   flutter pub get
   flutter run
   ```
3. لبناء ملف APK للأندرويد:
   ```
   flutter build apk --release
   ```
   الملف بيطلع في `build/app/outputs/flutter-apk/app-release.apk`

> الكاميرا ما بتشتغل على المحاكي غالبًا، جرّب على جوال حقيقي (وصّله بالكابل وفعّل USB debugging).

## ملاحظات
- أقل نسخة أندرويد: 7.0 (API 24). إذن الكاميرا مضاف في `AndroidManifest.xml` و `Info.plist`.
- خط Readex Pro مضمّن في `assets/google_fonts/` (رخصة SIL Open Font License)، فالتطبيق يشتغل بدون إنترنت.
- اللون "ليموني على أسود" رمز معكوس الألوان؛ أغلب الكاميرات بتقرأه، بس للطباعة الأضمن "أسود على أبيض".
- قبل النشر على Google Play غيّر `applicationId` في `android/app/build.gradle.kts` وأضف توقيعك الخاص.

## رَمز برو (اشتراك)
- الشراء عن طريق StoreKit (آيفون) و Google Play Billing (أندرويد) مباشرة، بدون سيرفر ولا تحليلات. الكود في `lib/data/pro.dart` وشاشة الاشتراك في `lib/screens/paywall_screen.dart`.
- المنتجات (نفس المعرّف بالمتجرين): `com.alhasan.ramz.pro.monthly` شهري ‎$2.99، `com.alhasan.ramz.pro.yearly` سنوي ‎$14.99 مع تجربة ٣ أيام، `com.alhasan.ramz.pro.lifetime` مدى الحياة ‎$29.99 (شراء مرة وحدة).
- مجاني: المسح، الإنشاء العادي، ٥ قوالب، الرسالة السرية، درع الاحتيال، معاينة رموز الدفع، الكنز لحد ٣ محطات، ٣ مجلدات، استرجاع النسخة الاحتياطية، وإطفاء القفل.
- برو: كل القوالب، حفظ بدون علامة رَمز، التنسيق الكامل (شعار، تدرّج، ألوان، شكل العيون)، طباعة 300dpi وملف PDF، الإنشاء الجماعي، تصدير/استيراد الحضور، محطات كنز أكثر، تشغيل القفل وحفظ نسخة احتياطية، مجلدات بدون حد.
- الأسعار بتظهر بالتطبيق بس بعد ما تنعمل المنتجات بـ App Store Connect و Play Console.

## الحزم المستخدمة
mobile_scanner (المسح) · qr (توليد الرمز) · shared_preferences (السجل) · share_plus · url_launcher · gal (حفظ بالمعرض) · printing + pdf (طباعة) · google_fonts · path_provider · in_app_purchase (الاشتراك)

## iOS عن طريق GitHub Actions
في ملفين داخل `.github/workflows/`، والاثنين بيشتغلوا على جهاز ماك من GitHub عليه Xcode 27 (الـ runner `xcode-27`) (ما بتحتاج ماك عندك):

### 1. `ios-sideloadly.yml` (للتثبيت بـ Sideloadly)
- يبني ملف `ramz-qr-sideloadly.ipa` **بدون توقيع**.
- بيشتغل لحاله مع كل push على فرع `main`، أو يدويًا من تبويب **Actions** ← **iOS IPA for Sideloadly** ← **Run workflow**.
- بعد ما يخلص، نزّل الملف من أسفل صفحة التشغيل (Artifacts)، فك الضغط، وافتح الـ ipa بـ Sideloadly وسجّل بحساب Apple ID تبعك.
- مع حساب Apple مجاني التطبيق بيشتغل ٧ أيام، وبعدها بتعيد التثبيت.

### 2. `ios-testflight.yml` (للرفع على TestFlight)
- يبني نسخة موقّعة ويرفعها على TestFlight. بيشتغل يدويًا بس: **Actions** ← **iOS TestFlight** ← **Run workflow**.
- **التوقيع تلقائي**: ما في شهادة ولا provisioning profile تعملهم بإيدك. Xcode على جهاز GitHub بيستعمل شهادة توزيع محفوظة عند Apple (cloud-managed) وبيعمل الـ profile لحاله.
- الـ bundle id هو `com.alhasan.ramz`، ولازم يكون مسجّل كـ App ID، والتطبيق مسجّل في App Store Connect بنفسه.
- الـ Team ID بينقرا تلقائيًا من الـ API. إذا بدك تحدده بإيدك، اعمل متغيّر (Variables مش Secrets) اسمه `APPLE_TEAM_ID`.
- رقم البناء = رقم التشغيل، أو اكتب رقم أعلى من آخر رفعة في خانة `build_number`.

**مفتاح الـ API**: App Store Connect ← Users and Access ← Integrations ← App Store Connect API ← Team Keys ← زر +، واختار الدور **Admin**. (الشهادة المحفوظة عند Apple بتحتاج Admin، و App Manager ما بيكفي.) نزّل ملف `AuthKey_XXXX.p8`، بيتنزّل مرة وحدة بس.

الأسرار (Settings ← Secrets and variables ← Actions ← New repository secret):

| الاسم | شو تحط فيه |
| --- | --- |
| `APP_STORE_CONNECT_KEY_ID` | الـ Key ID تبع المفتاح (10 حروف وأرقام) |
| `APP_STORE_CONNECT_ISSUER_ID` | الـ Issuer ID اللي فوق جدول المفاتيح |
| `APP_STORE_CONNECT_PRIVATE_KEY` | افتح ملف `.p8` بـ Notepad وانسخ كل محتواه، مع سطر BEGIN وسطر END |

> أول مرة بترفع، App Store Connect ممكن يسألك عن التشفير (Export Compliance) قبل ما النسخة تصير متاحة للتجربة. هذا سؤالك إنت تجاوب عليه.
