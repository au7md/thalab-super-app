# تدقيق Android / Kotlin / CI — قراءة فقط

- **النطاق:** `~/workspace/thalab-final-audit-20261224` عند `main@23a33f1`
  (`23a33f14a8df5635f16c401aaa41a577e293b4fa`، 2026-12-24).
- **الطريقة:** ملفات محلية فقط. لم يُشغَّل بناء ولا اختبار ولا Gradle، ولم يُعدَّل
  أي ملف سوى هذا التقرير. كل ما يحتاج جهازًا أو GitHub حيًّا موسوم **MANUAL**.
- **الخلاصة:** لا P0 تقني/أسرار داخل النطاق، لكن **P1 واحد يوقف مسار الإصدار
  الموقّع كما هو مكتوب** (فحص عدد MP3). البنية العامة (توقيع، صلاحيات
  workflows، PendingIntent، خدمات أمامية، إعادة تسليح بعد الإقلاع) سليمة
  في معظمها وموثّقة بالأدلة أدناه.

---

## P0 — مانع نشر/أمان

### P0-1 (قانوني/نشر، معروف ومُقرّ في المستودع): حقوق 17 تسجيلًا بلا ترخيص موثّق
- `NOTICE.md:16`: ملفات `res/raw/*.mp3` ‏(17 ملفًا: 12 أذانًا + 2 فجر + 3 قبل
  الفجر) «لا ترخيص موثّق في المستودع» والمسؤولية على المالك.
- فعليًا في `res/raw`: ‏18 ملف MP3 (الـ17 أعلاه + `alarm_marimba_morning.mp3`
  الموثّقة CC0 في `docs/alarm-sounds/README.md`) + `fallback_cc0_adhan.ogg`.
- الأثر: لا يوقف البناء تقنيًا، لكنه مانع نشر متجري/قانوني حتى يُحسم كتابةً.
  لا جديد هنا عن التدقيق السابق؛ يُذكر حتى لا يختفي من الحكم النهائي.

**لا P0 آخر في النطاق:** لا مادة توقيع ولا أسرار مكشوفة (انظر «الأسرار»
أدناه)، لا `debuggable` ولا `usesCleartextTraffic` في الـManifest، وكل
المكوّنات غير الـwidgets/النشاط الرئيسي `exported=false`.

---

## P1 — يكسر مسار الإصدار

### P1-1: `verify_apk.sh` يطلب 20 MP3 والمستودع فيه 18 — وظيفة بناء الإصدار ستفشل دائمًا
- `tools/verify_apk.sh:96-102`: يفشل إن لم يكن عدد `*.mp3` داخل الـAPK
  ‏`-eq 20` (تعليقه: 14 أذان + 3 قبل الفجر + 3 أصوات منبّه).
- الواقع: `git ls-files | grep -c '\.mp3$'` = **18**، كلها في `res/raw`؛
  لا MP3 في `assets/` (فقط `tasbih_click.wav`).
- الكتالوج نفسه يقول صوت منبّه واحد مدمج وأربعة تُنزَّل:
  `lib/features/more/alarm/alarm_sounds.dart:100` ‏(`bundled: true` مرة
  واحدة) و`:110,120,130,139` ‏(`bundled: false` ×4)، وموثّق كذلك في
  `NOTICE.md:43` و`docs/alarm-sounds/README.md:35-39`.
- اختبار الأصوات يثبّت الواقع: `test/adhan_sounds_test.dart:58`
  ‏`expect(mp3Names.length, 18)`، بينما
  `test/pre_release_gate_contract_test.dart:74-82` يثبّت نص `-eq 20` في
  السكربت — أي الاختباران معًا يرسّخان التناقض ولا يلتقطانه.
- الأثر المتسلسل: خطوة «Verify every APK» في
  `.github/workflows/release-signed-apk.yml` ترجع `FAIL=1` لكل APK، فتفشل
  وظيفة `build`، ووظيفة `draft-release` ‏(`needs: build`، سطر 205) لا
  تعمل أصلًا — أي لا draft release من هذا المسار عند `23a33f1` مهما نجح
  البناء والتوقيع. الـAPKs تُرفع artifacts بـ`if: always()` لكن الحكم
  الرسمي للتشغيل أحمر.
