import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/arabic_text.dart' as arabic;
import 'package:thalab_app/core/fox_expression.dart';
import 'package:thalab_app/core/fox_mascot.dart';
import 'package:thalab_app/features/media/gallery_filter.dart';
import 'package:thalab_app/features/music/music_models.dart';

/// إصلاحات تهنيج آمنة: إقلاع متوازٍ بسقوف، فكّ صور بحجم العرض،
/// قوائم بحث كسولة، فرز بتطبيع مرة واحدة، وذاكرة حسابات المعرض —
/// عقود مصدر وسلوك حتى لا ترجع التهنيجة ولا يتغير أي ترتيب.
void main() {
  String src(String path) => path.contains('quran_reader')
      ? [
              'quran_reader.dart',
              'quran_reader_logic.dart',
              'quran_reader_verse_sheet.dart',
              'quran_reader_share.dart',
              'quran_reader_index.dart',
              'quran_reader_settings.dart',
              'quran_reader_page.dart',
              'quran_reader_search.dart',
            ]
            .map((f) => File('lib/features/rafiq/' + f).readAsStringSync())
            .join('\n')
      : File(path).readAsStringSync();

  ThalabAudioTrack track(
    String title, {
    String artist = '',
    String album = '',
  }) => ThalabAudioTrack(
    id: title,
    title: title,
    subtitle: '',
    folder: '',
    path: '/$title',
    durationSeconds: 60,
    dateAdded: 0,
    sourceType: 'library',
    artist: artist,
    album: album,
  );

  test('فرز المقاطع المزخرف يطابق المقارن الأصلي اسمًا وفنانًا وألبومًا', () {
    final tracks = [
      track('ز', album: ''),
      track('ب', artist: 'يوسف', album: 'ألبوم'),
      track('أ', artist: 'أحمد', album: 'ألبوم'),
      track('ج', artist: 'أحمد', album: 'ألبوم'),
      track('د', artist: '', album: 'آخر'),
    ];
    for (final byAlbum in [true, false]) {
      final expected = [...tracks]
        ..sort(
          (a, b) => compareTracksByMeta(
            a,
            b,
            byAlbum: byAlbum,
            titleOf: (t) => t.title,
          ),
        );
      final actual = sortTracksByNormalizedMeta(
        tracks,
        byAlbum: byAlbum,
        titleOf: (t) => t.title,
      );
      expect(
        actual.map((t) => t.title),
        expected.map((t) => t.title),
        reason: 'byAlbum=$byAlbum',
      );
    }
    final byName = sortTracksByNormalizedMeta(
      tracks,
      byAlbum: false,
      byName: true,
      titleOf: (t) => t.title,
    );
    expect(byName.map((t) => t.title), ['أ', 'ب', 'ج', 'د', 'ز']);
  });

  test('فرز المعرض: الاسم وكاسر تعادل التاريخ كما كانا', () {
    GalleryMediaMeta meta(String title, DateTime created) =>
        GalleryMediaMeta(title: title, created: created);
    final sameDay = DateTime(2026, 12, 18, 10);
    final items = [
      meta('ب.jpg', sameDay),
      meta('أ.jpg', sameDay),
      meta('ج.jpg', DateTime(2026, 12, 19)),
    ];
    final newest = applyGallery(
      items,
      (m) => m,
      sort: GallerySort.newest,
      now: sameDay,
    );
    expect(newest.map((m) => m.title), ['ج.jpg', 'أ.jpg', 'ب.jpg']);
    final byName = applyGallery(
      items,
      (m) => m,
      sort: GallerySort.nameAsc,
      now: sameDay,
    );
    expect(byName.map((m) => m.title), ['أ.jpg', 'ب.jpg', 'ج.jpg']);
    final byNameDesc = applyGallery(
      items,
      (m) => m,
      sort: GallerySort.nameDesc,
      now: sameDay,
    );
    expect(byNameDesc.map((m) => m.title), ['ج.jpg', 'ب.jpg', 'أ.jpg']);
  });

  test('تطبيع العربية لم يتغير', () {
    expect(arabic.normalizeArabic('ٱلسَّلَامُ عَلَيْكُم'), 'ٱلسلام عليكم');
    expect(arabic.normalizeArabic('إبراهيم'), 'ابراهيم');
    expect(arabic.normalizeArabic('الليلة'), 'الليله');
  });

  test('الإقلاع: تحميلات ما قبل أول إطار متوازية ولكلٍّ سقفها', () {
    final code = src('lib/main.dart');
    expect(code, contains('await Future.wait(['));
    expect(code, contains('guarded(PrayerSettings.load()'));
    expect(code, contains('guarded(ThemeController.instance.load()'));
    expect(code, contains('guarded(LocaleController.instance.load()'));
    expect(code, isNot(contains('await PrayerSettings.load();')));
  });

  test('رفيقي لا يعيد البناء كل ثانية بلا تغيير مرئي', () {
    final code = src('lib/features/rafiq/rafiqi_screen.dart');
    expect(code, contains('_lastTickMinute'));
    expect(code, contains('nextPrayer != _lastNextPrayer'));
  });

  test('بحث المصحف كسول وأسماء السور مطبّعة مرة واحدة', () {
    final code = src('lib/features/rafiq/quran_reader.dart');
    expect('ListView.builder'.allMatches(code).length, greaterThanOrEqualTo(2));
    expect(code, contains('_normalizedSurahNames'));
    expect(code, isNot(contains('for (final hit in results.hits)')));
    // بطاقات الطلاب غير المحدودة كسولة أيضًا.
    expect(
      src('lib/features/more/academic/academic_flashcards_tab.dart'),
      contains('ListView.builder'),
    );
  });

  test('المعرض يخزّن حسابات البناء الثقيلة بمفاتيح مدخلاتها', () {
    final code = src('lib/features/media/gallery_screen.dart');
    expect(code, contains('_displayedCache'));
    expect(code, contains('_dupCache'));
    expect(code, contains('_fingerprint(_allAssets)'));
    final appbar = src('lib/features/media/gallery_screen_appbar.dart');
    expect(appbar, contains('_groupsCache'));
    final sections = src('lib/features/media/gallery_screen_sections.dart');
    expect(sections, contains('_posCache'));
  });

  test('صور الثعلب والجيب والكولاج تُفكّ بحجم العرض', () {
    for (final path in [
      'lib/core/fox_mascot.dart',
      'lib/core/fox_expression.dart',
      'lib/features/more/developer_sheet.dart',
      'lib/features/more/licenses_screen.dart',
      'lib/features/media/gallery_collage_screen.dart',
    ]) {
      expect(src(path), contains('cacheWidth:'), reason: path);
    }
    // صورة الملف مفكوكة مرة واحدة لا في كل بناء.
    expect(
      src('lib/features/more/more_hub_screen.dart'),
      contains('_profilePhotoBytes'),
    );
    expect(
      src('lib/features/more/system/profile_and_settings.dart'),
      contains('_photoBytesSeen'),
    );
  });

  testWidgets('الثعلب الحي: صورة بحجم العرض وشجرة ثابتة خارج الإطار', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: FoxMascot(size: 96)));
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<ResizeImage>());
    expect((image.image as ResizeImage).width, lessThanOrEqualTo(512));
    final builder = tester.widget<AnimatedBuilder>(
      find.descendant(
        of: find.byType(FoxMascot),
        matching: find.byType(AnimatedBuilder),
      ),
    );
    expect(builder.child, isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('تعبير الثعلب يُفكّ بحجم عرضه', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: FoxExpressionAvatar(expression: FoxExpression.laughing, size: 52),
      ),
    );
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<ResizeImage>());
    expect((image.image as ResizeImage).width, lessThan(512));
  });
}
