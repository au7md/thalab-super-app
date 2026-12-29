import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/gallery_album_meta_load.dart';

/// GAL-05 (P3، تدقيق 2026-12-27): عدد وغلاف كل ألبوم كانا
/// يُجلبان متتابعين ألبومًا بعد ألبوم، فزمن ظهور الألبومات
/// مجموع زمن كل ألبوم. المطلوب توازٍ محدود: عدة ألبومات
/// معًا بسقف ثابت لا يغرق قناة الوسائط، مع بقاء الترتيب
/// وعزل فشل ألبوم واحد عن الباقي.
void main() {
  test('التوازي محدود بالسقف ويبدأ أكثر من ألبوم معًا', () async {
    var active = 0;
    var peak = 0;
    final gates = <int, Completer<void>>{};
    final future = galleryMapBounded<int, int>(
      List.generate(10, (i) => i),
      concurrency: galleryAlbumMetaConcurrency,
      task: (i) async {
        active++;
        if (active > peak) peak = active;
        final gate = Completer<void>();
        gates[i] = gate;
        await gate.future;
        active--;
        return i * 10;
      },
    );
    // دع العمال يبدأون: يجب أن يبدأ السقف كاملًا لا واحد فقط
    // (المتتابع القديم) ولا العشرة كلهم (توازٍ بلا حد).
    await Future<void>.delayed(Duration.zero);
    expect(gates.length, galleryAlbumMetaConcurrency);
    expect(peak, galleryAlbumMetaConcurrency);
    expect(galleryAlbumMetaConcurrency, inInclusiveRange(2, 8));
    // إكمال واحد يفتح مكانًا للتالي وحده.
    gates[0]!.complete();
    await Future<void>.delayed(Duration.zero);
    expect(gates.length, galleryAlbumMetaConcurrency + 1);
    for (final gate in gates.values) {
      if (!gate.isCompleted) gate.complete();
    }
    // الباقون يبدأون تباعًا؛ أكمل كل ما يظهر حتى تنتهي الكل.
    var done = false;
    unawaited(future.then((_) => done = true));
    while (!done) {
      await Future<void>.delayed(Duration.zero);
      for (final gate in gates.values) {
        if (!gate.isCompleted) gate.complete();
      }
    }
    expect(await future, [for (var i = 0; i < 10; i++) i * 10]);
    expect(peak, lessThanOrEqualTo(galleryAlbumMetaConcurrency));
  });

  test('النتيجة بترتيب الإدخال مهما اختلف زمن الإكمال', () async {
    final result = await galleryMapBounded<int, String>(
      [0, 1, 2, 3, 4, 5],
      concurrency: 3,
      task: (i) async {
        // الأوائل أبطأ: الإكمال عكس الترتيب تقريبًا.
        await Future<void>.delayed(Duration(milliseconds: (6 - i) * 5));
        return 'album$i';
      },
    );
    expect(result, [for (var i = 0; i < 6; i++) 'album$i']);
  });

  test('قائمة فارغة وسقف أكبر من العناصر وسقف غير صالح', () async {
    expect(
      await galleryMapBounded<int, int>(
        const [],
        concurrency: 4,
        task: (i) async => i,
      ),
      isEmpty,
    );
    expect(
      await galleryMapBounded<int, int>(
        [1, 2],
        concurrency: 99,
        task: (i) async => i + 1,
      ),
      [2, 3],
    );
    // سقف صفر أو سالب لا يجمّد: يُقصّ إلى عامل واحد.
    expect(
      await galleryMapBounded<int, int>(
        [1, 2, 3],
        concurrency: 0,
        task: (i) async => i * 2,
      ),
      [2, 4, 6],
    );
  });

  test('تحميل الألبومات يستعمل التوازي المحدود لا الحلقة المتتابعة', () {
    final load = File('lib/features/media/gallery_screen_load.dart')
        .readAsStringSync();
    expect(load, contains('galleryMapBounded'));
    expect(load, contains('galleryAlbumMetaConcurrency'));
    // لا بقاء لحلقة «لكل مسار انتظر عدده ثم غلافه» المتتابعة.
    expect(load, isNot(contains('for (final p in paths)')));
    // عزل الفشل والفرز القائمان يبقيان: ألبوم فاشل أو فارغ
    // يُتخطى وحده، و«الكل» أولًا ثم العدد تنازليًا.
    expect(load, contains("debugPrint('album meta:"));
    expect(load, contains('a.path.isAll'));
  });
}
