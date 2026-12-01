# 📌 دليل تطبيق باتش الربط الرئيسي (patch-master-wiring)
هذا الباتش هو حلقة الوصل النهائية التي تربط جميع التحديثات الجديدة في `lib/main.dart` و `lib/features/more/more_hub_screen.dart`:

1. **تبويب المعرض (`MediaTab`)** -> مربوط الآن بـ `SmartGalleryHomeScreen()` من `lib/gallery/screens/smart_gallery_home_screen.dart`.
2. **تبويب الموسيقى والصوتيات (`MusicTab`)** -> مربوط الآن بـ `AudioHubScreen()` من `lib/audio/screens/audio_hub_screen.dart`.
3. **تبويب رفيق (`RafiqTab`)** -> مفعّل فيه بطاقة تذكير الأذكار الذكية (`_adhkarReminderCard`)، بطاقة الصلاة القادمة، وآية اليوم، وشريط الالتزام الأسبوعي.
4. **تبويب المزيد (`MoreHubScreen`)** -> مصحح فيه `import 'dart:async';` ومضاف إليه وصول سريع لـ **الخزنة الخاصة للمعرض** و **استوديو الصوت والتسجيل**.

## طريقة التشغيل:
1. ارفع `patch-master-wiring.zip` في جذر المستودع وشغّل **Apply Patch**.
2. شغّل **Build Thalab APK** وثبّت النسخة الجديدة.
