// التلاوة الصوتية: الروابط الثابتة، وكاش الجهاز (إضافة/قراءة/حذف)،
// ومنع أي صوت محزَّم داخل التطبيق.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';

import 'support/lib_source.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('quran_audio_test');
  });

  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test('روابط المصدر ثابتة ومطابقة لما نُشر', () {
    final sources = libSource('lib/core/content_sources.dart');
    expect(sources, contains("kQuranAudioEdition = 'ar.alafasy'"));
    final src = libSource('lib/features/rafiq/quran_audio_data.dart');
    expect(src, contains('cdn.islamic.network/quran/audio-surah/'));
    expect(src, contains('cdn.islamic.network/quran/audio/'));
    expect(src, contains('alquran.cloud/terms-and-conditions'));
    expect(sources, contains('kQuranAudioReciterAr'));
    expect(sources, contains('kMp3QuranRightsUrl'));
    expect(src, contains('server11.mp3quran.net/yasser/'));
    expect(src, contains('server6.mp3quran.net/qtm/'));
    expect(
      quranSurahAudioUrl(2, edition: 'mp3quran.yasser-dosari'),
      'https://server11.mp3quran.net/yasser/002.mp3',
    );
    expect(
      quranMp3QuranAyahUrl(2, 255, edition: 'mp3quran.nasser-qatami'),
      'https://api.mp3quran.net/v4/recitations/nasser-qatami/r1'
      '/surahs/2/clip?ayah=255',
    );
  });

  test('ركن التلاوات هو الوصول الوحيد والسورة كاملة واضحة', () {
    expect(
      File('lib/features/rafiq/quran_audio_sheet.dart').existsSync(),
      isFalse,
    );
    final screen = libSource('lib/features/rafiq/recitations_screen.dart');
    final controller = libSource(
      'lib/features/rafiq/recitations_controller.dart',
    );
    // بنية أحمد المعتمدة: ثلاثة تبويبات (القرآن/بثوث هادئة/
    // المزيد) بلا ركن ولا نوادر، وبطاقات شيوخ بدائرة صورة
    // تفتح الفهرس، وكارت مشغل مصغر يفتح شاشة التشغيل الكاملة.
    expect(screen, contains("'القرآن', 'بثوث هادئة', 'المزيد'"));
    expect(screen, isNot(contains('ركن النوادر')));
    expect(screen, contains('CircleArtwork'));
    expect(screen, contains('_SheikhCard'));
    expect(screen, contains('_PlayerCard'));
    expect(screen, contains('fullSurah: true'));
    expect(controller, contains('ConcatenatingAudioSource'));
    expect(controller, contains('bool? fullSurah'));
  });

  test('مفيش صوت تلاوة محزَّم في الـAPK', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, isNot(contains('quran_audio')));
    expect(Directory('assets/audio/quran').existsSync(), isFalse);
    final src = libSource('lib/features/rafiq/quran_audio_data.dart');
    // المصدر الوحيد للصوت هو الشبكة، لا rootBundle.
    expect(src, isNot(contains('rootBundle')));
    expect(src, contains('HttpClient'));
  });

  test('الكاش: حفظ سورة، قراءتها، حجمها، وحذفها', () async {
    QuranAudioStore.debugDirOverride = tmp;
    addTearDown(() => QuranAudioStore.debugDirOverride = null);

    expect(await QuranAudioStore.isDownloaded(2), isFalse);
    expect(await QuranAudioStore.downloadedSurahs(), isEmpty);
    expect(await QuranAudioStore.totalBytes(), 0);

    final file = await QuranAudioStore.fileForSurah(2);
    await file.writeAsBytes(List<int>.filled(60 * 1024, 7));

    expect(await QuranAudioStore.isDownloaded(2), isTrue);
    expect(await QuranAudioStore.downloadedSurahs(), {2});
    expect(await QuranAudioStore.totalBytes(), 60 * 1024);

    await QuranAudioStore.deleteSurah(2);
    expect(await QuranAudioStore.isDownloaded(2), isFalse);
    expect(await QuranAudioStore.totalBytes(), 0);
  });

  test('ملف أصغر من الحد لا يُعتبر سورة محفوظة', () async {
    QuranAudioStore.debugDirOverride = tmp;
    addTearDown(() => QuranAudioStore.debugDirOverride = null);
    final file = await QuranAudioStore.fileForSurah(36);
    await file.writeAsBytes(List<int>.filled(1024, 1));
    expect(await QuranAudioStore.isDownloaded(36), isFalse);
    expect(await QuranAudioStore.downloadedSurahs(), isEmpty);
  });

  test('حذف الكل يشيل كل الملفات ويترك المجلد', () async {
    QuranAudioStore.debugDirOverride = tmp;
    addTearDown(() => QuranAudioStore.debugDirOverride = null);
    await (await QuranAudioStore.fileForSurah(1))
        .writeAsBytes(List<int>.filled(60 * 1024, 1));
    await (await QuranAudioStore.fileForSurah(112))
        .writeAsBytes(List<int>.filled(60 * 1024, 2));
    expect((await QuranAudioStore.downloadedSurahs()).length, 2);
    await QuranAudioStore.deleteAll();
    expect(await QuranAudioStore.downloadedSurahs(), isEmpty);
    expect(await tmp.exists(), isTrue);
  });

  test('الترقيم العام للآيات مطابق للمصحف', () {
    expect(quranGlobalAyahNumber(1, 1), 1);
    // الفاتحة ٧ آيات، فأول آية في البقرة رقمها ٨.
    expect(quranGlobalAyahNumber(2, 1), 8);
    expect(quranGlobalAyahNumber(2, 286), 293);
    // آخر آية في المصحف.
    expect(quranGlobalAyahNumber(114, 6), 6236);
  });

  test('رابط الآية ومسار كاشها بالترقيم العام', () async {
    QuranAudioStore.debugDirOverride = tmp;
    addTearDown(() => QuranAudioStore.debugDirOverride = null);
    expect(
      quranAyahAudioUrl(quranGlobalAyahNumber(2, 255)),
      'https://cdn.islamic.network/quran/audio/128/ar.alafasy/262.mp3',
    );
    // عبد الباسط والسديس آياتهما 192 فقط عند المصدر،
    // وطلب 128 كان يرجع 403 فلا يعملان.
    expect(
      quranAyahAudioUrl(1, edition: 'ar.abdulbasitmurattal'),
      'https://cdn.islamic.network/quran/audio/192/'
      'ar.abdulbasitmurattal/1.mp3',
    );
    expect(
      quranAyahAudioUrl(1, edition: 'ar.abdurrahmaansudais'),
      'https://cdn.islamic.network/quran/audio/192/'
      'ar.abdurrahmaansudais/1.mp3',
    );
    // ملفات السورة من mp3quran لتطابق توقيتات آياتها،
    // والسديس صار له ملف سورة كاملة كالباقين.
    expect(
      quranSurahAudioUrl(112, edition: 'ar.abdulbasitmurattal'),
      'https://server7.mp3quran.net/basit/112.mp3',
    );
    expect(
      quranSurahAudioUrl(1, edition: 'ar.abdurrahmaansudais'),
      'https://server11.mp3quran.net/sds/001.mp3',
    );
    expect(
      quranAyahTimingsUrl(1, edition: 'mp3quran.yasser-dosari'),
      'https://api.mp3quran.net/v4/recitations/yasser-dosari/r1'
      '/surahs/1/ayah-timings',
    );
    final file = await QuranAudioStore.fileForAyah(262);
    expect(file.path.endsWith('/ayah_262.mp3'), isTrue);
    expect(file.path.contains('surah_'), isFalse);
  });

  test('كاش الآيات: المحفوظ وحده يُحسب، والحذف يشيل آيات السورة فقط', () async {
    QuranAudioStore.debugDirOverride = tmp;
    addTearDown(() => QuranAudioStore.debugDirOverride = null);
    final first = quranGlobalAyahNumber(112, 1);
    // آية صالحة وآية أصغر من الحد الموحّد (1024 بايت).
    await (await QuranAudioStore.fileForAyah(first))
        .writeAsBytes(List<int>.filled(60 * 1024, 1));
    await (await QuranAudioStore.fileForAyah(first + 1))
        .writeAsBytes(List<int>.filled(512, 1));
    // وسورة كاملة محفوظة لازم تفضل زي ما هي.
    await (await QuranAudioStore.fileForSurah(1))
        .writeAsBytes(List<int>.filled(60 * 1024, 1));

    expect(await QuranAudioStore.cachedAyahsOfSurah(112), {first});

    await QuranAudioStore.deleteAyahsOfSurah(112);
    expect(await QuranAudioStore.cachedAyahsOfSurah(112), isEmpty);
    expect(await QuranAudioStore.isDownloaded(1), isTrue);
    expect(await QuranAudioStore.totalBytes(), 60 * 1024);
  });

  group('سقف الكاش الإجمالي وإخلاء LRU', () {
    Future<File> sized(String name, int bytes, DateTime modified) async {
      final file = File('${tmp.path}/$name');
      final raf = await file.open(mode: FileMode.write);
      try {
        await raf.truncate(bytes);
      } finally {
        await raf.close();
      }
      await file.setLastModified(modified);
      return file;
    }

    setUp(() {
      QuranAudioStore.debugDirOverride = tmp;
      addTearDown(() => QuranAudioStore.debugDirOverride = null);
    });

    test('السقف المعلن ٢٠٠ ميجا', () {
      expect(kQuranAudioCacheMaxBytes, 200 * 1024 * 1024);
    });

    test('تحت السقف لا يُحذف شيء', () async {
      final old = await sized('surah_1.mp3', 400, DateTime(2026, 1, 1));
      final freed = await QuranAudioStore.enforceCacheLimit(maxBytes: 1000);
      expect(freed, 0);
      expect(await old.exists(), isTrue);
    });

    test('فوق السقف يُخلى الأقدم أولًا حتى الهبوط للسقف', () async {
      final oldest = await sized('surah_1.mp3', 500, DateTime(2026, 1, 1));
      final middle = await sized('ayah_8.mp3', 400, DateTime(2026, 1, 2));
      final newest = await sized('surah_2.mp3', 400, DateTime(2026, 1, 3));
      final freed = await QuranAudioStore.enforceCacheLimit(maxBytes: 1000);
      // 1300 ← حذف الأقدم (500) يكفي: 800 ≤ 1000.
      expect(freed, 500);
      expect(await oldest.exists(), isFalse);
      expect(await middle.exists(), isTrue);
      expect(await newest.exists(), isTrue);
    });

    test('الأحدث لا يُحذف ولو وحده فوق السقف', () async {
      final only = await sized('surah_2.mp3', 5000, DateTime(2026, 1, 1));
      final freed = await QuranAudioStore.enforceCacheLimit(maxBytes: 1000);
      expect(freed, 0);
      expect(await only.exists(), isTrue);
    });

    test('المحمي والـkeep لا يُحذفان ولو الأقدم', () async {
      final kept = await sized('surah_1.mp3', 600, DateTime(2026, 1, 1));
      final playing = await sized('surah_36.mp3', 600, DateTime(2026, 1, 2));
      final victim = await sized('ayah_8.mp3', 600, DateTime(2026, 1, 3));
      final newest = await sized('surah_2.mp3', 600, DateTime(2026, 1, 4));
      QuranAudioStore.protect(playing);
      addTearDown(() => QuranAudioStore.unprotect(playing));
      await QuranAudioStore.enforceCacheLimit(
        maxBytes: 1000,
        keepPaths: {kept.path},
      );
      expect(await kept.exists(), isTrue);
      expect(await playing.exists(), isTrue);
      expect(await victim.exists(), isFalse);
      expect(await newest.exists(), isTrue);
    });

    test('markUsed يقدّم الملف فينجو من الإخلاء', () async {
      final used = await sized('surah_1.mp3', 600, DateTime(2026, 1, 1));
      final idle = await sized('surah_36.mp3', 600, DateTime(2026, 1, 2));
      await QuranAudioStore.markUsed(used);
      await QuranAudioStore.enforceCacheLimit(maxBytes: 1000);
      expect(await used.exists(), isTrue);
      expect(await idle.exists(), isFalse);
    });

    test('ملفات كل القراء واليتامى تدخل سقف الكاش', () async {
      final tagged = await sized(
        'surah_mp3q_ar_mahermuaiqly_2.mp3',
        600,
        DateTime(2026, 1, 1),
      );
      final orphan = await sized(
        'surah_mp3quran_yasser-dosari_2.mp3',
        600,
        DateTime(2026, 1, 2),
      );
      final ayahTagged = await sized(
        'ayah_ar_mahermuaiqly_123.mp3',
        600,
        DateTime(2026, 1, 3),
      );
      final newest = await sized('surah_2.mp3', 600, DateTime(2026, 1, 4));
      await QuranAudioStore.enforceCacheLimit(maxBytes: 1000);
      expect(await tagged.exists(), isFalse);
      expect(await orphan.exists(), isFalse);
      expect(await ayahTagged.exists(), isFalse);
      expect(await newest.exists(), isTrue);
    });

    test('part الجاري يبقى والميت يُحذف والغريب لا يُلمس', () async {
      final freshPart = await sized('surah_2.mp3.part', 900, DateTime.now());
      final stalePart = await sized(
        'surah_3.mp3.part',
        900,
        DateTime.now().subtract(const Duration(hours: 2)),
      );
      final foreign = await sized('notes.txt', 5000, DateTime(2026, 1, 1));
      final kept = await sized('surah_1.mp3', 400, DateTime(2026, 1, 2));
      await QuranAudioStore.enforceCacheLimit(maxBytes: 1000);
      expect(await freshPart.exists(), isTrue);
      expect(await stalePart.exists(), isFalse);
      expect(await foreign.exists(), isTrue);
      expect(await kept.exists(), isTrue);
    });

    // R-09: توقيتات التلاوات وبقاياها كانت خارج السقف:
    // ملفات timings في نفس مجلد الكاش لا تُحسب ولا تُخلى،
    // والقديمة/المُصدَّرة القديمة و`.part` الميت منها تبقى
    // للأبد ما لم تُفتح السورة نفسها عند القارئ نفسه.
    test('توقيتات حالية تُحسب في السقف وتُخلى LRU مع الصوت', () async {
      final timings = await sized(
        'timings_v2_ar_alafasy_2.json',
        600,
        DateTime(2026, 1, 1),
      );
      final middle = await sized('surah_36.mp3', 400, DateTime(2026, 1, 2));
      final newest = await sized('surah_2.mp3', 400, DateTime(2026, 1, 3));
      // ١٤٠٠ بالحساب الكامل؛ بلا التوقيتات ٨٠٠ تحت السقف فلا إخلاء.
      final freed = await QuranAudioStore.enforceCacheLimit(maxBytes: 1000);
      expect(freed, 600);
      expect(await timings.exists(), isFalse);
      expect(await middle.exists(), isTrue);
      expect(await newest.exists(), isTrue);
    });

    test('توقيتات أحدث من صوت قديم: الصوت الأقدم يُخلى أولًا', () async {
      final oldest = await sized('surah_36.mp3', 600, DateTime(2026, 1, 1));
      final timings = await sized(
        'timings_v2_mp3quran_yasser-dosari_36.json',
        400,
        DateTime(2026, 1, 2),
      );
      final newest = await sized('surah_2.mp3', 400, DateTime(2026, 1, 3));
      final freed = await QuranAudioStore.enforceCacheLimit(maxBytes: 1000);
      expect(freed, 600);
      expect(await oldest.exists(), isFalse);
      expect(await timings.exists(), isTrue);
      expect(await newest.exists(), isTrue);
    });

    test('بقايا توقيتات قديمة تُكنس ولو تحت السقف', () async {
      final legacy = await sized(
        'timings_ar_alafasy_2.json',
        300,
        DateTime(2026, 1, 1),
      );
      final oldVersion = await sized(
        'timings_v1_ar_alafasy_2.json',
        200,
        DateTime(2026, 1, 2),
      );
      final current = await sized(
        'timings_v2_ar_alafasy_2.json',
        100,
        DateTime(2026, 1, 3),
      );
      final foreign = await sized('timings_notes.json', 5000, DateTime(2026));
      final freed = await QuranAudioStore.enforceCacheLimit(maxBytes: 100000);
      expect(freed, 500);
      expect(await legacy.exists(), isFalse);
      expect(await oldVersion.exists(), isFalse);
      expect(await current.exists(), isTrue);
      expect(await foreign.exists(), isTrue);
    });

    test('part توقيتات ميت يُكنس والجاري يبقى', () async {
      final stalePart = await sized(
        'timings_v2_ar_alafasy_2.json.part',
        900,
        DateTime.now().subtract(const Duration(hours: 2)),
      );
      final freshPart = await sized(
        'timings_v2_ar_alafasy_36.json.part',
        900,
        DateTime.now(),
      );
      final kept = await sized('surah_2.mp3', 400, DateTime(2026, 1, 2));
      await QuranAudioStore.enforceCacheLimit(maxBytes: 1000);
      expect(await stalePart.exists(), isFalse);
      expect(await freshPart.exists(), isTrue);
      expect(await kept.exists(), isTrue);
    });
  });
  test('توقيتات الآيات تُفك وتزامن الآية مع الموضع', () {
    // R-08: تغطية كاملة فقط؛ الجزئية كانت تُحفظ للأبد.
    final timings = parseQuranAyahTimings(
      '{"data":{"surah":1,"ayahs":[[0,0,100],[1,169,3200],'
      '[2,3369,9320],[3,9500,14000],[4,14200,18000],'
      '[5,18200,23000],[6,23200,30000],[7,32194,48013]]}}',
      maxVerse: 7,
    );
    expect(timings.map((t) => t.verse), [1, 2, 3, 4, 5, 6, 7]);
    expect(quranVerseAtPosition(timings, Duration.zero), 1);
    expect(
      quranVerseAtPosition(timings, const Duration(milliseconds: 5000)),
      2,
    );
    expect(quranVerseAtPosition(timings, const Duration(seconds: 60)), 7);
    expect(parseQuranAyahTimings('not json'), isEmpty);
    // جزئية أو آية خارج عدد سورها أو توقيت عبثي: رفض كامل.
    expect(
      parseQuranAyahTimings(
        '{"data":{"ayahs":[[1,169,3200],[2,3369,9320],'
        '[7,32194,48013]]}}',
        maxVerse: 7,
      ),
      isEmpty,
    );
    final bounded = parseQuranAyahTimings(
      '{"data":{"ayahs":[[1,0,100],[99,100,200],[2,-5,50],'
      '[3,200,999999999]]}}',
      maxVerse: 7,
    );
    expect(bounded, isEmpty);
    expect(parseQuranAyahTimings('x' * (1024 * 1024 + 1)), isEmpty);
  });
}
