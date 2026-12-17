import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/home_widgets/widget_data.dart';

/// ويدجت الشاشة الرئيسية الـ21: منطق نقي + عقد أصلي (مانيفست،
/// مقاسات، وجهات مغلقة، خصوصية الجيب والذكرى، كتم مرة واحدة).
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
      // 17 ديسمبر 2026 في رجب 1448، فالأقرب الإسراء والمعراج
      // (27 رجب) بعد نحو ثلاثة أسابيع.
      final event = widgetNextHijriEvent(DateTime(2026, 12, 17), 0);
      expect(event.id, 'isra');
      expect(event.daysUntil, inInclusiveRange(10, 30));
    });

    test('حالة رمضان قبل الشهر وداخله', () {
      final before = widgetRamadanState(DateTime(2026, 12, 17), 0);
      expect(before.inRamadan, isFalse);
      expect(before.daysUntil, greaterThan(30));
      // رمضان 1447 بدأ حسابيًا حول 18 فبراير 2026.
      final inside = widgetRamadanState(DateTime(2026, 2, 25), 0);
      expect(inside.inRamadan, isTrue);
      expect(inside.hijriDay, inInclusiveRange(1, 30));
    });

    test('خطوة رفيقي الجاية أول غير منجزة', () {
      expect(widgetRafiqiNextStep([true, false, false]), 1);
      expect(widgetRafiqiNextStep([true, true]), -1);
      expect(widgetRafiqiNextStep([false]), 0);
    });

    test('حمولات الويدجت قائمة مغلقة وتبويباتها صحيحة', () {
      for (final payload in [
        'prayer',
        'wird',
        'adhkar:masaa',
        'verse:94:6',
        'gallery:memories',
        'music:play',
        'pomodoro:start',
        'pocket',
        'qr',
        'students',
        'backup',
        'rafiqi',
        'sadaqah',
      ]) {
        expect(isWidgetPayload(payload), isTrue, reason: payload);
      }
      for (final payload in [
        'adhkar:unknown',
        'verse:999:1',
        'verse:2:999',
        'vault:open',
        'https://example.com',
        '',
      ]) {
        expect(isWidgetPayload(payload), isFalse, reason: payload);
      }
      expect(widgetPayloadTab('gallery:memories'), 1);
      expect(widgetPayloadTab('music'), 2);
      expect(widgetPayloadTab('pocket'), 3);
      expect(widgetPayloadTab('sadaqah'), 3);
      expect(widgetPayloadTab('prayer'), 0);
    });
  });

  group('عقد الويدجت الأصلي', () {
    String read(String path) => File(path).readAsStringSync();

    test('21 ويدجت مسجلة في المانيفست بملفات تعريف ومقاسات', () {
      final manifest = read('android/app/src/main/AndroidManifest.xml');
      final receivers = RegExp(
        r'android:name="com\.au7md\.thalab_app\.(Thalab\w+WidgetReceiver)"',
      ).allMatches(manifest).map((m) => m.group(1)).toSet();
      expect(receivers.length, 21, reason: '$receivers');
      final infos = Directory('android/app/src/main/res/xml')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('widget_') && f.path.contains('_info'))
          .toList();
      expect(infos.length, 21);
      for (final info in infos) {
        final xml = info.readAsStringSync();
        expect(xml, contains('android:resizeMode="horizontal|vertical"'),
            reason: info.path);
        expect(xml, contains('android:targetCellWidth='), reason: info.path);
        expect(xml, contains('android:description="@string/widget_'),
            reason: info.path);
      }
    });

    test('أسماء الويدجت عربية وإنجليزية كاملة', () {
      final ar = read('android/app/src/main/res/values-ar/strings.xml');
      final en = read('android/app/src/main/res/values-en/strings.xml');
      final arDesc =
          read('android/app/src/main/res/values-ar/widget_strings.xml');
      final enDesc =
          read('android/app/src/main/res/values-en/widget_strings.xml');
      for (final name in [
        'adhkar',
        'wird',
        'tasbih',
        'qibla',
        'hijri',
        'ramadan',
        'memory',
        'music',
        'focus',
        'pocket',
        'shortcuts',
        'students',
        'verse',
        'backup',
        'rafiqi',
        'prayer_night',
        'ramadan_night',
        'dhikr_night',
        'sadaqah',
      ]) {
        expect(ar, contains('widget_${name}_label'), reason: name);
        expect(en, contains('widget_${name}_label'), reason: name);
        expect(arDesc, contains('widget_${name}_desc'), reason: name);
        expect(enDesc, contains('widget_${name}_desc'), reason: name);
      }
      expect(ar, contains('الصوتيات'));
    });

    test('الجيب لا يكشف محتوى والذكرى بلا صور مخفية', () {
      final widgets = read(
        'android/app/src/main/kotlin/com/au7md/thalab_app/ThalabWidgets.kt',
      );
      final pocket = widgets.substring(
        widgets.indexOf('class ThalabPocketWidgetReceiver'),
        widgets.indexOf('class ThalabShortcutsWidgetReceiver'),
      );
      expect(pocket, contains('مقفل'));
      expect(pocket, isNot(contains('snapshot')));
      expect(pocket, isNot(contains('count')));
      final service = read('lib/home_widgets/widget_snapshot_service.dart');
      expect(service, contains('includeHiddenAssets: false'));
      expect(service, contains('getPermissionState'));
      expect(service, isNot(contains('requestPermissionExtend')));
    });

    test('كتم مرة واحدة يفحصه مستقبل الأذان نفسه', () {
      final adhan = read(
        'android/app/src/main/kotlin/com/au7md/thalab_app/AdhanSystem.kt',
      );
      expect(adhan, contains('isPrayerMutedOnce'));
      expect(adhan, contains('prayerKey'));
      final service = read('lib/core/rafiq_notifications_service.dart');
      expect(service, contains("'prayerKey': key"));
    });

    test('تحديث بالدقيقة لا بالثانية ووجهات مغلقة أصلية', () {
      final updater = read(
        'android/app/src/main/kotlin/com/au7md/thalab_app/'
        'ThalabWidgetUpdater.kt',
      );
      expect(updater, contains('add(Calendar.MINUTE, 1)'));
      expect(updater, isNot(contains('add(Calendar.SECOND')));
      final mainActivity = read(
        'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
      );
      expect(mainActivity, contains('"gallery:memories"'));
      expect(mainActivity, contains('"pomodoro:start"'));
      expect(mainActivity, contains('verseOk'));
    });

    test('حزمة ليلية عريضة: عدّاد كبير وستة مواقيت وصدقة صادقة', () {
      final night = read(
        'android/app/src/main/kotlin/com/au7md/thalab_app/'
        'ThalabNightWidgets.kt',
      );
      for (final cls in [
        'ThalabPrayerNightWidgetReceiver',
        'ThalabRamadanNightWidgetReceiver',
        'ThalabDhikrNightWidgetReceiver',
        'ThalabSadaqahWidgetReceiver',
      ]) {
        expect(night, contains('class $cls'), reason: cls);
      }
      // العدّاد الكبير Chronometer نظامي، والنشطة مميزة، والمدينة
      // والهجري من اللقطة الحقيقية لا من نص ثابت.
      expect(night, contains('bindCountdown'));
      expect(night, contains('widget_night_chip_bg'));
      expect(night, contains('locationLabel'));
      expect(night, contains('hijriDays'));
      expect(night, contains('widget_prayer_night_compact'));
      final layout = read(
        'android/app/src/main/res/layout/widget_prayer_night.xml',
      );
      expect(layout, contains('<Chronometer'));
      expect(layout, contains('widget_night_bg'));
      for (var i = 1; i <= 6; i++) {
        expect(layout, contains('w_c${i}_icon'), reason: 'col $i');
        expect(layout, contains('w_c${i}_time'), reason: 'col $i');
      }
      final updater = read(
        'android/app/src/main/kotlin/com/au7md/thalab_app/'
        'ThalabWidgetUpdater.kt',
      );
      expect(updater, contains('ThalabPrayerNightWidgetReceiver::class.java'));
      expect(updater, contains('ThalabSadaqahWidgetReceiver::class.java'));
      // صدقة جارية: دعوة وعدّاد محلي فقط، بلا تبرعات وهمية.
      final service = read('lib/home_widgets/widget_snapshot_service.dart');
      expect(service, contains("'sadaqah': {"));
      expect(service, contains('sadaqah_dua_count'));
      final screen = read('lib/features/more/sadaqah_screen.dart');
      expect(screen, contains('developerDuaTitle'));
      expect(screen, contains('incrementDua'));
      expect(screen, isNot(contains('http')));
      final mainActivity = read(
        'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
      );
      expect(mainActivity, contains('"sadaqah"'));
    });
  });
}
