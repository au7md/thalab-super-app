// توطين المعرض (U7): العربية كما كانت حرفيًا في الشاشة والعارض،
// والإنجليزية بلا عربية صلبة. كلمات بحث المعرض تبقى ثنائية اللغة
// بالتصميم (gallery_filter) مهما كانت لغة الواجهة.

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/gallery_filter.dart';
import 'package:thalab_app/features/media/gallery_grid.dart';
import 'package:thalab_app/features/media/gallery_grouping.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

final _arabic = RegExp(r'[\u0600-\u06FF]');

void main() {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));

  group('معرض U7: العربية حرفيًا', () {
    test('فئات وعناوين وحالات فارغة وصلاحية', () {
      expect(ar.commonAll, 'الكل');
      expect(ar.galleryCategoryPhotos, 'الصور');
      expect(ar.galleryCategoryVideos, 'الفيديوهات');
      expect(ar.galleryCategoryAlbums, 'الألبومات');
      expect(ar.galleryCategoryFavorites, 'المفضلة');
      expect(ar.galleryCategoryScreenshots, 'لقطات الشاشة');
      expect(ar.galleryCategoryThalabEdits, 'تعديلات الثعلب');
      expect(ar.gallerySmartTitle, 'المعرض الذكي');
      expect(ar.galleryAllMedia, 'كل الوسائط');
      expect(
        ar.galleryEmptyScreenshots,
        'لا توجد لقطات شاشة ضمن الوسائط المحمّلة',
      );
      expect(
        ar.galleryEmptyThalabEdits,
        'ستظهر هنا الصور والفيديوهات التي تعدّلها بالثعلب',
      );
      expect(
        ar.galleryEmptyFavorites,
        'لا توجد صور أو فيديوهات في المفضلة بعد 💛\n'
        'اضغط النجمة داخل أي صورة لإضافتها',
      );
      expect(ar.galleryEmptySection, 'لا توجد وسائط في هذا القسم');
      expect(ar.galleryPermissionTitle, 'السماح بالوصول إلى الصور والفيديوهات');
      expect(ar.galleryPermissionGrant, 'منح الصلاحية الآن');
      expect(
        ar.galleryLimitedAccess,
        'الوصول للوسائط محدود — بعض صورك غير ظاهرة.',
      );
      expect(ar.galleryManageAccess, 'إدارة');
      expect(ar.galleryStatVideo, 'الفيديو');
    });

    test('تحديد ومفضلة وPDF وقائمة', () {
      expect(ar.gallerySelectedCount(3), 'محدد (3)');
      expect(ar.gallerySelectionClear, 'إلغاء التحديد');
      expect(ar.gallerySelectAll, 'تحديد الكل');
      expect(ar.galleryDeselectAll, 'إلغاء تحديد الكل');
      expect(ar.galleryConvertToPdf, 'تحويل إلى PDF');
      expect(ar.galleryShareSelected, 'مشاركة المحدد');
      expect(ar.galleryDeleteSelected, 'حذف المحدد');
      expect(ar.galleryMenuSelect, 'تحديد');
      expect(ar.galleryMenuThumbSize(3), 'حجم المصغّرات (3)');
      expect(ar.galleryMenuRefresh, 'تحديث المعرض');
      expect(ar.galleryFavAddedCount(2), 'أُضيف 2 إلى المفضلة');
      expect(ar.galleryFavRemovedCount(2), 'أُزيل 2 من المفضلة');
      expect(ar.gallerySharePreparing, 'جاري تجهيز الملفات للمشاركة...');
      expect(
        ar.galleryPdfMaxImages(60),
        'الحد الأقصى 60 صورة في ملف PDF واحد، قلّل التحديد وأعد المحاولة',
      );
      expect(ar.galleryPdfSavedTo('/x/a.pdf'), 'تم حفظ ملف PDF في: /x/a.pdf');
      expect(
        ar.galleryPdfSavedAppFolder,
        'تم حفظ ملف PDF في مجلد التطبيق — اضغط "مشاركة" لحفظه في مكان تاني',
      );
      expect(ar.galleryPdfCreateFailed('e'), 'تعذر إنشاء ملف PDF: e');
    });

    test('عارض الوسائط والفيديو', () {
      expect(ar.galleryViewerDeleteTitle, 'حذف من الجهاز؟');
      expect(
        ar.galleryViewerDeleteVideoBody,
        'سيتم حذف هذا الفيديو نهائيًا من جهازك.',
      );
      expect(
        ar.galleryViewerDeletePhotoBody,
        'سيتم حذف هذه الصورة نهائيًا من جهازك.',
      );
      expect(ar.galleryViewerDeleteFailed, 'لم يتم حذف الملف');
      expect(
        ar.galleryViewerSlideshowRunning,
        'عرض الشرائح يعمل — اضغط على الشاشة للإيقاف',
      );
      expect(ar.galleryViewerUseAsFailed, 'تعذّر فتح الخيار');
      expect(ar.galleryViewerOpenWithFailed, 'تعذّر فتح الملف');
      expect(ar.galleryViewerPdfCreating, 'جاري إنشاء ملف PDF...');
      expect(ar.galleryViewerPdfReadFailed, 'تعذّر قراءة الصورة');
      expect(
        ar.galleryViewerPdfSavedTo('/x/a.pdf'),
        'تم حفظ الـ PDF في: /x/a.pdf',
      );
      expect(
        ar.galleryViewerPdfSavedAppFolder,
        'تم حفظ الـ PDF في مجلد التطبيق — اضغط "مشاركة" لحفظه في مكان تاني',
      );
      expect(ar.galleryViewerPdfCreateFailed('e'), 'تعذّر إنشاء الـ PDF: e');
      expect(ar.galleryViewerPickAlbum, 'اختر الألبوم');
      expect(ar.galleryViewerNewAlbum, 'ألبوم جديد');
      expect(ar.galleryViewerNewAlbumName, 'اسم الألبوم الجديد');
      expect(ar.galleryViewerNewAlbumHint, 'مثال: رحلة الصيف');
      expect(ar.galleryViewerCreate, 'إنشاء');
      expect(ar.galleryViewerMoving, 'جاري النقل...');
      expect(ar.galleryViewerCopying, 'جاري النسخ...');
      expect(ar.galleryViewerTransferFailed, 'تعذّر إتمام العملية');
      expect(ar.galleryViewerMovedTo('كاميرا'), 'تم النقل إلى "كاميرا"');
      expect(
        ar.galleryViewerCopiedOriginalKept,
        'تم النسخ، لكن لم يُحذف الأصل (لم تُمنح الموافقة)',
      );
      expect(ar.galleryViewerCopiedTo('كاميرا'), 'تم النسخ إلى "كاميرا"');
      expect(ar.galleryViewerFileNameCopied, 'تم نسخ اسم الملف');
      expect(ar.galleryViewerCopyToAlbum, 'نسخ إلى ألبوم');
      expect(ar.galleryViewerMoveToAlbum, 'نقل إلى ألبوم');
      expect(ar.galleryViewerUseAs, 'استخدام كخلفية / صورة جهة اتصال');
      expect(ar.galleryViewerSlideshow, 'عرض الشرائح');
      expect(ar.galleryViewerOpenWith, 'فتح بواسطة تطبيق آخر');
      expect(ar.galleryViewerCopyFileName, 'نسخ اسم الملف');
      expect(ar.galleryViewerSeekSeconds('+10'), '+10 ث');
      expect(ar.galleryViewerSeekSeconds('-10'), '-10 ث');
      expect(ar.galleryViewerVideoPlayFailed, 'تعذّر تشغيل هذا الفيديو');
      expect(ar.galleryViewerPortraitView, 'عرض عمودي');
      expect(ar.galleryViewerRotateScreen, 'تدوير الشاشة');
      expect(ar.galleryViewerPlaybackOptions, 'خيارات التشغيل');
      expect(ar.galleryViewerPrevious, 'السابق');
      expect(ar.galleryViewerRewind10, 'رجوع 10 ثوانٍ');
      expect(ar.galleryViewerForward10, 'تقدّم 10 ثوانٍ');
      expect(ar.commonNext, 'التالي');
      expect(ar.galleryViewerPlaybackSpeed, 'سرعة التشغيل');
      expect(ar.galleryViewerLoopVideo, 'تكرار الفيديو');
      expect(ar.galleryViewerFillScreen, 'ملء الشاشة (قص الأطراف الزائدة)');
      expect(ar.galleryViewerTouchLock, 'قفل اللمس');
      expect(ar.commonAm, 'ص');
      expect(ar.commonPm, 'م');
    });

    test('عدد العناصر بصيغ الجمع الأصلية', () {
      expect(galleryCountLabel(ar, 0), 'فارغ');
      expect(galleryCountLabel(ar, 1), 'عنصر واحد');
      expect(galleryCountLabel(ar, 2), 'عنصران');
      expect(galleryCountLabel(ar, 3), '3 عناصر');
      expect(galleryCountLabel(ar, 10), '10 عناصر');
      expect(galleryCountLabel(ar, 11), '11 عنصراً');
      expect(galleryCountLabel(ar, 100), '100 عنصراً');
      expect(galleryCountLabel(en, 0), 'Empty');
      expect(galleryCountLabel(en, 1), '1 item');
      expect(galleryCountLabel(en, 5), '5 items');
    });

    test('تواريخ التجميع من ARB المشترك وإملاء الاثنين الأصلي', () {
      final now = DateTime(2026, 12, 13);
      expect(galleryMonthName(ar, now), 'ديسمبر');
      expect(galleryWeekdayName(ar, DateTime(2026, 12, 14)), 'الاثنين');
      expect(galleryDayMonthLabel(ar, now, now: now), '13 ديسمبر');
      expect(galleryMonthYearLabel(ar, now), 'ديسمبر 2026');
    });
  });

  group('معرض U7: الإنجليزية بلا عربية صلبة', () {
    test('عينات من كل سطح', () {
      final samples = <String>[
        en.galleryCategoryPhotos,
        en.galleryCategoryScreenshots,
        en.galleryCategoryThalabEdits,
        en.gallerySmartTitle,
        en.galleryAllMedia,
        en.galleryEmptyFavorites,
        en.galleryPermissionBody,
        en.galleryLimitedAccess,
        en.gallerySelectedCount(3),
        en.galleryFavAddedCount(2),
        en.galleryPdfMaxImages(60),
        en.galleryPdfSavedAppFolder,
        en.galleryViewerDeleteTitle,
        en.galleryViewerDeletePhotoBody,
        en.galleryViewerSlideshowRunning,
        en.galleryViewerPdfSavedAppFolder,
        en.galleryViewerPickAlbum,
        en.galleryViewerNewAlbumHint,
        en.galleryViewerMovedTo('Camera'),
        en.galleryViewerCopiedOriginalKept,
        en.galleryViewerUseAs,
        en.galleryViewerSeekSeconds('+10'),
        en.galleryViewerVideoPlayFailed,
        en.galleryViewerPlaybackOptions,
        en.galleryViewerFillScreen,
        en.galleryViewerTouchLock,
        en.commonAm,
        en.commonPm,
        galleryMonthName(en, DateTime(2026, 12, 13)),
        galleryWeekdayName(en, DateTime(2026, 12, 14)),
        galleryDayMonthLabel(
          en,
          DateTime(2026, 12, 13),
          now: DateTime(2026, 12, 13),
        ),
      ];
      for (final s in samples) {
        expect(_arabic.hasMatch(s), isFalse, reason: s);
        expect(s.trim(), isNotEmpty);
      }
      expect(en.gallerySmartTitle, 'Smart gallery');
      expect(en.galleryViewerSeekSeconds('-10'), '-10s');
    });

    test('بحث المعرض يعمل بالعربية والإنجليزية معًا', () {
      final meta = GalleryMediaMeta(
        title: 'IMG_1.jpg',
        folder: 'Camera',
        isVideo: false,
        created: DateTime(2026, 12, 13),
        width: 100,
        height: 200,
        isFavorite: true,
      );
      final now = DateTime(2026, 12, 13);
      for (final q in [
        'صورة',
        'photo',
        'ديسمبر',
        'december',
        'طولية',
        'portrait',
        'مفضلة',
        'favorite',
        'اليوم',
        'today',
      ]) {
        expect(galleryMatchesQuery(meta, q, now: now), isTrue, reason: q);
      }
      expect(galleryMatchesQuery(meta, 'فيديو', now: now), isFalse);
    });
  });
}
