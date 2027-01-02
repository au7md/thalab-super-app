// حارس تنظيف المهملات (2026-12-30): المفاتيح والإعلانات
// والمسارات الميتة المحذوفة لا ترجع، والوثائق المصححة لا
// ترجع لصياغتها القديمة.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/app_routes.dart';

import 'support/lib_source.dart';

void main() {
  test('مفاتيح ARB الميتة محذوفة من اللغتين والمولّد', () {
    const deadKeys = [
      'adhanScreenPhrase',
      'adhanScreenRemains',
      'adhanScreenVerseFajr',
      'adhanScreenVerseDhuhr',
      'adhanScreenVerseAsr',
      'adhanScreenVerseMaghrib',
      'adhanScreenVerseIsha',
      'adhanScreenAfterDua',
      'mushafTafsirRightsLink',
      'quranAudioRange',
    ];
    for (final path in [
      'lib/l10n/app_ar.arb',
      'lib/l10n/app_en.arb',
      'lib/l10n/app_localizations.dart',
      'lib/l10n/app_localizations_ar.dart',
      'lib/l10n/app_localizations_en.dart',
    ]) {
      final text = File(path).readAsStringSync();
      for (final key in deadKeys) {
        // quranAudioRangeVerse ونحوها مفاتيح حية: الحدّ بعد الاسم
        // يمنع مطابقة البادئة وحدها.
        expect(
          RegExp('"$key"').hasMatch(text) ||
              RegExp('\\b$key\\b').hasMatch(text),
          isFalse,
          reason: '$path → $key',
        );
      }
    }
  });

  test('strings أندرويد غير المستخدمة محذوفة من القيمتين', () {
    const dead = [
      'widget_maghrib',
      'widget_qibla',
      'widget_remaining',
      'widget_calendar',
      'widget_single_notes_desc',
    ];
    // values-en/strings.xml حُذف: الافتراضي values إنجليزي
    // حرفيًا فلا نسخة مكررة تنحرف عنه.
    for (final dir in ['values', 'values-ar']) {
      final text = File('android/app/src/main/res/$dir/strings.xml')
          .readAsStringSync();
      for (final name in dead) {
        expect(text, isNot(contains('name="$name"')), reason: '$dir → $name');
      }
    }
  });

  test('الإعلانات الميتة الصغيرة محذوفة من مواضعها', () {
    expect(
      libSource('lib/core/fox_mascot.dart'),
      isNot(contains('foxBadgeFor')),
    );
    expect(
      libSource('lib/features/more/alarm/alarm_models.dart'),
      isNot(contains('alarmDayKey')),
    );
    expect(
      libSource('lib/features/more/vault2/password_generator_screen.dart'),
      isNot(contains('toolInput')),
    );
    expect(
      libSource('lib/core/content_sources.dart'),
      isNot(contains('kFallbackAdhanRawName')),
    );
    // الغلاف وحده محذوف؛ خطة/تطبيق الإنتاج باقيان.
    final backupPrefs = libSource('lib/core/backup_prefs.dart');
    expect(RegExp(r'\brestoreBackupPrefs\b').hasMatch(backupPrefs), isFalse);
    expect(backupPrefs, contains('planRestoreBackupPrefs'));
    expect(backupPrefs, contains('applyPlannedPrefs'));
  });

  test('مسارا profile وalarm بلا مستدعٍ محذوفان من AppRoute', () {
    final names = AppRoute.values.map((r) => r.name).toSet();
    expect(names, isNot(contains('profile')));
    expect(names, isNot(contains('alarm')));
  });

  test('الوثائق المصححة لا تحمل الصياغة القديمة', () {
    final contentSources = File('docs/CONTENT_SOURCES.md').readAsStringSync();
    expect(contentSources, isNot(contains('حُذف نهائيًا محتوى التفسير')));
    expect(contentSources, contains('التفسير الميسر'));
    expect(contentSources, contains('التلاوات'));

    final quranSource = File('docs/QURAN_SOURCE.md').readAsStringSync();
    expect(quranSource, isNot(contains('لا حاجة\nلإحداثيات')));
    expect(quranSource, contains('يظلّلها'));

    final releaseNotes = File('release-notes/27.1.0.md').readAsStringSync();
    expect(releaseNotes, isNot(contains('لم يُنشر بعد')));
    expect(releaseNotes, isNot(contains('not yet published')));
    expect(releaseNotes, contains('2027-01-02'));
  });
}
