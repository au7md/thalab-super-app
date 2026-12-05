# الثعلب — Thalab Super App

تطبيق أندرويد واحد يجمع ما يحتاجه المسلم في يومه: مواقيت الصلاة والأذان، المصحف، الأذكار، القبلة، التقويم الهجري، ومعه مكتبة صور وفيديو ومشغّل صوتيات وأدوات يومية.

مبني بـ Flutter/Dart ومعظم ميزاته تعمل بدون إنترنت: الخطوط (Amiri وAmiri Quran وReadex Pro) محزومة داخل التطبيق، ومواقيت الصلاة والأذان والأذكار والقبلة تُحسب على الجهاز. التطبيق يعلن إذن الإنترنت لأمرين فقط: (1) تنزيل صفحات المصحف المصوّر (604 صفحة، حوالي 85 ميجابايت) من الشبكة مرة واحدة بطلبك، وتُحفظ على الجهاز ويعمل المصحف بعدها بدون إنترنت؛ (2) بث الأصوات المحيطية في المؤقّت والإنتاجية من cdn.pixabay.com عند تشغيلها. وروابط التواصل (واتساب، فيسبوك، إنستجرام، تليجرام) تُفتح في المتصفح عند الضغط عليها فقط. لا يوجد حساب ولا تسجيل دخول، وكل بياناتك تبقى على جهازك (التفاصيل في [سياسة الخصوصية](https://au7md.github.io/thalab-legal/)).

| | |
|---|---|
| اسم الحزمة | `com.au7md.thalab_app` |
| الإصدار | `1.0.0` |
| أقل إصدار أندرويد | 7.0 (API 24) |
| هدف الإصدار | Android 16 (API 36) |
| Flutter | 3.50.2 (مثبّت في متغير المستودع `FLUTTER_VERSION`) |

## الأقسام

| القسم | ما بداخله |
|---|---|
| **رفيق** | مواقيت الصلاة والأذان، المصحف، الأذكار، السبحة، اتجاه القبلة، التقويم الهجري |
| **المعرض** | تصفّح الصور والفيديو، المفضلة، المشاركة، تصدير PDF |
| **الصوتيات** | مشغّل موسيقى وقوائم تشغيل، تسجيل صوتي، قص المقاطع |
| **المزيد** | أدوات سريعة، ركن الطلاب، بومودورو، متتبع العادات، خزنة الثعلب، الإعدادات |

شاشة تعريفية عند أول تشغيل، وواجهة عربية بالكامل مع دعم RTL.

## هيكل المشروع

```
lib/
  main.dart              نقطة البدء والتنقّل بين الأقسام
  core/                  الثيم، الخدمات، المكوّنات المشتركة
  features/
    rafiq/               الصلاة والأذان والمصحف والأذكار والقبلة
    media/               المعرض
    music/               الصوتيات والتسجيل والقص
    more/                الأدوات والإعدادات
    onboarding/          شاشات أول تشغيل
    widgets/             مكوّنات خاصة بالأقسام
android/app/src/main/    كود Kotlin (الأذان، التسجيل، قص الفيديو) و AndroidManifest
assets/                  الأيقونات وأصوات الأذان والخطوط المحزومة (google_fonts/)
tools/                   سكربتات مساعدة للبناء
.github/workflows/       بناء الإصدارات
```

ملفات Gradle **ليست** في المستودع: يولدها البناء بـ `flutter create` (انظر أدناه)، فلا تعدّل شيئًا منها هنا.

## التشغيل محليًا

```bash
flutter pub get
# مرة واحدة: توليد ملفات أندرويد (لا تكتب فوق AndroidManifest أو MainActivity)
flutter create --platforms=android --org com.au7md --project-name thalab_app .
flutter run
```

التوقيع بالإصدار يحتاج `key.properties` محليًا أو الأسرار الأربعة (أدناه) — للبناء المحلي العادي لا تحتاجه.

## بناء الإصدارات (GitHub Actions)

كل بناء يتم من **Actions** بضغطة، وليس من جهاز:

| المخرج | الـworkflow | الناتج |
|---|---|---|
| APK للتثبيت المباشر | `Build Thalab APK to Release` | ملف APK في **Releases** كنسخة تجريبية (pre-release) باسم `Test build N (1.0.0)` ووسم `test-N` |
| AAB لمتجر جوجل بلاي | `Build Thalab AAB for Google Play` | ملف `.aab` كـ artifact في صفحة التشغيل |

### قواعد أرقام الإصدارات (مهمة)
- **APK:** رقم البناء = رقم التشغيل (`run_number`) + 2000 لأن البناء مقسّم حسب المعمارية (arm64). إصدار 1.0.0 الحالي رقمه **2179**.
- **AAB:** رقم البناء يُدخل يدويًا، ولازم يكون **أكبر من 2179** حتى يستطيع من ثبّت الـAPK أن يحدّث من المتجر. ابدأ من **3000**.
- اسم الإصدار داخل التطبيق يبقى **1.0.0** حتى يُنشر التطبيق فعلاً. النسخ التجريبية تحمل وسم `test-N` (رقم التشغيل) وتُنشر كـ pre-release، وتُرفع فقط عند النشر الحقيقي.

### أسرار التوقيع
تُضبط مرة واحدة في **Settings → Secrets and variables → Actions**:

`KEYSTORE_BASE64` · `KEYSTORE_PASSWORD` · `KEY_ALIAS` · `KEY_PASSWORD`

- بدونها يفشل البناء (إلا إذا فعّلت `allow_debug_signing`، والتوقيع بـdebug لا يسمح بالتحديث فوق نسخة مثبتة ولا يُقبل في المتاجر).
- ملف الـkeystore نفسه **لا** يُرفع للمستودع أبدًا، وهو مضاف إلى `.gitignore`. احتفظ بنسخة منه ومن كلمات السر خارج الجهاز: بلا هذا الملف لا يمكن تحديث التطبيق بعد النشر.

## تعديل الكود بالباتشات

ارفع `patch-*.zip` في جذر المستودع ثم شغّل **Apply Patch**؛ يفكّ الملف فوق المشروع ويحفظه كـcommit على `main`، ويحذف الـzip. ملف `DELETE_FILES.txt` (مسار في كل سطر) يحذف ملفات. الـworkflow لا يلمس `.github/`.

> تنبيه: هذا المسار يكتب على `main` مباشرة بلا مراجعة. استخدمه للتعديلات الصغيرة المعروفة فقط.

## قبل النشر على المتاجر

- [ ] بناء AAB ورفعه أول مرة (رقم أكبر من 2179).
- [ ] سياسة الخصوصية منشورة على رابط عام (https://au7md.github.io/thalab-legal/)، وتعبئة نموذج Data safety إن نُشر على Play.
- [ ] مراجعة الأذونات الحساسة: الميكروفون، المنبّهات الدقيقة، استثناء البطارية، الموقع.
- [ ] تثبيت أن التوقيع هو نفسه في كل بناء (البصمة `8B:63:84:E9…`).
- [x] حزم الخطوط داخل التطبيق (assets/google_fonts) وإيقاف تنزيلها وقت التشغيل (`GoogleFonts.config.allowRuntimeFetching = false`). الاتصال بالشبكة الآن فقط لتنزيل صفحات المصحف المصوّر (اختياري، مرة واحدة) وبث الأصوات المحيطية.
- [x] صفحات المصحف المصوّرة تُنزَّل من GitHub Pages لمستودع [thalab-legal](https://github.com/au7md/thalab-legal) بصيغة WebP (‏1024px، ‏604 صفحة، تُبنى في CI من ملفات SVG لمصحف مجمع الملك فهد عبر quranpedia/quran-svg). حقوق الرسم لمجمع الملك فهد، ورخصة مساهمة quran.ws هي CC BY 4.0، والتفاصيل في [mushaf/NOTICE.md](https://github.com/au7md/thalab-legal/blob/main/mushaf/NOTICE.md). لا اعتماد على Quran.com.
- [x] محتوى الخزنة (الملاحظات السرية وكبسولات الزمن) محفوظ **مشفّراً على الجهاز** بـAES-256-GCM، والمفتاح مشتق من رقم الخزنة عبر PBKDF2-HMAC-SHA256 (60 ألف دورة) ويُعاد لفّه عند تغيير الرقم بدل إعادة كتابة الملاحظات. عند أول فتح بعد التحديث يُرحَّل المحتوى القديم تلقائياً بلا فقد، وأي فشل في الفك لا يحذف شيئاً. فتح البصمة يحفظ المفتاح في تخزين Android الآمن (Keystore) ويُحذف عند إيقاف البصمة. لا شيء يخرج من الجهاز.

## الترخيص

حقوق محفوظة — انظر [LICENSE](LICENSE).

---

**About (English):** Thalab is an Islamic Android app built with Flutter: prayer times and adhan, Quran, adhkar, qibla, Hijri calendar, plus a media gallery, audio player/recorder and everyday tools. Most features work offline: fonts are bundled and prayer times, adhan, adhkar and qibla are computed on the device. The app declares the INTERNET permission for two things only: a one-time, user-initiated download of the 604 illustrated Quran page images (about 54 MB, from android.quran.com / files.quran.app), stored on the device afterwards, and streaming the optional ambient focus sounds from cdn.pixabay.com. Social links open in the browser only when tapped. No accounts, no ads, no analytics; all user data stays on the device. No accounts, no ads, no analytics; all user data stays on the device.
