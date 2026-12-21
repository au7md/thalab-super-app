import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/gallery_filter.dart';

void main() {
  final now = DateTime(2026, 12, 12, 21);
  GalleryMediaMeta meta({
    String title = 'IMG_0001.jpg',
    String folder = 'DCIM/Camera',
    bool isVideo = false,
    DateTime? created,
    int width = 1080,
    int height = 1920,
    int durationSeconds = 0,
    bool isFavorite = false,
  }) => GalleryMediaMeta(
    title: title,
    folder: folder,
    isVideo: isVideo,
    created: created ?? DateTime(2026, 12, 10),
    width: width,
    height: height,
    durationSeconds: durationSeconds,
    isFavorite: isFavorite,
  );

  group('بحث أبعد من اسم الملف', () {
    test('اسم الملف والمجلد بتطبيع عربي وأرقام مشرقية', () {
      final m = meta(title: 'صُورة_الأهل.jpg', folder: 'Pictures/العائلة');
      expect(galleryMatchesQuery(m, 'صوره الاهل', now: now), isTrue);
      expect(galleryMatchesQuery(m, 'العائله', now: now), isTrue);
      expect(galleryMatchesQuery(meta(), 'IMG ٠٠٠١', now: now), isTrue);
      expect(galleryMatchesQuery(m, 'غير موجود', now: now), isFalse);
    });

    test('النوع والشهر والسنة واليوم النسبي', () {
      final vid = meta(
        title: 'VID_9.mp4',
        isVideo: true,
        created: DateTime(2026, 12, 12),
      );
      expect(galleryMatchesQuery(vid, 'فيديو ديسمبر ٢٠٢٦', now: now), isTrue);
      expect(galleryMatchesQuery(vid, 'اليوم', now: now), isTrue);
      expect(galleryMatchesQuery(vid, 'صورة', now: now), isFalse);
      expect(galleryMatchesQuery(vid, 'نوفمبر', now: now), isFalse);
      final yesterday = meta(created: DateTime(2026, 12, 11));
      expect(galleryMatchesQuery(yesterday, 'أمس', now: now), isTrue);
    });

    test('الأبعاد والاتجاه والمفضلة ولقطة الشاشة وتعديلات الثعلب', () {
      expect(galleryMatchesQuery(meta(), '1080x1920 طولية', now: now), isTrue);
      expect(galleryMatchesQuery(meta(), 'عرضية', now: now), isFalse);
      expect(
        galleryMatchesQuery(meta(isFavorite: true), 'مفضلة', now: now),
        isTrue,
      );
      expect(
        galleryMatchesQuery(
          meta(title: 'Screenshot_2026.png'),
          'لقطة شاشة',
          now: now,
        ),
        isTrue,
      );
      expect(
        galleryMatchesQuery(
          meta(title: 'Thalab_edit.jpg'),
          'تعديلات الثعلب',
          now: now,
        ),
        isTrue,
      );
    });

    test('مدة الفيديو والاستعلام الفارغ', () {
      final vid = meta(isVideo: true, durationSeconds: 95);
      expect(galleryMatchesQuery(vid, '1:35', now: now), isTrue);
      expect(galleryMatchesQuery(vid, '  ', now: now), isTrue);
    });
  });

  group('الفلاتر السريعة', () {
    test('النوع والمفضلة والاتجاه', () {
      const f = GalleryFilter(
        type: GalleryTypeFilter.video,
        orientation: GalleryOrientationFilter.landscape,
        favoritesOnly: true,
      );
      expect(
        galleryMatchesFilter(
          meta(isVideo: true, width: 1920, height: 1080, isFavorite: true),
          f,
          now: now,
        ),
        isTrue,
      );
      expect(galleryMatchesFilter(meta(isVideo: true), f, now: now), isFalse);
      expect(const GalleryFilter().isActive, isFalse);
      expect(f.isActive, isTrue);
    });

    test('الفترات بحدودها', () {
      bool period(GalleryPeriodFilter p, DateTime d) => galleryMatchesFilter(
        meta(created: d),
        GalleryFilter(period: p),
        now: now,
      );
      expect(period(GalleryPeriodFilter.today, DateTime(2026, 12, 12)), isTrue);
      expect(
        period(GalleryPeriodFilter.today, DateTime(2026, 12, 11)),
        isFalse,
      );
      // آخر 7 أيام شاملة اليوم: 6 ديسمبر داخل، 5 خارجه
      expect(
        period(GalleryPeriodFilter.lastWeek, DateTime(2026, 12, 6)),
        isTrue,
      );
      expect(
        period(GalleryPeriodFilter.lastWeek, DateTime(2026, 12, 5)),
        isFalse,
      );
      expect(
        period(GalleryPeriodFilter.thisMonth, DateTime(2026, 12, 1)),
        isTrue,
      );
      expect(
        period(GalleryPeriodFilter.thisMonth, DateTime(2026, 11, 30)),
        isFalse,
      );
      expect(
        period(GalleryPeriodFilter.thisYear, DateTime(2026, 1, 1)),
        isTrue,
      );
      expect(
        period(GalleryPeriodFilter.thisYear, DateTime(2025, 12, 31)),
        isFalse,
      );
    });

    test('أبعاد صفرية لا تطابق اتجاهًا', () {
      expect(
        galleryMatchesFilter(
          meta(width: 0, height: 0),
          const GalleryFilter(orientation: GalleryOrientationFilter.portrait),
          now: now,
        ),
        isFalse,
      );
    });
  });

  group('الترتيب والتطبيق الكامل', () {
    test('مؤشرات الترتيب القديمة محفوظة والجديد في الآخر', () {
      expect(GallerySort.values.take(4).map((e) => e.name), [
        'newest',
        'oldest',
        'nameAsc',
        'nameDesc',
      ]);
    });

    test('الأكبر أبعادًا والأطول فيديو مع كسر تعادل حتمي', () {
      final items = [
        meta(title: 'b.jpg', width: 100, height: 100),
        meta(title: 'a.jpg', width: 4000, height: 3000),
        meta(title: 'c.mp4', isVideo: true, durationSeconds: 600),
      ];
      final largest = applyGallery(
        items,
        (m) => m,
        sort: GallerySort.largest,
        now: now,
      );
      expect(largest.first.title, 'a.jpg');
      final longest = applyGallery(
        items,
        (m) => m,
        sort: GallerySort.longest,
        now: now,
      );
      expect(longest.first.title, 'c.mp4');
    });

    test('بحث + فلتر + ترتيب معًا', () {
      final items = [
        meta(title: 'x.mp4', isVideo: true, created: DateTime(2026, 12, 1)),
        meta(title: 'y.mp4', isVideo: true, created: DateTime(2026, 12, 11)),
        meta(title: 'z.jpg', created: DateTime(2026, 12, 11)),
      ];
      final out = applyGallery(
        items,
        (m) => m,
        query: 'فيديو',
        filter: const GalleryFilter(period: GalleryPeriodFilter.lastWeek),
        sort: GallerySort.oldest,
        now: now,
      );
      expect(out.map((m) => m.title), ['y.mp4']);
    });
  });
}
