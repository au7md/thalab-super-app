import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/media/gallery_filter.dart';
import 'package:thalab_app/features/media/gallery_smart_album_sheet.dart';
import 'package:thalab_app/features/media/gallery_smart_albums.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

SmartAlbumAssetMeta _meta({
  String title = 'IMG_1.jpg',
  String folder = 'DCIM/Camera',
  bool isVideo = false,
  DateTime? created,
  int width = 4000,
  int height = 3000,
  int durationSeconds = 0,
  bool isFavorite = false,
  List<String> tags = const [],
  bool? hasLocation,
}) =>
    SmartAlbumAssetMeta(
      media: GalleryMediaMeta(
        title: title,
        folder: folder,
        isVideo: isVideo,
        created: created ?? DateTime(2026, 12, 10, 15),
        width: width,
        height: height,
        durationSeconds: durationSeconds,
        isFavorite: isFavorite,
      ),
      tags: tags,
      hasLocation: hasLocation,
    );

SmartAlbumRule _rule({
  SmartAlbumType type = SmartAlbumType.all,
  bool favoritesOnly = false,
  List<String> tags = const [],
  bool matchAllTags = true,
  String folderContains = '',
  String nameContains = '',
  DateTime? dateFrom,
  DateTime? dateTo,
  GalleryOrientationFilter orientation = GalleryOrientationFilter.all,
  int minDurationSeconds = 0,
  int minPixels = 0,
  SmartAlbumLocation location = SmartAlbumLocation.any,
  SmartAlbumSource source = SmartAlbumSource.any,
}) =>
    SmartAlbumRule(
      id: 'smart_test',
      name: 'اختبار',
      type: type,
      favoritesOnly: favoritesOnly,
      tags: tags,
      matchAllTags: matchAllTags,
      folderContains: folderContains,
      nameContains: nameContains,
      dateFrom: dateFrom,
      dateTo: dateTo,
      orientation: orientation,
      minDurationSeconds: minDurationSeconds,
      minPixels: minPixels,
      location: location,
      source: source,
    );

