import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/settings_map.dart';
import 'package:thalab_app/home_widgets/widget_customization.dart';
import 'package:thalab_app/home_widgets/widget_data.dart';

/// عقد ويدجت «الكحلي العملي» رقم ١ كما اعتمده أحمد: ثلاث
/// ويدجت عملية في المنتقي وبالحجم الافتراضي نفسه، بلا سبحة
/// وبلا «يومي». الصلاة ٤×٢، الصوتيات ٤×٢ متكاملة بلا فرد
/// يدوي، الاختصارات ٢×٢، ورمضان محذوفة نهائيًا من المنتقي
/// والتخصيص ونسخها الموضوعة ترسم الاختصارات. التخصيص قاعدة
/// واحدة كبيرة داخل إعدادات
/// «المزيد»، وافتراضيها هو التصميم المعتمد حرفيًا.
void main() {
  String read(String path) => File(path).readAsStringSync();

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

    test('ذكر الوقت وأقرب مناسبة', () {
      expect(widgetAdhkarKeyForHour(5), 'istiqaz');
      expect(widgetAdhkarKeyForHour(9), 'sabah');
      expect(widgetAdhkarKeyForHour(16), 'masaa');
      expect(widgetAdhkarKeyForHour(22), 'nawm');
      expect(widgetAdhkarKeyForHour(2), 'nawm');

      final event = widgetNextHijriEvent(DateTime(2026, 12, 17), 0);
      expect(event.id, 'isra');
      expect(event.daysUntil, inInclusiveRange(10, 30));
    });

    test('حمولات الويدجت مغلقة وتشمل المزيد والإشعارات والرجوع', () {
      for (final payload in [
        'prayer',
        'mushaf',
        'wird',
        'khatma',
        'tasbih',
        'qibla',
        'calendar',
        'ramadan',
        'gallery',
        'music',
        'more',
        'notifications',
        'music:play',
        'music:next',
        'music:prev',
        'music:ff',
        'music:rw',
        'qr',
        'sadaqah',
        'rafiqi',
        'adhkar:masaa',
        'verse:94:6',
        'verse:1:7',
        'verse:2:286',
        'verse:114:6',
      ]) {
        expect(isWidgetPayload(payload), isTrue, reason: payload);
      }
      for (final payload in [
        'gallery:memories',
        'pomodoro',
        'pocket',
        'students',
        'backup',
        'adhkar:unknown',
        'verse:999:1',
        'verse:2:999',
        // مشوّهة/ناقصة: كانت ترمي RangeError في شاشة الفتح.
        'verse:',
        'verse:2',
        'verse:a:b',
        'verse:999:999',
        'verse:2:255:extra',
        'verse:0:1',
        'verse:2:0',
        // داخل السقف العام القديم (286) لكن خارج آيات السورة:
        // الشرح 8 آيات، الفاتحة 7، الناس 6، البقرة 286.
        'verse:94:9',
        'verse:1:8',
        'verse:1:286',
        'verse:114:7',
        'verse:2:287',
        'vault:open',
        'https://example.com',
        '',
      ]) {
        expect(isWidgetPayload(payload), isFalse, reason: payload);
      }
      expect(widgetPayloadTab('gallery'), 1);
      expect(widgetPayloadTab('music:prev'), 2);
      expect(widgetPayloadTab('music:next'), 2);
      expect(widgetPayloadTab('more'), 3);
      expect(widgetPayloadTab('qr'), 3);
      expect(widgetPayloadTab('notifications'), 0);
      expect(widgetPayloadTab('prayer'), 0);
    });

    test('parseVersePayload يرجع المرجع الصالح وحده بلا رمي', () {
      expect(parseVersePayload('verse:94:6'), (94, 6));
      expect(parseVersePayload('verse:2:286'), (2, 286));
      for (final payload in [
        'verse:',
        'verse:2',
        'verse:a:b',
        'verse:999:999',
        'verse:94:9',
        'verse:1:286',
        'mushaf',
        '',
      ]) {
        expect(parseVersePayload(payload), isNull, reason: payload);
      }
    });

    test('افتراضي التخصيص هو الكحلي المعتمد بلا سبحة', () {
      const custom = WidgetCustomization();
      expect(custom.surface, 'navy');
      expect(custom.opacity, 'solid');
      expect(custom.accent, 'orange');
      expect(custom.radius, 'balanced');
      expect(custom.radiusDp, 26);
      expect(custom.textSize, 'balanced');
      expect(custom.textScale, 1);
      expect(custom.surfaceAlpha, 1);
      expect(custom.accentColor.toARGB32(), 0xFFF2A65A);
      expect(custom.palette.start.toARGB32(), 0xFF1D2C4D);
      expect(custom.palette.end.toARGB32(), 0xFF14213D);
      expect(custom.palette.ink.toARGB32(), 0xFFFFFFFF);
      expect(custom.palette.muted.toARGB32(), 0xFFC7D2E8);
      expect(custom.shortcuts, ['mushaf', 'adhkar', 'gallery', 'more']);
      expect(WidgetCustomization.shortcutOptions, [
        'mushaf',
        'adhkar',
        'gallery',
        'more',
        'qibla',
        'calendar',
        'qr',
        'music',
      ]);
      expect(WidgetCustomization.shortcutOptions, isNot(contains('tasbih')));
      expect(custom.showFox, isTrue);
      expect(custom.showLocation, isTrue);
      expect(custom.showHijri, isTrue);
      expect(custom.showPrayerIcons, isTrue);
      expect(custom.countdownSeconds, isTrue);
      expect(custom.showAudioProgress, isTrue);
      expect(custom.showShortcutLabels, isTrue);
    });

    test('خيارات التخصيص وتطبيع الاختصارات ولقطتها كاملة', () {
      expect(WidgetCustomization.surfaceOptions, ['navy', 'light', 'dark']);
      expect(WidgetCustomization.opacityOptions, [
        'solid',
        'soft',
        'translucent',
      ]);
      expect(WidgetCustomization.accentOptions, [
        'orange',
        'gold',
        'teal',
        'blue',
        'rose',
        'purple',
      ]);
      expect(WidgetCustomization.radiusOptions, [
        'compact',
        'balanced',
        'round',
      ]);
      expect(WidgetCustomization.textSizeOptions, [
        'compact',
        'balanced',
        'large',
      ]);
      expect(
        WidgetCustomization.normalizeShortcuts([
          'tasbih',
          'qibla',
          'qibla',
          null,
          'bogus',
          'music',
        ]),
        ['qibla', 'music', 'mushaf', 'adhkar'],
      );
      expect(WidgetCustomization.normalizeShortcuts([]), [
        'mushaf',
        'adhkar',
        'gallery',
        'more',
      ]);

      const light = WidgetCustomization(
        surface: 'light',
        opacity: 'translucent',
        accent: 'teal',
        radius: 'round',
        textSize: 'large',
      );
      expect(light.radiusDp, 34);
      expect(light.surfaceAlpha, 0.84);
      expect(light.textScale, 1.08);
      expect(light.palette.ink.toARGB32(), 0xFF14213D);
      expect(light.toSnapshot()['surface'], 'light');
      expect(light.toSnapshot()['shortcuts'], [
        'mushaf',
        'adhkar',
        'gallery',
        'more',
      ]);
    });

    test('لمسة الويدجت تتبع لون التطبيق والرجوع للكحلي دقيق', () async {
      expect(WidgetCustomization.accentForAppPreset('emerald'), 'teal');
      expect(WidgetCustomization.accentForAppPreset('royalBlue'), 'blue');
      expect(WidgetCustomization.accentForAppPreset('amethyst'), 'purple');
      expect(WidgetCustomization.accentForAppPreset('crimson'), 'rose');
      expect(WidgetCustomization.accentForAppPreset('foxOrange'), 'orange');

      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({
        'widget_custom_surface': 'light',
        'widget_custom_accent': 'orange',
        'widget_custom_shortcuts': ['ramadan', 'qibla', 'music', 'qr'],
      });
      // مزامنة مرة واحدة لمن اختار الأخضر قبلها، ورمضان
      // المحفوظة في الاختصارات تسقط بالتطبيع.
      await WidgetCustomization.syncAccentFromAppPreset('emerald');
      var custom = await WidgetCustomization.load();
      expect(custom.accent, 'teal');
      expect(custom.shortcuts, isNot(contains('ramadan')));
      expect(custom.shortcuts.length, 4);
      // بلا قوة لا تتجاوز تخصيصًا يدويًا لاحقًا.
      await custom.copyWith(accent: 'gold').save();
      await WidgetCustomization.syncAccentFromAppPreset('royalBlue');
      custom = await WidgetCustomization.load();
      expect(custom.accent, 'gold');
      // تأكيد لون تطبيق جديد يفرض المزامنة فورًا.
      await WidgetCustomization.syncAccentFromAppPreset(
        'royalBlue',
        force: true,
      );
      custom = await WidgetCustomization.load();
      expect(custom.accent, 'blue');
      // الرجوع للكحلي المعتمد حرفيًا ولا تعيد المزامنة تلوينه.
      custom = await WidgetCustomization.reset();
      expect(custom.surface, 'navy');
      expect(custom.opacity, 'solid');
      expect(custom.accent, 'orange');
      expect(custom.radius, 'balanced');
      expect(custom.textSize, 'balanced');
      expect(custom.shortcuts, ['mushaf', 'adhkar', 'gallery', 'more']);
      await WidgetCustomization.syncAccentFromAppPreset('emerald');
      custom = await WidgetCustomization.load();
      expect(custom.accent, 'orange');
    });
  });

  group('عقد الويدجت الأصلي', () {
    const kt = 'android/app/src/main/kotlin/com/au7md/thalab_app';
    const res = 'android/app/src/main/res';

    test('ثلاث ويدجت في المنتقي ورمضان محذوفة نهائيًا', () {
      final expected = {
        'widget_prayer_info.xml': (
          '4',
          '2',
          '@layout/widget_prayer_wide',
          '@layout/widget_prayer_preview',
        ),
        'widget_music_info.xml': (
          '4',
          '2',
          '@layout/widget_music_wide',
          '@layout/widget_music_preview',
        ),
        'widget_shortcuts_info.xml': (
          '2',
          '2',
          '@layout/widget_shortcuts_square',
          '@layout/widget_shortcuts_preview',
        ),
      };
      for (final entry in expected.entries) {
        final xml = read('$res/xml/${entry.key}');
        expect(
          xml,
          contains('android:targetCellWidth="${entry.value.$1}"'),
          reason: entry.key,
        );
        expect(
          xml,
          contains('android:targetCellHeight="${entry.value.$2}"'),
          reason: entry.key,
        );
        expect(
          xml,
          contains('android:initialLayout="${entry.value.$3}"'),
          reason: entry.key,
        );
        expect(
          xml,
          contains('android:previewLayout="${entry.value.$4}"'),
          reason: entry.key,
        );
        expect(xml, contains('android:widgetCategory="home_screen"'));
        expect(xml, isNot(contains('previewImage')));
      }

      // الصوتيات: افتراضي متكامل وحدود دنيا/قصوى عملية، فلا
      // مضغوطة عند الوضع ولا فراغ ميت عند التمديد.
      final musicInfo = read('$res/xml/widget_music_info.xml');
      expect(musicInfo, contains('android:minWidth="250dp"'));
      expect(musicInfo, contains('android:minHeight="110dp"'));
      expect(musicInfo, contains('android:minResizeWidth="250dp"'));
      expect(musicInfo, contains('android:minResizeHeight="76dp"'));
      expect(musicInfo, contains('android:maxResizeWidth="420dp"'));
      expect(musicInfo, contains('android:maxResizeHeight="260dp"'));
      final prayerInfo = read('$res/xml/widget_prayer_info.xml');
      expect(prayerInfo, contains('android:maxResizeWidth="460dp"'));
      expect(prayerInfo, contains('android:maxResizeHeight="260dp"'));

      // رمضان محذوفة نهائيًا: لا معلومات مزوّد ولا تخطيط ولا
      // تخصيص، ونسخها الموضوعة ترسم الاختصارات عبر tombstone
      // بنفس اسم الصنف ومعلومات keyguard فلا خطأ تحميل.
      expect(File('$res/xml/widget_ramadan_info.xml').existsSync(), isFalse);
      expect(
        File('$res/xml/widget_legacy_ramadan_info.xml').existsSync(),
        isFalse,
      );
      expect(
        File('$res/layout/widget_ramadan_square.xml').existsSync(),
        isFalse,
      );
      final widgetsKt = read('$kt/ThalabWidgets.kt');
      expect(widgetsKt, isNot(contains('class ThalabRamadanWidgetReceiver')));
      expect(widgetsKt, isNot(contains('showRamadanDua')));
      final tombstonesKt = read('$kt/ThalabWidgetTombstones.kt');
      expect(tombstonesKt, contains('class ThalabRamadanWidgetReceiver'));
      expect(tombstonesKt, contains('class ThalabRamadanNightWidgetReceiver'));

      final manifest = read('android/app/src/main/AndroidManifest.xml');
      expect(manifest, contains('رمضان محذوفة نهائيًا'));
      expect(manifest, contains('ThalabRamadanWidgetReceiver'));
      expect(manifest, contains('@xml/widget_prayer_info'));
      expect(manifest, contains('@xml/widget_music_info'));
      expect(manifest, contains('@xml/widget_shortcuts_info'));
      expect(manifest, isNot(contains('@xml/widget_ramadan_info')));
      expect(manifest, isNot(contains('@xml/widget_tasbih_info')));
      // نسخة سبحة قديمة على اللانشر لا تنكسر ولا تظهر في
      // المنتقي: نفس اسم المزوّد، عنوان الاختصارات، ومعلومات
      // keyguard ترسم الاختصارات.
      expect(manifest, contains('ThalabTasbihRingWidgetReceiver'));
      expect(manifest, contains('@xml/widget_legacy_shortcuts_info'));
      final legacy = read('$res/xml/widget_legacy_shortcuts_info.xml');
      expect(legacy, contains('android:widgetCategory="keyguard"'));
      expect(legacy, contains('@layout/widget_shortcuts_square'));

      final tombstones = read('$kt/ThalabWidgetTombstones.kt');
      expect(tombstones, contains('class ThalabTasbihRingWidgetReceiver'));
      expect(tombstones, contains('class ThalabRafiqiWidgetReceiver'));
      final updater = read('$kt/ThalabWidgetUpdater.kt');
      expect(updater, contains('ThalabTasbihRingWidgetReceiver::class.java'));
      expect(updater, contains('ThalabRafiqiWidgetReceiver::class.java'));
    });

    test('تخطيطات المعتمد والمعاينة بمحتوى وخطوط متناسقة', () {
      final prayer = read('$res/layout/widget_prayer_wide.xml');
      for (final id in [
        'w_root',
        'w_fox',
        'w_next_label',
        'w_chrono',
        'w_countdown_text',
        'w_bell',
        'w_refresh',
        'w_location_row',
        'w_location',
        'w_hijri',
      ]) {
        expect(prayer, contains('@+id/$id'), reason: id);
      }
      for (var i = 1; i <= 6; i++) {
        expect(prayer, contains('@+id/w_c$i'));
        expect(prayer, contains('@+id/w_c${i}_icon'));
        expect(prayer, contains('@+id/w_c${i}_name'));
        expect(prayer, contains('@+id/w_c${i}_time'));
      }
      expect(prayer, contains('android:textSize="42sp"'));
      expect(prayer, contains('android:textSize="16sp"'));
      expect(prayer, contains('android:textSize="14sp"'));
      expect(prayer, contains('android:textSize="13sp"'));
      expect(prayer, contains('android:textSize="12.5sp"'));
      expect(prayer, contains('android:fontFamily="sans-serif"'));
      expect(prayer, contains('android:fontFamily="sans-serif-medium"'));
      // لا فراغ أوسط: فاصل الوزن محذوف والمحتوى متمركز، فتصغر
      // البطاقة بدل أن يبقى فراغ أحمر بين العدّاد والمواقيت.
      expect(
        prayer,
        isNot(contains('android:layout_height="0dp" android:layout_weight')),
      );
      expect(prayer, contains('android:gravity="center_vertical"'));
      // الاتجاه بلغة التطبيق: نسخة عربية RTL كاملة (الفجر أول
      // عنصر فيبدأ يمينًا) والعدّاد يبقى LTR داخليًا بلا قلب أرقام.
      final prayerRtl = read('$res/layout/widget_prayer_wide_rtl.xml');
      expect(prayerRtl, contains('android:layoutDirection="rtl"'));
      expect(prayerRtl, contains('android:layoutDirection="ltr"'));
      expect(
        prayerRtl.indexOf('@+id/w_c1'),
        lessThan(prayerRtl.indexOf('@+id/w_c6')),
      );
      expect(
        prayerRtl.indexOf('@+id/w_fox'),
        lessThan(prayerRtl.indexOf('@+id/w_bell')),
      );
      for (final rtlLayout in [
        'widget_prayer_square_rtl.xml',
        'widget_prayer_strip_rtl.xml',
        'widget_music_wide_rtl.xml',
        'widget_music_square_rtl.xml',
        'widget_music_strip_rtl.xml',
      ]) {
        expect(
          read('$res/layout/$rtlLayout'),
          contains('android:layoutDirection="rtl"'),
          reason: rtlLayout,
        );
      }
      // معاينتا المنتقي باتجاه نظام RTL أيضًا.
      for (final preview in [
        'widget_prayer_preview.xml',
        'widget_music_preview.xml',
      ]) {
        expect(
          read('$res/layout-ldrtl/$preview'),
          contains('android:layoutDirection="rtl"'),
          reason: preview,
        );
      }

      final music = read('$res/layout/widget_music_strip.xml');
      for (final id in [
        'w_cover',
        'w_cover_icon',
        'w_body',
        'w_sub',
        'w_progress',
        'w_prev',
        'w_action',
        'w_play_bg',
        'w_play_icon',
        'w_next',
      ]) {
        expect(music, contains('@+id/$id'), reason: id);
      }
      expect(music, contains('android:textSize="16sp"'));
      expect(music, contains('android:textSize="12.5sp"'));
      expect(music, contains('android:contentDescription="Previous track"'));
      expect(music, contains('android:contentDescription="Next track"'));
      expect(music, isNot(contains('10 seconds')));

      // الواسعة الافتراضية متكاملة بلا فاصل فراغ: غلاف وعنوان
      // وتقدم ووقتان وأزرار في بطاقة واحدة متمركزة.
      final musicWide = read('$res/layout/widget_music_wide.xml');
      for (final id in [
        'w_cover',
        'w_body',
        'w_sub',
        'w_fox',
        'w_progress',
        'w_pos',
        'w_dur',
        'w_prev',
        'w_action',
        'w_next',
      ]) {
        expect(musicWide, contains('@+id/$id'), reason: id);
      }
      expect(
        musicWide,
        isNot(contains('android:layout_height="0dp" android:layout_weight')),
      );
      expect(musicWide, contains('android:gravity="center_vertical"'));
      // معاينة المنتقي نفس البطاقة المتكاملة بمحتوى عينة.
      final musicPreview = read('$res/layout/widget_music_preview.xml');
      for (final sample in [
        '@string/widget_track_sample',
        '@string/widget_artist_sample',
        '@string/widget_pos_sample',
        '@string/widget_dur_sample',
        '@drawable/widget_fox',
        '@drawable/widget_navy_ic_prev_ltr',
        '@drawable/widget_navy_ic_next_ltr',
      ]) {
        expect(musicPreview, contains(sample), reason: sample);
      }
      final musicPreviewRtl = read(
        '$res/layout-ldrtl/widget_music_preview.xml',
      );
      expect(musicPreviewRtl, contains('@drawable/widget_navy_ic_prev"'));
      expect(musicPreviewRtl, contains('@drawable/widget_navy_ic_next"'));

      final shortcuts = read('$res/layout/widget_shortcuts_square.xml');
      for (var i = 1; i <= 4; i++) {
        expect(shortcuts, contains('@+id/w_s$i'));
        expect(shortcuts, contains('@+id/w_s${i}_circle'));
        expect(shortcuts, contains('@+id/w_s${i}_icon'));
        expect(shortcuts, contains('@+id/w_s${i}_label'));
      }
      expect(shortcuts, contains('android:textSize="12sp"'));

      for (final preview in [
        'widget_prayer_preview.xml',
        'widget_music_preview.xml',
        'widget_shortcuts_preview.xml',
      ]) {
        final xml = read('$res/layout/$preview');
        expect(xml, contains('@drawable/widget_navy_surface'));
        expect(xml, contains('@string/'), reason: preview);
        expect(xml, isNot(contains('widget_glass')), reason: preview);
      }
    });

    test('موارد الكحلي والفاتح والداكن والتخصيص صريحة بلا زجاج', () {
      final theme = read('$kt/ThalabWidgetTheme.kt');
      expect(theme, contains('data class ThalabWidgetCustom'));
      expect(theme, contains('val surface: String = "navy"'));
      expect(theme, contains('listOf("mushaf", "adhkar", "gallery", "more")'));
      for (final surface in ['navy', 'light', 'dark']) {
        for (final opacity in ['solid', 'soft', 'translucent']) {
          for (final radius in ['compact', 'balanced', 'round']) {
            final name = 'widget_navy_surface_${surface}_${opacity}_$radius';
            expect(theme, contains('R.drawable.$name'), reason: name);
            expect(
              File('$res/drawable/$name.xml').existsSync(),
              isTrue,
              reason: name,
            );
          }
        }
        expect(
          File('$res/drawable/widget_navy_cell_$surface.xml').existsSync(),
          isTrue,
        );
        expect(
          File('$res/drawable/widget_navy_cell_on_$surface.xml').existsSync(),
          isTrue,
        );
      }
      for (final accent in [
        'orange',
        'gold',
        'teal',
        'blue',
        'rose',
        'purple',
      ]) {
        expect(
          File('$res/drawable/widget_navy_play_$accent.xml').existsSync(),
          isTrue,
        );
      }
      expect(theme, isNot(contains('getIdentifier')));
      expect(theme, contains('setTextViewTextSize'));
      expect(theme, contains('setColorFilter'));

      final active = [
        read('$kt/ThalabWidgetTheme.kt'),
        read('$kt/ThalabPrayerCombinedWidget.kt'),
        read('$kt/ThalabWidgets.kt'),
        read('$kt/ThalabWidgetUpdater.kt'),
        read('lib/home_widgets/widget_data.dart'),
        read('lib/home_widgets/widget_customization.dart'),
      ].join('\n');
      expect(active, isNot(contains('widget_glass')));
      expect(active, isNot(contains('widget_tasbih')));
      expect(active, isNot(contains('prayerWidget')));
    });

    test('الصلاة والصوتيات والاختصارات وظيفية بالتخصيص', () {
      final prayer = read('$kt/ThalabPrayerCombinedWidget.kt');
      expect(prayer, contains('ThalabWidgetTheme.custom(context)'));
      expect(prayer, contains('"notifications"'));
      expect(prayer, contains('"widget_refresh"'));
      expect(prayer, contains('custom.showFox'));
      expect(prayer, contains('custom.showLocation'));
      expect(prayer, contains('custom.showHijri'));
      expect(prayer, contains('custom.showPrayerIcons'));
      expect(prayer, contains('custom.countdownSeconds'));
      expect(prayer, contains('optJSONArray("hijriDays")'));
      expect(prayer, contains('cellResource(custom, active)'));

      final widgets = read('$kt/ThalabWidgets.kt');
      expect(widgets, contains('custom.shortcuts[i]'));
      expect(widgets, contains('custom.showShortcutLabels'));
      expect(widgets, isNot(contains('showRamadanDua')));
      expect(widgets, contains('custom.showAudioProgress'));
      // زرا يمين/يسار التشغيل: مقطع تالٍ/سابق فعلي عبر جلسة
      // الوسائط، لا تقديم/إرجاع وقت من الويدجت.
      expect(widgets, contains('"music_next"'));
      expect(widgets, contains('"music_prev"'));
      expect(widgets, contains('"THALAB_MEDIA_NEXT"'));
      expect(widgets, contains('"THALAB_MEDIA_PREV"'));
      expect(widgets, contains('"music:next"'));
      expect(widgets, contains('"music:prev"'));
      expect(widgets, contains('المقطع السابق'));
      expect(widgets, contains('المقطع التالي'));
      expect(widgets, isNot(contains('THALAB_MEDIA_FAST_FORWARD')));
      expect(widgets, isNot(contains('THALAB_MEDIA_REWIND')));
      expect(widgets, contains('wideMinHeight = 165'));
      expect(widgets, contains('R.layout.widget_music_wide_rtl'));
      expect(widgets, contains('optLong("updatedAt"'));
      expect(widgets, contains('durationMs'));
      expect(widgets, contains('positionMs'));
      expect(widgets, isNot(contains('tasbih_plus')));

      // عتبة الواسعة في الثيم والصلاة، واتجاه الصلاة بلغة التطبيق.
      final themeKt = read('$kt/ThalabWidgetTheme.kt');
      expect(themeKt, contains('wideMinHeight'));
      expect(prayer, contains('wideMinHeight = 165'));
      expect(prayer, contains('R.layout.widget_prayer_wide_rtl'));
      expect(prayer, contains('ThalabLocale.isEnglish(context)'));

      // جلسة الوسائط: السابق مقطع فعلي حتى منتصف المقطع.
      final media = read('lib/features/music/music_controller_media.dart');
      expect(media, contains('previous(forceTrack: true)'));
      final playback = read(
        'lib/features/music/music_controller_playback.dart',
      );
      expect(playback, contains('previous({bool forceTrack = false})'));

      final snapshot = read('lib/home_widgets/widget_snapshot_service.dart');
      expect(snapshot, contains("'custom': custom.toSnapshot()"));
      expect(snapshot, contains("'hijriDays': hijriDays"));
      expect(snapshot, contains("'positionMs':"));
      expect(snapshot, contains("'durationMs':"));
      expect(snapshot, contains("'updatedAt':"));
    });

    test('قاعدة التخصيص في إعدادات المزيد وقابلة للبحث', () {
      final entry = kSettingsMap.singleWhere((e) => e.id == 'home_widgets');
      expect(entry.section, SettingsSection.appearance);
      expect(entry.destination, SettingsDestination.widgetCustomization);
      List<String> ids(String query) => searchSettingsMap(
        query,
        displayTextOf: (e) => e.id,
      ).map((e) => e.id).toList();
      expect(ids('ويدجت'), contains('home_widgets'));
      expect(ids('الشاشة الرئيسية'), contains('home_widgets'));
      expect(ids('widgets'), contains('home_widgets'));
      expect(ids('home screen'), contains('home_widgets'));

      final settings = read(
        'lib/features/more/system/app_settings_screen.dart',
      );
      expect(settings, contains('settingsWidgetsTitle'));
      expect(settings, contains('WidgetCustomizationScreen'));
      expect(settings, contains('Icons.widgets_rounded'));

      final screen = read(
        'lib/features/more/system/widget_customization_screen.dart',
      );
      expect(screen, contains('class WidgetCustomizationScreen'));
      expect(screen, contains('WidgetCustomization.load()'));
      expect(screen, contains('copyWith(surface: value)'));
      expect(screen, contains('copyWith(opacity: value)'));
      expect(screen, contains('copyWith(accent: value)'));
      expect(screen, contains('copyWith(radius: value)'));
      expect(screen, contains('copyWith(textSize: value)'));
      expect(screen, contains('copyWith(showFox: value)'));
      expect(screen, contains('copyWith(countdownSeconds: value)'));
      expect(screen, isNot(contains('showRamadanDua')));
      expect(screen, isNot(contains('_ramadanCard')));
      expect(screen, contains('foxTransparentAsset'));

      final prayerSettings = [
        read('lib/features/rafiq/prayer_times_settings_sheet.dart'),
        read('lib/features/rafiq/prayer_times_widget_prefs.dart'),
        read('lib/features/rafiq/prayer_times_location.dart'),
        read('lib/features/rafiq/prayer_times_screen.dart'),
      ].join('\n');
      expect(prayerSettings, contains('WidgetCustomizationScreen'));
      expect(prayerSettings, isNot(contains('prayerWidget')));
      expect(prayerSettings, isNot(contains('_widgetShortcut')));
      expect(prayerSettings, isNot(contains('_widgetStyle')));

      final main = read('lib/main.dart');
      expect(main, contains("'more' => const MoreHubScreen()"));
      expect(
        main,
        contains("'notifications' => const NotificationsHubScreen()"),
      );
      expect(
        main,
        contains("'music:next' => const _WidgetMusicScreen(nextTrack: true)"),
      );
      expect(
        main,
        contains(
          "'music:prev' => const _WidgetMusicScreen(previousTrack: true)",
        ),
      );
      expect(main, contains('music.next()'));
      expect(main, contains('music.previous(forceTrack: true)'));

      final activity = read('$kt/MainActivity.kt');
      expect(activity, contains('"more"'));
      expect(activity, contains('"notifications"'));
      expect(activity, contains('"music:next"'));
      expect(activity, contains('"music:prev"'));
      // جلسة الوسائط تعلن وتستقبل تخطي المقطع فعلًا.
      expect(activity, contains('PlaybackState.ACTION_SKIP_TO_NEXT'));
      expect(activity, contains('PlaybackState.ACTION_SKIP_TO_PREVIOUS'));
      expect(activity, contains('override fun onSkipToNext()'));
      expect(activity, contains('override fun onSkipToPrevious()'));
    });
  });
}
