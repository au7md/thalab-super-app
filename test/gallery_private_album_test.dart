import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/media/gallery_private_album.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  group('ترشيح العرض العام', () {
    test('المخفي فرديًا أو بألبومه يخرج، والترتيب يبقى', () {
      const ids = ['a', 'b', 'c', 'd'];
      expect(
        visibleAssetIds(
          ids,
          assetIds: {'b'},
          albumMemberIds: {'d'},
        ),
        ['a', 'c'],
      );
      expect(visibleAssetIds(ids, assetIds: const {}), ids);
      expect(
        isPrivateHidden('b', assetIds: {'b'}),
        isTrue,
      );
      expect(
        isPrivateHidden('a', assetIds: {'b'}, albumMemberIds: {'d'}),
        isFalse,
      );
    });

    test('قرار المفضلة والبحث: نفس الترشيح يحكمهما', () {
      // مفضلة ونتائج بحث المعرض تُبنى من القائمة المرشّحة نفسها
      // في _displayedAssets؛ هنا يُختبَر قرار الترشيح ذاته:
      // مفضّل مخفي لا يظهر، وإظهاره يعيده لمكانه في المفضلة.
      const favorites = ['fav1', 'hiddenFav', 'fav2'];
      expect(
        visibleAssetIds(favorites, assetIds: {'hiddenFav'}),
        ['fav1', 'fav2'],
      );
      expect(
        visibleAssetIds(favorites, assetIds: const {}),
        favorites,
      );
      const searchResults = ['hit1', 'hiddenHit'];
      expect(
        visibleAssetIds(searchResults, assetIds: {'hiddenHit'}),
        ['hit1'],
      );
    });

    test('فكّ متسامح لقائمتي الإخفاء', () {
      final data = PrivateAlbumStore.decode(
        ['a', '', 'b'],
        'ليست قائمة',
      );
      expect(data.assetIds, {'a', 'b'});
      expect(data.albumIds, isEmpty);
      expect(PrivateAlbumStore.decode(null, null).isEmpty, isTrue);
    });
  });

  group('قرار النسخة: مستبعد قطعًا من كل نسخة', () {
    test('لا عادية ولا مشفّرة تحمل قائمتي الإخفاء', () async {
      expect(isBackupSecretKey(PrivateAlbumStore.assetIdsKey), isTrue);
      expect(isBackupSecretKey(PrivateAlbumStore.albumIdsKey), isTrue);

      SharedPreferences.setMockInitialValues({
        PrivateAlbumStore.assetIdsKey: ['secret1', 'secret2'],
        PrivateAlbumStore.albumIdsKey: ['album9'],
        'gallery_favorite_ids': ['fav1'],
      });
      final prefs = await SharedPreferences.getInstance();
      for (final snapshot in [
        backupSnapshotPrefs(prefs),
        backupSnapshotPrefs(prefs, includeSensitiveOptIn: true),
      ]) {
        expect(snapshot, isNot(contains(PrivateAlbumStore.assetIdsKey)));
        expect(snapshot, isNot(contains(PrivateAlbumStore.albumIdsKey)));
        expect(snapshot.toString(), isNot(contains('secret1')));
        expect(snapshot.toString(), isNot(contains('album9')));
      }
    });

    test('نسخة مستوردة لا تزرع قائمة إخفاء حتى لو كانت مشفّرة', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      for (final allowSensitive in [false, true]) {
        await restoreBackupPrefs(
          prefs,
          {
            PrivateAlbumStore.assetIdsKey: ['planted'],
            PrivateAlbumStore.albumIdsKey: ['plantedAlbum'],
          },
          allowSensitive: allowSensitive,
        );
        expect(
          prefs.getStringList(PrivateAlbumStore.assetIdsKey),
          isNull,
        );
        expect(
          prefs.getStringList(PrivateAlbumStore.albumIdsKey),
          isNull,
        );
      }
    });
  });

  group('بوابة الجهاز وصدق التسمية', () {
    test('المصادقة بالحقن تحترم النتيجة', () async {
      expect(
        await authenticatePrivateAlbum(
          reason: 'x',
          override: () async => true,
        ),
        isTrue,
      );
      expect(
        await authenticatePrivateAlbum(
          reason: 'x',
          override: () async => false,
        ),
        isFalse,
      );
    });

    test('النصوص تقول إخفاء لا تشفيرًا بالعربية والإنجليزية', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      final en = lookupAppLocalizations(const Locale('en'));
      expect(ar.privateAlbumLockedBody, contains('ليس تشفيرًا'));
      expect(ar.privateAlbumLockedBody, contains('تطبيقات أخرى'));
      expect(ar.privateAlbumHonestNote, contains('ليس تشفيرًا'));
      expect(en.privateAlbumLockedBody, contains('not encryption'));
      expect(en.privateAlbumLockedBody, contains('other apps'));
      expect(en.privateAlbumHonestNote, contains('not encryption'));
    });
  });

  group('اكتشاف وبحث', () {
    test('في السجل ويُبحث بالعربية والإنجليزية', () {
      final tool = MoreRegistry.byId('private_album');
      expect(tool, isNotNull);
      expect(tool!.matches('ألبومي الخاص'), isTrue);
      expect(tool.matches('صور مخفية'), isTrue);
      expect(tool.matches('private album'), isTrue);
      expect(tool.matches('hidden photos'), isTrue);
    });
  });
}