- انحراف مرافق: تعليق رأس الـworkflow يقول «17 ملف mp3»، و`docs/RELEASE.md:24`
  يقول 20، والواقع 18 — ثلاثة أرقام لشيء واحد.
- الإصلاح المتوقع (خارج نطاق هذا التدقيق): توحيد الرقم على 18 في
  السكربت/الاختبار/الوثائق، أو تضمين صوتَي منبّه إضافيين فعلًا إن كان
  القرار تضمين ثلاثة. لا يُترك الرقمان معًا.

---

## P2 — مخاطر حقيقية قبل الإصدار

### P2-1: `AlarmService` يكمل الرنين لو فشل `startForeground`
- `AlarmSystem.kt:644-654`: فشل `startForeground` يُسجَّل فقط ثم يكمل
  التشغيل/الاهتزاز/مؤقّت الـ10 دقائق. الخدمة بُدئت بـ
  `startForegroundService` من `AlarmReceiver:418`، فعدم دخولها الوضع
  الأمامي في المهلة يعرضها لإيقاف النظام/استثناء
  `ForegroundServiceDidNotStartInTime` على Android 12+ بدل رنين مضمون
  أو سقوط نظيف.
- قارن المسارين السليمين في نفس الكود: `AdhanSystem.kt:818-822`
  (fallback إشعار + `stopSelf`) و`AudioForegroundService.kt:124-128`
  ‏(`stopSelf`). المنبّه وحده بلا خطة بديلة.
- المعاينة `AlarmSystem.kt:761` تستدعي `startForeground` بلا نوع صريح
  (تعتمد نوع الـManifest `mediaPlayback`) بخلاف مسار الرنين `:645-648`
  الذي يمرّر النوع — اتساق ناقص على Android 14+، يحتاج تأكيد جهاز.

### P2-2: إيقاف/غفوة المنبّه من الإشعار عبر `startService` بلا حماية
- `AlarmReceiver:380-393`: فعلا `ACTION_STOP`/`ACTION_SNOOZE` يستدعيان
  `context.startService(...)` بلا `try/catch`. لو ماتت الخدمة/العملية
  وبقي الإشعار، أو قيّد النظام بدء خدمة من الخلفية، يرمي
  `IllegalStateException` داخل المستقبِل بدل تجاهل هادئ. نفس النمط بلا
  حماية في `AlarmChannel:1095-1115` ‏(`stop`/`snooze`/`stopPreview` من
  Dart، أخفّ لأن النشاط حاضر عادة).
- أزرار الإشعار نفسها مبنية صح: `AlarmNotifier.actionIntent:479-485`
  ‏`PendingIntent.getBroadcast` بـ`FLAG_IMMUTABLE` لمستقبِل
  `exported=false`.

### P2-3: تحقق الـAPK لا يثبّت الهوية/الإصدار المتوقعين
- `tools/verify_apk.sh:50-64` يقرأ `package/versionName/versionCode`
  ويكتفي بأنها مقروءة؛ لا مقارنة بـ`com.au7md.thalab_app` ولا بـ
  `1.2.0` ولا بأكواد `21600/22600/23600/25600` ولا بـmin/target SDK
  ولا بقائمة الصلاحيات. APK بإصدار خاطئ لكن موقّع بالمفتاح الصحيح
  يمرّ (عدا عثرة P1-1). ما يثبّته فعلًا: عدم `debuggable` ‏(`:65-70`)،
  بصمة الشهادة المثبّتة `EXPECT_CERT` ‏(`:79-87`)، عدد MP3، ووجود
  `libflutter.so` لكل ABI متوقعة.
- مرافق: الـworkflow يمرّر `--dart-define=APP_BUILD=21600` حتى للنسخ
  المقسومة (`release-signed-apk.yml:92,99`) بينما `versionCode` الفعلي
  فيها 22600/23600/25600، فالرقم الظاهر داخل التطبيق
  (`lib/core/app_info.dart:16-20`) لا يطابق كود النسخة المقسومة
  المثبّتة. والقيمة الافتراضية `1.2.0` مكررة يدويًا في
  `app_info.dart:12` بجانب مصدر الحقيقة `pubspec.yaml:9`.

