import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:pointycastle/export.dart';

import '../l10n/app_localizations.dart';
import 'locale_controller.dart';

/// صوت أذان: المعرّف = اسم الملف، ومعه الحجم والبصمة للتحقق بعد التنزيل.
class AdhanSound {
  final String id;
  final int bytes;
  final String sha256;

  const AdhanSound(this.id, this.bytes, this.sha256);

  /// اسم الصوت/المؤذن بلغة الواجهة (مفاتيح adhanSound*Name في ARB).
  String nameFor(AppLocalizations l10n) => switch (id) {
        'haram' => l10n.adhanSoundHaramName,
        'nour_maghribi' => l10n.adhanSoundNourMaghribiName,
        'abdul_basit' => l10n.adhanSoundAbdulBasitName,
        'mustafa_ismail' => l10n.adhanSoundMustafaIsmailName,
        'fajr_kuwait' => l10n.adhanSoundFajrKuwaitName,
        'mishary_afasy' => l10n.adhanSoundMisharyAfasyName,
        'nasser_qatami' => l10n.adhanSoundNasserQatamiName,
        'fajr_egypt' => l10n.adhanSoundFajrEgyptName,
        'hamad_daghreeri' => l10n.adhanSoundHamadDaghreeriName,
        'hamza_majali' => l10n.adhanSoundHamzaMajaliName,
        _ => id,
      };

  /// وصف قصير بلغة الواجهة (مفاتيح adhanSound*Note في ARB).
  String noteFor(AppLocalizations l10n) => switch (id) {
        'haram' => l10n.adhanSoundHaramNote,
        'nour_maghribi' => l10n.adhanSoundNourMaghribiNote,
        'abdul_basit' => l10n.adhanSoundAbdulBasitNote,
        'mustafa_ismail' => l10n.adhanSoundMustafaIsmailNote,
        'fajr_kuwait' => l10n.adhanSoundFajrKuwaitNote,
        'mishary_afasy' => l10n.adhanSoundMisharyAfasyNote,
        'nasser_qatami' => l10n.adhanSoundNasserQatamiNote,
        'fajr_egypt' => l10n.adhanSoundFajrEgyptNote,
        'hamad_daghreeri' => l10n.adhanSoundHamadDaghreeriNote,
        'hamza_majali' => l10n.adhanSoundHamzaMajaliNote,
        _ => '',
      };
}

/// أصوات الأذان: واحد مدمج في التطبيق (يشتغل دايماً بدون نت)،
/// والتسعة الباقية تُنزَّل عند الطلب من مستودع المشروع العام.
///
/// التنزيل بيتحقق من البصمة (SHA-256) ومن الحجم، وبيستكمل من آخر بايت
/// لو النت قطع. الملف المدمج مينفعش يتحذف أبداً.
class AdhanSounds {
  /// الصوت المدمج — أذان الحرم المكي، أصغر ملف مناسب (≈472 كيلوبايت).
  static const String bundledId = 'haram';

  static const String _base =
      'https://raw.githubusercontent.com/au7md/thalab-super-app/main/adhan_remote';

  /// للاختبارات فقط: مجلد بديل بدل مجلد دعم التطبيق.
  static Directory? testDirOverride;

  static const List<AdhanSound> all = [
    AdhanSound('haram', 472589,
        '36801fa91f55edf641c86fc5db8154c79177b043ba4efc290f78ff91ea94999e'),
    AdhanSound('nour_maghribi', 370280,
        '26b78496858579f904c4350c18315b9c4bf95b252875c7a2c0f40f8b5a151957'),
    AdhanSound('abdul_basit', 465224,
        '2f97e880c0a51a5eedfb7623bdff8507b0a55dba9e84f3792a56a2a989bb816c'),
    AdhanSound('mustafa_ismail', 739896,
        'd769f18083cb05c2a26183d0a8495d4ecd76f60da4fc7013aa71ff313da69992'),
    AdhanSound('fajr_kuwait', 1567897,
        'e025f8cf040e6490edc3aef1dc13b5883339b6b9481092b4bed00b7b54087d5a'),
    AdhanSound('mishary_afasy', 1931082,
        '7889fb396f7d29debf1258c4d522d43fe680c786a9d9f06d4542d22cebe58fb8'),
    AdhanSound('nasser_qatami', 2117341,
        '77c9e53d0ad753d61fd0122d211291892e826a64c139422dc274c968c860c3cc'),
    AdhanSound('fajr_egypt', 2405983,
        '64e952de75f623576ec0348724d2089412dfb396a0486047378e5f70773373d1'),
    AdhanSound('hamad_daghreeri', 3078763,
        '5b04d2330248fc265358f9c04f1097d09f57e7a394bbd5c50d795368fb02a7f1'),
    AdhanSound('hamza_majali', 5652008,
        '24a3f58012c60cfe681e801dc30701d36bca35bcbe57182776d015d309a00797'),
  ];

