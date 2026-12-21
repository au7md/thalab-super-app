import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/home_widgets/widget_data.dart';

import 'support/lib_source.dart';

/// ويدجت الشاشة الرئيسية الست فقط كما في محاكاة v2 المعتمدة:
/// الصلاة المجمعة، عدّاد رمضان، الصوتيات، رفيقي اليوم، اختصارات
/// (المصحف/الأذكار/القبلة/السبحة) والسبحة. نظام موحّد داكن هادئ
/// (widget_v2) بلمسة لونية واحدة لكل ويدجت وثعلب شفاف، وثلاث
/// درجات لكل ويدجت: واسع افتراضي ٤×٢ ومربع وشريط، يختارها
/// النظام/الكود بالمقاس الفعلي، ومعاينة منتقٍ بمحتوى ظاهر
/// (تخطيط نص عينة + صورة جاهزة). المحذوفة نهائيًا بلا بقايا إلا
/// tombstones ترسم أقرب باقية لنسخ قديمة على اللانشر.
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
      // افتراضي v2: المصحف والأذكار كما في المحاكاة.
      expect(normalizePrayerWidgetShortcuts(null, null), ('mushaf', 'adhkar'));
      expect(normalizePrayerWidgetShortcuts('qibla', 'qr'), ('qibla', 'qr'));
      expect(normalizePrayerWidgetShortcuts('tasbih', 'tasbih'), (
        'tasbih',
        'adhkar',
      ));
      expect(normalizePrayerWidgetShortcuts('adhkar', 'adhkar'), (
        'adhkar',
        'mushaf',
      ));
      expect(normalizePrayerWidgetShortcuts('bogus', 'bogus'), (
        'mushaf',
        'adhkar',
      ));
      expect(prayerWidgetShortcutOptions, [
        'mushaf',
        'tasbih',
        'qibla',
        'adhkar',
        'qr',
        'calendar',
      ]);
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
    String read(String path) => path.contains('prayer_times_screen')
        ? [
                'prayer_times_screen.dart',
                'prayer_times_location.dart',
                'prayer_times_cards.dart',
                'prayer_times_prayer_card.dart',
                'prayer_times_settings_sheet.dart',
                'prayer_times_widget_prefs.dart',
                'prayer_times_nawafil.dart',
              ]
              .map((f) => File('lib/features/rafiq/' + f).readAsStringSync())
              .join('\n')
        : path.contains('ramadan_mode_screen')
        ? [
                'ramadan_mode_screen.dart',
                'ramadan_logic.dart',
                'ramadan_gate.dart',
                'ramadan_full.dart',
                'ramadan_crescent.dart',
                'ramadan_day.dart',
                'ramadan_khatma.dart',
                'ramadan_lastten.dart',
                'ramadan_timetable.dart',
              ]
              .map((f) => File('lib/features/rafiq/' + f).readAsStringSync())
              .join('\n')
        : path.contains('hijri_events_screen')
        ? [
                'hijri_events_screen.dart',
                'hijri_logic.dart',
                'hijri_settings.dart',
                'hijri_day_details.dart',
                'hijri_events_list.dart',
                'hijri_calendar_tab.dart',
                'hijri_converter.dart',
              ]
              .map((f) => File('lib/features/rafiq/' + f).readAsStringSync())
              .join('\n')
        : File(path).readAsStringSync();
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
      for (final m in RegExp(
        r'(\w+WidgetReceiver)\(\)\.build',
      ).allMatches(tombstoneCode)) {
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
          f.readAsStringSync(),
          contains('android:widgetCategory="keyguard"'),
          reason: f.path,
        );
      }
      // التخطيط الأولي هو الواسع نفسه (الافتراضي ٤×٢) للست كلها
      // في v2؛ المربع والشريط يختارهما المقاس الفعلي بعد ذلك.
      const initial = {
        'prayer': 'widget_prayer_wide',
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
        'tasbih',
      ]) {
        final xml = read(
          'android/app/src/main/res/xml/widget_${name}_info.xml',
        );
        expect(
          xml,
          contains('android:widgetCategory="home_screen"'),
          reason: name,
        );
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
        // الست كلها لها درجة شريط في v2، فأدنى تصغير الارتفاع
        // ٤٠ للجميع بما فيها الصلاة.
        expect(xml, contains('android:minResizeHeight="40dp"'), reason: name);
        expect(
          xml,
          contains('android:resizeMode="horizontal|vertical"'),
          reason: name,
        );
        expect(
          xml,
          contains('android:initialLayout="@layout/${initial[name]}"'),
          reason: name,
        );
        // معاينة المنتقي مزدوجة: تخطيط نص عينة للانشرات الحديثة،
        // وصورة جاهزة لمن يتجاهله، فلا أيقونة ثعلب على أبيض.
        expect(
          xml,
          contains('android:previewLayout="@layout/widget_${name}_preview"'),
          reason: name,
        );
        expect(
          xml,
          contains('android:previewImage="@drawable/widget_${name}_preview"'),
          reason: name,
        );
        expect(
          File(
            'android/app/src/main/res/drawable-nodpi/'
            'widget_${name}_preview.png',
          ).existsSync(),
          isTrue,
          reason: name,
        );
        expect(
          xml,
          contains('android:description="@string/widget_${name}_desc"'),
          reason: name,
        );
      }
    });

    test('أسماء الويدجت الست عربية وإنجليزية كاملة', () {
      final ar = read('android/app/src/main/res/values-ar/strings.xml');
      final en = read('android/app/src/main/res/values-en/strings.xml');
      final arDesc = read(
        'android/app/src/main/res/values-ar/widget_strings.xml',
      );
      final enDesc = read(
        'android/app/src/main/res/values-en/widget_strings.xml',
      );
      for (final name in [
        'prayer',
        'ramadan',
        'music',
        'rafiqi',
        'shortcuts',
        'tasbih',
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

    test('الست بثلاث درجات v2 و١٨ تخطيطًا وفولباك ومعاينات', () {
      final layouts = Directory('android/app/src/main/res/layout')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('widget_'))
          .toList();
      // ١٨ درجة v2 (ست ويدجت × واسع/مربع/شريط) زائد فولباك
      // وست معاينات منتقٍ كما هي في الريبو؛ لا درجات صلاة قديمة
      // (قصيرة/طويلة/XL) ولا تخطيطات محذوفة.
      expect(layouts.map((f) => f.uri.pathSegments.last).toSet(), {
        'widget_fallback.xml',
        'widget_prayer_wide.xml',
        'widget_prayer_square.xml',
        'widget_prayer_strip.xml',
        'widget_ramadan_wide.xml',
        'widget_ramadan_square.xml',
        'widget_ramadan_strip.xml',
        'widget_music_wide.xml',
        'widget_music_square.xml',
        'widget_music_strip.xml',
        'widget_rafiqi_wide.xml',
        'widget_rafiqi_square.xml',
        'widget_rafiqi_strip.xml',
        'widget_shortcuts_wide.xml',
        'widget_shortcuts_square.xml',
        'widget_shortcuts_strip.xml',
        'widget_tasbih_wide.xml',
        'widget_tasbih_square.xml',
        'widget_tasbih_strip.xml',
        'widget_prayer_preview.xml',
        'widget_ramadan_preview.xml',
        'widget_music_preview.xml',
        'widget_rafiqi_preview.xml',
        'widget_shortcuts_preview.xml',
        'widget_tasbih_preview.xml',
      });
      const grades = [
        'widget_prayer_wide',
        'widget_prayer_square',
        'widget_prayer_strip',
        'widget_ramadan_wide',
        'widget_ramadan_square',
        'widget_ramadan_strip',
        'widget_music_wide',
        'widget_music_square',
        'widget_music_strip',
        'widget_rafiqi_wide',
        'widget_rafiqi_square',
        'widget_rafiqi_strip',
        'widget_shortcuts_wide',
        'widget_shortcuts_square',
        'widget_shortcuts_strip',
        'widget_tasbih_wide',
        'widget_tasbih_square',
        'widget_tasbih_strip',
      ];
      // حذف النقاط لمعرفات ديناميكية فقط (نص يأتي من البيانات
      // وقد يطول)، وبنفس الخريطة الفعلية لكل درجة بلا زيادة.
      const dynamicEllipsize = {
        'w_body',
        'w_sub',
        'w_sub2',
        'w_date',
        'w_row1',
        'w_row2',
        'w_row3',
        'w_dates_hijri',
      };
      const ellipsizeByLayout = <String, Set<String>>{
        'widget_music_square': {'w_body', 'w_sub'},
        'widget_music_strip': {'w_body', 'w_sub'},
        'widget_music_wide': {'w_body', 'w_sub'},
        'widget_prayer_square': {'w_sub'},
        'widget_prayer_strip': {},
        'widget_prayer_wide': {'w_dates_hijri'},
        'widget_rafiqi_square': {'w_sub'},
        'widget_rafiqi_strip': {'w_body', 'w_sub'},
        'widget_rafiqi_wide': {'w_date', 'w_row1', 'w_row2', 'w_row3', 'w_sub'},
        'widget_ramadan_square': {},
        'widget_ramadan_strip': {},
        'widget_ramadan_wide': {'w_body', 'w_sub', 'w_sub2'},
        'widget_shortcuts_square': {},
        'widget_shortcuts_strip': {},
        'widget_shortcuts_wide': {},
        'widget_tasbih_square': {},
        'widget_tasbih_strip': {'w_body'},
        'widget_tasbih_wide': {'w_body', 'w_sub'},
      };
      for (final f in layouts) {
        final xml = f.readAsStringSync();
        // بلا <Space>/<View> غير المدعومة في RemoteViews، وبلا
        // حرف حذف يدوي في أي تخطيط بما فيه الفولباك والمعاينات.
        expect(xml, isNot(contains('<Space')), reason: f.path);
        expect(RegExp(r'<View[\s>]').hasMatch(xml), isFalse, reason: f.path);
        expect(xml, isNot(contains('…')), reason: f.path);
      }
      // الفولباك والمعاينات كما في الريبو: بلا حذف نقاط ولا
      // حاويات FrameLayout.
      for (final name in [
        'widget_fallback',
        'widget_prayer_preview',
        'widget_ramadan_preview',
        'widget_music_preview',
        'widget_rafiqi_preview',
        'widget_shortcuts_preview',
        'widget_tasbih_preview',
      ]) {
        final xml = read('android/app/src/main/res/layout/$name.xml');
        expect(xml, isNot(contains('ellipsize')), reason: name);
        expect(xml, isNot(contains('FrameLayout')), reason: name);
      }
      for (final name in grades) {
        final xml = read('android/app/src/main/res/layout/$name.xml');
        // اتجاه اللغة من الجهاز لا مفروض RTL، وبلا autoSize
        // (أحجام ثابتة مضبوطة بالميزانية)، وبلا زجاج/تذكرة.
        expect(
          xml,
          isNot(contains('android:layoutDirection="rtl"')),
          reason: name,
        );
        expect(xml, isNot(contains('autoSize')), reason: name);
        expect(xml, isNot(contains('glass')), reason: name);
        expect(xml, isNot(contains('ticket')), reason: name);
        // سطح v2 بحسب الدرجة: واسع/مربع/شريط.
        final card = name.endsWith('_square')
            ? 'widget_v2_card_square'
            : name.endsWith('_strip')
            ? 'widget_v2_card_strip'
            : 'widget_v2_card';
        expect(
          xml,
          contains('android:background="@drawable/$card"'),
          reason: name,
        );
        // الثعلب شفاف دائمًا: عنصره بلا خلفية إطلاقًا.
        final fox = RegExp(r'<ImageView[^>]*w_fox[^>]*/>').firstMatch(xml);
        if (fox != null) {
          expect(fox.group(0), isNot(contains('background')), reason: name);
          expect(fox.group(0), contains('@drawable/widget_fox'), reason: name);
        }
        // حذف النقاط بنفس الخريطة، وكل معرف محذوف ديناميكي.
        final ellipsized = RegExp(r'<\w+[^>]*ellipsize[^>]*>')
            .allMatches(xml)
            .map((m) {
              final id = RegExp(r'@\+id/(\w+)').firstMatch(m.group(0)!);
              return id?.group(1) ?? '';
            })
            .toSet();
        expect(ellipsized, ellipsizeByLayout[name], reason: name);
        for (final id in ellipsized) {
          expect(dynamicEllipsize, contains(id), reason: '$name $id');
        }
        // FrameLayout حاويات ثابتة فقط: ارتفاع ثابت بالـdp وبلا
        // وزن، وعرض ثابت أو match_parent للحاوية الكاملة، فلا
        // فراغ ميت يتمدد في الوسط.
        for (final m in RegExp(r'<FrameLayout[^>]*>').allMatches(xml)) {
          final tag = m.group(0)!;
          expect(
            RegExp(r'android:layout_height="\d+dp"').hasMatch(tag),
            isTrue,
            reason: '$name $tag',
          );
          expect(tag, isNot(contains('layout_weight')), reason: '$name $tag');
          expect(
            RegExp(r'android:layout_width="(\d+dp|match_parent)"')
                .hasMatch(tag),
            isTrue,
            reason: '$name $tag',
          );
        }
      }
      // الكود يرسم الدرجات الثلاث كلها: خمس عشرة في
      // ThalabWidgets وثلاث صلاة في ملفها.
      final widgets = read('$kt/ThalabWidgets.kt');
      final prayer = read('$kt/ThalabPrayerCombinedWidget.kt');
      for (final layout in grades.where(
        (g) => !g.startsWith('widget_prayer'),
      )) {
        expect(widgets, contains('R.layout.$layout'), reason: layout);
      }
      for (final layout in grades.where((g) => g.startsWith('widget_prayer'))) {
        expect(prayer, contains('R.layout.$layout'), reason: layout);
      }
      // اختيار الدرجة مركزي في ThalabWidgetTheme وحده: خيارات
      // اللانشر OPTION هناك لا مبعثرة في ملفات الويدجت،
      // والمتجاوب SizeF/variantFor بحدوده الفعلية.
      final theme = read('$kt/ThalabWidgetTheme.kt');
      for (final option in [
        'OPTION_APPWIDGET_MIN_WIDTH',
        'OPTION_APPWIDGET_MAX_WIDTH',
        'OPTION_APPWIDGET_MIN_HEIGHT',
        'OPTION_APPWIDGET_MAX_HEIGHT',
      ]) {
        expect(theme, contains(option), reason: option);
        expect(widgets, isNot(contains(option)), reason: option);
        expect(prayer, isNot(contains(option)), reason: option);
      }
      expect(theme, contains('enum class Variant { WIDE, SQUARE, STRIP }'));
      expect(theme, contains('fun responsive('));
      expect(theme, contains('RemoteViews(variants)'));
      expect(theme, contains('SizeF(110f, 70f)'));
      expect(theme, contains('SizeF(140f, 150f)'));
      expect(theme, contains('SizeF(250f, 70f)'));
      expect(theme, contains('SizeF(250f, 100f)'));
      expect(theme, contains('fun variantFor(width: Int, height: Int)'));
      expect(theme, contains('width <= 0 || height <= 0 -> Variant.WIDE'));
      expect(theme, contains('height < 100 && width >= 200'));
      expect(theme, contains('width >= 250 -> Variant.WIDE'));
      expect(widgets, contains('ThalabWidgetTheme.responsive'));
      expect(prayer, contains('ThalabWidgetTheme.responsive'));
      // نظام v2 لا زجاج ولا تذكرة في أي ملف ويدجت Kotlin،
      // وأسطح/خلايا widget_v2 موجودة فعلًا.
      final updater = read('$kt/ThalabWidgetUpdater.kt');
      for (final code in [theme, widgets, prayer, updater]) {
        expect(code, isNot(contains('glass')));
        expect(code, isNot(contains('ticket')));
        expect(code, isNot(contains('widget_glass')));
      }
      expect(theme, contains('0xFFF6ECDB'));
      expect(theme, contains('0xFFB9AC97'));
      expect(updater, contains('R.drawable.widget_v2_card'));
      for (final bg in [
        'widget_v2_card',
        'widget_v2_card_square',
        'widget_v2_card_strip',
        'widget_v2_cell',
        'widget_v2_cell_on',
        'widget_v2_circle',
        'widget_v2_pill_orange',
        'widget_v2_progress_orange',
      ]) {
        expect(
          File('android/app/src/main/res/drawable/$bg.xml').existsSync(),
          isTrue,
          reason: bg,
        );
      }
    });

    test('عقد كل درجة: معرفات كل تخطيط v2 حرفيًا', () {
      // مجموعة معرفات كل درجة كما صُممت: لا عنصر زائد من درجة
      // أخرى ولا عنصر ناقص؛ العدّاد والخلايا والاختصاران في
      // واسع الصلاة، والحلقة في مربع رفيقي/السبحة، وهكذا.
      const idsByLayout = {
        'widget_music_square': 'w_root w_body w_sub w_action w_play_icon',
        'widget_music_strip': 'w_root w_body w_sub w_action w_play_icon',
        'widget_music_wide': 'w_root w_icon w_title w_fox w_body w_sub w_prev w_action w_play_icon w_action2 w_progress w_pos w_dur',
        'widget_prayer_square':
            'w_root w_next_name w_fox w_next_time w_body w_progress w_sub',
        'widget_prayer_strip':
            'w_root w_icon w_next_name w_after w_chrono w_fox',
        'widget_prayer_wide': 'w_root w_fox w_city w_dates_hijri w_footer w_footer_text w_next_label w_chrono w_shortcuts w_short1 w_short1_icon w_short1_label w_short2 w_short2_icon w_short2_label w_c1 w_c1_name w_c1_time w_c2 w_c2_name w_c2_time w_c3 w_c3_name w_c3_time w_c4 w_c4_name w_c4_time w_c5 w_c5_name w_c5_time w_c6 w_c6_name w_c6_time',
        'widget_rafiqi_square':
            'w_root w_title w_fox w_progress w_big w_of w_sub',
        'widget_rafiqi_strip':
            'w_root w_fox w_body w_sub w_action w_action_text',
        'widget_rafiqi_wide': 'w_root w_icon w_title w_date w_fox w_row1 w_row1_end w_row2 w_row2_end w_row3 w_row3_end w_progress w_sub',
        'widget_ramadan_square': 'w_root w_title w_fox w_big w_body w_progress',
        'widget_ramadan_strip': 'w_root w_big w_body w_sub w_fox',
        'widget_ramadan_wide': 'w_root w_icon w_title w_fox w_big w_body w_sub w_action w_progress w_sub2',
        'widget_shortcuts_square': 'w_root w_title w_fox w_s1 w_s1_icon w_s1_label w_s2 w_s2_icon w_s2_label w_s3 w_s3_icon w_s3_label w_s4 w_s4_icon w_s4_label',
        'widget_shortcuts_strip': 'w_root w_s1 w_s1_icon w_s1_label w_s2 w_s2_icon w_s2_label w_s3 w_s3_icon w_s3_label w_s4 w_s4_icon w_s4_label',
        'widget_shortcuts_wide': 'w_root w_title w_fox w_s1 w_s1_icon w_s1_label w_s2 w_s2_icon w_s2_label w_s3 w_s3_icon w_s3_label w_s4 w_s4_icon w_s4_label w_sub',
        'widget_tasbih_square':
            'w_root w_title w_fox w_plus w_progress w_big w_of w_body',
        'widget_tasbih_strip': 'w_root w_body w_sub w_plus',
        'widget_tasbih_wide': 'w_root w_icon w_title w_reset w_fox w_body w_goal w_big w_plus w_progress w_sub',
      };
      for (final entry in idsByLayout.entries) {
        final xml = read('android/app/src/main/res/layout/${entry.key}.xml');
        final ids = RegExp(r'@\+id/(\w+)')
            .allMatches(xml)
            .map((m) => m.group(1)!)
            .toSet();
        expect(ids, entry.value.split(' ').toSet(), reason: entry.key);
      }
      // العدّاد الحي في واسع الصلاة وشريطها فقط، وخلايا
      // المواقيت الست في الواسع فقط.
      for (final name in ['widget_prayer_wide', 'widget_prayer_strip']) {
        final xml = read('android/app/src/main/res/layout/$name.xml');
        expect(xml, contains('<Chronometer'), reason: name);
      }
      final square = read(
        'android/app/src/main/res/layout/widget_prayer_square.xml',
      );
      expect(square, isNot(contains('<Chronometer')));
      expect(square, isNot(contains('w_c1')));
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
        final xml = read(
          'android/app/src/main/res/layout/widget_${name}_preview.xml',
        );
        expect(xml, contains('android:text="'), reason: name);
        expect(xml, contains(sample[name]), reason: name);
        expect(xml, contains('android:textColor="#'), reason: name);
        expect(xml, contains('@drawable/widget_preview_card_bg'), reason: name);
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
      // ميزانيات v2 الفعلية للدرجات الثماني عشرة كلها بما فيها
      // الشريط: حشو الجذر وأكبر خط في كل درجة كما في المحاكاة
      // (واسع ~343×184، مربع 172×172، شريط ~343×84)، والأقسام
      // بوزن تمتص أي ارتفاع لانشر فلا فراغ ميت ولا قص، وبلا
      // autoSize إطلاقًا: الحجم ثابت مضبوط بالميزانية.
      const budgets = {
        'widget_prayer_wide': [
          'android:paddingStart="16dp"',
          'android:paddingTop="15dp"',
          'android:textSize="36sp"',
        ],
        'widget_prayer_square': [
          'android:padding="14dp"',
          'android:textSize="34sp"',
        ],
        'widget_prayer_strip': [
          'android:paddingStart="16dp"',
          'android:paddingTop="11dp"',
          'android:textSize="15sp"',
        ],
        'widget_ramadan_wide': [
          'android:paddingStart="16dp"',
          'android:paddingTop="15dp"',
          'android:textSize="40sp"',
        ],
        'widget_ramadan_square': [
          'android:padding="14dp"',
          'android:textSize="52sp"',
        ],
        'widget_ramadan_strip': [
          'android:paddingStart="16dp"',
          'android:paddingTop="11dp"',
          'android:textSize="32sp"',
        ],
        'widget_music_wide': [
          'android:paddingStart="16dp"',
          'android:paddingTop="15dp"',
          'android:textSize="15sp"',
        ],
        'widget_music_square': [
          'android:padding="13dp"',
          'android:textSize="14sp"',
        ],
        'widget_music_strip': [
          'android:paddingStart="16dp"',
          'android:paddingTop="11dp"',
          'android:textSize="14sp"',
        ],
        'widget_rafiqi_wide': [
          'android:paddingStart="16dp"',
          'android:paddingTop="15dp"',
          'android:textSize="14sp"',
        ],
        'widget_rafiqi_square': [
          'android:padding="14dp"',
          'android:textSize="22sp"',
        ],
        'widget_rafiqi_strip': [
          'android:paddingStart="16dp"',
          'android:paddingTop="11dp"',
          'android:textSize="14sp"',
        ],
        'widget_shortcuts_wide': [
          'android:paddingStart="16dp"',
          'android:paddingTop="15dp"',
          'android:textSize="14sp"',
        ],
        'widget_shortcuts_square': [
          'android:padding="12dp"',
          'android:textSize="14sp"',
        ],
        'widget_shortcuts_strip': [
          'android:paddingStart="8dp"',
          'android:paddingTop="10dp"',
          'android:textSize="9.5sp"',
        ],
        'widget_tasbih_wide': [
          'android:paddingStart="16dp"',
          'android:paddingTop="15dp"',
          'android:textSize="44sp"',
        ],
        'widget_tasbih_square': [
          'android:padding="14dp"',
          'android:textSize="26sp"',
        ],
        'widget_tasbih_strip': [
          'android:paddingStart="16dp"',
          'android:paddingTop="11dp"',
          'android:textSize="28sp"',
        ],
      };
      expect(budgets.length, 18);
      for (final entry in budgets.entries) {
        final xml = read('android/app/src/main/res/layout/${entry.key}.xml');
        for (final needle in entry.value) {
          expect(xml, contains(needle), reason: '${entry.key} $needle');
        }
        expect(xml, isNot(contains('autoSize')), reason: entry.key);
      }
      // اختيار الدرجة بالمقاس مركزيًا: متجاوب دفعة واحدة على
      // أندرويد ١٢+ فيبدّل النظام عند التحجيم/التدوير بلا
      // إيقاظ التطبيق، وبالمقاس الفعلي على الأقدم.
      final theme = read('$kt/ThalabWidgetTheme.kt');
      expect(theme, contains('RemoteViews(variants)'));
      expect(theme, contains('SizeF(250f, 100f)'));
      expect(theme, contains('variantFor(width, height)'));
    });

    test('ويدجت الصلاة v2: يوم وهجري ودائرتان وستة مواقيت', () {
      final prayer = read('$kt/ThalabPrayerCombinedWidget.kt');
      expect(prayer, contains('class ThalabPrayerNightWidgetReceiver'));
      expect(prayer, contains('"widget_refresh"'));
      expect(prayer, contains('bindCountdown'));
      expect(prayer, contains('locationLabel'));
      expect(prayer, contains('hijriDays'));
      expect(prayer, contains('hijriLine'));
      // سطر التاريخ في الواسع: اسم اليوم والهجري فقط، بلا سطر
      // ميلادي gregorianLine كما في محاكاة v2.
      expect(prayer, contains('fun weekday'));
      expect(prayer, contains('weekday(context) + " · " + state.hijri'));
      expect(prayer, isNot(contains('gregorianLine')));
      expect(prayer, contains('progressPermille'));
      expect(prayer, contains('bindShortcuts'));
      expect(prayer, contains('flutter.prayer_widget_shortcut_1'));
      expect(prayer, contains('flutter.prayer_widget_shortcut_2'));
      // افتراضي الدائرتين في Kotlin كما في Dart: مصحف/أذكار.
      expect(prayer, contains('"flutter.prayer_widget_shortcut_1", "mushaf"'));
      expect(prayer, contains('"flutter.prayer_widget_shortcut_2", "adhkar"'));
      expect(prayer, contains('أذكار المساء'));
      expect(prayer, contains('أذكار الصباح'));
      // مفاتيح النمط/الإظهار القديمة لم تعد تُقرأ في Kotlin
      // (نظام v2 موحّد بلا أنماط)، لكنها باقية في Dart وشاشة
      // الإعدادات الآن ولا تُحذف حتى تنظيف لاحق متفق عليه.
      final widgets = read('$kt/ThalabWidgets.kt');
      final theme = read('$kt/ThalabWidgetTheme.kt');
      final updater = read('$kt/ThalabWidgetUpdater.kt');
      for (final code in [prayer, widgets, theme, updater]) {
        expect(code, isNot(contains('prayer_widget_style')));
        expect(code, isNot(contains('prayer_widget_show_shortcuts')));
        expect(code, isNot(contains('prayer_widget_show_dates')));
        expect(code, isNot(contains('prayer_widget_show_adhkar')));
      }
      final data = read('lib/home_widgets/widget_data.dart');
      expect(data, contains('prayerWidgetStyleKey'));
      expect(data, contains("'prayer_widget_style'"));
      expect(data, contains('prayerWidgetShowShortcutsKey'));
      expect(data, contains("'prayer_widget_show_shortcuts'"));
      expect(data, contains('prayerWidgetShowDatesKey'));
      expect(data, contains("'prayer_widget_show_dates'"));
      expect(data, contains('prayerWidgetShowAdhkarKey'));
      expect(data, contains("'prayer_widget_show_adhkar'"));
      expect(data, contains('prayerWidgetStyleOptions'));
      // بلا تذكرة ولا زجاج في كود الصلاة وتخطيطاتها الثلاثة.
      expect(prayer, isNot(contains('w_ticket')));
      expect(prayer, isNot(contains('ticket')));
      expect(prayer, isNot(contains('glass')));
      expect(
        File('android/app/src/main/res/drawable-nodpi/widget_fox.png')
            .existsSync(),
        isTrue,
      );
      // واسع: ثعلب ومدينة وهجري وحبة أذكار وعدّاد ودائرتان
      // كاملتان وست خلايا، بلا هيرو ولا تاريخ ميلادي.
      final wide = read(
        'android/app/src/main/res/layout/widget_prayer_wide.xml',
      );
      expect(wide, contains('<Chronometer'));
      for (final id in [
        'w_fox',
        'w_city',
        'w_dates_hijri',
        'w_footer',
        'w_footer_text',
        'w_next_label',
        'w_chrono',
        'w_shortcuts',
        'w_short1',
        'w_short1_icon',
        'w_short1_label',
        'w_short2',
        'w_short2_icon',
        'w_short2_label',
      ]) {
        expect(wide, contains('@+id/$id'), reason: id);
      }
      for (var i = 1; i <= 6; i++) {
        expect(wide, contains('w_c${i}_name'), reason: 'cell $i');
        expect(wide, contains('w_c${i}_time'), reason: 'cell $i');
      }
      // مربع: القادمة ووقتها وبعد كم وشريط تقدّم والتي بعدها.
      final square = read(
        'android/app/src/main/res/layout/widget_prayer_square.xml',
      );
      for (final id in [
        'w_next_name',
        'w_fox',
        'w_next_time',
        'w_body',
        'w_progress',
        'w_sub',
      ]) {
        expect(square, contains('@+id/$id'), reason: id);
      }
      expect(square, isNot(contains('w_shortcuts')));
      // شريط: القادمة ووقتها وعدّاد حي وثعلب.
      final strip = read(
        'android/app/src/main/res/layout/widget_prayer_strip.xml',
      );
      expect(strip, contains('<Chronometer'));
      for (final id in ['w_next_name', 'w_after', 'w_chrono', 'w_fox']) {
        expect(strip, contains('@+id/$id'), reason: id);
      }
      for (final layout in [wide, square, strip]) {
        expect(layout, isNot(contains('w_refresh')));
        expect(layout, isNot(contains('w_dates_gregorian')));
        expect(layout, isNot(contains('w_hero')));
        expect(layout, isNot(contains('w_ticket')));
        expect(layout, isNot(contains('w_short1_circle')));
        expect(layout, isNot(contains('w_short1_edit')));
        expect(layout, isNot(contains('android:layoutDirection="rtl"')));
        final foxElement = layout.substring(
          layout.indexOf('w_fox'),
          layout.indexOf('/>', layout.indexOf('w_fox')),
        );
        expect(foxElement, isNot(contains('background')));
      }
      // هوية v2 ثابتة داكنة بصرف النظر عن وضع التطبيق: الثيم
      // لا يقرأ app_theme_mode ولا أسطح بطاقة فاتح/ليلي قديمة.
      expect(theme, isNot(contains('flutter.app_theme_mode')));
      expect(theme, isNot(contains('widget_card_bg_dark')));
      expect(theme, contains('0xFFF6ECDB'));
      expect(theme, contains('0xFFF0B27A'));
      // القادمة مضيئة بخلية v2 البرتقالية، بلا ألوان تذكرة
      // لكل صلاة ولا بلاطات/هيرو قديمة في الكود.
      expect(prayer, contains('R.drawable.widget_v2_cell_on'));
      expect(prayer, contains('R.drawable.widget_v2_cell'));
      expect(prayer, contains('ThalabWidgetTheme.ACCENT'));
      expect(prayer, isNot(contains('ticketAccent')));
      expect(prayer, isNot(contains('widget_ticket_on_')));
      expect(prayer, isNot(contains('widget_prayer_tile_')));
      expect(prayer, isNot(contains('widget_prayer_hero_')));
      expect(prayer, isNot(contains('widget_prayer_cell_')));
      for (final bg in [
        'widget_v2_cell',
        'widget_v2_cell_on',
        'widget_v2_pill_orange',
        'widget_v2_progress_orange',
        'widget_v2_ic_book_orange',
        'widget_v2_ic_sun_orange',
        'widget_v2_ic_beads_orange',
        'widget_v2_ic_compass_orange',
        'widget_v2_ic_qr_orange',
        'widget_v2_ic_cal_orange',
      ]) {
        expect(
          File('android/app/src/main/res/drawable/$bg.xml').existsSync(),
          isTrue,
          reason: bg,
        );
      }
      // التخصيص من داخل التطبيق في إعدادات المواقيت، وإعدادات
      // النمط/الإظهار باقية الآن (تنظيفها لاحق) فلا تُحذف هنا.
      final settings = read('lib/features/rafiq/prayer_times_screen.dart');
      expect(settings, contains('prayerWidgetShortcuts'));
      expect(settings, contains('prayerWidgetShortcutOptions'));
      expect(settings, contains('_saveWidgetShortcuts'));
      expect(settings, contains('prayerWidgetStyleOptions'));
      expect(settings, contains('_saveWidgetPrefs'));
      expect(settings, contains('prayer-widget-show-shortcuts'));
      expect(settings, contains('prayer-widget-show-dates'));
      expect(settings, contains('prayer-widget-show-adhkar'));
      // معاينة المنتقي كما هي في الريبو بنص عينتها.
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

    test('الباقية تعمل بمحتواها المعتمد v2', () {
      final widgets = read('$kt/ThalabWidgets.kt');
      for (final cls in [
        'ThalabRamadanWidgetReceiver',
        'ThalabMusicWidgetReceiver',
        'ThalabRafiqiWidgetReceiver',
        'ThalabShortcutsWidgetReceiver',
        'ThalabTasbihRingWidgetReceiver',
      ]) {
        expect(widgets, contains('class $cls'), reason: cls);
      }
      // رمضان: عدّاد كبير قبل الشهر وتوقّع وحبة استعد وشريط
      // العام الهجري، وفيه الإفطار/السحور وركن رمضان.
      expect(widgets, contains('يومًا على رمضان'));
      expect(widgets, contains('يومًا ويهلّ الشهر'));
      expect(widgets, contains('استعد'));
      expect(widgets, contains('المتوقع'));
      expect(widgets, contains('ركن رمضان'));
      expect(widgets, contains('الإفطار'));
      expect(widgets, contains('السحور'));
      expect(widgets, contains('R.id.w_big'));
      expect(widgets, contains('"ramadan"'));
      // صوتيات: تشغيل/إيقاف وتقديم وإرجاع ١٠ ثوانٍ وأيقونتا v2.
      expect(widgets, contains('"music_toggle"'));
      expect(widgets, contains('"music_ff"'));
      expect(widgets, contains('"music_rw"'));
      expect(widgets, contains('لا مقطع بعد'));
      expect(widgets, contains('R.drawable.widget_v2_ic_play'));
      expect(widgets, contains('R.drawable.widget_v2_ic_pause'));
      // رفيقي: صفوف ورد وخطوة وصلاة في الواسع، وحلقة ورد في
      // المربع، وأكمل وردك في الشريط؛ بلا شارات/نقاط قديمة.
      expect(widgets, contains('ورد المصحف'));
      expect(widgets, contains('ورد اليوم'));
      expect(widgets, contains('أكمل وردك'));
      expect(widgets, contains('R.id.w_row1'));
      expect(widgets, contains('R.id.w_row2'));
      expect(widgets, contains('R.id.w_row3'));
      expect(widgets, contains('R.id.w_progress'));
      expect(widgets, isNot(contains('w_chip_wird')));
      expect(widgets, isNot(contains('w_chip_verse')));
      expect(widgets, isNot(contains('w_dots')));
      // اختصارات: المصحف والأذكار والقبلة والسبحة فقط، بلا QR
      // وبلا معرض؛ والسبحة بأيقونتها الوردية في الدرجات الثلاث.
      expect(widgets, contains('"mushaf"'));
      expect(widgets, contains('"adhkar:'));
      expect(widgets, contains('"qibla"'));
      expect(widgets, contains('"tasbih"'));
      expect(widgets, contains('السبحة'));
      expect(widgets, isNot(contains('"qr"')));
      expect(widgets, isNot(contains('"gallery"')));
      for (final name in [
        'widget_shortcuts_wide',
        'widget_shortcuts_square',
        'widget_shortcuts_strip',
      ]) {
        final layout = read('android/app/src/main/res/layout/$name.xml');
        expect(layout, contains('@string/widget_tasbih_label'), reason: name);
        expect(
          layout,
          contains('@drawable/widget_v2_ic_beads_pink'),
          reason: name,
        );
        expect(layout, isNot(contains('qr')), reason: name);
        expect(layout, isNot(contains('QR')), reason: name);
      }
      // سبحة: عدّ محلي وتصفير وهدف مئة في الدرجات الثلاث.
      expect(widgets, contains('"tasbih_plus"'));
      expect(widgets, contains('"tasbih_reset"'));
      expect(widgets, contains('سبحان الله'));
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
