import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/settings_map.dart';
import 'package:thalab_app/home_widgets/widget_customization.dart';
import 'package:thalab_app/home_widgets/widget_data.dart';

/// عقد ويدجت «الكحلي العملي» رقم ١ كما اعتمده أحمد: أربع
/// ويدجت عملية فقط وبالحجم الافتراضي نفسه، بلا سبحة وبلا
/// «يومي». الصلاة ٤×٢، الصوتيات ٤×١، الاختصارات ٢×٢،
/// ورمضان ٢×٢. التخصيص قاعدة واحدة كبيرة داخل إعدادات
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

    test('ذكر الوقت وأقرب مناسبة وحالة رمضان', () {
      expect(widgetAdhkarKeyForHour(5), 'istiqaz');
      expect(widgetAdhkarKeyForHour(9), 'sabah');
      expect(widgetAdhkarKeyForHour(16), 'masaa');
      expect(widgetAdhkarKeyForHour(22), 'nawm');
      expect(widgetAdhkarKeyForHour(2), 'nawm');

      final event = widgetNextHijriEvent(DateTime(2026, 12, 17), 0);
      expect(event.id, 'isra');
      expect(event.daysUntil, inInclusiveRange(10, 30));

      final before = widgetRamadanState(DateTime(2026, 12, 17), 0);
      expect(before.inRamadan, isFalse);
      expect(before.daysUntil, greaterThan(30));
      final inside = widgetRamadanState(DateTime(2026, 2, 25), 0);
      expect(inside.inRamadan, isTrue);
      expect(inside.hijriDay, inInclusiveRange(1, 30));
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
        'music:ff',
        'music:rw',
        'qr',
        'sadaqah',
        'rafiqi',
        'adhkar:masaa',
        'verse:94:6',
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
        'vault:open',
        'https://example.com',
        '',
      ]) {
        expect(isWidgetPayload(payload), isFalse, reason: payload);
      }
      expect(widgetPayloadTab('gallery'), 1);
      expect(widgetPayloadTab('music:rw'), 2);
      expect(widgetPayloadTab('more'), 3);
      expect(widgetPayloadTab('qr'), 3);
      expect(widgetPayloadTab('notifications'), 0);
      expect(widgetPayloadTab('prayer'), 0);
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
      expect(custom.shortcuts, [
        'mushaf',
        'adhkar',
        'gallery',
        'more',
      ]);
      expect(WidgetCustomization.shortcutOptions, [
        'mushaf',
        'adhkar',
        'gallery',
        'more',
        'qibla',
        'calendar',
        'qr',
        'music',
        'ramadan',
      ]);
      expect(
        WidgetCustomization.shortcutOptions,
        isNot(contains('tasbih')),
      );
      expect(custom.showFox, isTrue);
      expect(custom.showLocation, isTrue);
      expect(custom.showHijri, isTrue);
      expect(custom.showPrayerIcons, isTrue);
      expect(custom.countdownSeconds, isTrue);
      expect(custom.showAudioProgress, isTrue);
      expect(custom.showShortcutLabels, isTrue);
      expect(custom.showRamadanDua, isTrue);
    });

    test('خيارات التخصيص وتطبيع الاختصارات ولقطتها كاملة', () {
      expect(WidgetCustomization.surfaceOptions, [
        'navy',
        'light',
        'dark',
      ]);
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
  });

  group('عقد الويدجت الأصلي', () {
    const kt = 'android/app/src/main/kotlin/com/au7md/thalab_app';
    const res = 'android/app/src/main/res';

    test('أربع ويدجت فقط في المنتقي وبالأحجام المعتمدة', () {
      final expected = {
        'widget_prayer_info.xml': (
          '4',
          '2',
          '@layout/widget_prayer_wide',
          '@layout/widget_prayer_preview',
        ),
        'widget_music_info.xml': (
          '4',
          '1',
          '@layout/widget_music_strip',
          '@layout/widget_music_preview',
        ),
        'widget_shortcuts_info.xml': (
          '2',
          '2',
          '@layout/widget_shortcuts_square',
          '@layout/widget_shortcuts_preview',
        ),
        'widget_ramadan_info.xml': (
          '2',
          '2',
          '@layout/widget_ramadan_square',
          '@layout/widget_ramadan_preview',
        ),
      };
      for (final entry in expected.entries) {
        final xml = read('$res/xml/${entry.key}');
        expect(
          xml,
          contains(
            'android:targetCellWidth="${entry.value.$1}"',
          ),
          reason: entry.key,
        );
        expect(
          xml,
          contains(
            'android:targetCellHeight="${entry.value.$2}"',
          ),
          reason: entry.key,
        );
        expect(
          xml,
          contains(
            'android:initialLayout="${entry.value.$3}"',
          ),
          reason: entry.key,
        );
        expect(
          xml,
          contains(
            'android:previewLayout="${entry.value.$4}"',
          ),
          reason: entry.key,
        );
        expect(xml, contains('android:widgetCategory="home_screen"'));
        expect(xml, isNot(contains('previewImage')));
      }

      final manifest = read('android/app/src/main/AndroidManifest.xml');
      expect(manifest, contains('ويدجت الشاشة الرئيسية الأربع فقط'));
      expect(manifest, contains('@xml/widget_prayer_info'));
      expect(manifest, contains('@xml/widget_music_info'));
      expect(manifest, contains('@xml/widget_shortcuts_info'));
      expect(manifest, contains('@xml/widget_ramadan_info'));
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
      expect(
        tombstones,
        contains('class ThalabTasbihRingWidgetReceiver'),
      );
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
      expect(
        prayer,
        contains('android:fontFamily="sans-serif-medium"'),
      );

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

      final shortcuts = read('$res/layout/widget_shortcuts_square.xml');
      for (var i = 1; i <= 4; i++) {
        expect(shortcuts, contains('@+id/w_s$i'));
        expect(shortcuts, contains('@+id/w_s${i}_circle'));
        expect(shortcuts, contains('@+id/w_s${i}_icon'));
        expect(shortcuts, contains('@+id/w_s${i}_label'));
      }
      expect(shortcuts, contains('android:textSize="12sp"'));

      final ramadan = read('$res/layout/widget_ramadan_square.xml');
      for (final id in ['w_icon', 'w_big', 'w_body', 'w_sub']) {
        expect(ramadan, contains('@+id/$id'), reason: id);
      }
      expect(ramadan, contains('android:textSize="46sp"'));
      expect(ramadan, contains('android:textSize="16sp"'));
      expect(ramadan, contains('android:textSize="12sp"'));

      for (final preview in [
        'widget_prayer_preview.xml',
        'widget_music_preview.xml',
        'widget_shortcuts_preview.xml',
        'widget_ramadan_preview.xml',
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
      expect(
        theme,
        contains('listOf("mushaf", "adhkar", "gallery", "more")'),
      );
      for (final surface in ['navy', 'light', 'dark']) {
        for (final opacity in ['solid', 'soft', 'translucent']) {
          for (final radius in ['compact', 'balanced', 'round']) {
            final name =
                'widget_navy_surface_${surface}_${opacity}_$radius';
            expect(theme, contains('R.drawable.$name'), reason: name);
            expect(
              File('$res/drawable/$name.xml').existsSync(),
              isTrue,
              reason: name,
            );
          }
        }
        expect(
          File('$res/drawable/widget_navy_cell_$surface.xml')
              .existsSync(),
          isTrue,
        );
        expect(
          File('$res/drawable/widget_navy_cell_on_$surface.xml')
              .existsSync(),
          isTrue,
        );
      }
      for (final accent in ['orange', 'gold', 'teal', 'blue', 'rose']) {
        expect(
          File('$res/drawable/widget_navy_play_$accent.xml')
              .existsSync(),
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

    test('الصلاة والصوتيات والاختصارات ورمضان وظيفية بالتخصيص', () {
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
      expect(widgets, contains('custom.showRamadanDua'));
      expect(widgets, contains('custom.showAudioProgress'));
      expect(widgets, contains('"music_rw"'));
      expect(widgets, contains('"music:rw"'));
      expect(widgets, contains('optLong("updatedAt"'));
      expect(widgets, contains('durationMs'));
      expect(widgets, contains('positionMs'));
      expect(widgets, isNot(contains('tasbih_plus')));

      final snapshot = read(
        'lib/home_widgets/widget_snapshot_service.dart',
      );
      expect(snapshot, contains("'custom': custom.toSnapshot()"));
      expect(snapshot, contains("'hijriDays': hijriDays"));
      expect(snapshot, contains("'positionMs':"));
      expect(snapshot, contains("'durationMs':"));
      expect(snapshot, contains("'updatedAt':"));
    });

    test('قاعدة التخصيص في إعدادات المزيد وقابلة للبحث', () {
      final entry = kSettingsMap.singleWhere(
        (e) => e.id == 'home_widgets',
      );
      expect(entry.section, SettingsSection.appearance);
      expect(
        entry.destination,
        SettingsDestination.widgetCustomization,
      );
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
      expect(screen, contains('copyWith(showRamadanDua: value)'));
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
        contains(
          "'notifications' => const NotificationsHubScreen()",
        ),
      );
      expect(
        main,
        contains(
          "'music:rw' => const _WidgetMusicScreen(rewind: true)",
        ),
      );
      expect(main, contains('music.seekRelative(-10)'));

      final activity = read('$kt/MainActivity.kt');
      expect(activity, contains('"more"'));
      expect(activity, contains('"notifications"'));
      expect(activity, contains('"music:rw"'));
    });
  });
}
