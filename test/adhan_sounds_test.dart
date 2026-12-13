import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhan_sounds.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('adhan_sounds_test');
    AdhanSounds.testDirOverride = tmp;
    // عزل عن أصوات مستوردة من ملفات اختبار أخرى تعمل بالتوازي:
    // downloadedBytes يجمعها بحق، فلا بد من تفضيلات فارغة هنا.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    UserAdhanSounds.resetCacheForTest();
  });

  tearDown(() async {
    AdhanSounds.testDirOverride = null;
    UserAdhanSounds.resetCacheForTest();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test('كل صوت في القائمة له بصمة SHA-256 صحيحة وحجم موجب', () {
    expect(AdhanSounds.all.length, 10);
    final ids = <String>{};
    for (final s in AdhanSounds.all) {
      expect(ids.add(s.id), isTrue, reason: 'معرّف مكرر: ${s.id}');
      expect(s.sha256.length, 64, reason: s.id);
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(s.sha256), isTrue,
          reason: s.id);
      expect(s.bytes, greaterThan(0), reason: s.id);
      expect(AdhanSounds.nameOf(s.id).trim(), isNotEmpty);
    }
  });

  test('الصوت المدمج موجود في القائمة ومعلَّم كـ مدمج', () {
    expect(AdhanSounds.byId(AdhanSounds.bundledId), isNotNull);
    expect(AdhanSounds.isBundled(AdhanSounds.bundledId), isTrue);
    expect(AdhanSounds.isBundled('mishary_afasy'), isFalse);
  });

  test('المدمج متاح دايماً ومينفعش يتحذف', () async {
    expect(await AdhanSounds.isDownloaded(AdhanSounds.bundledId), isTrue);
    expect(await AdhanSounds.localPath(AdhanSounds.bundledId), isNull);
    await AdhanSounds.deleteDownload(AdhanSounds.bundledId);
    expect(await AdhanSounds.isDownloaded(AdhanSounds.bundledId), isTrue);
  });

  test('صوت مش منزَّل بيرجع للمدمج في resolvedId', () async {
    expect(
        await AdhanSounds.resolvedId('nasser_qatami'), AdhanSounds.bundledId);
  });

  test('ملف بحجم مطابق بيتعامل كمنزَّل، والحجم الغلط لا', () async {
    final s = AdhanSounds.byId('nasser_qatami')!;
    final f = File('${tmp.path}/${s.id}.mp3')
      ..writeAsBytesSync(List.filled(10, 1));
    expect(await AdhanSounds.isDownloaded(s.id), isFalse); // الحجم مش مطابق
    f.writeAsBytesSync(List.filled(s.bytes, 0));
    expect(await AdhanSounds.isDownloaded(s.id), isTrue);
    expect(await AdhanSounds.resolvedId(s.id), s.id);
    expect(await AdhanSounds.downloaded(), contains(s.id));
    expect(await AdhanSounds.downloadedBytes(), s.bytes);
    await AdhanSounds.deleteDownload(s.id);
    expect(await AdhanSounds.isDownloaded(s.id), isFalse);
    expect(await AdhanSounds.downloadedBytes(), 0);
  });

  test('اسم غير معروف بيرجع للمدمج بدون استثناء', () async {
    expect(await AdhanSounds.resolvedId('nope'), AdhanSounds.bundledId);
    expect(AdhanSounds.nameOf('nope'), 'nope');
  });

  test('الأسماء المعروضة عربية ومختلفة', () {
    final names = AdhanSounds.all.map((s) => AdhanSounds.nameOf(s.id)).toSet();
    expect(names.length, AdhanSounds.all.length);
    expect(AdhanSounds.nameOf(AdhanSounds.bundledId), contains('الحرم'));
  });
}
