import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/gallery_dup_verify.dart';
import 'package:thalab_app/features/media/gallery_dupes.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('gal19_');
  });
  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  File make(String name, List<int> bytes, {DateTime? modified}) {
    final f = File('${dir.path}/$name')..writeAsBytesSync(bytes);
    if (modified != null) f.setLastModifiedSync(modified);
    return f;
  }

  test('يقرأ الحجم وبصمة العينة ووقت التعديل من الملف', () async {
    final bytes = List<int>.generate(5000, (i) => i % 251);
    final when = DateTime(2026, 1, 2, 3, 4, 5);
    final f = make('a.jpg', bytes, modified: when);
    final results = await GalleryDupVerifier().run([
      GalleryDupVerifyJob(id: 'a', path: f.path),
    ]).toList();
    expect(results, hasLength(1));
    final r = results.single;
    expect(r.unreadable, isFalse);
    expect(r.unchanged, isFalse);
    expect(r.evidence!.sizeBytes, bytes.length);
    expect(
      r.evidence!.fingerprint,
      galleryDupFingerprint(bytes.length, [bytes]),
    );
    expect(
      r.evidence!.modifiedMillis,
      f.statSync().modified.millisecondsSinceEpoch,
    );
  });

  test('ختم معروف مطابق: لا إعادة قراءة ويرجع unchanged', () async {
    final when = DateTime(2026, 1, 2, 3, 4, 5);
    final f = make('a.jpg', List<int>.filled(4000, 7), modified: when);
    final stamp = f.statSync();
    // محتوى مختلف بنفس الحجم ووقت التعديل نفسه: لو أُعيدت القراءة
    // لتغيّرت البصمة، فـunchanged يثبت أن القراءة لم تحدث.
    f.writeAsBytesSync(List<int>.filled(4000, 9));
    f.setLastModifiedSync(when);
    final results = await GalleryDupVerifier().run([
      GalleryDupVerifyJob(
        id: 'a',
        path: f.path,
        knownSizeBytes: stamp.size,
        knownModifiedMillis: stamp.modified.millisecondsSinceEpoch,
      ),
    ]).toList();
    expect(results.single.unchanged, isTrue);
    expect(results.single.evidence, isNull);
  });

  test('تغير وقت التعديل يُبطل الختم: إعادة قراءة ببصمة جديدة', () async {
    final f = make(
      'a.jpg',
      List<int>.filled(4000, 7),
      modified: DateTime(2026, 1, 2, 3, 4, 5),
    );
    final stamp = f.statSync();
    f.writeAsBytesSync(List<int>.filled(4000, 9));
    f.setLastModifiedSync(DateTime(2026, 1, 2, 3, 4, 6));
    final results = await GalleryDupVerifier().run([
      GalleryDupVerifyJob(
        id: 'a',
        path: f.path,
        knownSizeBytes: stamp.size,
        knownModifiedMillis: stamp.modified.millisecondsSinceEpoch,
      ),
    ]).toList();
    expect(results.single.unchanged, isFalse);
    expect(
      results.single.evidence!.fingerprint,
      galleryDupFingerprint(4000, [List<int>.filled(4000, 9)]),
    );
  });

  test('ملف مفقود أو فارغ: unreadable بلا دليل', () async {
    final empty = make('empty.jpg', const []);
    final results = await GalleryDupVerifier().run([
      GalleryDupVerifyJob(id: 'gone', path: '${dir.path}/nope.jpg'),
      GalleryDupVerifyJob(id: 'empty', path: empty.path),
    ]).toList();
    expect(results.map((r) => r.id), ['gone', 'empty']);
    expect(results.every((r) => r.unreadable && r.evidence == null), isTrue);
  });

  test('الإلغاء يقتل العمل فعليًا: البث ينتهي ولا تصل كل النتائج', () async {
    // ملفات كثيرة بعينة كاملة (192KB) حتى لا ينتهي العمل قبل الإلغاء.
    final jobs = <GalleryDupVerifyJob>[];
    for (var i = 0; i < 300; i++) {
      final f = make(
        'f$i.bin',
        List<int>.generate(galleryDupSampleBytes * 3, (j) => (j + i) % 251),
      );
      jobs.add(GalleryDupVerifyJob(id: '$i', path: f.path));
    }
    final verifier = GalleryDupVerifier();
    final seen = <GalleryDupVerifyResult>[];
    await for (final r in verifier.run(jobs)) {
      seen.add(r);
      verifier.cancel();
    }
    expect(seen, isNotEmpty);
    expect(seen.length, lessThan(jobs.length));
  });
}