  static AdhanSound? byId(String id) {
    for (final s in all) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// الاسم بلغة الواجهة الحالية؛ [l10n] صريح من الشاشات، وبدونه
  /// لغة التطبيق المحفوظة (خدمة الإشعارات بلا BuildContext).
  static String nameOf(String id, [AppLocalizations? l10n]) =>
      byId(id)?.nameFor(l10n ??
          lookupAppLocalizations(LocaleController.instance.locale.value)) ??
      id;

  /// المدمج جوه الـAPK: متاح دايماً ومينفعش يتحذف.
  static bool isBundled(String id) => id == bundledId;

  static Future<Directory> _dir() async {
    final override = testDirOverride;
    if (override != null) return override;
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}/adhan');
  }

  /// مسار الملف المحلي (للمدمج: null لأن النظام بيقرأه من res/raw).
  static Future<String?> localPath(String id) async {
    if (isBundled(id)) return null;
    final dir = await _dir();
    final f = File('${dir.path}/$id.mp3');
    return await f.exists() ? f.path : null;
  }

  static Future<bool> isDownloaded(String id) async {
    if (isBundled(id)) return true;
    final s = byId(id);
    if (s == null) return false;
    final dir = await _dir();
    final f = File('${dir.path}/$id.mp3');
    if (!await f.exists()) return false;
    return await f.length() == s.bytes;
  }

  static Future<Set<String>> downloaded() async {
    final out = <String>{bundledId};
    for (final s in all) {
      if (await isDownloaded(s.id)) out.add(s.id);
    }
    return out;
  }

  /// المعرّف اللي هيتشغّل فعلاً: المطلوب لو متاح، وإلا المدمج.
  static Future<String> resolvedId(String id) async {
    if (await isDownloaded(id)) return id;
    return bundledId;
  }

  /// بيحمّل الصوت من المستودع، ويستكمل لو النت قطع، ويتحقق من البصمة.
  static Future<void> download(String id,
      {void Function(double progress)? onProgress}) async {
    final s = byId(id);
    if (s == null) {
      throw ArgumentError(
          lookupAppLocalizations(LocaleController.instance.locale.value)
              .adhanSoundUnknown(id));
    }
    if (isBundled(id)) return;

    final dir = await _dir();
    await dir.create(recursive: true);
    final part = File('${dir.path}/$id.part');
    final target = File('${dir.path}/$id.mp3');

    var have = await part.exists() ? await part.length() : 0;
    if (have > s.bytes) {
      await part.delete();
      have = 0;
    }
    var attempt = 0;
    while (have < s.bytes) {
      attempt++;
      try {
        await _fetch(part, s, have, onProgress);
        break;
      } catch (e) {
        have = await part.exists() ? await part.length() : 0;
        // ثلاث محاولات كحد أقصى، وكل محاولة بتستكمل من آخر بايت اتكتب.
        if (attempt >= 3 || have >= s.bytes) rethrow;
      }
    }

    final length = await part.length();
    if (length != s.bytes) {
      throw FileSystemException(
          lookupAppLocalizations(LocaleController.instance.locale.value)
              .adhanDownloadSizeMismatch(length, s.bytes));
    }
    final digest = await _sha256OfFile(part);
    if (digest != s.sha256) {
      await part.delete();
      throw FileSystemException(
          lookupAppLocalizations(LocaleController.instance.locale.value)
              .adhanDownloadChecksumMismatch);
    }
    if (await target.exists()) await target.delete();
    await part.rename(target.path);
    onProgress?.call(1);
  }

  static Future<void> _fetch(File part, AdhanSound s, int have,
      void Function(double)? onProgress) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.getUrl(Uri.parse('$_base/${s.id}.mp3'));
      if (have > 0) req.headers.set(HttpHeaders.rangeHeader, 'bytes=$have-');
      final res = await req.close();
      if (res.statusCode != 200 && res.statusCode != 206) {
        await res.drain<void>();
        throw HttpException('HTTP ${res.statusCode}', uri: req.uri);
      }
      final append = res.statusCode == 206 && have > 0;
      var received = append ? have : 0;
      final sink =
          part.openWrite(mode: append ? FileMode.append : FileMode.write);
      try {
        await for (final chunk in res) {
          sink.add(chunk);
          received += chunk.length;
          final p = s.bytes == 0 ? 0.0 : received / s.bytes;
          onProgress?.call(p.clamp(0.0, 1.0).toDouble());
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
    } finally {
      client.close(force: true);
    }
  }

  static Future<String> _sha256OfFile(File f) async {
    final bytes = await f.readAsBytes();
    final digest = SHA256Digest().process(Uint8List.fromList(bytes));
    final sb = StringBuffer();
    for (final b in digest) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  /// حذف صوت منزَّل. المدمج مينفعش يتحذف.
  static Future<void> deleteDownload(String id) async {
    if (isBundled(id)) return;
    final dir = await _dir();
    final f = File('${dir.path}/$id.mp3');
    if (await f.exists()) await f.delete();
    final part = File('${dir.path}/$id.part');
    if (await part.exists()) await part.delete();
  }

  /// حجم كل المنزَّل على الجهاز (بايت).
  static Future<int> downloadedBytes() async {
    var total = 0;
    for (final s in all) {
      if (isBundled(s.id)) continue;
      if (await isDownloaded(s.id)) total += s.bytes;
    }
    return total;
  }
}
