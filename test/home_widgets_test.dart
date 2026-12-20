import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/home_widgets/widget_data.dart';

/// ويدجت الشاشة الرئيسية الست فقط كما في التصميم المعتمد:
/// الصلاة المجمعة، عدّاد رمضان، الصوتيات، رفيقي اليوم، اختصارات
/// (المصحف/الأذكار/القبلة/QR). شكل ديناميكي فاتح/ليلي هادئ، حجم
/// افتراضي واسع ٤×٢ ومربع عند تصغيرها، بأسطح وأزرار وخلايا بوزن
/// تتمدد مع ارتفاع اللانشر فلا فراغ ميت في الوسط، ومعاينة منتقٍ
/// بمحتوى ظاهر بنفس البنية (تخطيط نص عينة + صورة جاهزة)، بلا قص. المحذوفة نهائيًا بلا
/// بقايا إلا tombstones ترسم أقرب باقية لنسخ قديمة على اللانشر.
void main() {
  group('منطق الويدجت النقي', () {
    test('آية اليوم ثابتة لليوم وتدور بين الأيام بمرجع موثّق', () {
      final a = widgetVerseRefFor(DateTime(2026, 12, 17));
      final b = widgetVerseRefFor(DateTime(2026, 12, 17, 23, 59));
      expect(a, b);
      expect(widgetVerseRefs, contains(a));
      final seen = {
        for (var i = 0; i < widgetVerseRefs.length; i++)
          widgetVerseRefFor(DateTime(2026, 1, 1 + i)),
      };
      expect(seen.length, widgetVerseRefs.length);
      for (final (surah, verse) in widgetVerseRefs) {
        expect(surah, inInclusiveRange(1, 114));
        expect(verse, greaterThan(0));
      }
    });

    test('اختصارا ويدجت الصلاة افتراضي وتطبيع بلا تكرار', () {
      expect(normalizePrayerWidgetShortcuts(null, null),
          ('mushaf', 'tasbih'));
      expect(normalizePrayerWidgetShortcuts('qibla', 'qr'),
          ('qibla', 'qr'));
      expect(normalizePrayerWidgetShortcuts('tasbih', 'tasbih'),
          ('tasbih', 'mushaf'));
      expect(normalizePrayerWidgetShortcuts('bogus', 'bogus'),
          ('mushaf', 'tasbih'));
      expect(prayerWidgetShortcutOptions.length, 6);
      expect(normalizePrayerWidgetStyle(null), 'balanced');
      expect(normalizePrayerWidgetStyle('hero'), 'hero');
      expect(normalizePrayerWidgetStyle('times'), 'times');
      expect(normalizePrayerWidgetStyle('bogus'), 'balanced');
      expect(prayerWidgetStyleOptions.length, 3);
    });

    test('ذكر الوقت بنفس حدود بانر الأذكار', () {
      expect(widgetAdhkarKeyForHour(5), 'istiqaz');
      expect(widgetAdhkarKeyForHour(9), 'sabah');
      expect(widgetAdhkarKeyForHour(16), 'masaa');
      expect(widgetAdhkarKeyForHour(22), 'nawm');
      expect(widgetAdhkarKeyForHour(2), 'nawm');
    });

    test('أقرب مناسبة هجرية وأيامها', () {
      final event = widgetNextHijriEvent(DateTime(2026, 12, 17), 0);
      expect(event.id, 'isra');
      expect(event.daysUntil, inInclusiveRange(10, 30));
    });

    test('حالة رمضان قبل الشهر وداخله', () {
      final before = widgetRamadanState(DateTime(2026, 12, 17), 0);
      expect(before.inRamadan, isFalse);
      expect(before.daysUntil, greaterThan(30));
      final inside = widgetRamadanState(DateTime(2026, 2, 25), 0);
      expect(inside.inRamadan, isTrue);
      expect(inside.hijriDay, inInclusiveRange(1, 30));
    });

    test('خطوة رفيقي الجاية أول غير منجزة', () {
      expect(widgetRafiqiNextStep([true, false, false]), 1);
      expect(widgetRafiqiNextStep([true, true]), -1);
      expect(widgetRafiqiNextStep([false]), 0);
    });

    test('حمولات الويدجت قائمة مغلقة بلا وجهات محذوفة', () {
      for (final payload in [
        'prayer',
        'mushaf',
        'wird',
        'tasbih',
        'qibla',
        'calendar',
        'ramadan',
        'gallery',
        'music',
        'music:play',
        'qr',
        'rafiqi',
        'sadaqah',
        'adhkar:masaa',
        'verse:94:6',
      ]) {
        expect(isWidgetPayload(payload), isTrue, reason: payload);
      }
      // وجهات الويدجت المحذوفة لا تفتح شيئًا بعد اليوم.
      for (final payload in [
        'gallery:memories',
        'pomodoro',
        'pomodoro:start',
        'pocket',
        'students',
        'backup',
        'adhkar:unknown',
        'verse:999:1',
        'verse:2:999',
        'vault:open',
        'https://example.com',
        '',
      ]) {
        expect(isWidgetPayload(payload), isFalse, reason: payload);
      }
      expect(widgetPayloadTab('gallery'), 1);
      expect(widgetPayloadTab('music'), 2);
      expect(widgetPayloadTab('sadaqah'), 3);
      expect(widgetPayloadTab('qr'), 3);
      expect(widgetPayloadTab('prayer'), 0);
    });
  });

  group('عقد الويدجت الأصلي', () {
    String read(String path) => File(path).readAsStringSync();
    const kt = 'android/app/src/main/kotlin/com/au7md/thalab_app';
    const visible = [
      'ThalabPrayerNightWidgetReceiver',
      'ThalabRamadanWidgetReceiver',
      'ThalabMusicWidgetReceiver',
      'ThalabRafiqiWidgetReceiver',
      'ThalabShortcutsWidgetReceiver',
      'ThalabTasbihRingWidgetReceiver',
    ];
    const tombstones = [
      'ThalabPrayerWidgetReceiver',
      'ThalabDhikrTasbihWidgetReceiver',
      'ThalabQiblaHijriWidgetReceiver',
      'ThalabSadaqahWidgetReceiver',
      'ThalabSectionShortcutsWidgetReceiver',
      'ThalabPrayerDayWidgetReceiver',
      'ThalabAdhkarWidgetReceiver',
      'ThalabWirdWidgetReceiver',
      'ThalabTasbihWidgetReceiver',
      'ThalabDhikrNightWidgetReceiver',
      'ThalabQiblaWidgetReceiver',
      'ThalabHijriWidgetReceiver',
      'ThalabRamadanNightWidgetReceiver',
      'ThalabVerseWidgetReceiver',
      'ThalabMemoryWidgetReceiver',
      'ThalabFocusWidgetReceiver',
      'ThalabPocketWidgetReceiver',
      'ThalabStudentsWidgetReceiver',
      'ThalabBackupWidgetReceiver',
    ];

    test('ست ويدجت فقط في المنتقي بافتراضي ٤×٢ ومعاينة ظاهرة', () {
      final manifest = read('android/app/src/main/AndroidManifest.xml');
      final receivers = RegExp(
        r'android:name="com\.au7md\.thalab_app\.(Thalab\w+WidgetReceiver)"',
      ).allMatches(manifest).map((m) => m.group(1)).toSet();
      // الست المعتمدة، زائد tombstones بأسماء المزوّدات المحذوفة
      // حرفيًا حتى لا تنكسر نسخة قديمة على الشاشة بخطأ تحميل
      // النظام؛ معلوماتها keyguard فلا تظهر في المنتقي.
      expect(receivers, {...visible, ...tombstones});
      final tombstoneCode = read('$kt/ThalabWidgetTombstones.kt');
      for (final cls in tombstones) {
        expect(tombstoneCode, contains('class $cls'), reason: cls);
      }
      // كل tombstone ترسم واحدة من الست الباقية فقط.
      for (final m in RegExp(r'(\w+WidgetReceiver)\(\)\.build')
          .allMatches(tombstoneCode)) {
        expect(visible, contains(m.group(1)), reason: m.group(1));
      }
      final updater = read('$kt/ThalabWidgetUpdater.kt');
      expect(updater, contains('fun safeBuild'));
      expect(updater, contains('R.layout.widget_fallback'));
      for (final cls in [...visible, ...tombstones]) {
        expect(updater, contains('$cls::class.java'), reason: cls);
      }
      final infos = Directory('android/app/src/main/res/xml')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('widget_') && f.path.contains('_info'))
          .toList();
      // ست معلومات للمنتقي + أربع انتقالية keyguard مشتركة.
      expect(infos.length, 10);
      for (final f in infos.where((f) => f.path.contains('legacy'))) {
        expect(
            f.readAsStringSync(), contains('android:widgetCategory="keyguard"'),
            reason: f.path);
      }
      // التخطيط الأولي هو الواسع نفسه (الافتراضي ٤×٢)، والصلاة
      // بنسختها الواسعة القصيرة لأن ارتفاع ٤×٢ هو الأقصر.
      const initial = {
        'prayer': 'widget_prayer_wide_short',
        'ramadan': 'widget_ramadan_wide',
        'music': 'widget_music_wide',
        'rafiqi': 'widget_rafiqi_wide',
        'shortcuts': 'widget_shortcuts_wide',
        'tasbih': 'widget_tasbih_wide',
      };
      for (final name in [
        'prayer',
        'ramadan',
        'music',
        'rafiqi',
        'shortcuts',
        'tasbih'
      ]) {
        final xml = read('android/app/src/main/res/xml/widget_${name}_info.xml');
        expect(xml, contains('android:widgetCategory="home_screen"'),
            reason: name);
        // افتراضي ٤×٢ لا ٢×٢: خلايا مستهدفة ومقاس افتراضي بصيغة
        // النظام (٧٠×الخلايا−٣٠ = ٢٥٠×١١٠)، وأدنى تصغير عرضًا
        // ١٥٠ حتى يبقى المربع بلا قص. minHeight هو الافتراضي
        // لا أدنى التصغير، فلا ينزل لـ٤٠ وإلا وُلدت الويدجت
        // شريطًا على اللانشرات القديمة رغم targetCellHeight=2.
        expect(xml, contains('android:targetCellWidth="4"'), reason: name);
        expect(xml, contains('android:targetCellHeight="2"'), reason: name);
        expect(xml, contains('android:minWidth="250dp"'), reason: name);
        expect(xml, contains('android:minHeight="110dp"'), reason: name);
        expect(xml, contains('android:minResizeWidth="150dp"'), reason: name);
        // الصلاة وحدها أدنى تصغيرها ١١٠ ارتفاعًا (درجتها القصيرة
        // مصممة له ولا شريط لها)، والباقية ٤٠ لأن لها تخطيط
        // شريط ٤×١ يختاره الكود دون ١١٠ ارتفاعًا.
        expect(
            xml,
            contains(name == 'prayer'
                ? 'android:minResizeHeight="110dp"'
                : 'android:minResizeHeight="40dp"'),
            reason: name);
        expect(xml, contains('android:resizeMode="horizontal|vertical"'),
            reason: name);
        expect(xml,
            contains('android:initialLayout="@layout/${initial[name]}"'),
            reason: name);
        // معاينة المنتقي مزدوجة: تخطيط نص عينة للانشرات الحديثة،
        // وصورة جاهزة لمن يتجاهله، فلا أيقونة ثعلب على أبيض.
        expect(xml,
            contains('android:previewLayout="@layout/widget_${name}_preview"'),
            reason: name);
        expect(xml,
            contains('android:previewImage="@drawable/widget_${name}_preview"'),
            reason: name);
        expect(
            File('android/app/src/main/res/drawable-nodpi/'
                    'widget_${name}_preview.png')
                .existsSync(),
            isTrue,
            reason: name);
        expect(xml, contains('android:description="@string/widget_${name}_desc"'),
            reason: name);
      }
    });

    test('أسماء الويدجت الست عربية وإنجليزية كاملة', () {
      final ar = read('android/app/src/main/res/values-ar/strings.xml');
      final en = read('android/app/src/main/res/values-en/strings.xml');
      final arDesc =
          read('android/app/src/main/res/values-ar/widget_strings.xml');
      final enDesc =
          read('android/app/src/main/res/values-en/widget_strings.xml');
      for (final name in [
        'prayer',
        'ramadan',
        'music',
        'rafiqi',
        'shortcuts',
        'tasbih'
      ]) {
        expect(ar, contains('widget_${name}_label'), reason: name);
        expect(en, contains('widget_${name}_label'), reason: name);
        expect(arDesc, contains('widget_${name}_desc'), reason: name);
        expect(enDesc, contains('widget_${name}_desc'), reason: name);
      }
      expect(ar, contains('الصلاة المجمعة'));
      expect(ar, contains('عدّاد رمضان'));
      expect(ar, contains('الصوتيات'));
      expect(ar, contains('رفيقي اليوم'));
      expect(ar, contains('اختصارات الثعلب'));
      expect(ar, contains('السبحة'));
      // لا أسماء ولا أوصاف للويدجت المحذوفة.
      for (final gone in [
        'prayer_night',
        'dhikr_tasbih',
        'qibla_hijri',
        'sadaqah',
        'section_shortcuts',
        'memory',
        'focus',
        'pocket',
        'students',
        'backup',
        'remaining',
      ]) {
        expect(ar, isNot(contains('widget_${gone}_label')), reason: gone);
        expect(arDesc, isNot(contains('widget_${gone}_desc')), reason: gone);
      }
    });

    test('الست بمربعة وواسعة بلا قص ولا نقاط حذف ولا View', () {
      final layouts = Directory('android/app/src/main/res/layout')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('widget_'))
          .toList();
      expect(
        layouts.map((f) => f.uri.pathSegments.last).toSet(),
        {
          'widget_fallback.xml',
          'widget_prayer_square.xml',
          'widget_prayer_square_tall.xml',
          'widget_prayer_wide.xml',
          'widget_prayer_wide_short.xml',
          'widget_prayer_wide_tall.xml',
          'widget_prayer_wide_xl.xml',
          'widget_ramadan_square.xml',
          'widget_ramadan_wide.xml',
          'widget_ramadan_strip.xml',
          'widget_music_square.xml',
          'widget_music_wide.xml',
          'widget_music_strip.xml',
          'widget_rafiqi_square.xml',
          'widget_rafiqi_wide.xml',
          'widget_rafiqi_strip.xml',
          'widget_shortcuts_square.xml',
          'widget_shortcuts_wide.xml',
          'widget_shortcuts_strip.xml',
          'widget_prayer_preview.xml',
          'widget_ramadan_preview.xml',
          'widget_music_preview.xml',
          'widget_rafiqi_preview.xml',
          'widget_shortcuts_preview.xml',
          'widget_tasbih_square.xml',
          'widget_tasbih_wide.xml',
          'widget_tasbih_strip.xml',
          'widget_tasbih_preview.xml',
        },
      );
      for (final f in layouts) {
        final xml = f.readAsStringSync();
        // بلا قص نص ولا نقاط حذف، وبلا <View> غير المدعومة في
        // RemoteViews (كانت سبب خطأ تحميل الويدجت).
        expect(xml, isNot(contains('ellipsize')), reason: f.path);
        expect(xml, isNot(contains('<View')), reason: f.path);
        expect(xml, isNot(contains('…')), reason: f.path);
        // لا فواصل فارغة تدفع المحتوى للأطراف وتترك فراغًا ميتًا
        // في الوسط عند ارتفاع اللانشر الفعلي؛ التمدد للأسطح نفسها.
        expect(xml, isNot(contains('FrameLayout')), reason: f.path);
      }
      // الكود يختار المربعة أوليًا والواسعة عند التمديد أفقيًا.
      final widgets = read('$kt/ThalabWidgets.kt');
      final prayer = read('$kt/ThalabPrayerCombinedWidget.kt');
      for (final layout in [
        'widget_ramadan_square',
        'widget_ramadan_wide',
        'widget_ramadan_strip',
        'widget_music_square',
        'widget_music_wide',
        'widget_music_strip',
        'widget_rafiqi_square',
        'widget_rafiqi_wide',
        'widget_rafiqi_strip',
        'widget_shortcuts_square',
        'widget_shortcuts_wide',
        'widget_shortcuts_strip',
        'widget_tasbih_square',
        'widget_tasbih_wide',
        'widget_tasbih_strip',
      ]) {
        expect(widgets, contains('R.layout.$layout'), reason: layout);
      }
      for (final layout in [
        'widget_prayer_square',
        'widget_prayer_square_tall',
        'widget_prayer_wide',
        'widget_prayer_wide_short',
        'widget_prayer_wide_tall',
        'widget_prayer_wide_xl',
      ]) {
        expect(prayer, contains('R.layout.$layout'), reason: layout);
      }
      expect(widgets, contains('OPTION_APPWIDGET_MIN_WIDTH'));
      expect(widgets, contains('OPTION_APPWIDGET_MIN_HEIGHT'));
      // «زجاج ليلي»: سطح ملوّن لكل ويدجت وخلايا زجاجية.
      for (final name in [
        'prayer', 'ramadan', 'music', 'rafiqi', 'shortcuts', 'tasbih'
      ]) {
        expect(
          File('android/app/src/main/res/drawable/widget_glass_$name.xml')
              .existsSync(),
          isTrue,
          reason: name,
        );
      }
      final theme = read('$kt/ThalabWidgetTheme.kt');
      expect(theme, contains('widget_glass_pill'));
      expect(theme, contains('0xFFF4F7FC'));
      expect(prayer, contains('OPTION_APPWIDGET_MIN_WIDTH'));
    });

    test('معاينة المنتقي نص عينة وألوان صريحة وميزانيات بلا قص', () {
      // كل معاينة تحمل نص عينة عربيًا ظاهرًا وألوانًا صريحة
      // وخلفيات معاينة، لا نصوصًا فارغة تُملأ برمجيًا ولا ألوان
      // موارد قد لا يقرأها اللانشر في المنتقي.
      const sample = {
        'prayer': 'خلال',
        'ramadan': 'يومًا على رمضان',
        'music': 'الصوتيات',
        'rafiqi': 'رفيقي اليوم',
        'shortcuts': 'المصحف',
        'tasbih': 'السبحة',
      };
      for (final name in sample.keys) {
        final xml =
            read('android/app/src/main/res/layout/widget_${name}_preview.xml');
        expect(xml, contains('android:text="'), reason: name);
        expect(xml, contains(sample[name]), reason: name);
        expect(xml, contains('android:textColor="#'), reason: name);
        expect(xml, contains('@drawable/widget_preview_card_bg'),
            reason: name);
        expect(xml, isNot(contains('@color/widget_')), reason: name);
        expect(xml, isNot(contains('ellipsize')), reason: name);
        expect(xml, isNot(contains('<View')), reason: name);
      }
      for (final bg in [
        'widget_preview_card_bg',
        'widget_preview_chip_bg',
        'widget_preview_cell_bg',
        'widget_preview_cell_on_bg',
        'widget_preview_action_bg',
      ]) {
        final xml = read('android/app/src/main/res/drawable/$bg.xml');
        expect(xml, contains('android:color="#'), reason: bg);
      }
      // ميزانيات الارتفاع الثابتة (سطر = ١٫٣×حجم الخط تقريبًا
      // وبلا حشو خط): الواسعة عند ٢٥٠×١١٠، وصلاة بثلاث درجات
      // ١١٠/١٤٠/١٦٥، والمربعة عند ١٥٠×١٥٠. فوق كل حد تتمدد
      // الأسطح والخلايا والأزرار بالوزن فلا فراغ ميت ولا قص.
      // الحشوات وأحجام الخطوط المثبتة هنا هي أرقام الميزانية.
      const budgets = {
        // تذكرة قصيرة ١١٠: ١٠ حشو + رأس ٢٢ + عنوان/عدّاد ٢٤
        // بوزن يتمدد + حبة أذكار، والكعب ثلاث صفوف خلايا بوزن.
        'widget_prayer_wide_short': ['android:padding="6dp"', '25sp'],
        // تذكرة واسعة ١٤٠: ١٤ حشو + رأس ٢٦ + عدّاد ٣٠ بوزن.
        'widget_prayer_wide': ['android:padding="8dp"', '33sp'],
        // تذكرة طويلة ١٦٥: ١٦ حشو + رأس ٣٠ + عدّاد ٣٧ بوزن.
        'widget_prayer_wide_tall': ['android:padding="10dp"', '46sp'],
        // تذكرة مربعة عمودية ١٥٠: جسم فوق وخط مقصوص وكعب
        // صفين بوزن تحت، عدّاد ٢٦ بجانب حبة الأذكار.
        'widget_prayer_square': ['android:padding="7dp"', '27sp'],
        // رمضان واسعة ١١٠: ١٨ حشو + ٢٤ رأس + ٦ هامش + سطح ٦٢
        'widget_ramadan_wide': ['android:padding="13dp"', '36sp'],
        // رمضان مربعة ١٥٠: ٢٦ حشو + ٢٤ رأس + ٧ هامش + سطح ٩٣
        'widget_ramadan_square': ['android:padding="13dp"', '38sp'],
        // صوتيات واسعة ١١٠: سطح مقطع وزرا تشغيل بوزن كامل
        'widget_music_wide': ['android:padding="13dp"', '15sp'],
        // صوتيات مربعة ١٥٠: ١٦ حشو + ٢٤ رأس + سطح ٦١ + أزرار ٤٢
        'widget_music_square': ['android:padding="7dp"', '14sp'],
        // رفيقي واسعة ١١٠: سطح خطوة وشارتان بوزن كامل
        'widget_rafiqi_wide': ['android:padding="13dp"', '14.5sp'],
        // رفيقي مربعة ١٥٠: ١٦ حشو + ١٨ رأس + سطح ٦٩ + شارتان ٤٠
        'widget_rafiqi_square': ['android:padding="7dp"', '13.5sp'],
        'widget_shortcuts_wide': ['android:padding="13dp"', '13sp'],
        // اختصارات مربعة ١٥٠: ١٨ حشو + ١٦ عنوان + بلاطات بوزن
        'widget_shortcuts_square': ['android:padding="9dp"', '12.5sp'],
      };
      for (final entry in budgets.entries) {
        final xml =
            read('android/app/src/main/res/layout/${entry.key}.xml');
        for (final needle in entry.value) {
          expect(xml, contains(needle), reason: '${entry.key} $needle');
        }
        // نصوص طويلة قابلة للتصغير التلقائي بدل القص أينما وُجدت.
        if (entry.key.contains('music') || entry.key.contains('rafiqi')) {
          expect(xml, contains('android:autoSizeTextType="uniform"'),
              reason: entry.key);
        }
      }
      // اختيار التخطيط بالمقاس: واسعة من ٢٥٠ عرضًا، والصلاة
      // قصيرة دون ١٤٠ ارتفاعًا (والمجهول ٠ منها)، وواسعة حتى
      // ١٦٤، وطويلة بعنوان فوق العدّاد من ١٦٥.
      final widgets = read('$kt/ThalabWidgets.kt');
      final prayer = read('$kt/ThalabPrayerCombinedWidget.kt');
      expect(widgets, contains('OPTION_APPWIDGET_MIN_WIDTH) >= 250'));
      // الصلاة بست درجات: متجاوبة دفعة واحدة على أندرويد ١٢+
      // فيبدّل النظام عند التحجيم/التدوير بلا إيقاظ التطبيق،
      // وبالمقاس الفعلي (عرض/ارتفاع حسب الاتجاه) على الأقدم.
      expect(prayer, contains('RemoteViews(variants)'));
      expect(prayer, contains('SizeF(bucket.minWidth, bucket.minHeight)'));
      expect(prayer, contains('OPTION_APPWIDGET_MAX_HEIGHT'));
      expect(prayer, contains('height < 135'));
      expect(prayer, contains('height < 195'));
      expect(prayer, contains('height < 285'));
      expect(prayer, contains('R.layout.widget_prayer_wide_tall'));
      expect(prayer, contains('R.layout.widget_prayer_wide_xl'));
      expect(prayer, contains('R.layout.widget_prayer_square_tall'));
    });

    test('ويدجت الصلاة المعاد بناؤها: تاريخان وبلاطتان وستة مواقيت وتحكم', () {
      final prayer = read('$kt/ThalabPrayerCombinedWidget.kt');
      expect(prayer, contains('class ThalabPrayerNightWidgetReceiver'));
      expect(prayer, contains('"widget_refresh"'));
      expect(prayer, contains('bindCountdown'));
      expect(prayer, contains('locationLabel'));
      expect(prayer, contains('hijriDays'));
      expect(prayer, contains('hijriLine'));
      expect(prayer, contains('gregorianLine'));
      expect(prayer, contains('progressPermille'));
      expect(prayer, contains('flutter.prayer_widget_style'));
      expect(prayer, contains('flutter.prayer_widget_show_shortcuts'));
      expect(prayer, contains('flutter.prayer_widget_show_dates'));
      expect(prayer, contains('flutter.prayer_widget_show_adhkar'));
      expect(prayer, contains('bindShortcuts'));
      expect(prayer, contains('flutter.prayer_widget_shortcut_1'));
      expect(prayer, contains('flutter.prayer_widget_shortcut_2'));
      expect(prayer, contains('أذكار المساء'));
      expect(prayer, contains('أذكار الصباح'));
      expect(prayer, isNot(contains('w_ticket')));
      expect(
        File('android/app/src/main/res/drawable-nodpi/widget_fox.png')
            .existsSync(),
        isTrue,
      );
      for (final name in [
        'widget_prayer_wide_short',
        'widget_prayer_wide',
        'widget_prayer_wide_tall',
        'widget_prayer_wide_xl',
        'widget_prayer_square',
        'widget_prayer_square_tall',
      ]) {
        final layout = read('android/app/src/main/res/layout/$name.xml');
        expect(layout, contains('<Chronometer'), reason: name);
        expect(layout, contains('w_fox'), reason: name);
        expect(layout, isNot(contains('w_refresh')), reason: name);
        expect(layout, contains('w_next_label'), reason: name);
        // تاريخان سطران منفصلان لا سطر مضغوط، وبلاطتا اختصار
        // بسطح كامل لا دائرتان صغيرتان، ولوحة هيرو وشريط تقدّم.
        expect(layout, contains('w_dates_hijri'), reason: name);
        expect(layout, contains('w_dates_gregorian'), reason: name);
        expect(layout, contains('w_footer_text'), reason: name);
        expect(layout, contains('w_hero'), reason: name);
        expect(layout, contains('w_progress'), reason: name);
        expect(layout, contains('w_shortcuts'), reason: name);
        expect(layout, contains('w_short1_icon'), reason: name);
        expect(layout, contains('w_short2_label'), reason: name);
        expect(layout, isNot(contains('w_short1_circle')), reason: name);
        expect(layout, isNot(contains('w_short1_edit')), reason: name);
        // الاتجاه من لغة الجهاز لا مفروض RTL في التخطيط الحقيقي.
        expect(layout, isNot(contains('android:layoutDirection="rtl"')),
            reason: name);
        expect(layout, isNot(contains('w_ticket')), reason: name);
        expect(layout, isNot(contains('w_hijri')), reason: name);
        final foxElement = layout.substring(
          layout.indexOf('w_fox'),
          layout.indexOf('/>', layout.indexOf('w_fox')),
        );
        expect(foxElement, isNot(contains('background')), reason: name);
        for (var i = 1; i <= 6; i++) {
          expect(layout, contains('w_c${i}_name'), reason: '$name cell $i');
          expect(layout, contains('w_c${i}_time'), reason: '$name cell $i');
        }
      }
      final theme = read('$kt/ThalabWidgetTheme.kt');
      expect(theme, contains('flutter.app_theme_mode'));
      expect(theme, contains('widget_card_bg_dark'));
      // لون القادمة الديناميكي في خليتها والعنوان وحبة الأذكار.
      expect(prayer, contains('ticketAccent'));
      for (final key in [
        'fajr',
        'sunrise',
        'dhuhr',
        'asr',
        'maghrib',
        'isha',
      ]) {
        expect(prayer, contains('widget_ticket_on_$key'), reason: key);
      }
      for (final bg in [
        'widget_prayer_tile_gold_light',
        'widget_prayer_tile_blue_light',
        'widget_prayer_tile_gold_dark',
        'widget_prayer_tile_blue_dark',
        'widget_prayer_hero_light',
        'widget_prayer_hero_dark',
        'widget_prayer_cell_light',
        'widget_prayer_cell_dark',
        'widget_prayer_progress',
        'widget_ic_cal',
      ]) {
        expect(
          File('android/app/src/main/res/drawable/$bg.xml').existsSync(),
          isTrue,
          reason: bg,
        );
      }
      // التخصيص من داخل التطبيق في إعدادات المواقيت.
      final settings =
          read('lib/features/rafiq/prayer_times_screen.dart');
      expect(settings, contains('prayerWidgetShortcuts'));
      expect(settings, contains('prayerWidgetShortcutOptions'));
      expect(settings, contains('_saveWidgetShortcuts'));
      // النمط والإظهار من نفس مجموعة إعدادات الويدجت.
      expect(settings, contains('prayerWidgetStyleOptions'));
      expect(settings, contains('_saveWidgetPrefs'));
      expect(settings, contains('prayer-widget-show-shortcuts'));
      expect(settings, contains('prayer-widget-show-dates'));
      expect(settings, contains('prayer-widget-show-adhkar'));
      // معاينة بنفس هيكل الواسعة ونص العينة والتاريخين والبلاطتين.
      final preview = read(
        'android/app/src/main/res/layout/widget_prayer_preview.xml',
      );
      expect(preview, contains('w_short1'));
      expect(preview, contains('w_short2'));
      expect(preview, contains('w_dates_hijri'));
      expect(preview, contains('w_progress'));
      expect(preview, isNot(contains('w_short1_circle')));
      expect(preview, contains('الفجر خلال'));
      expect(preview, contains('7:16:21'));
      expect(preview, contains('١٠ رجب ١٤٤٨هـ'));
      expect(preview, contains('١٩ ديسمبر ٢٠٢٦م'));
      expect(preview, contains('أذكار المساء'));
    });

    test('الباقية تعمل بمحتواها المعتمد', () {
      final widgets = read('$kt/ThalabWidgets.kt');
      for (final cls in [
        'ThalabRamadanWidgetReceiver',
        'ThalabMusicWidgetReceiver',
        'ThalabRafiqiWidgetReceiver',
        'ThalabShortcutsWidgetReceiver',
      ]) {
        expect(widgets, contains('class $cls'), reason: cls);
      }
      // رمضان: رقم عدّاد كبير قبل الشهر وإفطار/سحور فيه وشارة الركن.
      expect(widgets, contains('يومًا على رمضان'));
      expect(widgets, contains('R.id.w_big'));
      expect(widgets, contains('اللهم بلّغنا رمضان'));
      expect(widgets, contains('"ramadan"'));
      // صوتيات: تشغيل/إيقاف وتقديم ١٠ ثوانٍ.
      expect(widgets, contains('"music_toggle"'));
      expect(widgets, contains('"music_ff"'));
      expect(widgets, contains('لا مقطع بعد'));
      // رفيقي: خطوة جاية ونقاط وشارتا ورد وآية اليوم.
      expect(widgets, contains('R.id.w_chip_wird'));
      expect(widgets, contains('R.id.w_chip_verse'));
      expect(widgets, contains('R.id.w_dots'));
      // اختصارات: المصحف والأذكار والقبلة وQR فقط.
      expect(widgets, contains('"mushaf"'));
      expect(widgets, contains('"adhkar:'));
      expect(widgets, contains('"qibla"'));
      expect(widgets, contains('"qr"'));
      expect(widgets, isNot(contains('"gallery"')));
    });

    test('المحذوفة بلا بقايا في الكود والموارد واللقطة', () {
      final widgets = read('$kt/ThalabWidgets.kt');
      final prayer = read('$kt/ThalabPrayerCombinedWidget.kt');
      for (final gone in [
        'class ThalabDhikrTasbihWidgetReceiver',
        'class ThalabQiblaHijriWidgetReceiver',
        'class ThalabSadaqahWidgetReceiver',
        'class ThalabSectionShortcutsWidgetReceiver',
        'class ThalabPrayerWidgetReceiver',
        'adhkar_next',
        'tasbih_count',
        'sadaqah_ameen',
        'prayer_mute',
        'needleBitmap',
        'gallery:memories',
      ]) {
        expect(widgets, isNot(contains(gone)), reason: gone);
        expect(prayer, isNot(contains(gone)), reason: gone);
      }
      // ملفات المحذوفة غائبة فعلًا.
      for (final path in [
        '$kt/ThalabNightWidgets.kt',
        '$kt/ThalabPrayerWidgetReceiver.kt',
        'android/app/src/main/res/layout/widget_dhikr_tasbih.xml',
        'android/app/src/main/res/layout/widget_qibla_hijri.xml',
        'android/app/src/main/res/layout/widget_sadaqah.xml',
        'android/app/src/main/res/layout/widget_section_shortcuts.xml',
        'android/app/src/main/res/layout/widget_prayer_small.xml',
        'android/app/src/main/res/layout/widget_prayer_night.xml',
        'android/app/src/main/res/xml/widget_dhikr_tasbih_info.xml',
        'android/app/src/main/res/xml/widget_qibla_hijri_info.xml',
        'android/app/src/main/res/xml/widget_sadaqah_info.xml',
        'android/app/src/main/res/xml/widget_section_shortcuts_info.xml',
        'android/app/src/main/res/xml/widget_prayer_night_info.xml',
        'android/app/src/main/res/drawable/widget_ic_heart.xml',
        'android/app/src/main/res/drawable/widget_ic_calendar.xml',
        'android/app/src/main/res/drawable/widget_ic_image.xml',
      ]) {
        expect(File(path).existsSync(), isFalse, reason: path);
      }
      // اللقطة تحمل ما ترسمه الست فقط، بلا أقسام محذوفة، وبلا
      // استعلام معرض؛ وصورة ذكرى القديمة تُمسح.
      final service = read('lib/home_widgets/widget_snapshot_service.dart');
      expect(service, isNot(contains('photo_manager')));
      expect(service, contains('_purgeDeletedMemoryThumb'));
      for (final gone in [
        "'adhkar':",
        "'tasbih':",
        "'qibla':",
        "'hijri':",
        "'sadaqah':",
        "'memory':",
        "'focus':",
        "'students':",
        "'backup':",
      ]) {
        expect(service, isNot(contains(gone)), reason: gone);
      }
      for (final kept in [
        "'locationLabel':",
        "'wird':",
        "'ramadan':",
        "'music':",
        "'verses':",
        "'hijriDays':",
        "'rafiqi':",
      ]) {
        expect(service, contains(kept), reason: kept);
      }
      // أفعال قديمة متراكمة من ويدجت محذوفة تُصرف مرة واحدة حتى
      // لا يضيع عدّ/آمين سابق، بلا كاتب جديد لها.
      expect(service, contains('ameenDelta'));
      expect(service, contains('tasbihDelta'));
      final store = read('$kt/ThalabWidgetStore.kt');
      expect(store, contains('fun takeActions'));
      expect(store, isNot(contains('fun addAmeenDelta')));
      expect(store, isNot(contains('fun addTasbihDelta')));
      expect(store, isNot(contains('fun setAdhkarPending')));
      expect(store, isNot(contains('fun togglePrayerMutedOnce')));
      expect(store, isNot(contains('fun bgFor')));
    });

    test('كتم أذان سابق محترم وتحديث بالدقيقة لا بالثانية', () {
      final adhan = read('$kt/AdhanSystem.kt');
      expect(adhan, contains('isPrayerMutedOnce'));
      final updater = read('$kt/ThalabWidgetUpdater.kt');
      expect(updater, contains('add(Calendar.MINUTE, 1)'));
      expect(updater, isNot(contains('add(Calendar.SECOND')));
    });
  });
}
