import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/gallery_organize.dart';

GalleryAssetMeta asset(
  String id, {
  String title = 'IMG_1.jpg',
  bool video = false,
  DateTime? created,
  int w = 4000,
  int h = 3000,
  int dur = 0,
  int? size,
}) => GalleryAssetMeta(
  id: id,
  title: title,
  isVideo: video,
  created: created ?? DateTime(2026, 12, 13, 10),
  width: w,
  height: h,
  durationSeconds: dur,
  sizeBytes: size,
);

void main() {
  group('الوسوم', () {
    test('تنظيف: # ومسافات وحد طول', () {
      expect(cleanGalleryTag('  #عائلة  '), 'عائلة');
      expect(cleanGalleryTag('رحلة   البحر'), 'رحلة البحر');
      expect(cleanGalleryTag('###'), '');
      expect(cleanGalleryTag('x' * 40).length, galleryTagMaxLength);
    });

    test('إدخال بفواصل عربية وإنجليزية بلا تكرار بالمفتاح المطبّع', () {
      expect(parseGalleryTagsInput('عائلة، بحر, عائله\nFamily, family'), [
        'عائلة',
        'بحر',
        'Family',
      ]);
      expect(parseGalleryTagsInput(' ، , '), isEmpty);
    });

    test('إضافة/إزالة/كل الوسوم بعدّادها وترتيبها', () {
      var tags = GalleryTags.empty
          .addTags(['1', '2'], ['عائلة', 'بحر'])
          .addTags(['1'], ['عائله', 'سفر']);
      expect(tags.tagsFor('1'), ['عائلة', 'بحر', 'سفر']);
      expect(tags.allHaveTag(['1', '2'], 'عائلة'), isTrue);
      expect(tags.allHaveTag(['1', '2'], 'بحر'), isTrue);
      expect(tags.assetIdsForTag('عائله'), {'1', '2'});
      expect(tags.allTags.map((e) => (e.tag, e.count)).toList(), [
        ('بحر', 2), // تعادل العدد: الترتيب بالاسم المطبّع
        ('عائلة', 2),
        ('سفر', 1),
      ]);
      tags = tags.removeTag(['1', '2'], 'عائلة');
      expect(tags.tagsFor('2'), ['بحر']);
      expect(tags.allTags.any((e) => e.tag == 'عائلة'), isFalse);
    });

    test('حد الوسوم لكل أصل محترم', () {
      final many = [for (var i = 0; i < 30; i++) 'وسم$i'];
      final tags = GalleryTags.empty.addTags(['1'], many);
      expect(tags.tagsFor('1').length, galleryTagsPerAssetMax);
    });

    test('ترميز/فكّ دائري، وفكّ فاسد لا يسقط شيئًا', () {
      final tags = GalleryTags.empty.addTags(['42'], ['عائلة']);
      expect(GalleryTags.decode(tags.encode()).tagsFor('42'), ['عائلة']);
      expect(GalleryTags.decode(null).isEmpty, isTrue);
      expect(GalleryTags.decode('مش json').isEmpty, isTrue);
      expect(GalleryTags.decode('[1,2]').isEmpty, isTrue);
      // أنواع عبثية داخل JSON صالح تُنقّى لا تُقبل كما هي
      final dirty = GalleryTags.decode(
        '{"": ["x"], "7": "مش قائمة", "8": ["#بحر", "بحر", "", 5]}',
      );
      expect(dirty.tagsFor('8'), ['بحر', '5']);
      expect(dirty.tagsFor('7'), isEmpty);
    });

    test('نسيان أصول محذوفة فقط', () {
      final tags = GalleryTags.empty.addTags(['1', '2'], ['بحر']);
      expect(tags.forgetAssets(['1']).tagsFor('2'), ['بحر']);
      expect(tags.forgetAssets(['9']).tagsFor('1'), ['بحر']);
    });
  });

  group('المكررات المحتملة', () {
    test('اسم أساسي: امتداد ولواحق نسخ تُطوى', () {
      expect(galleryDuplicateBaseName('IMG_1 (1).jpg'), 'img 1');
      expect(galleryDuplicateBaseName('IMG_1 - Copy.jpg'), 'img 1');
      expect(galleryDuplicateBaseName('IMG_1_copy_2.jpg'), 'img 1');
      expect(galleryDuplicateBaseName('صورة نسخة.jpg'), 'صوره');
      expect(galleryDuplicateBaseName('IMG_2.jpg'), 'img 2');
    });

    test('نفس الاسم والأبعاد مجموعة، والأقدم أولًا', () {
      final groups = findGalleryDuplicates([
        asset('b', title: 'IMG_1 (1).jpg', created: DateTime(2026, 12, 2)),
        asset('a', created: DateTime(2026, 12, 1)),
        asset('c', title: 'IMG_9.jpg'),
      ]);
      expect(groups.length, 1);
      expect(
        groups.single.reason,
        GalleryDuplicateReason.sameNameAndDimensions,
      );
      expect(groups.single.items.map((e) => e.id), ['a', 'b']);
    });

    test('نفس الأبعاد فقط (burst) لا يُجمَّع — صدق الكشف', () {
      final groups = findGalleryDuplicates([
        asset(
          'a',
          title: 'IMG_1.jpg',
          created: DateTime(2026, 12, 1, 10, 0, 0),
        ),
        asset(
          'b',
          title: 'IMG_2.jpg',
          created: DateTime(2026, 12, 1, 10, 0, 1),
        ),
      ]);
      expect(groups, isEmpty);
    });

    test('نفس اللحظة والأبعاد باسم مختلف مجموعة لحظة', () {
      final t = DateTime(2026, 12, 1, 10, 0, 0);
      final groups = findGalleryDuplicates([
        asset('a', title: 'IMG_1.jpg', created: t),
        asset('b', title: 'تصدير.jpg', created: t),
      ]);
      expect(
        groups.single.reason,
        GalleryDuplicateReason.sameMomentAndDimensions,
      );
    });

    test('اختلاف أبعاد/نوع/مدة أو أبعاد صفرية يمنع التجميع', () {
      expect(
        findGalleryDuplicates([
          asset('a'),
          asset('b', title: 'IMG_1 (1).jpg', w: 2000, h: 1500),
        ]),
        isEmpty,
      );
      expect(
        findGalleryDuplicates([
          asset('a', video: true, dur: 30, title: 'VID.mp4'),
          asset('b', video: true, dur: 31, title: 'VID (1).mp4'),
        ]),
        isEmpty,
      );
      expect(
        findGalleryDuplicates([
          asset('a', w: 0, h: 0),
          asset('b', title: 'IMG_1 (1).jpg', w: 0, h: 0),
        ]),
        isEmpty,
      );
    });

    test('GAL-18: مرشح بالحجم يشمل المعاد تسميته بتاريخ مختلف', () {
      // الاسم والتاريخ مختلفان تمامًا: الكشف الوصفي يفوتهما،
      // وتجميع الحجم+الأبعاد يلتقطهما مرشحَين للتحقق بالمحتوى.
      final assets = [
        asset(
          'a',
          title: 'IMG_1.jpg',
          created: DateTime(2026, 1, 1),
          size: 123456,
        ),
        asset(
          'b',
          title: 'صورة البحر النهائية.jpg',
          created: DateTime(2026, 12, 1),
          size: 123456,
        ),
        asset('c', title: 'أخرى.jpg', created: DateTime(2026, 6, 1), size: 999),
      ];
      expect(findGalleryDuplicates(assets), isEmpty);
      final candidates = findGalleryDuplicateCandidatesBySize(assets);
      expect(candidates.length, 1);
      expect(
        candidates.single.reason,
        GalleryDuplicateReason.sameSizeAndDimensions,
      );
      expect(candidates.single.items.map((e) => e.id), ['a', 'b']);
    });

    test('GAL-18: حجم واحد لا يكفي وحده — أبعاد/مدة/نوع وحجم موجب', () {
      expect(
        findGalleryDuplicateCandidatesBySize([
          asset('a', size: 100),
          asset('b', title: 'x.jpg', w: 2000, h: 1500, size: 100),
        ]),
        isEmpty,
      );
      expect(
        findGalleryDuplicateCandidatesBySize([
          asset('a', video: true, dur: 30, title: 'v.mp4', size: 100),
          asset('b', video: true, dur: 31, title: 'w.mp4', size: 100),
        ]),
        isEmpty,
      );
      expect(
        findGalleryDuplicateCandidatesBySize([
          asset('a', size: 0),
          asset('b', title: 'x.jpg', size: 0),
          asset('c', title: 'y.jpg'),
          asset('d', title: 'z.jpg'),
        ]),
        isEmpty,
      );
    });

    test('GAL-18: مسح الحجم يقتصر على متشابهي الأبعاد والمدة', () {
      final ids = galleryDupSizeScanCandidateIds([
        asset('a'),
        asset('b', title: 'x.jpg'),
        asset('unique', title: 'u.jpg', w: 111, h: 222),
        asset('zero1', title: 'z1.jpg', w: 0, h: 0),
        asset('zero2', title: 'z2.jpg', w: 0, h: 0),
        asset('vid', video: true, dur: 30, title: 'v.mp4'),
      ]);
      expect(ids, {'a', 'b'});
    });

    test('لا تجميع مزدوج: مجموعة الاسم تسبق مجموعة اللحظة', () {
      final t = DateTime(2026, 12, 1);
      final groups = findGalleryDuplicates([
        asset('a', created: t),
        asset('b', title: 'IMG_1 (1).jpg', created: t),
        asset('c', title: 'آخر.jpg', created: t),
      ]);
      expect(groups.length, 1);
      expect(groups.single.items.map((e) => e.id), ['a', 'b']);
    });
  });

  group('الذكريات', () {
    test('نفس اليوم من سنوات سابقة فقط، الأقرب سنة أولًا', () {
      final today = DateTime(2026, 12, 13, 9);
      final mem = galleryMemoriesOnThisDay([
        asset('old', created: DateTime(2023, 12, 13, 20)),
        asset('recent', created: DateTime(2025, 12, 13, 8)),
        asset('today', created: DateTime(2026, 12, 13, 1)),
        asset('other-day', created: DateTime(2024, 12, 12)),
        asset('future', created: DateTime(2027, 12, 13)),
      ], today: today);
      expect(mem.map((e) => e.id), ['recent', 'old']);
      expect(galleryMemoryYearsAgo(DateTime(2023, 12, 13), today), 3);
    });

    test('29 فبراير يظهر 28 فبراير في غير الكبيسة فقط', () {
      final leapDay = asset('leap', created: DateTime(2024, 2, 29));
      expect(
        galleryMemoriesOnThisDay([
          leapDay,
        ], today: DateTime(2026, 2, 28)).length,
        1,
      );
      // في سنة كبيسة ينتظر يومه الحقيقي
      expect(
        galleryMemoriesOnThisDay([leapDay], today: DateTime(2028, 2, 28)),
        isEmpty,
      );
      expect(
        galleryMemoriesOnThisDay([
          leapDay,
        ], today: DateTime(2028, 2, 29)).length,
        1,
      );
    });
  });
}
