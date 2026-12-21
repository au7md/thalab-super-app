import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/motion.dart';
import 'package:thalab_app/core/ui_kit.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

/// شريحة الأداء C: فصل مزامنة الإشعارات عن الحفظ والخروج،
/// عزل عدّاد الرئيسية، حركة دخول سريعة بسقف تتابع، مصحف أخف،
/// وتقليص حجم آمن — عقود مصدر وسلوك حتى لا ترجع التهنيجة.
void main() {
  // مركز الإشعارات مكتبة متقسّمة: أي قراءة لملفه الأم بتجمع أجزاءه.
  String src(String path) => path.contains('notifications_hub')
      ? [
          'lib/features/rafiq/notifications_hub_screen.dart',
          'lib/features/rafiq/notifications_hub_load.dart',
          'lib/features/rafiq/notifications_hub_sounds.dart',
          'lib/features/rafiq/notifications_hub_widgets.dart',
          'lib/features/rafiq/notifications_hub_status.dart',
          'lib/features/rafiq/notifications_hub_prayers.dart',
          'lib/features/rafiq/notifications_hub_prayer_sheet.dart',
          'lib/features/rafiq/notifications_hub_reminders.dart',
          'lib/features/rafiq/notifications_hub_quiet.dart',
        ].map((p) => File(p).readAsStringSync()).join('\n')
      : path.contains('quran_reader')
      ? [
              'quran_reader.dart',
              'quran_reader_logic.dart',
              'quran_reader_verse_sheet.dart',
              'quran_reader_share.dart',
              'quran_reader_index.dart',
              'quran_reader_settings.dart',
              'quran_reader_page.dart',
              'quran_reader_search.dart',
            ]
            .map((f) => File('lib/features/rafiq/' + f).readAsStringSync())
            .join('\n')
      : path.contains('prayer_times_screen')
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

  test('لا حفظ في رفيق ينتظر المزامنة الكاملة', () {
    for (final path in [
      'lib/features/rafiq/notifications_hub_screen.dart',
      'lib/features/rafiq/prayer_times_screen.dart',
      'lib/features/rafiq/quran_khatma.dart',
      'lib/features/rafiq/ramadan_mode_screen.dart',
      'lib/features/rafiq/qibla_screen.dart',
      'lib/features/rafiq/hijri_events_screen.dart',
    ]) {
      final code = src(path);
      // لا انتظار لمزامنة كاملة في مسار حفظ؛ الطلب الخلفي وحده.
      expect(
        'await RafiqNotificationsService.instance.resyncFromSavedLocation'
            .allMatches(code)
            .length,
        0,
        reason: path,
      );
      expect(
        code,
        isNot(contains('await _syncNotificationsNow')),
        reason: path,
      );
      expect(code, contains('request'), reason: path);
    }
    // زر إعادة الجدولة اليدوي وحده ينتظر ويعلن الانتهاء.
    final hub = src('lib/features/rafiq/notifications_hub_screen.dart');
    expect(hub, contains('notifResyncDone'));
    expect('.resyncFromSavedLocation()'.allMatches(hub).length, 1);
  });

  test('المزامنة مجمّعة بعلم متّسخ وفحص منبّه دقيق واحد', () {
    final code = src('lib/core/rafiq_notifications_service.dart');
    expect(code, contains('_syncDirty'));
    expect(code, contains('requestSyncInBackground'));
    expect(code, contains('requestResyncFromSavedLocation'));
    expect(code, contains('_exactAlarmsThisSync'));
    expect(code, isNot(contains('Future<void> _queue')));
  });

  test('الخروج من الأركان عرض وودجت فقط، والمزامنة عند البدء', () {
    // تبويب رفيق اتقسّم لملفات part، فالقراءة بتجمع المكتبة كلها.
    final code = [
      'lib/features/rafiq/rafiq_tab.dart',
      'lib/features/rafiq/rafiq_tab_logic.dart',
      'lib/features/rafiq/rafiq_tab_doors.dart',
      'lib/features/rafiq/rafiq_tab_rail.dart',
      'lib/features/rafiq/rafiq_tab_painters.dart',
    ].map(src).join('\n');
    expect(code, contains('_refreshWidgets(syncNotifications: true)'));
    expect(code, contains('pushWidgetPrayers'));
    expect(code, isNot(contains('syncAllScheduledNotifications')));
    // العدّاد معزول بنبضة قيمة، لا setState للرئيسية كل ثانية.
    expect(code, contains('ValueNotifier<int> _tick'));
    expect(code, contains('ValueListenableBuilder<int>'));
    expect(code, contains('RepaintBoundary(child: _doorsGrid())'));
  });

  test('المصحف: cacheWidth وبلا existsSync في البناء', () {
    final code = src('lib/features/rafiq/quran_reader.dart');
    expect(code, contains('cacheWidth: cacheWidth'));
    expect(code, isNot(contains('.existsSync()')));
    expect(code, contains('_scanLocalPages'));
    expect(code, contains('RepaintBoundary('));
  });

  test('تشخيص مركز الإشعارات مؤجل لتبويب الهدوء', () {
    final code = src('lib/features/rafiq/notifications_hub_screen.dart');
    expect(code, contains('if (_tab == 2) _refreshDiagnostics();'));
    expect(code, contains('_refreshPermBadge'));
    expect(code, contains('_diagStale'));
  });

  test('حجم آمن: لا خطوط res مكررة', () {
    expect(
      File('android/app/src/main/res/font/amiri_quran.ttf').existsSync(),
      isFalse,
    );
    expect(
      File('android/app/src/main/res/font/readex_medium.ttf').existsSync(),
      isFalse,
    );
    // تكميم صورتي الثعلب والبداية جاهز محليًا لكنه ثنائي لم يُشحن بعد،
    // فلا يُشترط حجمهما هنا حتى يصلا الفرع فعلًا.
  });

  test('أقسام الأذكار مخزّنة وتتبدل مع اللغة', () {
    final ar = lookupAppLocalizations(const Locale('ar', 'EG'));
    final en = lookupAppLocalizations(const Locale('en'));
    final first = adhkarCategories(l10n: ar);
    final second = adhkarCategories(l10n: ar);
    expect(identical(first.first, second.first), isTrue);
    final english = adhkarCategories(l10n: en);
    expect(
      english.firstWhere((c) => c.key == 'asma').items.first.reference,
      isNot(first.firstWhere((c) => c.key == 'asma').items.first.reference),
    );
    // المفضلة تُركَّب طازجة ولا تدخل الذاكرة.
    final withFav = adhkarCategories(l10n: ar, favoriteItems: const []);
    expect(withFav.last.key, 'favorites');
    expect(adhkarCategories(l10n: ar).last.key, isNot('favorites'));
  });

  testWidgets('تأخير التتابع الطويل يُسقَّف عند 180ms', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: FadeSlideIn(delay: Duration(seconds: 5), child: Text('مرحبًا')),
      ),
    );
    var opacity = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(opacity.opacity, 0);
    expect(opacity.duration, ThalabMotion.entrance);
    await tester.pump(const Duration(milliseconds: 200));
    opacity = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(opacity.opacity, 1);
  });
}
