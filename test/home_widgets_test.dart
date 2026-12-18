import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/home_widgets/widget_data.dart';

/// ويدجت الشاشة الرئيسية العشر بعد إعادة التعيين: المعلّمة السبع
/// (مواقيت ليلية بتحديث يدوي، رفيقي اليوم، ذكر وسبحة مدمجة، قبلة
/// وتقويم مدمجة، صوتيات، صدقة باستمرارية، اختصارات الأقسام الثلاثة)
/// والباقية كما هي (صلاة مصغرة، رمضان، اختصارات عامة)، وحذف/دمج
/// باقي الـ21 بلا بقايا.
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

    test('عشر ويدجت فقط مسجلة بمقاساتها المعلّمة', () {
      final manifest = read('android/app/src/main/AndroidManifest.xml');
      final receivers = RegExp(
        r'android:name="com\.au7md\.thalab_app\.(Thalab\w+WidgetReceiver)"',
      ).allMatches(manifest).map((m) => m.group(1)).toSet();
      // العشر المعتمدة في المنتقي، زائد مستقبلات انتقالية بأسماء
      // المزوّدات المحذوفة حرفيًا حتى لا تنكسر نسخة قديمة على
      // الشاشة الرئيسية بخطأ تحميل النظام؛ معلوماتها keyguard
      // فلا تظهر في المنتقي ولا تزيد العشر.
      expect(receivers, {
        'ThalabPrayerNightWidgetReceiver',
        'ThalabRafiqiWidgetReceiver',
        'ThalabDhikrTasbihWidgetReceiver',
        'ThalabQiblaHijriWidgetReceiver',
        'ThalabMusicWidgetReceiver',
        'ThalabSadaqahWidgetReceiver',
        'ThalabSectionShortcutsWidgetReceiver',
        'ThalabPrayerWidgetReceiver',
        'ThalabRamadanWidgetReceiver',
        'ThalabShortcutsWidgetReceiver',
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
      });
      final tombstones = read('$kt/ThalabWidgetTombstones.kt');
      expect(tombstones, contains('ThalabPrayerNightWidgetReceiver()'));
      final updater = read('$kt/ThalabWidgetUpdater.kt');
      expect(updater, contains('fun safeBuild'));
      expect(updater, contains('R.layout.widget_fallback'));
      // ويدجت الصلاة الأول في القائمة هي الليلية 4×2.
      expect(
        manifest.indexOf('ThalabPrayerNightWidgetReceiver'),
        lessThan(manifest.indexOf('ThalabPrayerWidgetReceiver')),
      );
      final infos = Directory('android/app/src/main/res/xml')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('widget_') && f.path.contains('_info'))
          .toList();
      // عشر معلومات للمنتقي + ست انتقالية keyguard مشتركة.
      expect(infos.length, 16);
      for (final f in infos.where((f) => f.path.contains('legacy'))) {
        expect(
            f.readAsStringSync(), contains('android:widgetCategory="keyguard"'),
            reason: f.path);
      }
      for (final f in infos.where((f) => !f.path.contains('legacy'))) {
        expect(f.readAsStringSync(),
            contains('android:widgetCategory="home_screen"'),
            reason: f.path);
      }
      String info(String name) =>
          read('android/app/src/main/res/xml/widget_${name}_info.xml');
      void cells(String name, int w, int h) {
        final xml = info(name);
        expect(xml, contains('android:targetCellWidth="$w"'), reason: name);
        expect(xml, contains('android:targetCellHeight="$h"'), reason: name);
        expect(xml, contains('android:resizeMode="horizontal|vertical"'),
            reason: name);
        expect(xml, contains('android:description="@string/widget_'),
            reason: name);
      }

      cells('prayer_night', 4, 2);
      cells('rafiqi', 4, 1);
      cells('dhikr_tasbih', 2, 2);
      cells('qibla_hijri', 2, 2);
      cells('music', 4, 1);
      cells('sadaqah', 4, 1);
      cells('section_shortcuts', 4, 1);
      cells('prayer', 2, 2);
      cells('ramadan', 4, 1);
      cells('shortcuts', 4, 1);
    });

    test('أسماء الويدجت العشر عربية وإنجليزية كاملة', () {
      final ar = read('android/app/src/main/res/values-ar/strings.xml');
      final en = read('android/app/src/main/res/values-en/strings.xml');
      final arDesc =
          read('android/app/src/main/res/values-ar/widget_strings.xml');
      final enDesc =
          read('android/app/src/main/res/values-en/widget_strings.xml');
      for (final name in [
        'prayer_night',
        'rafiqi',
        'dhikr_tasbih',
        'qibla_hijri',
        'music',
        'sadaqah',
        'section_shortcuts',
        'prayer',
        'ramadan',
        'shortcuts',
      ]) {
        expect(ar, contains('widget_${name}_label'), reason: name);
        expect(en, contains('widget_${name}_label'), reason: name);
        expect(arDesc, contains('widget_${name}_desc'), reason: name);
        expect(enDesc, contains('widget_${name}_desc'), reason: name);
      }
      expect(ar, contains('مواقيت اليوم الليلية'));
      expect(ar, contains('ذكر وقتك وسبحة'));
      expect(ar, contains('قبلة وتقويم'));
      expect(ar, contains('اختصارات صوتيات ومعرض ومصحف'));
      // لا أسماء للويدجت المحذوفة.
      for (final gone in [
        'memory',
        'focus',
        'pocket',
        'students',
        'backup',
        'prayer_day',
        'ramadan_night',
        'dhikr_night',
        'adhkar',
        'tasbih',
        'qibla',
        'hijri',
        'wird',
        'verse',
      ]) {
        expect(ar, isNot(contains('widget_${gone}_label')), reason: gone);
        expect(arDesc, isNot(contains('widget_${gone}_desc')), reason: gone);
      }
    });

    test('الصلاة المجمعة بالمقاس المعتمد 340×170 حرفيًا', () {
      final night = read('$kt/ThalabNightWidgets.kt');
      expect(night, contains('class ThalabPrayerNightWidgetReceiver'));
      expect(night, contains('class ThalabSadaqahWidgetReceiver'));
      expect(night, isNot(contains('RamadanNight')));
      expect(night, isNot(contains('DhikrNight')));
      expect(night, contains('"widget_refresh"'));
      expect(night, contains('bindCountdown'));
      expect(night, contains('locationLabel'));
      expect(night, contains('hijriDays'));
      expect(night, contains('الصلاة القادمة ·'));
      // الثعلب الشفاف بلا أي خلفية نهائيًا، والتحديث الدائري معه
      // في العمود الجانبي نفسه كما في التصور المعتمد.
      expect(
        File('android/app/src/main/res/drawable-nodpi/widget_fox.png')
            .existsSync(),
        isTrue,
      );
      final layout =
          read('android/app/src/main/res/layout/widget_prayer_night.xml');
      expect(layout, contains('android:layout_width="46dp"')); // العمود
      expect(layout, contains('android:layout_width="44dp"')); // الثعلب
      expect(layout, contains('android:layout_width="34dp"')); // التحديث
      expect(layout, contains('android:paddingTop="16dp"'));
      expect(layout, contains('android:paddingStart="18dp"'));
      expect(layout, contains('android:layout_marginStart="14dp"'));
      expect(layout, contains('android:textSize="31sp"')); // العدّاد
      expect(layout, contains('android:textSize="14sp"')); // القادمة
      expect(layout, contains('android:textSize="12sp"')); // مدينة/هجري
      expect(layout, contains('<Chronometer'));
      expect(layout, contains('w_side'));
      // العمود الجانبي آخر عنصر في جذر RTL فهو في الشمال فعلًا،
      // والثعلب فوق زر التحديث داخله.
      expect(
        layout.indexOf('w_side'),
        greaterThan(layout.indexOf('w_city')),
      );
      expect(
        layout.indexOf('w_fox'),
        lessThan(layout.indexOf('w_refresh')),
      );
      final foxElement = layout.substring(
        layout.indexOf('w_fox'),
        layout.indexOf('/>', layout.indexOf('w_fox')),
      );
      expect(foxElement, isNot(contains('background')));
      // ست خلايا بلا أيقونات، اسم 11 ووقت 13 عريض.
      expect(layout, isNot(contains('_icon')));
      for (var i = 1; i <= 6; i++) {
        expect(layout, contains('w_c${i}_name'), reason: 'cell $i');
        expect(layout, contains('w_c${i}_time'), reason: 'cell $i');
      }
      final compact = read(
        'android/app/src/main/res/layout/widget_prayer_night_compact.xml',
      );
      expect(compact, contains('w_side'));
      expect(compact, contains('w_fox'));
      expect(compact, contains('w_refresh'));
      // ألوان معتمدة ديناميكية: أربع عائلات حسب الفرض القادم
      // ووضع التطبيق نفسه لا النظام وحده، والنشطة برتقالية.
      expect(night, contains('flutter.app_theme_mode'));
      expect(night, contains('fun appDark'));
      expect(night, contains('fun prayerPalette'));
      for (final family in ['night', 'night2', 'day', 'sunset']) {
        expect(
          File('android/app/src/main/res/drawable/'
                  'widget_prayer_bg_$family.xml')
              .existsSync(),
          isTrue,
          reason: family,
        );
        expect(night, contains('widget_prayer_bg_$family'), reason: family);
      }
      // خلية نشطة لكل أكسنت، مربوطة في الكود لا مورد يتيم.
      final widgetTheme = read('$kt/ThalabWidgetTheme.kt');
      for (final accent in ['fox', 'blue', 'emerald', 'amethyst', 'crimson']) {
        expect(
          File('android/app/src/main/res/drawable/'
                  'widget_cell_on_bg_$accent.xml')
              .existsSync(),
          isTrue,
          reason: accent,
        );
        expect(widgetTheme, contains('widget_cell_on_bg_$accent'),
            reason: accent);
      }
      final widgets = read('$kt/ThalabWidgets.kt');
      expect(widgets, contains('"widget_refresh"'));
    });

    test('المدمجة تعمل: ذكر وسبحة، قبلة وتقويم، رفيقي بورد وآية', () {
      final widgets = read('$kt/ThalabWidgets.kt');
      for (final cls in [
        'ThalabDhikrTasbihWidgetReceiver',
        'ThalabQiblaHijriWidgetReceiver',
        'ThalabRafiqiWidgetReceiver',
        'ThalabMusicWidgetReceiver',
        'ThalabSectionShortcutsWidgetReceiver',
        'ThalabRamadanWidgetReceiver',
        'ThalabShortcutsWidgetReceiver',
      ]) {
        expect(widgets, contains('class $cls'), reason: cls);
      }
      // ذكر وسبحة في ويدجت واحدة: التالي وعدّ باللمس معًا.
      expect(widgets, contains('R.layout.widget_dhikr_tasbih'));
      expect(widgets, contains('"adhkar_next"'));
      expect(widgets, contains('R.id.w_tasbih_tap'));
      expect(widgets, contains('"tasbih_count"'));
      // قبلة وتقويم في ويدجت واحدة: إبرة وهجري وزرا فتح.
      expect(widgets, contains('R.layout.widget_qibla_hijri'));
      expect(widgets, contains('needleBitmap'));
      expect(widgets, contains('"calendar"'));
      // رفيقي تحمل الورد وآية اليوم شارتين بدل ويدجتين منفصلتين.
      expect(widgets, contains('R.id.w_chip_wird'));
      expect(widgets, contains('R.id.w_chip_verse'));
      expect(widgets, contains('R.id.w_dots'));
      // اختصارات الأقسام الثلاثة تحديدًا.
      expect(widgets, contains('R.layout.widget_section_shortcuts'));
      expect(widgets, contains('"gallery"'));
      expect(widgets, contains('"mushaf"'));
    });

    test('المحذوفة بلا بقايا: ذكرى وجيب وطلاب وتركيز ونسخ', () {
      final service = read('lib/home_widgets/widget_snapshot_service.dart');
      // لا استعلام معرض ولا صورة ذكرى في اللقطة؛ القديمة تُمسح.
      expect(service, isNot(contains('photo_manager')));
      expect(service, isNot(contains('PhotoManager')));
      expect(service, contains('_purgeDeletedMemoryThumb'));
      expect(service, isNot(contains("'memory':")));
      expect(service, isNot(contains("'focus':")));
      expect(service, isNot(contains("'students':")));
      expect(service, isNot(contains("'backup':")));
      expect(service, isNot(contains('studentToggles')));
      final widgets = read('$kt/ThalabWidgets.kt');
      for (final gone in [
        'MemoryWidget',
        'PocketWidget',
        'StudentsWidget',
        'FocusWidget',
        'BackupWidget',
        'VerseWidget',
        'WirdWidget',
        'gallery:memories',
        'student_toggle',
      ]) {
        expect(widgets, isNot(contains(gone)), reason: gone);
      }
      final store = read('$kt/ThalabWidgetStore.kt');
      expect(store, isNot(contains('student')));
      final mainActivity = read('$kt/MainActivity.kt');
      expect(mainActivity, contains('"gallery"'));
      expect(mainActivity, isNot(contains('gallery:memories')));
      expect(mainActivity, isNot(contains('"pomodoro')));
      expect(mainActivity, isNot(contains('"pocket"')));
      expect(mainActivity, isNot(contains('"students"')));
      expect(mainActivity, isNot(contains('"backup"')));
      // ملفات المحذوفة غائبة فعلًا.
      for (final path in [
        '$kt/ThalabPrayerDayWidgetReceiver.kt',
        'android/app/src/main/res/layout/widget_memory.xml',
        'android/app/src/main/res/layout/widget_students.xml',
        'android/app/src/main/res/layout/widget_prayer_day.xml',
        'android/app/src/main/res/layout/widget_ramadan_night.xml',
        'android/app/src/main/res/layout/widget_dhikr_night.xml',
        'android/app/src/main/res/xml/widget_memory_info.xml',
        'android/app/src/main/res/xml/widget_pocket_info.xml',
      ]) {
        expect(File(path).existsSync(), isFalse, reason: path);
      }
    });

    test('صدقة باستمرارية حقيقية وآمين من الويدجت', () {
      final service = read('lib/home_widgets/widget_snapshot_service.dart');
      expect(service, contains("'sadaqah': {"));
      expect(service, contains('more_sadaqah_streak_days'));
      expect(service, contains('more_sadaqah_total_days'));
      expect(service, contains('more_sadaqah_last_done_date'));
      expect(service, contains('ameenDelta'));
      final night = read('$kt/ThalabNightWidgets.kt');
      expect(night, contains('sadaqahStreak'));
      expect(night, contains('R.id.w_streak'));
      expect(night, contains('"sadaqah_ameen"'));
      final store = read('$kt/ThalabWidgetStore.kt');
      expect(store, contains('addAmeenDelta'));
      expect(store, contains('ameenDelta'));
      final screen = read('lib/features/more/sadaqah_screen.dart');
      expect(screen, contains('sadaqahEffectiveStreak'));
      expect(screen, isNot(contains('http')));
    });

    test('كتم مرة واحدة وتحديث بالدقيقة لا بالثانية', () {
      final adhan = read('$kt/AdhanSystem.kt');
      expect(adhan, contains('isPrayerMutedOnce'));
      expect(adhan, contains('prayerKey'));
      final updater = read('$kt/ThalabWidgetUpdater.kt');
      expect(updater, contains('add(Calendar.MINUTE, 1)'));
      expect(updater, isNot(contains('add(Calendar.SECOND')));
      for (final cls in [
        'ThalabPrayerNightWidgetReceiver',
        'ThalabRafiqiWidgetReceiver',
        'ThalabDhikrTasbihWidgetReceiver',
        'ThalabQiblaHijriWidgetReceiver',
        'ThalabMusicWidgetReceiver',
        'ThalabSadaqahWidgetReceiver',
        'ThalabSectionShortcutsWidgetReceiver',
        'ThalabPrayerWidgetReceiver',
        'ThalabRamadanWidgetReceiver',
        'ThalabShortcutsWidgetReceiver',
      ]) {
        expect(updater, contains('$cls::class.java'), reason: cls);
      }
    });
  });
}
