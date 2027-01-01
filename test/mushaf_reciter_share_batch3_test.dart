// بندا أحمد ٢٢:١٧ (٩ و١٠): اختيار الشيخ والتلاوة من
// المصحف بقائمة قسم التلاوات نفسها (١٥ شيخًا، ١٩ تلاوة،
// صور دائرية وبحث وعلامة اختيار وتشغيل فعلي بصوت المختار)،
// وكارت مشاركة الآية منظمًا بلا عناصر شكلية وبلا كسر
// «محاذاة الآية» عموديًا.

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/features/rafiq/recitations_catalog.dart';

import 'support/lib_source.dart';

void main() {
  group('قائمة شيوخ المصحف هي قائمة قسم التلاوات نفسها', () {
    final sheikhs = kMushafSheikhOptions;
    final recitations = [for (final s in sheikhs) ...s.recitations];

    test('١٥ شيخًا و١٩ تلاوة بلا تكرار شيخ أو إصدار', () {
      expect(sheikhs, hasLength(15));
      expect(recitations, hasLength(19));
      expect(sheikhs.map((s) => s.nameAr).toSet(), hasLength(15));
      expect(recitations.map((r) => r.edition).toSet(), hasLength(19));
      // مرتل التسعة أولًا كما في القسم، ثم شيوخ المجالس.
      expect(sheikhs.first.nameAr, kQuranReciters.first.nameAr);
      expect(
        sheikhs.map((s) => s.nameAr),
        containsAll(['محمد صديق المنشاوي', 'محمد رفعت', 'شعبان الصياد']),
      );
    });

    test('كل جلسة كتالوج موجودة بنفس الإصدار والقاعدة والتغطية', () {
      for (final session in kMajlisSessions) {
        final found = mushafSheikhRecitationForEdition(session.edition);
        expect(found, isNotNull, reason: session.edition);
        final (sheikh, recitation) = found!;
        expect(sheikh.nameAr, session.reciterAr);
        expect(sheikh.nameEn, session.reciterEn);
        expect(recitation.surahBaseUrl, session.baseUrl);
        expect(recitation.isMajlisSession, isTrue);
        // التغطية مطابقة: كاملة أو نفس قائمة السور الجزئية.
        if (session.surahs.length == 114) {
          expect(recitation.surahs, isNull, reason: session.edition);
        } else {
          expect(recitation.surahs, session.surahs, reason: session.edition);
        }
        // رابط السورة من قاعدة الكتالوج نفسها.
        expect(
          recitation.surahUrl(2),
          '${session.baseUrl}002.mp3',
          reason: session.edition,
        );
        // كود توقيتات رسمي مشتق من القاعدة نفسها.
        expect(recitation.timingsCode, majlisTimingsCode(session));
      }
      // ومرتل التسعة بإصداراتهم بلا قاعدة مجلس.
      for (final reciter in kQuranReciters) {
        final found = mushafSheikhRecitationForEdition(reciter.edition);
        expect(found, isNotNull, reason: reciter.edition);
        expect(found!.$2.isMajlisSession, isFalse);
        expect(found.$2.coversSurah(114), isTrue);
      }
    });

    test('المنشاوي بثلاث تلاوات والحصري وعبد الباسط باثنتين', () {
      int countOf(String name) =>
          sheikhs.firstWhere((s) => s.nameAr == name).recitations.length;
      expect(countOf('محمد صديق المنشاوي'), 3);
      expect(countOf('محمود خليل الحصري'), 2);
      expect(countOf('عبد الباسط عبد الصمد'), 2);
      expect(
        mushafSheikhRecitationForEdition('mp3quran.majlis.minshawi-murattal'),
        isNotNull,
      );
    });

    test('صور موثقة لثمانية وبديل حرفي للباقين بلا صورة مخترعة', () {
      final withPhoto = sheikhs.where((s) => s.photoAsset != null).toList();
      final without = sheikhs.where((s) => s.photoAsset == null).toList();
      expect(withPhoto, hasLength(8));
      expect(without, hasLength(7));
      expect(
        without.map((s) => s.nameAr),
        containsAll(['أبو بكر الشاطري', 'محمد صديق المنشاوي', 'محمد رفعت']),
      );
      for (final sheikh in withPhoto) {
        expect(sheikh.photoAsset, startsWith('assets/images/reciters/'));
      }
    });

    test('التلاوات الجزئية لا تغطي خارج سورها فلا اسم ميت', () {
      final refaat = mushafSheikhRecitationForEdition(
        'mp3quran.majlis.refaat-mujawwad',
      )!.$2;
      expect(refaat.coversSurah(18), isTrue);
      expect(refaat.coversSurah(2), isFalse);
      final sayyad = mushafSheikhRecitationForEdition(
        'mp3quran.majlis.sayyad-mujawwad',
      )!.$2;
      expect(sayyad.coversSurah(65), isTrue);
      expect(sayyad.coversSurah(66), isFalse);
    });
  });

  group('تشغيل المصحف يتبع الاختيار فعلًا', () {
    final reader = libSource('lib/features/rafiq/quran_reader.dart');

    test('قائمة بالصور والبحث وعلامة الاختيار بدل الأسماء فقط', () {
      expect(reader, contains("Key('mushaf_reciter_picker')"));
      expect(reader, contains("Key('mushaf_reciter_search')"));
      expect(reader, contains('mushaf_reciter_option_'));
      expect(reader, contains('ClipOval'));
      expect(reader, contains('Icons.check_circle_rounded'));
      // القائمة النصية القديمة (أسماء مرتل التسعة فقط
      // في ListTile) زالت من الاختيار.
      expect(reader, contains('kMushafSheikhOptions'));
      expect(reader, isNot(contains('showModalBottomSheet<QuranReciter>')));
    });

    test('المجلس يُشغَّل من ملف سورته بمقطع الآية لا برابط ميت', () {
      expect(reader, contains('_loadMajlisTimings'));
      expect(reader, contains('recitation.surahUrl(surah)'));
      expect(reader, contains('_instantSegmentEndMs'));
      expect(reader, contains('لا تشمل سورة'));
      // الاختيار يُحفظ ويُسترجع خامًا فلا يضيع مرتل المنشاوي.
      expect(reader, contains('_loadInstantSettings'));
      expect(reader, contains("prefs.getString('quran_audio_reciter')"));
      expect(
        reader,
        contains('settings.copyWith(reciterEdition: chosen).save()'),
      );
    });
  });

  group('كارت مشاركة الآية منظم وكل عنصر فيه يعمل', () {
    final share = libSource('lib/features/rafiq/quran_reader_share.dart');

    test('قوالب بأسماء ومقاسات ومحاذاة بعرض كامل بلا كسر', () {
      expect(share, contains('mushaf_share_template_'));
      expect(share, contains('mushafCardTemplateGoldenIvory'));
      expect(share, contains('mushaf_share_size_'));
      expect(share, contains("Key('mushaf_share_align')"));
      expect(share, contains('mushaf_share_align_'));
      expect(share, contains('Icons.format_align_justify_rounded'));
      // صف الاختصارات القديم المضغوط زال.
      expect(share, isNot(contains('_shortcutsRow')));
    });

    test('منزلقات بقيم ظاهرة وألوان واستدارة تؤثر في الكارت', () {
      for (final key in [
        'mushaf_share_font_slider',
        'mushaf_share_line_slider',
        'mushaf_share_padding_slider',
        'mushaf_share_radius_slider',
        'mushaf_share_ink',
        'mushaf_share_accent',
      ]) {
        expect(share, contains(key), reason: key);
      }
      // التباعد يعمل مع التفسير أيضًا، والآية RTL دائمًا.
      expect(share, contains('_lineHeight * 0.88'));
      expect(share, contains('direction: TextDirection.rtl'));
      // الألوان والاستدارة محفوظة كغيرها.
      expect(share, contains('mushaf_card_ink'));
      expect(share, contains('mushaf_card_accent'));
      expect(share, contains('mushaf_card_radius'));
    });

    test('أزرار مشاركة وحفظ ونسخ وإعادة ضبط كلها موسومة', () {
      for (final key in [
        'mushaf_share_share_button',
        'mushaf_share_save_button',
        'mushaf_share_copy_button',
        'mushaf_share_reset',
        'mushaf_share_card_new',
        'mushaf_share_include_tafsir',
      ]) {
        expect(share, contains(key), reason: key);
      }
      // سبب تعطّل التفسير ظاهر بدل مفتاح شكلي.
      expect(share, contains('mushafCardTafsirUnavailable'));
    });
  });

  group('المزيد والتنزيل (بندا ٢٢:٣٧)', () {
    final reader = libSource('lib/features/rafiq/quran_reader.dart');
    final settings = libSource('lib/features/rafiq/quran_reader_settings.dart');
    final logic = libSource('lib/features/rafiq/quran_reader_logic.dart');

    test('لا دائرة علامة في المزيد والثلاثة موزعة بتناسق', () {
      expect(reader, isNot(contains('mushaf_more_save_page_bookmark')));
      for (final key in [
        'mushaf_more_search',
        'mushaf_more_share_page',
        'mushaf_more_tafsir_page',
        'mushaf_dock_bookmark',
      ]) {
        expect(reader, contains(key), reason: key);
      }
      // هدف لمس واسع: دائرة ٥٨ وحشوة حولها داخل Expanded.
      expect(reader, contains('width: 58'));
    });

    test('كارت تنزيل المزيد منظم بلا تصغير نص والأحجام كما هي', () {
      for (final key in [
        'mushaf_download_card',
        'mushaf_download_approx_size',
        'mushaf_download_staged_hint',
        'mushaf_download_surah',
        'mushaf_download_juz',
        'mushaf_download_full',
        'mushaf_download_delete',
      ]) {
        expect(settings, contains(key), reason: key);
      }
      // بلاطات الاختيار بلا FittedBox يصغّر الكلام: الاسم
      // والوصف يلتفّان على سطرين. (ذكر الاسم في تعليق
      // الكود لا يُحسب استخدامًا، فالفحص على الاستدعاء.)
      final card = settings.substring(
        settings.indexOf('Widget _downloadChoicesCard'),
        settings.indexOf('void _openDownloadRangeSheet'),
      );
      expect(card, isNot(contains('FittedBox(')));
      expect(card, contains('maxLines: 2'));
      expect(
        card,
        contains('mushafApproxDownloadBytes(604 - downloadedCount)'),
      );
      expect(card, contains('mushafApproxDownloadBytes(20)'));
    });

    test('كارت أول مرة بأسلوب هادئ وبنفس الأحجام والمنطق', () {
      for (final key in [
        'mushaf_download_dialog_staged',
        'mushaf_download_dialog_size',
        'mushaf_download_dialog_full',
      ]) {
        expect(logic, contains(key), reason: key);
      }
      expect(logic, contains('mushafApproxDownloadBytes(juzMissing)'));
      expect(logic, contains('604 - _localPages.length.clamp(0, 604)'));
      expect(logic, contains('_downloadRangeAndReport'));
      expect(logic, contains('_downloadFullAndReport'));
    });
  });
}
