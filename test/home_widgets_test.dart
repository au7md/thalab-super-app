import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/home_widgets/widget_data.dart';

/// ويدجت الشاشة الرئيسية الخمس فقط كما في التصميم المعتمد:
/// الصلاة المجمعة، عدّاد رمضان، الصوتيات، رفيقي اليوم، اختصارات
/// (المصحف/الأذكار/القبلة/QR). شكل ديناميكي فاتح/ليلي هادئ، حجم
/// مربع أولي مختصر وواسع، بلا قص نص. المحذوفة نهائيًا بلا بقايا
/// إلا tombstones ترسم أقرب باقية لنسخ قديمة على اللانشر.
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

    test('خمس ويدجت فقط في المنتقي بمربع أولي وواسع', () {
      final manifest = read('android/app/src/main/AndroidManifest.xml');
      final receivers = RegExp(
        r'android:name="com\.au7md\.thalab_app\.(Thalab\w+WidgetReceiver)"',
      ).allMatches(manifest).map((m) => m.group(1)).toSet();
      // الخمس المعتمدة، زائد tombstones بأسماء المزوّدات المحذوفة
      // حرفيًا حتى لا تنكسر نسخة قديمة على الشاشة بخطأ تحميل
      // النظام؛ معلوماتها keyguard فلا تظهر في المنتقي.
      expect(receivers, {...visible, ...tombstones});
      final tombstoneCode = read('$kt/ThalabWidgetTombstones.kt');
      for (final cls in tombstones) {
        expect(tombstoneCode, contains('class $cls'), reason: cls);
      }
      // كل tombstone ترسم واحدة من الخمس الباقية فقط.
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
      // خمس معلومات للمنتقي + أربع انتقالية keyguard مشتركة.
      expect(infos.length, 9);
      for (final f in infos.where((f) => f.path.contains('legacy'))) {
        expect(
            f.readAsStringSync(), contains('android:widgetCategory="keyguard"'),
            reason: f.path);
      }
      for (final name in ['prayer', 'ramadan', 'music', 'rafiqi', 'shortcuts']) {
        final xml = read('android/app/src/main/res/xml/widget_${name}_info.xml');
        expect(xml, contains('android:widgetCategory="home_screen"'),
            reason: name);
        // مربع أولي ٢×٢ بصياغة مختصرة، وأدنى مقاس يحفظ النص كاملًا.
        expect(xml, contains('android:targetCellWidth="2"'), reason: name);
        expect(xml, contains('android:targetCellHeight="2"'), reason: name);
        expect(xml, contains('android:minWidth="160dp"'), reason: name);
        expect(xml, contains('android:minHeight="160dp"'), reason: name);
        expect(xml, contains('android:minResizeWidth="150dp"'), reason: name);
        expect(xml, contains('android:minResizeHeight="150dp"'), reason: name);
        expect(xml, contains('android:resizeMode="horizontal|vertical"'),
            reason: name);
        expect(xml, contains('@layout/widget_${name}_square'), reason: name);
        expect(xml, contains('android:description="@string/widget_${name}_desc"'),
            reason: name);
      }
    });

    test('أسماء الويدجت الخمس عربية وإنجليزية كاملة', () {
      final ar = read('android/app/src/main/res/values-ar/strings.xml');
      final en = read('android/app/src/main/res/values-en/strings.xml');
      final arDesc =
          read('android/app/src/main/res/values-ar/widget_strings.xml');
      final enDesc =
          read('android/app/src/main/res/values-en/widget_strings.xml');
      for (final name in ['prayer', 'ramadan', 'music', 'rafiqi', 'shortcuts']) {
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

    test('الخمس بمربعة وواسعة بلا قص ولا نقاط حذف ولا View', () {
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
          'widget_prayer_wide.xml',
          'widget_prayer_wide_short.xml',
          'widget_ramadan_square.xml',
          'widget_ramadan_wide.xml',
          'widget_music_square.xml',
          'widget_music_wide.xml',
          'widget_rafiqi_square.xml',
          'widget_rafiqi_wide.xml',
          'widget_shortcuts_square.xml',
          'widget_shortcuts_wide.xml',
        },
      );
      for (final f in layouts) {
        final xml = f.readAsStringSync();
        // بلا قص نص ولا نقاط حذف، وبلا <View> غير المدعومة في
        // RemoteViews (كانت سبب خطأ تحميل الويدجت).
        expect(xml, isNot(contains('ellipsize')), reason: f.path);
        expect(xml, isNot(contains('<View')), reason: f.path);
        expect(xml, isNot(contains('…')), reason: f.path);
      }
      // الكود يختار المربعة أوليًا والواسعة عند التمديد أفقيًا.
      final widgets = read('$kt/ThalabWidgets.kt');
      final prayer = read('$kt/ThalabPrayerCombinedWidget.kt');
      for (final layout in [
        'widget_ramadan_square',
        'widget_ramadan_wide',
        'widget_music_square',
        'widget_music_wide',
        'widget_rafiqi_square',
        'widget_rafiqi_wide',
        'widget_shortcuts_square',
        'widget_shortcuts_wide',
      ]) {
        expect(widgets, contains('R.layout.$layout'), reason: layout);
      }
      for (final layout in [
        'widget_prayer_square',
        'widget_prayer_wide',
        'widget_prayer_wide_short',
      ]) {
        expect(prayer, contains('R.layout.$layout'), reason: layout);
      }
      expect(widgets, contains('OPTION_APPWIDGET_MIN_WIDTH'));
      expect(prayer, contains('OPTION_APPWIDGET_MIN_WIDTH'));
    });

    test('الصلاة المجمعة: ثعلب شفاف وتحديث وقادمة وعدّاد وستة أوقات', () {
      final prayer = read('$kt/ThalabPrayerCombinedWidget.kt');
      expect(prayer, contains('class ThalabPrayerNightWidgetReceiver'));
      expect(prayer, contains('"widget_refresh"'));
      expect(prayer, contains('bindCountdown'));
      expect(prayer, contains('locationLabel'));
      expect(prayer, contains('hijriDays'));
      expect(prayer, contains('الصلاة القادمة ·'));
      expect(
        File('android/app/src/main/res/drawable-nodpi/widget_fox.png')
            .existsSync(),
        isTrue,
      );
      for (final name in ['widget_prayer_wide', 'widget_prayer_square']) {
        final layout = read('android/app/src/main/res/layout/$name.xml');
        expect(layout, contains('<Chronometer'), reason: name);
        expect(layout, contains('w_fox'), reason: name);
        expect(layout, contains('w_refresh'), reason: name);
        expect(layout, contains('w_next_label'), reason: name);
        expect(layout, contains('w_next_time'), reason: name);
        // الثعلب الشفاف بلا أي خلفية نهائيًا.
        final foxElement = layout.substring(
          layout.indexOf('w_fox'),
          layout.indexOf('/>', layout.indexOf('w_fox')),
        );
        expect(foxElement, isNot(contains('background')), reason: name);
        // ستة أوقات كاملة في المربعة والواسعة معًا.
        for (var i = 1; i <= 6; i++) {
          expect(layout, contains('w_c${i}_name'), reason: '$name cell $i');
          expect(layout, contains('w_c${i}_time'), reason: '$name cell $i');
        }
      }
      // شكل ديناميكي فاتح/ليلي هادئ من وضع التطبيق نفسه، نشط بني
      // ولمسة مشمشي، بلا عائلات لونية صارخة حسب الفرض.
      final theme = read('$kt/ThalabWidgetTheme.kt');
      expect(theme, contains('flutter.app_theme_mode'));
      expect(theme, contains('widget_card_bg_dark'));
      expect(theme, contains('widget_cell_on_bg'));
      expect(prayer, isNot(contains('prayerPalette')));
      expect(prayer, isNot(contains('widget_prayer_bg_')));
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
      // رمضان: عدّاد قبل الشهر وإفطار/سحور فيه وشارة الركن.
      expect(widgets, contains('باقي على رمضان'));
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
      // اللقطة تحمل ما ترسمه الخمس فقط، بلا أقسام محذوفة، وبلا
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
