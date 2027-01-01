// بحث الآيات بعبارات متعددة الكلمات: العبارة التامة مرتبطة
// أولًا (ولو اختلف الرسم العثماني)، ثم آيات فيها كل الكلمات
// معًا، ولا آية أبدًا بكلمة واحدة من عبارة متعددة.
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/quran_search.dart';
import 'package:thalab_app/features/search/unified_search_feeds.dart';

void main() {
  final index = QuranSearchIndex.ensureLoaded();

  List<String> refs(String query) => [
    for (final hit in index.search(query).hits) '${hit.surah}:${hit.verse}',
  ];

  test('«لا ينهاكم»: الممتحنة ٨ وحدها أولًا عبارة تامة', () {
    // رسمها «لَا يَنْهَىٰكُمُ»؛ كانت ترجع ٧ نتائج لآيات فيها
    // «لا» وحدها (البقرة ١٣٦ والمؤمنون ١١٥ وغيرهما).
    final result = index.search('لا ينهاكم');
    expect(result.total, 1);
    expect((result.hits.single.surah, result.hits.single.verse), (60, 8));
    expect(result.hits.single.rank, 0);
    expect(refs('لا ينهاكم'), isNot(contains('2:136')));
    expect(refs('لا ينهاكم'), isNot(contains('23:115')));
    // التظليل على العبارة كاملة بتشكيلها العثماني.
    final hit = result.hits.single;
    final highlighted = [
      for (final (start, end) in hit.snippetHighlights)
        hit.snippet.substring(start, end),
    ].join(' ');
    expect(normalizeQuranSearchText(highlighted), contains('لا ينهيكم'));
    // وبإضافة كلمة ثالثة من الآية نفسها تبقى هي وحدها.
    expect(refs('لا ينهاكم الله'), ['60:8']);
    // وكلمة غائبة عنها تُخرجها: لا نتيجة بكلمة واحدة.
    expect(index.search('لا ينهون').total, 0);
    expect(index.search('ينهاكم زبرجد').total, 0);
  });

  test('عبارة تامة برسم عثماني مختلف أولًا رتبة صفر', () {
    final cases = <String, String>{
      'إن الله مع الصابرين': '2:153', // الصٰبرين
      'اهدنا الصراط المستقيم': '1:6', // الصرٰط
      'مالك يوم الدين': '1:4', // مٰلك
      'رب العالمين': '1:2', // العٰلمين
      'الحياة الدنيا': '2:85', // الحيوة
      'أقيموا الصلاة': '2:43', // وأقيموا الصلوة
      'ذلك الكتاب لا ريب فيه': '2:2', // ذٰلك الكتٰب
      'إياك نعبد وإياك نستعين': '1:5',
      'قل هو الله أحد': '112:1',
      'تطمئن القلوب': '13:28',
    };
    for (final entry in cases.entries) {
      final result = index.search(entry.key);
      expect(result.hits, isNotEmpty, reason: entry.key);
      final first = result.hits.first;
      expect('${first.surah}:${first.verse}', entry.value, reason: entry.key);
      expect(first.rank, 0, reason: entry.key);
    }
  });

  test('كل الكلمات معًا بعد العبارة، ولا كلمة وحدها', () {
    // ترتيب معكوس: لا عبارة مرتبطة، لكن كل الكلمات حاضرة.
    final reversed = index.search('الصابرين الله');
    expect(reversed.total, greaterThan(0));
    expect(reversed.hits.first.rank, 1);
    expect(
      reversed.hits.every(
        (h) =>
            normalizeQuranSearchText(h.verseText).contains('الله') ||
            h.verseText.contains('ٱللَّه'),
      ),
      isTrue,
    );
    // «الله لا إله إلا هو»: العبارات التامة قبل كل-الكلمات.
    final shahada = index.search('الله لا إله إلا هو');
    expect((shahada.hits.first.surah, shahada.hits.first.verse), (2, 255));
    expect(shahada.hits.first.rank, 0);
    final ranks = [for (final h in shahada.hits) h.rank];
    expect(ranks, orderedEquals([...ranks]..sort()));
    // كلمة من العبارة غائبة عن كل آية مع الباقي = صفر نتائج،
    // لا نتائج بالكلمات الحاضرة وحدها.
    expect(index.search('لا ينهاكم الصابرين').total, 0);
    expect(index.search('تطمئن زبرجد').total, 0);
  });

  test('كلمة واحدة: تامة أولًا وبلا تتابع حروف مخمّن', () {
    final yanhakum = index.search('ينهاكم');
    expect(refs('ينهاكم').take(2), ['60:8', '60:9']);
    expect(yanhakum.hits.first.rank, 0);
    // «ينهون» كلمة أخرى: آياتها التامة أولًا، و٦٠:٨ ليست منها.
    expect(refs('ينهون'), isNot(contains('60:8')));
    expect(index.search('ينهون').hits.first.rank, 0);
    // الرسم العثماني المكافئ لكلمة واحدة يعمل.
    expect(refs('الصلاة'), contains('2:43'));
    expect(refs('الزكاة'), contains('2:43'));
    expect(refs('الرحمن').first, '1:1');
  });

  test('بحث رفيق: الآيات بالعبارة نفسها، وإنجليزي بلا تخمين', () {
    final ayahs = ayahSearch('لا ينهاكم', limit: 3);
    expect(ayahs.total, 1);
    expect(ayahs.hits.single.doc.id, '60:8');
    expect(ayahs.hits.single.score, 100);
    // لا نص آيات إنجليزي في التطبيق: الاستعلام الإنجليزي لا
    // يرجع آيات عربية بكلمة شبيهة.
    expect(ayahSearch('allah').total, 0);
    expect(ayahSearch('quran radio').total, 0);
  });
}