void main() {
  group('مطابقة القواعد الصريحة', () {
    test('النوع والمفضلة تُركَّب بـ«و»', () {
      final rule = _rule(type: SmartAlbumType.video, favoritesOnly: true);
      expect(smartAlbumMatches(rule, _meta(isVideo: true, isFavorite: true)),
          isTrue);
      expect(smartAlbumMatches(rule, _meta(isVideo: true)), isFalse);
      expect(smartAlbumMatches(rule, _meta(isFavorite: true)), isFalse);
    });

    test('الوسوم: كلها أو أيها، بتطبيع عربي', () {
      final all = _rule(tags: ['عائلة', 'سفر']);
      expect(smartAlbumMatches(all, _meta(tags: ['عائله', 'سفر'])), isTrue);
      expect(smartAlbumMatches(all, _meta(tags: ['عائلة'])), isFalse);
      final any = _rule(tags: ['عائلة', 'سفر'], matchAllTags: false);
      expect(smartAlbumMatches(any, _meta(tags: ['سفر'])), isTrue);
      expect(smartAlbumMatches(any, _meta(tags: ['عمل'])), isFalse);
    });

    test('نطاق التاريخ شامل اليومين ويقارن باليوم لا الساعة', () {
      final rule = _rule(
          dateFrom: DateTime(2026, 12, 1), dateTo: DateTime(2026, 12, 10));
      expect(
          smartAlbumMatches(
              rule, _meta(created: DateTime(2026, 12, 10, 23, 59))),
          isTrue);
      expect(
          smartAlbumMatches(rule, _meta(created: DateTime(2026, 12, 1, 0, 1))),
          isTrue);
      expect(smartAlbumMatches(rule, _meta(created: DateTime(2026, 11, 30))),
          isFalse);
      expect(smartAlbumMatches(rule, _meta(created: DateTime(2026, 12, 11))),
          isFalse);
    });

    test('المجلد واسم الملف بحث مطبّع بلا حساسية حالة', () {
      final rule = _rule(folderContains: 'whatsapp', nameContains: 'رحلة');
      expect(
          smartAlbumMatches(
              rule,
              _meta(
                  folder: 'Pictures/WhatsApp Images', title: 'رحله_البحر.jpg')),
          isTrue);
      expect(smartAlbumMatches(rule, _meta(title: 'رحلة.jpg')), isFalse);
    });

    test('الاتجاه والمدة والدقة حدود دنيا صادقة مع المجهول', () {
      expect(
          smartAlbumMatches(
              _rule(orientation: GalleryOrientationFilter.portrait),
              _meta(width: 3000, height: 4000)),
          isTrue);
      // أبعاد مجهولة لا تدّعي اتجاهًا ولا دقة.
      expect(
          smartAlbumMatches(
              _rule(orientation: GalleryOrientationFilter.portrait),
              _meta(width: 0, height: 0)),
          isFalse);
      expect(
          smartAlbumMatches(
              _rule(minPixels: 8000000), _meta(width: 0, height: 0)),
          isFalse);
      expect(smartAlbumMatches(_rule(minPixels: 8000000), _meta()), isTrue);
      final long = _rule(minDurationSeconds: 60);
      expect(smartAlbumMatches(long, _meta(isVideo: true, durationSeconds: 61)),
          isTrue);
      expect(smartAlbumMatches(long, _meta()), isFalse);
    });

    test('الموقع ثلاثي: المجهول لا يطابق أيًّا من الخيارين', () {
      final withLoc = _rule(location: SmartAlbumLocation.withLocation);
      final without = _rule(location: SmartAlbumLocation.withoutLocation);
      expect(smartAlbumMatches(withLoc, _meta(hasLocation: true)), isTrue);
      expect(smartAlbumMatches(withLoc, _meta(hasLocation: false)), isFalse);
      expect(smartAlbumMatches(withLoc, _meta()), isFalse);
      expect(smartAlbumMatches(without, _meta(hasLocation: false)), isTrue);
      expect(smartAlbumMatches(without, _meta()), isFalse);
    });

    test('المصدر من الاسم فقط: لقطات وتعديلات الثعلب', () {
      expect(
          smartAlbumMatches(_rule(source: SmartAlbumSource.screenshot),
              _meta(title: 'Screenshot_2026.png')),
          isTrue);
      expect(
          smartAlbumMatches(_rule(source: SmartAlbumSource.screenshot),
              _meta(title: 'IMG.png')),
          isFalse);
      expect(
          smartAlbumMatches(_rule(source: SmartAlbumSource.thalabEdit),
              _meta(title: 'Thalab_edit.jpg')),
          isTrue);
    });

    test('قاعدة فارغة تطابق كل شيء وعدّادها صفر (الواجهة تمنع حفظها)', () {
      expect(_rule().hasRules, isFalse);
      expect(smartAlbumMatches(_rule(), _meta()), isTrue);
      expect(
          _rule(type: SmartAlbumType.image, favoritesOnly: true)
              .activeRuleCount,
          2);
    });

    test('الأعضاء يحفظون ترتيب القائمة الأصلي', () {
      final items = [
        _meta(title: 'a', isVideo: true),
        _meta(title: 'b'),
        _meta(title: 'c', isVideo: true),
      ];
      final members =
          smartAlbumMembers(_rule(type: SmartAlbumType.video), items, (m) => m);
      expect(members.map((m) => m.media.title), ['a', 'c']);
    });

    test('أداء مكتبة كبيرة وهمية: 20000 عنصر بلا انفجار', () {
      final items = [
        for (var i = 0; i < 20000; i++)
          _meta(
            title: 'IMG_$i.jpg',
            isVideo: i.isEven,
            isFavorite: i % 10 == 0,
            tags: i % 5 == 0 ? const ['سفر'] : const [],
          ),
      ];
      final sw = Stopwatch()..start();
      final members = smartAlbumMembers(
        _rule(
            type: SmartAlbumType.video,
            favoritesOnly: true,
            tags: const ['سفر']),
        items,
        (m) => m,
      );
      sw.stop();
      expect(members.length, 2000);
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });
  });

  group('التخزين والفك المتسامح', () {
    test('دورة ترميز/فك تحفظ كل القواعد', () {
      final rule = SmartAlbumRule(
        id: 'smart_1',
        name: 'فيديوهات السفر',
        type: SmartAlbumType.video,
        favoritesOnly: true,
        tags: const ['سفر'],
        matchAllTags: false,
        folderContains: 'Camera',
        nameContains: 'trip',
        dateFrom: DateTime(2026, 1, 2),
        dateTo: DateTime(2026, 12, 31),
        orientation: GalleryOrientationFilter.landscape,
        minDurationSeconds: 30,
        minPixels: 8000000,
        location: SmartAlbumLocation.withLocation,
        source: SmartAlbumSource.thalabEdit,
      );
      final decoded =
          SmartAlbums.decode(SmartAlbums.empty.upsert(rule).encode());
      expect(decoded.albums.single, rule);
    });

    test('JSON فاسد وقواعد بلا اسم ومعرّفات مكررة تُسقط بصمت', () {
      expect(SmartAlbums.decode('not json').isEmpty, isTrue);
      expect(SmartAlbums.decode('{"a":1}').isEmpty, isTrue);
      final decoded = SmartAlbums.decode(jsonEncode([
        {'id': 'a', 'name': 'أول', 'type': 'video'},
        {'id': 'a', 'name': 'مكرر'},
        {'id': 'b'},
        {'name': 'بلا معرّف'},
        'نص',
        {
          'id': 'c',
          'name': 'ثانٍ',
          'type': 'bogus',
          'dateFrom': '2026-02-31',
          'dateTo': '2026-01-01',
          'minDurationSeconds': -5,
          'tags': [' سفر ', '#سفر', ''],
        },
      ]));
      expect(decoded.albums.map((a) => a.id), ['a', 'c']);
      final c = decoded.byId('c')!;
      expect(c.type, SmartAlbumType.all);
      expect(c.dateFrom, isNull);
      expect(c.minDurationSeconds, 0);
      expect(c.tags, ['سفر']);
    });

    test('نطاق تاريخ معكوس يُصلح، وإنشاء/تحديث/حذف بالمعرّف', () {
      final decoded = SmartAlbums.decode(jsonEncode([
        {
          'id': 'a',
          'name': 'x',
          'dateFrom': '2026-12-10',
          'dateTo': '2026-12-01',
        },
      ]));
      expect(decoded.albums.single.dateFrom, DateTime(2026, 12, 1));
      var albums = SmartAlbums.empty.upsert(_rule());
      albums = albums.upsert(_rule().copyWith(name: 'جديد'));
      expect(albums.length, 1);
      expect(albums.albums.single.name, 'جديد');
      expect(albums.remove('smart_test').isEmpty, isTrue);
      expect(albums.remove('missing'), same(albums));
    });
  });

  group('قرار النسخة الاحتياطية: القواعد تدخل، الوسائط لا', () {
    test('المفتاح غير مستبعد والتصدير/الاستيراد يحملانه', () async {
      expect(isBackupSecretKey(gallerySmartAlbumsPrefsKey), isFalse);
      final encoded = SmartAlbums.empty
          .upsert(_rule(type: SmartAlbumType.video, tags: const ['سفر']))
          .encode();
      // لا معرّفات أصول ولا إحداثيات في الحمولة أصلًا.
      expect(encoded.contains('latitude'), isFalse);
      expect(encoded.contains('asset'), isFalse);
      SharedPreferences.setMockInitialValues(<String, Object>{
        gallerySmartAlbumsPrefsKey: encoded,
        'gallery_asset_tags_json': '{"42":["سفر"]}',
      });
      final prefs = await SharedPreferences.getInstance();
      final snap = backupSnapshotPrefs(prefs);
      expect(snap[gallerySmartAlbumsPrefsKey], encoded);
      // وسوم الأصول نفسها تبقى مستبعدة بقرارها السابق.
      expect(snap.containsKey('gallery_asset_tags_json'), isFalse);

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final restored = await SharedPreferences.getInstance();
      await restoreBackupPrefs(restored, snap);
      final albums =
          SmartAlbums.decode(restored.getString(gallerySmartAlbumsPrefsKey));
      expect(albums.albums.single.type, SmartAlbumType.video);
      expect(albums.albums.single.tags, ['سفر']);
    });
  });

  group('الدمج: سجل المزيد والبحث الشامل', () {
    test('مدخل السجل موجود ويُبحث بالعربية والإنجليزية', () {
      final tool = MoreRegistry.byId('smart_albums');
      expect(tool, isNotNull);
      expect(tool!.matches('ألبومات ذكية'), isTrue);
      expect(tool.matches('البومات'), isTrue);
      expect(tool.matches('smart albums'), isTrue);
      expect(tool.matches('rules'), isTrue);
      expect(tool.matches('قواعد'), isTrue);
      final ar = lookupAppLocalizations(const Locale('ar'));
      final en = lookupAppLocalizations(const Locale('en'));
      expect(tool.titleFor(ar), 'ألبومات ذكية');
      expect(tool.titleFor(en), 'Smart albums');
      expect(tool.subtitleFor(en), isNotEmpty);
    });

    test('ملخص القواعد بلغة الواجهة ويذكر كل قاعدة مفعّلة', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      final en = lookupAppLocalizations(const Locale('en'));
      final rule = _rule(
        type: SmartAlbumType.video,
        favoritesOnly: true,
        tags: const ['سفر'],
        dateFrom: DateTime(2026, 12, 1),
      );
      final summaryAr =
          smartAlbumRuleSummary(ar, rule, now: DateTime(2026, 12, 13));
      expect(summaryAr, contains('فيديو'));
      expect(summaryAr, contains('#سفر'));
      expect(summaryAr, contains('ديسمبر'));
      final summaryEn =
          smartAlbumRuleSummary(en, rule, now: DateTime(2026, 12, 13));
      expect(summaryEn, contains('December'));
    });
  });

  group('ورقة التحرير', () {
    Widget app({Locale locale = const Locale('ar')}) => MaterialApp(
          locale: locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () async {
                    final saved = await showSmartAlbumEditor(
                      context,
                      loadedCount: 3,
                      countMatches: (draft) => [
                        _meta(isVideo: true, isFavorite: true),
                        _meta(isVideo: true),
                        _meta(isFavorite: true),
                      ].where((m) => smartAlbumMatches(draft, m)).length,
                    );
                    if (context.mounted && saved != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('saved:${saved.name}')));
                    }
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );

    testWidgets('إنشاء بقاعدة مع معاينة حية وحفظ', (t) async {
      final handle = t.ensureSemantics();
      t.view.physicalSize = const Size(900, 2400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(app());
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('ألبوم ذكي جديد'), findsOneWidget);
      // بلا قواعد: المعاينة تشمل الكل، والحفظ مرفوض حتى قاعدة.
      await t.enterText(find.byType(TextField).first, 'فيديوهاتي');
      await t.pump();
      await t.scrollUntilVisible(find.text('حفظ'), 300,
          scrollable: find.byType(Scrollable).last);
      await t.tap(find.text('حفظ'));
      await t.pump();
      expect(find.textContaining('قاعدة واحدة على الأقل'), findsOneWidget);
      await t.scrollUntilVisible(find.text('فيديو'), -300,
          scrollable: find.byType(Scrollable).last);
      await t.tap(find.text('فيديو'));
      await t.pump();
      await t.scrollUntilVisible(find.textContaining('يطابق 2 من 3'), 300,
          scrollable: find.byType(Scrollable).last);
      expect(find.textContaining('يطابق 2 من 3'), findsOneWidget);
      await t.tap(find.text('حفظ'));
      await t.pumpAndSettle();
      expect(find.text('saved:فيديوهاتي'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('الورقة بالإنجليزية عند اختيارها', (t) async {
      t.view.physicalSize = const Size(900, 2400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(app(locale: const Locale('en')));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('New smart album'), findsOneWidget);
      expect(find.text('Album name'), findsOneWidget);
    });
  });
}
