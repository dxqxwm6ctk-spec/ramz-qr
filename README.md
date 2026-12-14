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

## الحزم المستخدمة
mobile_scanner (المسح) · qr (توليد الرمز) · shared_preferences (السجل) · share_plus · url_launcher · gal (حفظ بالمعرض) · printing + pdf (طباعة) · google_fonts · path_provider

## iOS عن طريق GitHub Actions
في ملفين داخل `.github/workflows/`، والاثنين بيشتغلوا على جهاز ماك من GitHub (ما بتحتاج ماك عندك):

### 1. `ios-sideloadly.yml` (للتثبيت بـ Sideloadly)
- يبني ملف `ramz-qr-sideloadly.ipa` **بدون توقيع**.
- بيشتغل لحاله مع كل push على فرع `main`، أو يدويًا من تبويب **Actions** ← **iOS IPA for Sideloadly** ← **Run workflow**.
- بعد ما يخلص، نزّل الملف من أسفل صفحة التشغيل (Artifacts)، فك الضغط، وافتح الـ ipa بـ Sideloadly وسجّل بحساب Apple ID تبعك.
- مع حساب Apple مجاني التطبيق بيشتغل ٧ أيام، وبعدها بتعيد التثبيت.

### 2. `ios-testflight.yml` (للرفع على TestFlight)
- يبني نسخة موقّعة ويرفعها على TestFlight. بيشتغل يدويًا بس.
- **لازم**: حساب Apple Developer مدفوع، و App ID بنفس الـ bundle id، وتطبيق مسجّل في App Store Connect بنفس الـ bundle id.
- الـ bundle id والفريق بينقروا تلقائيًا من ملف الـ provisioning profile، فما بتحتاج تعدّل المشروع.
- رقم البناء = رقم التشغيل، أو اكتب رقم أعلى من آخر رفعة في خانة `build_number`.

الأسرار (Settings ← Secrets and variables ← Actions ← New repository secret):

| الاسم | شو هو ومن وين تجيبه |
| --- | --- |
| `BUILD_CERTIFICATE_BASE64` | شهادة **Apple Distribution** بصيغة `.p12` محوّلة لـ base64 (من developer.apple.com ← Certificates) |
| `P12_PASSWORD` | كلمة السر اللي حطيتها لملف الـ `.p12` |
| `BUILD_PROVISION_PROFILE_BASE64` | ملف provisioning profile من نوع **App Store Connect** للـ App ID تبعك، محوّل لـ base64 (developer.apple.com ← Profiles) |
| `APP_STORE_CONNECT_KEY_ID` | Key ID لمفتاح API (App Store Connect ← Users and Access ← Integrations ← App Store Connect API، دور App Manager أو Admin) |
| `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID بنفس الصفحة فوق جدول المفاتيح |
| `APP_STORE_CONNECT_PRIVATE_KEY` | محتوى ملف `AuthKey_XXXX.p8` كامل كنص (بيتنزّل مرة وحدة بس) |

تحويل ملف لـ base64 بسطر واحد:
```
# ماك / لينكس
base64 -i cert.p12 | tr -d '\n'
# ويندوز PowerShell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("cert.p12")) | Set-Clipboard
```

بدون ماك؟ تقدر تعمل الشهادة بـ OpenSSL:
```
openssl req -new -newkey rsa:2048 -nodes -keyout dist.key -out dist.csr -subj "/emailAddress=you@example.com/CN=Your Name/C=JO"
# ارفع dist.csr في developer.apple.com ← Certificates ← Apple Distribution، ونزّل distribution.cer
openssl x509 -inform DER -in distribution.cer -out dist.pem
openssl pkcs12 -export -legacy -inkey dist.key -in dist.pem -out cert.p12
```
(إذا نسختك من OpenSSL ما بتعرف `-legacy` احذفها.)

> أول مرة بترفع، App Store Connect ممكن يسألك عن التشفير (Export Compliance) قبل ما النسخة تصير متاحة للتجربة. هذا سؤالك إنت تجاوب عليه.
