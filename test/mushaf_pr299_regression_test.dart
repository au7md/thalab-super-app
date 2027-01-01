// انحدار مراجعة PR #299: نطاق الاستماع في المشغّل الفوري
// والشيت معًا، ومصالحة l10n مع مفاتيح الويدجت (#300/#301)
// فلا يمسح دفع المصحف مفاتيح غيره، والأخطاء الصغيرة
// الموثقة (عنوان/تنزيل الشيت، استئناف الإعدادات وانعكاس
// الشيخ، حالة أيقونة العلامة، قالب/مقاس المشاركة القديم).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';

import 'support/lib_source.dart';

void main() {
  group('نطاق الاستماع', () {
    test('نطاق الآية لا يتقدّم أبدًا', () {
      expect(
        quranAudioNextInRange(
          range: QuranAudioRange.verse,
          anchorSurah: 2,
          anchorVerse: 255,
          surah: 2,
          verse: 255,
        ),
        isNull,
      );
    });

    test('نطاق الصفحة يعبر حدّ السورة داخل الصفحة ويقف عند آخرها', () {
      // صفحة ٦٠٤ فيها الإخلاص والفلق والناس.
      expect(
        quranAudioNextInRange(
          range: QuranAudioRange.page,
          anchorSurah: 112,
          anchorVerse: 1,
          surah: 112,
          verse: 4,
        ),
        (113, 1),
      );
      // صفحة ٢ تنتهي عند البقرة ٥، فلا عبور لصفحة ٣.
      expect(
        quranAudioNextInRange(
          range: QuranAudioRange.page,
          anchorSurah: 2,
          anchorVerse: 1,
          surah: 2,
          verse: 5,
        ),
        isNull,
      );
    });

    test('نطاق السورة يقف عند آخر آية فيها', () {
      expect(
        quranAudioNextInRange(
          range: QuranAudioRange.surah,
          anchorSurah: 112,
          anchorVerse: 1,
          surah: 112,
          verse: 3,
        ),
        (112, 4),
      );
      expect(
        quranAudioNextInRange(
          range: QuranAudioRange.surah,
          anchorSurah: 112,
          anchorVerse: 1,
          surah: 112,
          verse: 4,
        ),
        isNull,
      );
    });

    test('نطاق الجزء يعبر السور ويقف عند حدّ الجزء', () {
      expect(
        quranAudioNextInRange(
          range: QuranAudioRange.juz,
          anchorSurah: 112,
          anchorVerse: 1,
          surah: 113,
          verse: 5,
        ),
        (114, 1),
      );
      // الجزء الأول ينتهي عند البقرة ١٤١.
      expect(
        quranAudioNextInRange(
          range: QuranAudioRange.juz,
          anchorSurah: 2,
          anchorVerse: 1,
          surah: 2,
          verse: 141,
        ),
        isNull,
      );
      // آخر آية في المصحف لا تالية لها في أي نطاق.
      expect(
        quranAudioNextInRange(
          range: QuranAudioRange.juz,
          anchorSurah: 114,
          anchorVerse: 1,
          surah: 114,
          verse: 6,
        ),
        isNull,
      );
    });

    test('المشغّل الفوري وركن التلاوات يستخدمان دالة النطاق نفسها', () {
      final reader = libSource('lib/features/rafiq/quran_reader.dart');
      final controller = libSource(
        'lib/features/rafiq/recitations_controller.dart',
      );
      expect(reader, contains('quranAudioNextInRange('));
      expect(reader, contains('_onInstantCompleted'));
      expect(controller, contains('quranAudioNextInRange('));
      expect(controller, contains('ConcatenatingAudioSource'));
    });
  });

  group('مصالحة l10n مع الويدجت', () {
    Map<String, dynamic> arb(String lang) =>
        jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
            as Map<String, dynamic>;

    test('لا مفتاح مفقودًا بين العربية والإنجليزية', () {
      final ar = arb('ar').keys.where((k) => !k.startsWith('@')).toSet();
      final en = arb('en').keys.where((k) => !k.startsWith('@')).toSet();
      expect(ar.difference(en), isEmpty);
      expect(en.difference(ar), isEmpty);
    });

    test('مفاتيح تخصيص الويدجت باقية ومفاتيح أسلوب الصلاة القديمة محذوفة مع مفاتيح المصحف', () {
      for (final lang in ['ar', 'en']) {
        final keys = arb(lang).keys.toSet();
        expect(
          keys.where((k) => k.startsWith('widgetCustom')).length,
          9,
          reason: 'widgetCustom في $lang',
        );
        // quranAudioRange العاري حُذف في تنظيف المهملات (بلا
        // مستهلك؛ الحيّة هي اللواحق Verse/Page/Surah/Juz).
        expect(keys, isNot(contains('quranAudioRange')), reason: lang);
        for (final key in [
          'quranAudioRangeJuz',
          'mushafSavePageBookmark',
          'mushafCardAddTafsir',
        ]) {
          expect(keys, contains(key), reason: '$key في $lang');
        }
      }
      final generated = libSource('lib/l10n/app_localizations.dart');
      expect(generated, contains('widgetCustomTitle'));
      expect(generated, isNot(contains('prayerWidgetStyle')));
      expect(generated, contains('quranAudioRangeJuz'));
    });
  });

  group('الأخطاء الصغيرة الموثقة', () {
    test('وصول تلاوة واحد فقط والشيت القديم محذوف', () {
      expect(
        File('lib/features/rafiq/quran_audio_sheet.dart').existsSync(),
        isFalse,
      );
      final screen = libSource('lib/features/rafiq/quran_screen.dart');
      final reader = libSource('lib/features/rafiq/quran_reader.dart');
      expect(screen, contains('const RecitationsScreen()'));
      expect(screen, isNot(contains('_openHomeRecitation')));
      expect(reader, contains('const RecitationsScreen()'));
      expect(reader, isNot(contains('_QuranAudioSheetBody')));
    });

    test('إعدادات المشغّل تستأنف الصوت وتعكس تغيير الشيخ على الكارت', () {
      final reader = libSource('lib/features/rafiq/quran_reader.dart');
      expect(reader, contains('final wasPlaying = _instantPlaying;'));
      // R-06: الاستئناف عند العودة محروس — إن بدأ صوت آخر أو
      // انقطاع أثناء الإعدادات لا ترجع الآية وحدها فوقه.
      expect(
        reader,
        contains(
          'final resumeAllowed = wasPlaying && !_instantAutoResumeBlocked;',
        ),
      );
      expect(reader, contains('autoplay: resumeAllowed'));
      expect(
        reader,
        contains('if (resumeAllowed) await _resumeInstantPlayback();'),
      );
      expect(reader, contains('settings.reciterEdition != loadedEdition'));
      expect(reader, contains('autoplay: _instantPlaying'));
    });

    test('حفظ الصفحة من قاعدة القارئ وحالته ظاهرة بلا دائرة المزيد', () {
      final reader = libSource('lib/features/rafiq/quran_reader.dart');
      // دائرة «حفظ الصفحة كعلامة» حُذفت من المزيد بأمر أحمد؛
      // الحفظ نفسه باقٍ من نجمة القاعدة بحالة محفوظة ظاهرة.
      expect(reader, contains("Key('mushaf_dock_bookmark')"));
      expect(reader, contains('_savedPageBookmarks.contains(_currentPage)'));
      // تسمية الحفظ تظهر مرة واحدة فقط: نجمة القاعدة،
      // لا دائرة ثانية في ورقة المزيد.
      expect('mushafSavePageBookmark'.allMatches(reader).length, 1);
    });

    test('قالب/مقاس مشاركة محفوظان قديمان يُقصّان لاختيار ظاهر', () {
      final share = libSource('lib/features/rafiq/quran_reader_share.dart');
      expect(share, contains('_visibleTemplates - 1'));
      expect(share, contains('_visibleSizes - 1'));
    });
  });
}
