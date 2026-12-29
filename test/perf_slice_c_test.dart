// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/motion.dart';
import 'package:thalab_app/core/ui_kit.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/lib_source.dart';

/// شريحة الأداء C: فصل مزامنة الإشعارات عن الحفظ والخروج،
/// عزل عدّاد الرئيسية، حركة دخول سريعة بسقف تتابع، مصحف أخف،
/// وتقليص حجم آمن — عقود مصدر وسلوك حتى لا ترجع التهنيجة.
void main() {
  // مركز الإشعارات مكتبة متقسّمة: أي قراءة لملفه الأم بتجمع أجزاءه.
  String src(String path) => libSource(path);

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

  test('المصحف المصوّر: مضلعات مخزّنة وبلا existsSync في البناء', () {
    final code = [
      'lib/features/rafiq/quran_screen.dart',
      'lib/features/rafiq/quran_reader.dart',
      'lib/features/rafiq/quran_reader_page.dart',
      'lib/features/rafiq/quran_reader_logic.dart',
    ].map(src).join('\n');
    // صفحة عثمانية مصوّرة لا نصية، وتحديد الآية بمضلعات
    // مخزّنة محليًا، ومسح الصفحات المحلية مرة عند الفتح.
    expect(code, contains('_buildScannedMushafPage'));
    expect(code, contains('static final _cache = MushafPolygonCache();'));
    expect(code, isNot(contains('_buildTextMushafPage')));
    // لا existsSync في مسار البناء؛ فحص ٦٠٤ ملفات داخل عزلة compute.
    final buildCode = [
      'lib/features/rafiq/quran_reader.dart',
      'lib/features/rafiq/quran_reader_page.dart',
    ].map(src).join('\n');
    expect(buildCode, isNot(contains('.existsSync()')));
    expect(code, contains('compute(scanMushafLocalPagesSync'));
    expect(code, contains('_scanLocalPages'));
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
