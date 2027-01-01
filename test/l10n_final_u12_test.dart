// تحقق ختامي للتوطين (U12): جرد شامل لأي عربية صلبة متبقية في
// Dart خارج ARB، وتدقيق ARB (مفاتيح/عناصر نائبة/صيغ جمع/عربية
// مقصودة داخل الإنجليزية). القائمة أدناه ليست سماحًا عامًا: كل
// ملف له سبب موثق، وأي ملف جديد فيه عربية صلبة يفشل هنا حتى
// يُستخرج إلى ARB أو يُوثق سببه. ملفات المعرض بانتظار مزامنة
// وحدة U7 عند الشحن؛ بعدها تخرج من الجرد تلقائيًا لأن الاختبار
// يمنع المجهول ولا يفرض بقاء المعلوم.

// ignore_for_file: deprecated_member_use
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/lib_source.dart';

final _arabic = RegExp(r'[\u0600-\u06FF]');

/// ملفات Dart الوحيدة المسموح أن تحتوي سلاسل عربية، مع السبب.
const _knownArabicFiles = <String, String>{
  // أسماء المحطات ومحتوى الإذاعة المصاحب لهما لغويًا بطبيعته.
  'lib/features/rafiq/religious_radio_data.dart':
      'bilingual station and radio catalog content',
  // نسختا الواجهة محفوظتان معًا في محول النصوص الخاص بميزة الإذاعة.
  'lib/features/rafiq/religious_radio_screen.dart':
      'feature-scoped Arabic and English radio catalog copy',
  'lib/features/rafiq/religious_radio_player.dart':
      'feature-scoped Arabic and English radio player copy',
  'lib/features/more/sources_rights_screen.dart':
      'bilingual source and rights disclosures for the recitation catalogs',
  'lib/features/rafiq/recitations_catalog.dart': 'source-provided Arabic reciter names, recording titles, and search normalization',
  'lib/features/rafiq/recitations_controller.dart':
      'Arabic live-radio performer fallback shown by the playback controller',
  'lib/features/rafiq/recitations_tabs.dart':
      'feature-scoped Arabic and English catalog, tab, and library copy',
  'lib/features/rafiq/recitations_screen.dart':
      'feature-scoped Arabic and English recitation, search, and player copy',
  // محتوى ديني يبقى عربيًا بالتصميم.
  'lib/core/adhkar_data.dart': 'adhkar religious content',
  'lib/features/rafiq/adhan_screen.dart':
      'rotating verse/dua/hadith religious content',
  'lib/features/rafiq/adhkar_reader_screen.dart': 'basmala detection',
  'lib/features/rafiq/tasbih_screen.dart': 'default dhikr phrases',
  // بيانات/تطبيع/قيم مخزنة قديمة وكلمات بحث ثنائية اللغة.
  'lib/core/arabic_text.dart': 'normalization letters',
  'lib/features/more/alarm/alarm_ringing.dart':
      'challenge answer normalization letters and digits',
  'lib/core/error_log.dart': 'sensitive-field redaction pattern',
  'lib/core/location_places.dart': 'legacy stored location modes',
  'lib/core/user_gender.dart': 'legacy stored gender values',
  'lib/features/more/utilities/quick_tools_math.dart': 'sentence punctuation',
  'lib/features/music/m3u_playlist.dart': 'normalization letters',
  'lib/features/music/music_models.dart': 'normalization letters',
  'lib/features/rafiq/prayer_times_ui.dart': 'canonical offline city names',
  'lib/features/rafiq/qibla_screen.dart': 'canonical quick-city labels',
  'lib/features/rafiq/quran_reader.dart':
      'mushaf reader literals (split entry)',
  'lib/features/rafiq/quran_reader_logic.dart':
      'mushaf reader literals (split)',
  'lib/features/rafiq/quran_reader_verse_sheet.dart':
      'mushaf reader literals (split)',
  'lib/features/rafiq/quran_tafsir_data.dart':
      'tafsir text and extraction rule (bundled source text)',
  'lib/core/content_sources.dart': 'bilingual reciter name for attribution',
  'lib/features/rafiq/quran_reader_share.dart':
      'mushaf reader literals (split)',
  'lib/features/rafiq/quran_reader_index.dart':
      'mushaf reader literals (split)',
  'lib/features/rafiq/quran_reader_settings.dart':
      'mushaf reader literals (split)',
  'lib/features/rafiq/quran_reader_page.dart': 'mushaf reader literals (split)',
  'lib/features/rafiq/quran_reader_search.dart': 'search normalization letters',
  'lib/features/rafiq/quran_search.dart':
      'verse search normalization letters and word cores',
  'lib/features/rafiq/quran_screen.dart':
      'Eastern Arabic digits and digit input range',
  'lib/features/rafiq/quran_mushaf_logic.dart':
      'vocalized surah names (religious data, Arabic in both locales)',
  'lib/features/rafiq/quran_mushaf_data.dart':
      'Eastern Arabic digits and digit input range',
  'lib/core/muezzin_catalog.dart': 'bilingual muezzin and country names',
  'lib/features/rafiq/quran_audio_data.dart': 'bilingual reciter names',
  'lib/core/fajr_pre_alarm.dart': 'bilingual fajr-pre sound names',
  // أسماء ملفات/مطابقة خطأ نظام ثابتة عمدًا (U8ب).
  'lib/features/music/audio_channel_hub.dart': 'recording fallback title',
  'lib/features/music/audio_trim_logic.dart': 'recording fallback title',
  'lib/features/music/audio_trimmer_screen.dart': 'native error matching',
  'lib/features/music/audio_trimmer_views_part.dart':
      'trim studio labels kept from the original screen',
  'lib/features/music/audio_trimmer_painters_part.dart':
      'trim studio labels kept from the original screen',
  'lib/features/music/voice_recorder_screen.dart': 'recording filename prefix',
  // AUD-22: بادئة اسم ملف التسجيل انتقلت لباني الاسم الفريد هنا؛
  // ثابتة على القرص عمدًا (مفاتيح الفصول مشتقة منها) فلا تُوطَّن.
  'lib/features/music/recording_logic.dart': 'recording filename prefix',
  // بانتظار مزامنة U7 (المعرض) عند الشحن، لا توطين جديد هنا.
  'lib/features/media/gallery_filter.dart': 'gallery pending U7 sync',
  'lib/features/media/gallery_grid.dart': 'gallery pending U7 sync',
  'lib/features/media/gallery_grouping.dart': 'gallery pending U7 sync',
  'lib/features/media/gallery_organize.dart': 'gallery pending U7 sync',
  'lib/features/media/gallery_screen.dart': 'gallery pending U7 sync',
  'lib/features/media/media_viewer_screen.dart': 'gallery pending U7 sync',
};

