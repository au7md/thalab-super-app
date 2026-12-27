import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';

/// R-08: توقيتات آيات جزئية محفوظة للأبد.
/// `parseQuranAyahTimings` كان يقبل أي مجموعة غير فارغة
/// (آيات ناقصة أو مكررة أو صفوف فاسدة تُتخطى صامتًا)،
/// والمتحكم كان يثق بأي ملف كاش غير فارغ بلا إصدار ولا
/// انتهاء فلا يُعاد الجلب أبدًا وتتزامن الآية المعروضة
/// خطأً لبقية السورة. العقد: تغطية كاملة ١..عدد آيات
/// السورة مرة واحدة ببدايات متزايدة، وكاش مُصدَّر ينتهي
/// فيُعاد جلبه، والملف القديم الجزئي يُحذف لا يُورث.
void main() {
  String payload(List<List<int>> ayahs) =>
      '{"data":{"ayahs":[${ayahs.map((r) => '[${r.join(',')}]').join(',')}]}}';

  final full = payload([
    [-1, 0, 100],
    [0, 100, 169],
    [1, 169, 3200],
    [2, 3369, 9320],
    [3, 9500, 14000],
    [4, 14200, 18000],
    [5, 18200, 23000],
    [6, 23200, 30000],
    [7, 32194, 48013],
  ]);

  test('التغطية الكاملة مع بسملة واستعاذة تُقبل مرتبة', () {
    final timings = parseQuranAyahTimings(full, maxVerse: 7);
    expect(timings.map((t) => t.verse), [1, 2, 3, 4, 5, 6, 7]);
    expect(
      quranVerseAtPosition(timings, const Duration(milliseconds: 5000)),
      2,
    );
  });

  test('آية ناقصة واحدة ترفض المجموعة كلها لا تُحفظ جزئية', () {
    final partial = payload([
      [1, 169, 3200],
      [2, 3369, 9320],
      [7, 32194, 48013],
    ]);
    expect(parseQuranAyahTimings(partial, maxVerse: 7), isEmpty);
  });

  test('آية مكررة أو خارج عدد السورة ترفض المجموعة كلها', () {
    final duplicate = payload([
      [1, 0, 100],
      [1, 100, 200],
      [2, 200, 300],
    ]);
    expect(parseQuranAyahTimings(duplicate, maxVerse: 2), isEmpty);
    final outOfRange = payload([
      [1, 0, 100],
      [2, 100, 200],
      [99, 200, 300],
    ]);
    expect(parseQuranAyahTimings(outOfRange, maxVerse: 2), isEmpty);
  });

  test('صف فاسد لآية داخل السورة يرفض الكل لا يُتخطى صامتًا', () {
    final badRow = payload([
      [1, 0, 100],
      [2, -5, 50],
      [3, 200, 300],
    ]);
    expect(parseQuranAyahTimings(badRow, maxVerse: 3), isEmpty);
    final absurdEnd = payload([
      [1, 0, 100],
      [2, 100, 999999999],
    ]);
    expect(parseQuranAyahTimings(absurdEnd, maxVerse: 2), isEmpty);
  });

  test('بدايات غير متزايدة مع ترتيب الآيات ترفض المجموعة', () {
    final shuffled = payload([
      [1, 1000, 2000],
      [2, 500, 900],
      [3, 2100, 3000],
    ]);
    expect(parseQuranAyahTimings(shuffled, maxVerse: 3), isEmpty);
  });

  test('الكاش مُصدَّر وله انتهاء والقديم يُحذف لا يُقرأ للأبد', () {
    final data = File('lib/features/rafiq/quran_audio_data.dart')
        .readAsStringSync();
    expect(data, contains('kQuranTimingsCacheVersion'));
    expect(data, contains('kQuranTimingsCacheMaxAge'));
    expect(data, contains('timings_v'));

    final controller = File('lib/features/rafiq/recitations_controller.dart')
        .readAsStringSync();
    final start = controller.indexOf('Future<void> _loadSurahTimings(');
    final end = controller.indexOf('Future<void> playResume()', start);
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    final segment = controller.substring(start, end);
    expect(segment, contains('quranTimingsCacheFileName'));
    expect(segment, contains('quranTimingsLegacyCacheFileName'));
    expect(segment, contains('quranTimingsCacheFresh'));
    expect(
      segment,
      isNot(contains(r"'${dir.path}/timings_${safeEdition}_")),
      reason: 'اسم الكاش القديم بلا إصدار كان يُقرأ للأبد',
    );
  });
}