### P2-4: حزمة صلاحيات حساسة — عبء سياسات متجر وثقة مستخدم
الـManifest يعلن **23 صلاحية** (`AndroidManifest.xml:7-45`)، منها ما
يتطلب إقرارات/تبريرًا خاصًا عند أي نشر متجري (Play تحديدًا) ولو كان
مبررًا وظيفيًا هنا:
- `USE_EXACT_ALARM` + `SCHEDULE_EXACT_ALARM` معًا (`:13-14`): الأولى
  مقيدة بسياسة المتجر لتطبيقات المنبّه/التقويم أساسًا؛ الجمع بينهما
  زائد ما دام `setAlarmClock` هو المسار الأول أصلًا
  (`AdhanSystem.kt:449`، `AlarmSystem.kt:201`).
- `USE_FULL_SCREEN_INTENT` ‏(`:22`): على Android 14+ مقيد افتراضيًا
  لتطبيقات الاتصال/المنبّه؛ الكود يفحص `canUseFullScreenIntent`
  ‏(`AdhanSystem.kt:1611-1615`) ويسقط لإشعار عالٍ — سليم تقنيًا،
  إقرار متجري ما زال مطلوبًا.
- `PACKAGE_USAGE_STATS` ‏(`:28-30`، `tools:ignore="ProtectedPermissions"`):
  لا يُطلب داخل التطبيق ولا يُحفظ اسم حزمة، والقراءة لحظية ومشروطة
  (`AdhanSystem.kt:241-246,287-309,344-360` — لا قراءة أصلًا عند
  القفل/الإطفاء/داخل الثعلب). هذا أنظف تنفيذ ممكن، لكن مجرد الإعلان
  يرفع حساسية مراجعة الخصوصية.
- `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` ‏(`:18`)،
  `ACCESS_FINE_LOCATION`+`ACCESS_COARSE_LOCATION` ‏(`:9-10`)،
  `RECORD_AUDIO`+`FOREGROUND_SERVICE_MICROPHONE` ‏(`:35,45`)،
  `READ_MEDIA_AUDIO/IMAGES/VIDEO` ‏(`:36-38`) مع
  `READ_EXTERNAL_STORAGE` ‏(maxSdk 32) و`WRITE_EXTERNAL_STORAGE`
  ‏(maxSdk 29) ‏(`:39-40`) — الأخيرة مقيدة زمنيًا صح.
- **MANUAL:** الـManifest المدمج فعليًا بعد إضافات Flutter
  (photo_manager/geolocator/local_auth…) لا يوجد محليًا؛ صلاحيات
  إضافية من الإضافات لا تُرى إلا من APK مبني.

### P2-5: CI يرفع تقرير تغطية قديمًا كأنه حالي
- `.github/workflows/ci.yml:45` يشغّل `flutter test --concurrency=1`
  **بلا** `--coverage`، ثم `:47-55` يرفع `coverage/lcov.info`
  بـ`if: always()`. الملف متتبَّع في git (487KB، آخر لمس `ec282b4`
  بتاريخ 2026-12-22) فيوجد في كل checkout ويُرفع كما هو — دليل
  تغطية مضلّل لأي قارئ للتشغيل. `docs/WORKFLOW.md` §7 يدّعي
  `flutter test --coverage` أصلًا (انحراف وثائق، انظر P3-2).

### P2-6: لا قفل تزامن لمسار الإصدار
- `ci.yml:17-19` عنده `concurrency` مع إلغاء، أما
  `release-signed-apk.yml` فبلا أي `concurrency`: تشغيلان يدويان
  متزامنان لنفس الإصدار يتسابقان على حذف/إنشاء draft بنفس الوسم
  `v1.2.0` ‏(`:230-253`). الحماية الموجودة تمنع مسّ المنشور فقط،
  لا سباق مسودتين.

### P2-7: `MediaSession` مربوطة بالنشاط لا بخدمة
- الجلسة تُبنى في `MainActivity.initMediaSession:814-846` وتُحرَّر في
  `onDestroy:1598`، وأزرارها تصل Dart عبر `studioChannel`، بينما
  إبقاء العملية حيّة مهمة `AudioForegroundService`. إغلاق النشاط
  (سحب من الأخيرة/تدمير محرك Flutter) يقتل الجلسة والمستقبِل الديناميكي
  (`MainActivity:245-247`، `RECEIVER_NOT_EXPORTED` صح) ولو بقي إشعار/
  خدمة — تحكّم شاشة القفل/السماعة يموت مع النشاط لا مع التشغيل.
  التنفيذ نفسه كامل: metadata + playback state بأفعال
  play/pause/next/prev/seek/±10/stop ‏(`:950-1035`) و`MediaStyle`
  مربوط بالجلسة. **MANUAL:** سلوك السحب/القفل/البلوتوث على جهاز.