/// مفاتيح إنجليزية تحتوي عربية مقصودة: دعاء/ذكر يبقى عربيًا،
/// أسماء اللغات، وأمثلة بحث عربية داخل الشرح.
const _englishWithIntentionalArabic = {
  'appTitle', // اسم التطبيق «الثعلب» بالعربية في اللغتين
  'settingsLanguageGroup',
  'settingsLanguageArabic',
  'settingsSearchHint',
  'developerDuaBody',
  'mushafSearchExamples', // كلمات بحث قرآنية عربية في اللغتين
  'rafiqHomeTimelyWakingSubtitle',
  'rafiqHomeTimelyMorningSubtitle',
  'rafiqHomeTimelyEveningSubtitle',
  'rafiqHomeTimelySleepSubtitle',
  'rafiqHomeTimelyMiddaySubtitle',
  // كلمات بحث أقسام رفيق ثنائية اللغة بالتصميم: عربي+إنجليزي في
  // القيمتين حتى يعمل البحث الشامل باللغتين مهما كانت لغة الواجهة.
  'rafiqSearchKeywordsMushaf',
  'rafiqSearchKeywordsAdhkar',
  'rafiqSearchKeywordsTasbeeh',
  'rafiqSearchKeywordsQibla',
  'rafiqSearchKeywordsCalendar',
  'rafiqSearchKeywordsRamadan',
  'rafiqSearchKeywordsRafiqi',
  'rafiqSearchKeywordsSadaqah',
  'rafiqSearchKeywordsRecitations',
  'rafiqSearchKeywordsRadio',
};

/// استخراج سلاسل Dart الحرفية مع تجاهل التعليقات. يكفي للجرد:
/// لا يقيّم الاستيفاء، لكنه يلتقط أي نص عربي داخل سلسلة.
List<String> _dartLiterals(String source) {
  final out = <String>[];
  var i = 0;
  while (i < source.length) {
    if (source.startsWith('//', i)) {
      final end = source.indexOf('\n', i);
      i = end < 0 ? source.length : end + 1;
      continue;
    }
    if (source.startsWith('/*', i)) {
      final end = source.indexOf('*/', i + 2);
      i = end < 0 ? source.length : end + 2;
      continue;
    }
    final ch = source[i];
    if (ch == "'" || ch == '"') {
      final raw = i > 0 && source[i - 1] == 'r';
      final triple = source.startsWith(ch * 3, i);
      var j = i + (triple ? 3 : 1);
      final buf = StringBuffer();
      while (j < source.length) {
        if (triple && source.startsWith(ch * 3, j)) {
          j += 3;
          break;
        }
        if (!raw && source[j] == '\\' && j + 1 < source.length) {
          buf.write(source.substring(j, j + 2));
          j += 2;
          continue;
        }
        if (!triple && source[j] == ch) {
          j++;
          break;
        }
        buf.write(source[j]);
        j++;
      }
      out.add(buf.toString());
      i = j;
      continue;
    }
    i++;
  }
  return out;
}

