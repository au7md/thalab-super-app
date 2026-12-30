import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhan_sounds.dart';
import 'package:thalab_app/core/backup_prefs.dart';

/// صوت أذان يستورده المستخدم بنفسه: تحقق، نسخ لتخزين التطبيق،
/// ظهور في منتقي المؤذن (resolvedId/nameOf/available)، إعادة
/// تسمية وحذف، وقرار النسخة الاحتياطية: لا يدخلها أبدًا.
void main() {
  late Directory tmp;
  late Directory srcDir;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('user_adhan_test');
    srcDir = await Directory.systemTemp.createTemp('user_adhan_src');
    AdhanSounds.testDirOverride = tmp;
    UserAdhanSounds.resetCacheForTest();
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() async {
    AdhanSounds.testDirOverride = null;
    UserAdhanSounds.resetCacheForTest();
    if (await tmp.exists()) await tmp.delete(recursive: true);
    if (await srcDir.exists()) await srcDir.delete(recursive: true);
  });

  File makeSource(String name, int bytes) {
    final f = File('${srcDir.path}/$name');
    f.writeAsBytesSync(List.filled(bytes, 7));
    return f;
  }

  group('التحقق من النوع والحجم', () {
    test('صيغ صوتية مدعومة بالامتداد أو MIME', () {
      expect(
        UserAdhanSounds.validateImport(
          fileName: 'adhan.mp3',
          mime: 'audio/mpeg',
          size: 5000,
        ),
        'mp3',
      );
      expect(
        UserAdhanSounds.validateImport(
          fileName: 'adhan',
          mime: 'audio/mp4',
          size: 5000,
        ),
        'm4a',
      );
      expect(
        UserAdhanSounds.validateImport(
          fileName: 'adhan.ogg',
          mime: '',
          size: 5000,
        ),
        'ogg',
      );
      expect(
        UserAdhanSounds.validateImport(
          fileName: 'adhan.WAV',
          mime: 'audio/x-wav',
          size: 5000,
        ),
        'wav',
      );
      // MIME المعروف يتقدّم على امتداد كاذب في الاسم.
      expect(
        UserAdhanSounds.validateImport(
          fileName: 'adhan.mp3',
          mime: 'audio/ogg',
          size: 5000,
        ),
        'ogg',
      );
    });

    test('غير الصوتي يُرفض حتى لو الامتداد يبدو صوتيًا', () {
      for (final (name, mime) in [
        ('adhan.mp3', 'image/png'),
        ('adhan.mp3', 'application/pdf'),
        ('adhan.txt', 'text/plain'),
        ('adhan.xyz', ''),
        ('adhan', 'audio/x-unknown-format'),
      ]) {
        expect(
          () => UserAdhanSounds.validateImport(
            fileName: name,
            mime: mime,
            size: 5000,
          ),
          throwsA(
            isA<UserAdhanException>().having(
              (e) => e.error,
              'error',
              UserAdhanError.unsupportedType,
            ),
          ),
          reason: '$name / $mime',
        );
      }
    });

    test('سقف الحجم وحدّه الأدنى', () {
      expect(
        () => UserAdhanSounds.validateImport(
          fileName: 'a.mp3',
          mime: 'audio/mpeg',
          size: UserAdhanSounds.maxBytes + 1,
        ),
        throwsA(
          isA<UserAdhanException>().having(
            (e) => e.error,
            'error',
            UserAdhanError.tooLarge,
          ),
        ),
      );
      expect(
        UserAdhanSounds.validateImport(
          fileName: 'a.mp3',
          mime: 'audio/mpeg',
          size: UserAdhanSounds.maxBytes,
        ),
        'mp3',
      );
      expect(
        () => UserAdhanSounds.validateImport(
          fileName: 'a.mp3',
          mime: 'audio/mpeg',
          size: 10,
        ),
        throwsA(
          isA<UserAdhanException>().having(
            (e) => e.error,
            'error',
            UserAdhanError.tooSmall,
          ),
        ),
      );
    });

    test('اسم العرض من اسم الملف', () {
      expect(
        UserAdhanSounds.displayNameFromFile('adhan_masjid_al-noor.mp3', 'بديل'),
        'adhan masjid al noor',
      );
      expect(UserAdhanSounds.displayNameFromFile('.mp3', 'بديل'), 'بديل');
      expect(UserAdhanSounds.displayNameFromFile('', 'بديل'), 'بديل');
    });
  });

  test('الاستيراد ينسخ لتخزين التطبيق ويظهر كصوت متاح باسمه وحجمه', () async {
    final src = makeSource('my_adhan.m4a', 12345);
    final sound = await UserAdhanSounds.importFile(
      sourcePath: src.path,
      originalName: 'my_adhan.m4a',
      mime: 'audio/mp4',
      fallbackName: 'صوت مستورد',
    );
    expect(UserAdhanSounds.isUserId(sound.id), isTrue);
    expect(sound.name, 'my adhan');
    expect(sound.ext, 'm4a');
    expect(sound.bytes, 12345);
    // الملف داخل مجلد الأذان نفسه حيث يبحث النظام الأصلي.
    final stored = File('${tmp.path}/${sound.id}.m4a');
    expect(await stored.exists(), isTrue);
    expect(await stored.length(), 12345);
    // الأصل لم يُمس.
    expect(await src.exists(), isTrue);

    expect(await AdhanSounds.isAvailable(sound.id), isTrue);
    expect(await AdhanSounds.resolvedId(sound.id), sound.id);
    expect(await UserAdhanSounds.pathIfExists(sound.id), stored.path);
    expect(await AdhanSounds.available(), contains(sound.id));
    expect(AdhanSounds.nameOf(sound.id), 'my adhan');
    expect(await UserAdhanSounds.totalBytes(), 12345);
    expect(await AdhanSounds.importedBytes(), 12345);

    // يبقى بعد إعادة القراءة من التفضيلات (إعادة تشغيل التطبيق).
    UserAdhanSounds.resetCacheForTest();
    final loaded = await UserAdhanSounds.load(force: true);
    expect(loaded.single.id, sound.id);
    expect(AdhanSounds.nameOf(sound.id), 'my adhan');
  });

  test('استيراد مرفوض لا يترك ملفًا ولا بيانات', () async {
    final src = makeSource('photo.mp3', 5000);
    await expectLater(
      UserAdhanSounds.importFile(
        sourcePath: src.path,
        originalName: 'photo.mp3',
        mime: 'image/png',
        fallbackName: 'بديل',
      ),
      throwsA(isA<UserAdhanException>()),
    );
    expect(await UserAdhanSounds.load(force: true), isEmpty);
    expect(tmp.listSync(), isEmpty);
  });

  test('إعادة التسمية والحذف', () async {
    final src = makeSource('a.mp3', 5000);
    final sound = await UserAdhanSounds.importFile(
      sourcePath: src.path,
      originalName: 'a.mp3',
      mime: 'audio/mpeg',
      fallbackName: 'بديل',
    );
    final renamed = await UserAdhanSounds.rename(sound.id, '  أذان مسجدنا  ');
    expect(renamed.name, 'أذان مسجدنا');
    expect(AdhanSounds.nameOf(sound.id), 'أذان مسجدنا');
    await expectLater(
      UserAdhanSounds.rename(sound.id, '   '),
      throwsA(
        isA<UserAdhanException>().having(
          (e) => e.error,
          'error',
          UserAdhanError.emptyName,
        ),
      ),
    );

    await UserAdhanSounds.delete(sound.id);
    expect(await UserAdhanSounds.load(force: true), isEmpty);
    expect(File('${tmp.path}/${sound.id}.mp3').existsSync(), isFalse);
    // اختيار معلّق بعد الحذف يرجع للافتراضي، لا صمت.
    expect(await AdhanSounds.resolvedId(sound.id), AdhanSounds.defaultId);
    expect(await AdhanSounds.isAvailable(sound.id), isFalse);
  });

  test('بيانات بلا ملف تُنقّى ولا تظهر كصوت وهمي', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      UserAdhanSounds.prefsKey: jsonEncode([
        {
          'id': 'user_1_1',
          'name': 'اختفى',
          'ext': 'mp3',
          'bytes': 5000,
          'addedMs': 1,
        },
      ]),
      'prayer_muezzin_fajr': 'user_1_1',
    });
    expect(await UserAdhanSounds.load(force: true), isEmpty);
    expect(await AdhanSounds.resolvedId('user_1_1'), AdhanSounds.defaultId);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(UserAdhanSounds.prefsKey), '[]');
  });

  test(
    'قرار النسخة الاحتياطية: الصوت المستورد لا يدخلها ولا يُستعاد منها',
    () async {
      final src = makeSource('mine.mp3', 6000);
      final sound = await UserAdhanSounds.importFile(
        sourcePath: src.path,
        originalName: 'mine.mp3',
        mime: 'audio/mpeg',
        fallbackName: 'بديل',
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('prayer_muezzin_fajr', sound.id);

      expect(isBackupSecretKey(UserAdhanSounds.prefsKey), isTrue);
      final snap = backupSnapshotPrefs(prefs);
      expect(snap.containsKey(UserAdhanSounds.prefsKey), isFalse);
      // لا اسم الصوت ولا أي بيانات وصفية في النسخة.
      expect(jsonEncode(snap), isNot(contains(sound.name)));
      expect(jsonEncode(snap), isNot(contains('.mp3')));

      // نسخة قديمة/معدّلة تحمل المفتاح: الاستيراد يرفضه.
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final fresh = await SharedPreferences.getInstance();
      await applyPlannedPrefs(
        fresh,
        planRestoreBackupPrefs({
          UserAdhanSounds.prefsKey: '[{"id":"user_9_9","name":"x"}]',
          'prayer_muezzin_fajr': sound.id,
        }),
      );
      expect(fresh.getString(UserAdhanSounds.prefsKey), isNull);
      // الاختيار وحده قد يرجع، لكن بلا ملف على الجهاز يرجع للافتراضي.
      UserAdhanSounds.resetCacheForTest();
      expect(await AdhanSounds.resolvedId(sound.id), AdhanSounds.defaultId);
    },
  );
}