### P2-8: تثبيت `compileSdk=35` للمكتبات مقابل SDK عائم للتطبيق
- `android/build.gradle.kts:36` يفرض `compileSdk = 35` على كل إضافة،
  بينما التطبيق `compileSdk = flutter.compileSdkVersion`
  ‏(`android/app/build.gradle.kts:45`) وكذلك `minSdk/targetSdk/ndkVersion`
  ‏(`:46,57-58`) — أرقامها الفعلية غير مكتوبة في المستودع وتتغير
  صامتًا بتغيير تثبيت Flutter ‏(`3.50.2` في الـworkflows). رفع Flutter
  قد يرفع targetSdk (سلوك نظام جديد) أو يفصل compileSdk التطبيق عن
  إضافاته دون أي سطر مراجعة في هذا المستودع.

---

## P3 — نظافة/انحراف/دين تقني

- **P3-1 ملفات مولّدة متتبَّعة رغم `.gitignore`:**
  `coverage/lcov.info` ‏(487KB) و
  `android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java`
  (آخر لمس 2026-12-20) متتبَّعان بينما `.gitignore` يستثني
  `android/app/src/main/java/` — الاستثناء لا يسري على المتتبَّع،
  فالنسخة المحفوظة قد تنحرف عن الإضافات الفعلية وتضلّل القارئ
  (البناء يعيد توليدها). لا ملفات `.orig/.bak/.tmp/DS_Store` متتبَّعة.
- **P3-2 وثائق سير عمل منجرفة:** `docs/WORKFLOW.md` §6-7 يقول إن
  الفحص المطلوب `analyze-test` فقط، و`format-check` «استشاري»،
  و`flutter test --coverage` — بينما `ci.yml` يجعل format بوابة
  إجبارية (`:58-72`)، ولا coverage، وفيه وظيفتا `repo-guard`
  و`android-build` (debug + release arm64/R8) غير مذكورتين كشرط.
  أيّ الوظائف required فعليًا في حماية الفرع: **MANUAL** (إعدادات
  GitHub لا تُقرأ محليًا).
- **P3-3 تضخّم مستقبلات widgets:** ‏25 مستقبِل widget في الـManifest
  كلها `exported=true` (لازم للنظام)؛ 3 فقط `home_screen` في المنتقي
  (صلاة/صوتيات/اختصارات — `res/xml/widget_*_info.xml`) والباقي
  tombstones بفئة `keyguard` ترسم أقرب بديل
  (`ThalabWidgetTombstones.kt`، 196 سطرًا) وبنفس label الاختصارات
  غالبًا. منطقي للترحيل، لكنه سطح صيانة دائم وافتراض أن `keyguard`
  يخفيها من كل منتقٍ يحتاج تأكيد لانشرات (**MANUAL**). تعليق
  الـManifest نفسه متردد بين «الأربع» وثلاث في المنتقي.
- **P3-4 سجلات إنتاج بلا تجريد:** عشرات `Log.i/w/e` في Kotlin
  (منها مسار ملف صوت كامل `AdhanSystem.kt:1282` وأسماء مؤذنين/حالات
  رنين) و`proguard-rules.pro` بلا `assumenosideeffects` للـLog —
  تبقى في release وتُقرأ بـlogcat. لا أسرار فيها، لكنها ضجيج/بصمة
  سلوك. نمط «swallowed failure» واسع: فشل يُبتلع ويُسجَّل فقط في
  مواضع كثيرة — يصعّب التشخيص الميداني.
- **P3-5 بقايا إصدار قديمة:** `release-notes/publish-split.flag` و
  `publish-universal.flag` (بصمات/أحجام 1.1.x) لا مستهلِك لهما في
  أي workflow/كود محلي — ملفات ميتة قد تُقرأ كإشارة نشر.
  `release-notes/` عمومًا تقارير 1.1.0/1.1.1 فقط.