Set<String> _placeholders(String message, Set<String> declared) {
  final out = <String>{};
  // عنصر نائب ملتصق بكلمة (adhan{note}) لا يميّزه المسح وحده عن
  // جسم فرع جمع (=0{Empty})؛ بيانات ARB الوصفية تحسمه.
  for (final name in declared) {
    if (RegExp('\\{\\s*$name\\s*(,|\\})').hasMatch(message)) {
      out.add(name);
    }
  }
  final pattern = RegExp(r'\{\s*([A-Za-z_][A-Za-z0-9_]*)\s*(,|\})');
  for (final match in pattern.allMatches(message)) {
    // جسم فرع جمع مثل =0{Empty} ليس عنصرًا نائبًا: قوسه ملتصق
    // برقم/كلمة الفرع، بينما العنصر النائب يسبقه فراغ أو ترقيم
    // أو قوس فرع مفتوح في {{count} ...}.
    if (match.start == 0) {
      out.add(match.group(1)!);
      continue;
    }
    final before = message[match.start - 1];
    if (!RegExp(r'[A-Za-z0-9_=]').hasMatch(before)) {
      out.add(match.group(1)!);
    }
  }
  return out;
}

void main() {
  group('U12 final localization verification', () {
    test('no unknown Dart file contains hard-coded Arabic literals', () {
      final unknown = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (path.startsWith('lib/l10n/')) continue;
        final hasArabic = _dartLiterals(libSource(entity.path))
            .any(_arabic.hasMatch);
        if (hasArabic && !_knownArabicFiles.containsKey(path)) {
          unknown.add(path);
        }
      }
      expect(
        unknown,
        isEmpty,
        reason:
            'Hard-coded Arabic outside the documented U12 inventory: '
            '$unknown. Extract it to ARB or document why it stays.',
      );
    });

    test('ARB keys, placeholders and plural forms are complete', () {
      Map<String, dynamic> load(String path) =>
          jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
      final ar = load('lib/l10n/app_ar.arb');
      final en = load('lib/l10n/app_en.arb');
      Set<String> keys(Map<String, dynamic> d) =>
          d.keys.where((k) => !k.startsWith('@')).toSet();

      expect(keys(ar), keys(en));
      expect(keys(ar).length, greaterThanOrEqualTo(2600));
      for (final key in keys(ar)) {
        final arValue = ar[key] as String;
        final enValue = en[key] as String;
        expect(arValue.trim(), isNotEmpty, reason: 'ar/$key');
        expect(enValue.trim(), isNotEmpty, reason: 'en/$key');
        Set<String> declared(Map<String, dynamic> d) {
          final meta = d['@$key'];
          if (meta is! Map<String, dynamic>) return {};
          final placeholders = meta['placeholders'];
          if (placeholders is! Map<String, dynamic>) return {};
          return placeholders.keys.toSet();
        }

        final declaredNames = {...declared(ar), ...declared(en)};
        expect(
          _placeholders(arValue, declaredNames),
          _placeholders(enValue, declaredNames),
          reason: 'placeholder mismatch: $key',
        );
        if (arValue.contains(', plural,')) {
          expect(
            arValue.replaceAll(' ', ''),
            contains('other{'),
            reason: 'ar plural without other: $key',
          );
        }
        if (enValue.contains(', plural,')) {
          expect(
            enValue.replaceAll(' ', ''),
            contains('other{'),
            reason: 'en plural without other: $key',
          );
        }
        if (_arabic.hasMatch(enValue)) {
          expect(
            _englishWithIntentionalArabic,
            contains(key),
            reason: 'undocumented Arabic in English ARB: $key',
          );
        }
      }
    });

    test('generated localizations and plural samples behave', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      final en = lookupAppLocalizations(const Locale('en'));
      expect(ar.appTitle, 'الثعلب');
      expect(en.appTitle, 'الثعلب');

      expect(ar.musicTracksCount(0), 'فارغة');
      expect(ar.musicTracksCount(1), 'مقطع واحد');
      expect(ar.musicTracksCount(2), 'مقطعان');
      expect(ar.musicTracksCount(5), '5 مقاطع');
      expect(ar.musicTracksCount(20), '20 مقطعاً');
      expect(en.musicTracksCount(0), 'Empty');
      expect(en.musicTracksCount(1), '1 track');
      expect(en.musicTracksCount(2), '2 tracks');

      expect(ar.hijriAfterDays(1), 'بعد يوم');
      expect(ar.hijriAfterDays(2), 'بعد يومين');
      expect(en.hijriAfterDays(1), 'in 1 day');
      expect(en.hijriAfterDays(3), 'in 3 days');
      expect(en.vaultWrongPinAttempts(1), 'Wrong PIN (1 attempt left)');
      expect(en.vaultWrongPinAttempts(3), 'Wrong PIN (3 attempts left)');
    });
  });
}
