# تطبيق الثعلب (Thalab Super App)

تطبيق Flutter/Dart لأندرويد بأربعة أقسام:

| القسم | المحتوى |
|---|---|
| رفيق | مواقيت الصلاة والأذان، المصحف، الأذكار، السبحة، القبلة، التقويم الهجري |
| المعرض | تصفح الصور والفيديوهات، مفضلة، مشاركة، تصدير PDF |
| الصوتيات | مشغل موسيقى، قوائم تشغيل، تسجيل صوتي، قص المقاطع |
| المزيد | أدوات سريعة، ركن الطلاب، بومودورو، متتبع العادات، خزنة الثعلب، الإعدادات |

## هيكل المشروع
- `lib/main.dart` — نقطة البدء وتبويب رفيق
- `lib/core/` — الثيم والخدمات والمكونات المشتركة
- `lib/features/` — شاشات كل قسم
- `android/app/src/main/` — كود Kotlin (الأذان، تسجيل الصوت، قص الفيديو) والـ Manifest
- `tools/` — سكربتات مساعدة للبناء

## البناء (GitHub Actions)
1. **Actions → Build Thalab APK to Release → Run workflow**، واكتب رقم الإصدار (مثل `v1.0.1`).
2. الناتج APK يُرفع في **Releases**، ومعه artifact باسم `build-diagnostics` (نتيجة `flutter analyze` ونسخة Flutter و`pubspec.lock`).

### أسرار التوقيع (Settings → Secrets and variables → Actions)
`KEYSTORE_BASE64` و`KEYSTORE_PASSWORD` و`KEY_ALIAS` و`KEY_PASSWORD`.
بدونها يفشل البناء (إلا لو فعّلت `allow_debug_signing`)، لأن التوقيع بمفتاح debug لا يسمح بالتحديث فوق النسخة المثبتة.

### تثبيت نسخة Flutter
أنشئ متغيرًا باسم `FLUTTER_VERSION` في **Settings → Secrets and variables → Actions → Variables** (مثل `3.35.0`). لو تُرك فارغًا يُستخدم آخر stable.

## التعديل عبر الباتشات
ارفع ملف `patch-*.zip` في جذر المستودع ثم شغّل **Apply Patch**. يدعم الملف `DELETE_FILES.txt` لحذف ملفات (سطر لكل مسار).