- **P3-6 حجم المستودع:** ‏902 ملفًا متتبَّعًا، حزمة git ‏76MiB،
  `res/raw` ‏19MB، أكبر ملف `assets/tafsir/ar-tafsir-muyassar.json`
  ‏(2.37MB) ثم MP3s حتى 2.1MB — كلها تحت حارس الـ10MB
  (`ci.yml` repo-guard، للملفات الجديدة في PR فقط). لا Git LFS؛
  النمو التاريخي للأصوات يبقى في كل clone.
- **P3-7 غياب بوابات معتادة:** لا Android Lint، لا فحص ثغرات
  اعتماديات (Dependabot/CodeQL/dependency-review)، لا
  `gradle/verification-metadata` ولا dependency locking لـGradle،
  لا `.gitattributes`/`.editorconfig`. الاعتماديات المباشرة مثبّتة
  إصداراتها في `build.gradle.kts:95-102` (biometric 1.1.0،
  media3 1.5.1، desugar 2.1.4) و`pubspec.lock` موجود ومقفول —
  الأساس موجود، المراقبة غائبة.
- **P3-8 لا اختبارات Kotlin/Android:** لا `androidTest` ولا unit
  tests أصلية؛ منطق الجدولة/الخدمات/الwidgets (نحو 9,400 سطر Kotlin
  في 20 ملفًا، أكبرها `AdhanSystem.kt` ‏1665 و`MainActivity.kt`
  ‏1601 و`VaultKeystoreChannel.kt` ‏1207) تغطيه اختبارات Dart
  تعاقدية نصية (166 ملف اختبار) لا تنفيذ أندرويدي. أي انكسار
  سلوكي في الخدمات لا يلتقطه CI.

## P4 — ملاحظات صغيرة

- `gradle-wrapper.properties`: توزيعة `gradle-9.5.0-all` (الأكبر)
  بدل `-bin`؛ بلا `distributionSha256Sum`.
- `android/gradle.properties`: `org.gradle.jvmargs=-Xmx2048m` متواضع
  لبناء R8+media3؛ قد يبطئ CI لا يكسره. `android.newDsl=false` و
  `builtInKotlin=false` أعلام قالب Flutter باقية.
- إصدارات الأدوات مثبّتة صراحة: AGP `9.3.1` وKotlin `2.4.20`
  ‏(`android/settings.gradle.kts`)، Java 17 في كل مكان
  (compileOptions + jvmTarget + فرضه على الإضافات)، Flutter
  `3.50.2` في كل وظائف الـworkflowين، و`pubspec.yaml` يعلن
  Dart `>=3.14.0` مطابقًا لأرضية `pubspec.lock` ‏(flutter `>=3.47.0`).
  لا تعارض ظاهر بينها محليًا؛ توافقها الفعلي يثبته بناء CI لا هذا
  التدقيق.
- `MainActivity` ‏`launchMode=singleTop` + `taskAffinity=""`
  ‏(قالب Flutter) مع `configChanges` واسعة — مقصود لفلاتر، ويعني أن
  تغيّر اللغة/الخط لا يعيد إنشاء النشاط (مسؤولية Dart).
- لا `uses-feature` في الـManifest (كاميرا/بصمة/موقع): التطبيق
  يُعرض لأجهزة بلا بصمة/موقع GPS — غالبًا مقصود لاتساع الوصول.
- `values/strings.xml` الافتراضية إنجليزية (`app_name=Althalab`)
  والعربية في `values-ar` — مطابق لقرار الاسم بحسب لغة الجهاز.

---

## ما ثبت سليمًا (PASS بأدلة)

### Manifest والمكوّنات
- `allowBackup=false` + `fullBackupContent=false` +
  `dataExtractionRules` تستثني كل المجالات من النسخ السحابي والنقل
  بين جهازين (`res/xml/data_extraction_rules.xml`) — الخزنة لا
  تسافر بنسخ النظام.
