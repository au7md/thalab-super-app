import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/gallery_dupes.dart';
import 'package:thalab_app/features/media/gallery_organize.dart';

GalleryAssetMeta asset(
  String id, {
  String title = 'IMG_1.jpg',
  DateTime? created,
}) => GalleryAssetMeta(
  id: id,
  title: title,
  isVideo: false,
  created: created ?? DateTime(2026, 12, 13, 10),
  width: 4000,
  height: 3000,
);

GalleryDupEvidence ev(int size, String fp, [int modifiedMillis = 0]) =>
    GalleryDupEvidence(size, fp, modifiedMillis);

void main() {
  group('نطاقات العينة', () {
    test('ملف صغير يُقرأ كله كنطاق واحد، والصفر لا نطاقات له', () {
      expect(galleryDupSampleRanges(0), isEmpty);
      expect(galleryDupSampleRanges(-5), isEmpty);
      expect(galleryDupSampleRanges(1000), [(0, 1000)]);
      expect(galleryDupSampleRanges(galleryDupSampleBytes * 3), [
        (0, galleryDupSampleBytes * 3),
      ]);
    });

    test('ملف كبير: أول ووسط وآخر بلا تداخل وبحدود صحيحة', () {
      const size = 10 * 1024 * 1024;
      final ranges = galleryDupSampleRanges(size);
      expect(ranges.length, 3);
      expect(ranges.first, (0, galleryDupSampleBytes));
      expect(ranges.last, (size - galleryDupSampleBytes, size));
      for (final (start, end) in ranges) {
        expect(end - start, galleryDupSampleBytes);
        expect(start, greaterThanOrEqualTo(0));
        expect(end, lessThanOrEqualTo(size));
      }
      // مرتبة وغير متداخلة
      expect(ranges[0].$2, lessThanOrEqualTo(ranges[1].$1));
      expect(ranges[1].$2, lessThanOrEqualTo(ranges[2].$1));
    });
  });

  group('بصمة العينة', () {
    test('حتمية، وتتغير بتغير بايت أو الحجم أو حدود النطاقات', () {
      final a = galleryDupFingerprint(1000, [
        [1, 2, 3],
        [4, 5],
      ]);
      expect(
        galleryDupFingerprint(1000, [
          [1, 2, 3],
          [4, 5],
        ]),
        a,
      );
      expect(
        galleryDupFingerprint(1000, [
          [1, 2, 3],
          [4, 6],
        ]),
        isNot(a),
      );
      expect(
        galleryDupFingerprint(1001, [
          [1, 2, 3],
          [4, 5],
        ]),
        isNot(a),
      );
      // نفس البايتات بحدود نطاقات مختلفة بصمة مختلفة
      expect(
        galleryDupFingerprint(1000, [
          [1, 2],
          [3, 4, 5],
        ]),
        isNot(a),
      );
      expect(a.length, 16);
    });
  });

  group('بطلان الدليل بتغير الملف (GAL-19)', () {
    test('الدليل صالح فقط عند تطابق الحجم ووقت التعديل معًا', () {
      final e = ev(1000, 'a', 1700000000123);
      expect(
        galleryDupEvidenceIsCurrent(
          e,
          sizeBytes: 1000,
          modifiedMillis: 1700000000123,
        ),
        isTrue,
      );
      // تغير الحجم وحده أو وقت التعديل وحده يُبطل الدليل
      expect(
        galleryDupEvidenceIsCurrent(
          e,
          sizeBytes: 1001,
          modifiedMillis: 1700000000123,
        ),
        isFalse,
      );
      expect(
        galleryDupEvidenceIsCurrent(
          e,
          sizeBytes: 1000,
          modifiedMillis: 1700000000456,
        ),
        isFalse,
      );
    });

    test('دليل بلا وقت تعديل (صفر) لا يُعد صالحًا أبدًا', () {
      expect(
        galleryDupEvidenceIsCurrent(
          ev(1000, 'a'),
          sizeBytes: 1000,
          modifiedMillis: 0,
        ),
        isFalse,
      );
    });

    test('مطابقة ثانية التعديل: اختلاف الثانية يُبطل، وغيابها يُبطل', () {
      final e = ev(1000, 'a', 1700000000123);
      expect(galleryDupEvidenceMatchesSecond(e, 1700000000), isTrue);
      expect(galleryDupEvidenceMatchesSecond(e, 1700000001), isFalse);
      expect(galleryDupEvidenceMatchesSecond(e, null), isFalse);
      expect(galleryDupEvidenceMatchesSecond(e, 0), isFalse);
      expect(
        galleryDupEvidenceMatchesSecond(ev(1000, 'a'), 1700000000),
        isFalse,
      );
    });
  });

  group('حكم المجموعة', () {
    test('بلا أدلة أو بدليل واحد: غير متحقق', () {
      expect(
        assessGalleryDupGroup(['1', '2'], {}),
        GalleryDupVerdict.unverified,
      );
      expect(
        assessGalleryDupGroup(['1', '2'], {'1': ev(10, 'a')}),
        GalleryDupVerdict.unverified,
      );
    });

    test('حجم وبصمة متطابقان للكل: تطابق على الأرجح', () {
      expect(
        assessGalleryDupGroup(
          ['1', '2', '3'],
          {'1': ev(10, 'a'), '2': ev(10, 'a'), '3': ev(10, 'a')},
        ),
        GalleryDupVerdict.sameSizeAndSample,
      );
    });

    test('اختلاف الحجم يتقدم، واختلاف العينة عند تساوي الحجم', () {
      expect(
        assessGalleryDupGroup(['1', '2'], {'1': ev(10, 'a'), '2': ev(11, 'a')}),
        GalleryDupVerdict.differentSize,
      );
      expect(
        assessGalleryDupGroup(['1', '2'], {'1': ev(10, 'a'), '2': ev(10, 'b')}),
        GalleryDupVerdict.differentSample,
      );
    });

    test('دليل اختلاف مثبت لا يلغيه عضو لم يُقرأ أو تعذّرت قراءته', () {
      expect(
        assessGalleryDupGroup(
          ['1', '2', '3'],
          {'1': ev(10, 'a'), '2': ev(11, 'a')},
          unreadableIds: {'3'},
        ),
        GalleryDupVerdict.differentSize,
      );
    });

    test('تعذر قراءة بلا دليل اختلاف: لا حكم، ونقص بلا تعذر: غير متحقق', () {
      expect(
        assessGalleryDupGroup(
          ['1', '2'],
          {'1': ev(10, 'a')},
          unreadableIds: {'2'},
        ),
        GalleryDupVerdict.unreadable,
      );
      expect(
        assessGalleryDupGroup(
          ['1', '2', '3'],
          {'1': ev(10, 'a'), '2': ev(10, 'a')},
        ),
        GalleryDupVerdict.unverified,
      );
    });
  });

  group('خطة الإبقاء', () {
    test('يبقى الأقدم، والزائد الباقي مرتبًا بالإنشاء', () {
      final plan = galleryDupKeepPlan([
        asset('new', created: DateTime(2026, 12, 13)),
        asset('old', created: DateTime(2026, 1, 1)),
        asset('mid', created: DateTime(2026, 6, 1)),
      ], {});
      expect(plan.keepId, 'old');
      expect(plan.keepIsFavorite, isFalse);
      expect(plan.extraIds, ['mid', 'new']);
    });

    test('المفضلة تُبقى وتُحمى: لا تُقترح زائدة أبدًا ولو تعددت', () {
      final plan = galleryDupKeepPlan(
        [
          asset('old', created: DateTime(2026, 1, 1)),
          asset('fav1', created: DateTime(2026, 6, 1)),
          asset('fav2', created: DateTime(2026, 7, 1)),
          asset('new', created: DateTime(2026, 12, 1)),
        ],
        {'fav1', 'fav2'},
      );
      expect(plan.keepId, 'fav1');
      expect(plan.keepIsFavorite, isTrue);
      expect(plan.extraIds, ['old', 'new']); // fav2 محمية لا زائدة
    });

    test('كلها مفضلة: لا زائد مقترح أصلًا', () {
      final plan = galleryDupKeepPlan(
        [asset('1'), asset('2', created: DateTime(2026, 12, 14))],
        {'1', '2'},
      );
      expect(plan.extraIds, isEmpty);
    });

    test('تعادل الإنشاء يُحسم بالاسم ثم المعرّف بثبات', () {
      final plan = galleryDupKeepPlan([
        asset('b', title: 'IMG_1 (1).jpg'),
        asset('a', title: 'IMG_1.jpg'),
      ], {});
      expect(plan.keepId, 'a');
      expect(plan.extraIds, ['b']);
    });
  });

  group('تقدير ما يتحرر', () {
    test('المتحقق منها فقط: المثبت اختلافها وغير المتحقق لا تدخل', () {
      final groups = [
        (
          plan: const GalleryDupKeepPlan('k1', false, ['x', 'y']),
          verdict: GalleryDupVerdict.sameSizeAndSample,
        ),
        (
          plan: const GalleryDupKeepPlan('k2', false, ['z']),
          verdict: GalleryDupVerdict.differentSample,
        ),
        (
          plan: const GalleryDupKeepPlan('k3', false, ['w']),
          verdict: GalleryDupVerdict.unverified,
        ),
      ];
      expect(
        galleryDupReclaimableBytes(groups, {
          'x': ev(100, 'a'),
          'z': ev(50, 'b'),
          'w': ev(70, 'c'),
        }),
        100,
      );
      expect(galleryDupReclaimableBytes(groups, {}), isNull);
      expect(galleryDupReclaimableBytes(const [], {'x': ev(1, 'a')}), isNull);
    });
  });

  group('GAL-18: تأكيد مرشحي الحجم بالمحتوى قبل العرض', () {
    GalleryDuplicateGroup candidate(List<String> ids) => GalleryDuplicateGroup([
      for (final id in ids) asset(id, title: '$id.jpg'),
    ], GalleryDuplicateReason.sameSizeAndDimensions);

    test('بلا بصمات أو ببصمة واحدة: لا شيء يُعرض كمكرر', () {
      expect(
        confirmedGallerySizeDuplicates([
          candidate(['a', 'b']),
        ], {}),
        isEmpty,
      );
      expect(
        confirmedGallerySizeDuplicates(
          [
            candidate(['a', 'b']),
          ],
          {'a': ev(100, 'x')},
        ),
        isEmpty,
      );
    });

    test('حجم واحد وبصمة مختلفة: لا مجموعة (محتوى مختلف)', () {
      expect(
        confirmedGallerySizeDuplicates(
          [
            candidate(['a', 'b']),
          ],
          {'a': ev(100, 'x'), 'b': ev(100, 'y')},
        ),
        isEmpty,
      );
    });

    test('تطابق جزئي: المتطابقان فقط مجموعة، والمختلف يخرج', () {
      final groups = confirmedGallerySizeDuplicates(
        [
          candidate(['a', 'b', 'c']),
        ],
        {'a': ev(100, 'x'), 'b': ev(100, 'x'), 'c': ev(100, 'y')},
      );
      expect(groups.length, 1);
      expect(groups.single.items.map((e) => e.id), ['a', 'b']);
      expect(
        groups.single.reason,
        GalleryDuplicateReason.sameSizeAndDimensions,
      );
    });

    test('الدمج: المؤكدة أولًا ولا أصل يظهر في مجموعتين', () {
      final descriptive = [
        GalleryDuplicateGroup([
          asset('a'),
          asset('b', title: 'IMG_1 (1).jpg'),
        ], GalleryDuplicateReason.sameNameAndDimensions),
        GalleryDuplicateGroup([
          asset('c', title: 'VID.mp4'),
          asset('d', title: 'VID (1).mp4'),
        ], GalleryDuplicateReason.sameNameAndDimensions),
      ];
      final merged = mergeGalleryDuplicateGroups(
        descriptive: descriptive,
        confirmedSize: [
          candidate(['a', 'b']),
        ],
      );
      expect(merged.length, 2);
      expect(merged.first.reason, GalleryDuplicateReason.sameSizeAndDimensions);
      final allIds = merged.expand((g) => g.items.map((e) => e.id)).toList();
      expect(allIds.toSet().length, allIds.length);
      expect(merged.last.items.map((e) => e.id), ['c', 'd']);
    });
  });

  group('أقسام الذكريات بالسنة', () {
    test('الأقرب سنة أولًا وداخل السنة الأحدث أولًا', () {
      final today = DateTime(2026, 12, 13);
      final sections = groupGalleryMemoriesByYear([
        asset('a', created: DateTime(2023, 12, 13, 9)),
        asset('b', created: DateTime(2025, 12, 13, 8)),
        asset('c', created: DateTime(2025, 12, 13, 20)),
        asset('d', created: DateTime(2024, 12, 13, 12)),
      ], today: today);
      expect(sections.map((s) => s.yearsAgo), [1, 2, 3]);
      expect(sections.map((s) => s.year), [2025, 2024, 2023]);
      expect(sections.first.items.map((m) => m.id), ['c', 'b']);
      expect(sections.first.anchor, DateTime(2025, 12, 13, 20));
    });

    test('لا ذكريات: لا أقسام', () {
      expect(
        groupGalleryMemoriesByYear([], today: DateTime(2026, 12, 13)),
        isEmpty,
      );
    });
  });
}
