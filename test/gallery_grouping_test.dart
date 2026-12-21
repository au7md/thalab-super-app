// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/gallery_grouping.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  // الأحد ١٣ ديسمبر ٢٠٢٦ ظهرًا — مرجع ثابت لكل الحدود.
  final now = DateTime(2026, 12, 13, 12);

  group('تجميع حسب اليوم', () {
    test('اليوم/أمس/أول أمس/يوم أسبوع/تاريخ صريح بترتيب القائمة', () {
      final dates = [
        DateTime(2026, 12, 13, 9),
        DateTime(2026, 12, 13, 8),
        DateTime(2026, 12, 12, 23),
        DateTime(2026, 12, 11, 1),
        DateTime(2026, 12, 8, 10), // منذ ٥ أيام
        DateTime(2026, 12, 6, 10), // منذ ٧ أيام: تاريخ صريح
        DateTime(2025, 12, 13, 10),
      ];
      final groups = groupGalleryIndices(dates, GalleryGrouping.day, now: now);
      expect(groups.map((g) => g.kind), [
        GalleryGroupKind.today,
        GalleryGroupKind.yesterday,
        GalleryGroupKind.dayBeforeYesterday,
        GalleryGroupKind.recentWeekday,
        GalleryGroupKind.date,
        GalleryGroupKind.date,
      ]);
      expect(groups.first.indices, [0, 1]);
      expect(groups.expand((g) => g.indices), List.generate(7, (i) => i));
    });

    test('حد منتصف الليل: قبلها بدقيقة أمس وبعدها اليوم', () {
      final groups = groupGalleryIndices(
        [DateTime(2026, 12, 13, 0, 1), DateTime(2026, 12, 12, 23, 59)],
        GalleryGrouping.day,
        now: DateTime(2026, 12, 13, 0, 30),
      );
      expect(groups.map((g) => g.kind), [
        GalleryGroupKind.today,
        GalleryGroupKind.yesterday,
      ]);
    });

    test('تاريخ مستقبلي (ساعة جهاز) لا يصير «اليوم» ولا سالبًا', () {
      final groups = groupGalleryIndices(
        [DateTime(2026, 12, 20)],
        GalleryGrouping.day,
        now: now,
      );
      expect(groups.single.kind, GalleryGroupKind.date);
    });

    test('ترتيب الأقدم أولًا يجمع تصاعديًا بلا دمج متباعد', () {
      final groups = groupGalleryIndices(
        [
          DateTime(2026, 12, 11),
          DateTime(2026, 12, 12),
          DateTime(2026, 12, 13),
        ],
        GalleryGrouping.day,
        now: now,
      );
      expect(groups.map((g) => g.kind), [
        GalleryGroupKind.dayBeforeYesterday,
        GalleryGroupKind.yesterday,
        GalleryGroupKind.today,
      ]);
    });
  });

  group('تجميع حسب الشهر', () {
    test('هذا الشهر/الماضي/شهر بسنة، وعبر حد السنة', () {
      final groups = groupGalleryIndices(
        [
          DateTime(2026, 12, 1),
          DateTime(2026, 11, 30),
          DateTime(2026, 11, 1),
          DateTime(2025, 12, 31),
        ],
        GalleryGrouping.month,
        now: now,
      );
      expect(groups.map((g) => g.kind), [
        GalleryGroupKind.thisMonth,
        GalleryGroupKind.lastMonth,
        GalleryGroupKind.month,
      ]);
      expect(groups[1].indices, [1, 2]);

      final january = groupGalleryIndices(
        [DateTime(2026, 12, 15)],
        GalleryGrouping.month,
        now: DateTime(2027, 1, 5),
      );
      expect(january.single.kind, GalleryGroupKind.lastMonth);
    });

    test('بدون تجميع وقائمة فارغة يعيدان لا مجموعات', () {
      expect(
        groupGalleryIndices([now], GalleryGrouping.none, now: now),
        isEmpty,
      );
      expect(groupGalleryIndices([], GalleryGrouping.day, now: now), isEmpty);
      expect(groupGalleryIndices([], GalleryGrouping.month, now: now), isEmpty);
    });
  });

  group('عناوين التواريخ', () {
    test('شهر/يوم أسبوع عربي وإنجليزي من ARB', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      final en = lookupAppLocalizations(const Locale('en'));
      expect(galleryMonthName(ar, now), 'ديسمبر');
      expect(galleryMonthName(en, now), 'December');
      expect(galleryWeekdayName(ar, now), 'الأحد'); // ١٣/١٢/٢٠٢٦
      // إملاء المعرض الأصلي للاثنين بلا همزة يبقى حرفيًا.
      expect(galleryWeekdayName(ar, DateTime(2026, 12, 14)), 'الاثنين');
      expect(galleryWeekdayName(en, DateTime(2026, 12, 14)), 'Monday');
      expect(galleryDayMonthLabel(ar, now, now: now), '13 ديسمبر');
      expect(
        galleryDayMonthLabel(ar, DateTime(2025, 1, 5), now: now),
        '5 يناير 2025',
      );
      expect(galleryMonthYearLabel(en, now), 'December 2026');
    });
  });

  group('ترتيب الألبومات', () {
    GalleryAlbumSortKey album(String name, int count, [DateTime? latest]) =>
        GalleryAlbumSortKey(
          name: name,
          isAll: name == 'كل الوسائط',
          count: count,
          latest: latest,
        );

    final albums = [
      album('واتساب', 50, DateTime(2026, 12, 1)),
      album('كل الوسائط', 10, DateTime(2026, 12, 13)),
      album('الكاميرا', 50, DateTime(2026, 12, 12)),
      album('لقطات', 5),
    ];

    test('«كل الوسائط» أولًا دائمًا رغم قلة عددها', () {
      for (final sort in GalleryAlbumSort.values) {
        expect(sortedAlbumIndices(albums, sort).first, 1, reason: '$sort');
      }
    });

    test('الأكثر عناصر، والتعادل بالاسم', () {
      // الكاميرا وواتساب ٥٠ لكل منهما: الاسم يحسم (الكاميرا قبل واتساب)
      expect(sortedAlbumIndices(albums, GalleryAlbumSort.countDesc), [
        1,
        2,
        0,
        3,
      ]);
    });

    test('الاسم أبجديًا مع تطبيع عربي', () {
      final names = [album('إجازة', 1), album('احمد', 1), album('بحر', 1)];
      // «إجازة» تُطبَّع إلى «اجازه» فتسبق «احمد»
      expect(sortedAlbumIndices(names, GalleryAlbumSort.nameAsc), [0, 1, 2]);
    });

    test('الأحدث نشاطًا، وبلا تاريخ في الذيل', () {
      expect(sortedAlbumIndices(albums, GalleryAlbumSort.recentFirst), [
        1,
        2,
        0,
        3,
      ]);
    });

    test('مؤشرات التفضيل المحفوظة ثابتة', () {
      expect(GalleryGrouping.day.index, 0);
      expect(GalleryGrouping.month.index, 1);
      expect(GalleryGrouping.none.index, 2);
      expect(GalleryAlbumSort.countDesc.index, 0);
    });
  });
}