- كل مكوّنات الثعلب الـ34 في الـManifest لها كلاسات Kotlin موجودة
  فعلًا (فحص آلي اسمًا باسم)؛ 3 خدمات (`AdhanService`،
  `AlarmService` بنوع `mediaPlayback`، `AudioForegroundService`
  بنوع `mediaPlayback|microphone`) وكلها `exported=false`؛ مستقبلات
  الأذان/المنبّه/الأفعال/التحديث `exported=false`؛ مستقبلا إقلاع
  الأذان والمنبّه يلتقطان `BOOT_COMPLETED/MY_PACKAGE_REPLACED/
  TIME_SET/TIMEZONE_CHANGED` ويعيدان التسليح من قائمة محفوظة
  بـ`commit()` لا `apply()` (`AdhanSystem.kt:404-407`،
  `AlarmSystem.kt:157-160`).
- لا `FileProvider` معلن في Manifest التطبيق (المشاركة عبر إضافة
  share_plus)، لا WebView/JS bridge في Kotlin، لا `http://` غير
  نطاقات XML، لا تشفير ضعيف (MD5/DES/ECB) في Kotlin.

### الجدولة والأذان والمنبّه
- المسار الأول `setAlarmClock` (دقيق، يتجاوز Doze، بلا إذن خاص) ثم
  تدرّج `setExactAndAllowWhileIdle` ثم `setAndAllowWhileIdle`، كل
  منبّه مستقل ففشل واحد لا يسقط الباقي (`AdhanSystem.kt:445-463`،
  `AlarmSystem.kt:185-215`؛ تذكير النوم مستثنى من `setAlarmClock`
  قصدًا حتى لا يخطف خانة «المنبّه القادم»).
- كل `PendingIntent` في Kotlin بـ`FLAG_IMMUTABLE` (فحص شامل: لا
  `FLAG_MUTABLE` واحد)، وحمولات الفتح قائمة مغلقة تُتحقق في
  `MainActivity.captureOpenPayload:1493-1527` قبل أي فعل.
- حرّاس تقادم: أذان متأخر >10 دقائق يُتجاهل ويُعاد تسليح الباقي
  (`AdhanReceiver:529-545`)، منبّه متأخر >15 دقيقة يُسجَّل فائتًا
  (`AlarmReceiver:401-414`)، سلسلة إعادة تسليح عند كل إطلاق فلا
  تعتمد الصلاة التالية على فتح التطبيق، وكتم مرة واحدة من الـwidget
  محترم.
- شاشة الأذان فوق القفل مشروطة بقرار ظهور محسوب مرة واحدة
  (قفل/إطفاء/لانشر فقط، لا داخل تطبيق آخر) وتُطفأ عند الإغلاق
  (`setAdhanLockScreen:1532-1562` + قناة `clearAdhanLock`)، وبديل
  إشعار كامل الشاشة عند منع الخدمة (`postFallback:627-664`).
- المنبّه: سقف رنين 10 دقائق، غفوة/تأكيد استيقاظ بمعرّفات عابرة
  في نطاق لا يصطدم بمواعيد Dart (`transientId:842-850`)، حالة رنين
  محفوظة للاستئناف بعد قتل العملية أو تسجيل الفوات
  (`AlarmService:585-632,1030-1037`)، WakeLock بمهلة ومحرَّر،
  تركيز صوت يُطلب ويُترك.

### Gradle والتوقيع والإصدار
- غياب `key.properties` يفشل مهام release بصوت عالٍ ولا يوقّع
  debug صامتًا؛ الاستثناء علم صريح واحد لفحص R8 في CI وناتجه لا
  يُرفع (`android/app/build.gradle.kts:9-41`، `ci.yml` خطوة R8).
- R8 + تقليص موارد مفعّلان في release مع قواعد keep للإضافات
  الانعكاسية وقنوات الثعلب (`proguard-rules.pro`) — واسعة لكنها
  آمنة الاتجاه.
- مصدر إصدار واحد فعليًا: `pubspec.yaml:9` ‏`1.2.0+21600`،
  والـworkflow يقرأه ولا يكتبه، و`CHANGELOG.md` يفتتح بقسم
  «1.2.0 — قادم (لم يُنشر بعد)» بأكواد مقسومة 22600/23600/25600
  فوق تجارب 1.2.1 حتى 21500 — حساب التحديث متماسك وموثّق في
  `pubspec.yaml:5-8` و`README.md:74` و`docs/RELEASE.md`.
