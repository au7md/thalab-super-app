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
    expect(src, contains('cdn.islamic.network/quran/audio-surah/128/'));
    expect(src, contains('cdn.islamic.network/quran/audio/128/'));
    expect(src, contains('alquran.cloud/terms-and-conditions'));
    expect(sources, contains('kQuranAudioReciterAr'));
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
}