- الـrelease workflow يدوي فقط (`workflow_dispatch`)، صلاحياته
  `contents: read` والكتابة لوظيفة الـdraft وحدها بلا أسرار توقيع
  (`:205-209`)، يرفض مسّ release منشور بنفس الوسم، ويتحقق أن
  الناتج draft بـ4 assets على الأقل قبل النجاح. لا نشر تلقائي
  في أي مسار.

### CI
- 4 وظائف: analyze+test، format إجباري، repo-guard (يمنع
  `*.jks/*.keystore/key.properties/patch-*.zip` متتبَّعة وملفات
  جديدة >10MB في PR)، وبناء Android debug + release arm64
  (بوابة Kotlin/R8). صلاحيات `contents: read`، مهلات زمنية لكل
  وظيفة، وكل الـactions مثبّتة ببصمة SHA كاملة مع تعليق الإصدار
  (checkout/flutter-action/setup-java/upload/download-artifact).
- `paths-ignore` للوثائق على دفع main فقط، والـPR بلا تجاهل.

### الأسرار ونظافة المستودع
- لا ملفات توقيع/مفاتيح/بيانات اعتماد متتبَّعة
  (`*.jks/*.keystore/*.p12/*.pem/*.key/key.properties/.env/*.apk/*.aab`
  — صفر)، ولا في التاريخ المحلي المتاح (200 كوميت، clone ضحل —
  انظر MANUAL). أنماط أسرار معروفة (GitHub PAT/AWS/Google API/
  OpenAI/Slack/PEM private key) — صفر نتائج في الشجرة.
- أسرار الـworkflow تُقرأ من `secrets.*` فقط (أسماء:
  `KEYSTORE_BASE64/KEYSTORE_PASSWORD/KEY_ALIAS/KEY_PASSWORD` في
  وظيفة البناء، و`GITHUB_TOKEN` في الـdraft)؛ `key.properties`
  والـkeystore يُكتبان على الـrunner المؤقت ولا يُرفعان artifacts.
  بصمة الشهادة المثبّتة في `verify_apk.sh:79` معلومة عامة لا سر.
- `.gitignore` يغطي التوقيع والباتشات ومخرجات البناء؛ شجرة العمل
  نظيفة عند بدء التدقيق.

---

## MANUAL — لا يُحسم من الملفات المحلية

1. **PR #150:** لا أثر له محليًا — لا فرع ولا وسم ولا ذكر في
   الوثائق، والمستودع المحلي ضحل (`.git/shallow`، 200 كوميت،
   مرجع وحيد `main`). حالته (مفتوح/مجمّد/محتواه) تُقرأ من GitHub
   حيًّا فقط؛ لم يُمسّ شيء بخصوصه هنا.
2. **إعدادات GitHub:** حماية `main`، الوظائف المطلوبة فعليًا،
   وجود أسرار التوقيع الأربعة وصلاحيتها، وبيئة/موافقات
   `workflow_dispatch` — كلها خارج الملفات.
3. **أرقام SDK الفعلية** من Flutter 3.50.2 (min/target/compile/NDK)
   والـManifest المدمج بصلاحيات الإضافات — من APK مبني أو بناء.
4. **سلوك جهاز:** أذان كل صلاة والتطبيق مغلق/بعد إعادة تشغيل،
   `USE_FULL_SCREEN_INTENT` على Android 14+، FGS ميكروفون/وسائط
   على Android 14/15، إيقاف/غفوة المنبّه من الإشعار والهاتف
   مقفل، widgets في منتقي لانشرات مختلفة (إخفاء tombstones)،
   MediaSession مع سماعة/بلوتوث/شاشة قفل وسحب التطبيق من
   الأخيرة، وقيود بطارية OEM. لا شيء منها يثبته قراءة كود.
5. **تاريخ ما قبل الـclone الضحل:** فحص الأسرار/التوقيع في
   التاريخ الكامل يحتاج clone كاملًا أو فحص GitHub.

## الحكم

**FAIL لمسار الإصدار كما هو** بسبب P1-1 وحده (إصلاحه سطر رقم
واختبار ووثيقة، أو تضمين صوتين). عدا ذلك: بنية Android/CI
متماسكة، التوقيع والأسرار نظيفة محليًا، والمخاطر الباقية
P2 تشغيلية/سياساتية تُحسم قبل أي نشر متجري، وحقوق التسجيلات
P0-1 تبقى البند القانوني المفتوح المعروف.
