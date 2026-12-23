import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/corrupt_json_quarantine.dart';
import '../../../core/error_log.dart';
import '../vault2/vault2_picker.dart';

class AlarmSoundInfo {
  const AlarmSoundInfo({
    required this.id,
    required this.fileName,
    required this.bundled,
    required this.downloadUrl,
    required this.sha256,
    required this.bytes,
  });
  final String id;
  final String fileName;
  final bool bundled;

  /// رابط التنزيل المباشر من مصدر النغمة نفسه (لا من مستودع
  /// التطبيق): يُنزَّل مرة واحدة ويُتحقق من الحجم وبصمة
  /// SHA-256 قبل الحفظ، ثم يعمل دون اتصال. أي تغيير عند
  /// المصدر يفشل التحقق بأمان ويرنّ المدمج بدل ملف مجهول.
  final String downloadUrl;
  final String sha256;
  final int bytes;

  /// صفحة المصدر التي توثّق الترخيص (CC0) لكل النغمات.
  static const sourcePage = 'https://clipabay.com/free-ringtones';
  static const license = 'CC0 1.0';
}

/// توفّر الصوت المختار فعليًا على الجهاز. غيابه (تنزيل لم يتم
/// أو ملف هاتف لم يسافر مع النسخة الاحتياطية) لا يعني صمتًا:
/// يرنّ المدمج، لكن الواجهة تُظهر الغياب والسجل يوثّقه.
enum AlarmSoundAvailability { available, missingDownload, missingImported }

class ImportedAlarmSound {
  const ImportedAlarmSound({
    required this.id,
    required this.name,
    required this.ext,
    required this.bytes,
  });
  final String id;
  final String name;
  final String ext;
  final int bytes;
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'ext': ext,
    'bytes': bytes,
  };
  static ImportedAlarmSound? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = '${raw['id'] ?? ''}';
    final name = '${raw['name'] ?? ''}'.trim();
    final ext = '${raw['ext'] ?? ''}'.toLowerCase();
    if (!RegExp(r'^phone_[a-z0-9_]+$').hasMatch(id) || name.isEmpty) {
      return null;
    }
    if (!AlarmSounds.allowedExtensions.contains(ext)) return null;
    return ImportedAlarmSound(
      id: id,
      name: name,
      ext: ext,
      bytes: ((raw['bytes'] as num?)?.toInt() ?? 0).clamp(0, 1 << 31),
    );
  }
}

class AlarmSounds {
  AlarmSounds._();
  static const maxImportedBytes = 25 * 1024 * 1024;
  static const minImportedBytes = 1024;
  static const allowedExtensions = {'mp3', 'm4a', 'aac', 'ogg', 'wav', 'flac'};
  static const _importedKey = 'alarm_imported_sounds_v1';
  static Directory? testDirOverride;

  /// خمس نغمات منبّه حقيقية (ماريمبا/أجراس/كاليمبا/صندوق
  /// موسيقى/رنين كلاسيكي) من Clipabay، كلها CC0 موثّقة في
  /// صفحة المصدر مرتين (استعمال تجاري + أسئلة شائعة) مع رابط
  /// صكّ CC0 — التفاصيل والبصمات في docs/alarm-sounds/README.md.
  /// واحدة مدمجة في التطبيق (ماريمبا الصباح، الافتراضية
  /// والبديل عند أي فشل) والباقي يُنزَّل مرة واحدة بالإنترنت
  /// من المصدر ثم يعمل دون اتصال. لا ملفات محمية ولا أصوات
  /// مولّدة رديئة كما قبل.
  static const defaultId = 'marimba_morning';
  static const catalog = <AlarmSoundInfo>[
    AlarmSoundInfo(
      id: 'marimba_morning',
      fileName: 'alarm_marimba_morning.mp3',
      bundled: true,
      downloadUrl:
          'https://clipabay.com/downloads/preview/ring/marimba-morning.mp3',
      sha256:
          'f71c3dc317ca5577f2a703deb16a10ea1ba4a2704d862a5ab86d04bfeb54a69a',
      bytes: 303169,
    ),
    AlarmSoundInfo(
      id: 'glass_bells',
      fileName: 'alarm_glass_bells.mp3',
      bundled: false,
      downloadUrl:
          'https://clipabay.com/downloads/preview/ring/glass-bells.mp3',
      sha256:
          'd599b6c0024b25f62ee853c51c47d3ffb8fa75cf19b162b0098a36df8e20b634',
      bytes: 315081,
    ),
    AlarmSoundInfo(
      id: 'kalimba_walk',
      fileName: 'alarm_kalimba_walk.mp3',
      bundled: false,
      downloadUrl:
          'https://clipabay.com/downloads/preview/ring/kalimba-walk.mp3',
      sha256:
          '2f587fc5672131d5167b3743d5abfd6abc6d278122684e5d2d8b7dde150d658c',
      bytes: 327307,
    ),
    AlarmSoundInfo(
      id: 'music_box',
      fileName: 'alarm_music_box.mp3',
      bundled: false,
      downloadUrl: 'https://clipabay.com/downloads/preview/ring/music-box.mp3',
      sha256:
          '9b268519e33e1707c6b66e8201a3c6c0da25102a9c6bfbd5cfb484446ea00c15',
      bytes: 291258,
    ),
    AlarmSoundInfo(
      id: 'classic_ring',
      fileName: 'alarm_classic_ring.mp3',
      bundled: false,
      downloadUrl:
          'https://clipabay.com/downloads/preview/ring/classic-ring.mp3',
      sha256:
          '2b084eb62f115fa2a23d5535a75082c832a7c26d0dde91432a10f5fec4bf52cb',
      bytes: 291258,
    ),
  ];

  /// معرّفات الأصوات القديمة المحذوفة: اختيار محفوظ لأيٍّ
  /// منها يُرحَّل للمدمج الجديد بدل «صوت غير متاح» أبدي.
  static const legacyIds = {
    'classic_digital',
    'twin_bell',
    'rapid_beep',
    'two_tone',
    'heavy_buzzer',
  };

  static String canonicalId(String id) =>
      legacyIds.contains(id) ? defaultId : id;

  static AlarmSoundInfo? byId(String id) =>
      catalog.where((s) => s.id == canonicalId(id)).firstOrNull;

  static Future<Directory> dir() async {
    final override = testDirOverride;
    if (override != null) return override;
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}/alarm_sounds');
  }

  static Future<File> catalogFile(AlarmSoundInfo sound) async =>
      File('${(await dir()).path}/${sound.fileName}');

  static Future<bool> isDownloaded(AlarmSoundInfo sound) async {
    if (sound.bundled) return true;
    final file = await catalogFile(sound);
    if (!await file.exists() || await file.length() != sound.bytes) {
      return false;
    }
    // الحجم وحده لا يكفي: ملف تالف بنفس الحجم كان يُعدّ منزّلًا
    // فيرنّ البديل المدمج بصمت بدل الصوت المختار.
    return _sha256Hex(await file.readAsBytes()) == sound.sha256;
  }

  static String _sha256Hex(List<int> bytes) {
    final digest = SHA256Digest().process(Uint8List.fromList(bytes));
    return digest.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static final _downloadsInFlight = <String, Future<bool>>{};

  /// تنزيل صوت واحد بملف جزئي وبصمة SHA-256 وحجم معروفين؛ أي
  /// اختلاف يمسح الجزئي ولا يترك صوتًا تالفًا يرنّ لاحقًا.
  /// طلبان متزامنان لنفس الصوت (نقر مزدوج) يتشاركان تنزيلًا
  /// واحدًا بدل التسابق على ملف .part نفسه.
  static Future<bool> download(AlarmSoundInfo sound) {
    final inFlight = _downloadsInFlight[sound.id];
    if (inFlight != null) return inFlight;
    final future = _downloadOnce(sound);
    _downloadsInFlight[sound.id] = future;
    return future.whenComplete(() => _downloadsInFlight.remove(sound.id));
  }

  static Future<bool> _downloadOnce(AlarmSoundInfo sound) async {
    if (sound.bundled) return true;
    final directory = await dir();
    await directory.create(recursive: true);
    final target = await catalogFile(sound);
    if (await isDownloaded(sound)) return true;
    final part = File('${target.path}.part');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(Uri.parse(sound.downloadUrl));
      request.headers.set(HttpHeaders.userAgentHeader, 'Thalab-Alarm/1');
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      if (response.statusCode != HttpStatus.ok) return false;
      final sink = part.openWrite();
      var total = 0;
      // مهلة بين القطع: اتصال يبدأ ثم يصمت كان يعلّق التنزيل
      // والواجهة إلى الأبد.
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        total += chunk.length;
        if (total > sound.bytes) {
          await sink.close();
          return false;
        }
        sink.add(chunk);
      }
      await sink.close();
      if (total != sound.bytes) return false;
      final bytes = await part.readAsBytes();
      if (_sha256Hex(bytes) != sound.sha256) return false;
      if (await target.exists()) await target.delete();
      await part.rename(target.path);
      return true;
    } catch (e) {
      ErrorLog.instance.record(
        'alarm: sound download failed',
        StackTrace.current,
        kind: 'alarm',
        where: 'alarm:sound-download',
        errorType: '${e.runtimeType}',
      );
      return false;
    } finally {
      client.close(force: true);
      if (await part.exists()) {
        try {
          await part.delete();
        } catch (e) {
          ErrorLog.instance.record(
            'alarm: partial sound cleanup failed',
            StackTrace.current,
            kind: 'alarm',
            where: 'alarm:sound-part-cleanup',
            errorType: '${e.runtimeType}',
          );
        }
      }
    }
  }

  static Future<void> deleteDownload(AlarmSoundInfo sound) async {
    if (sound.bundled) return;
    final file = await catalogFile(sound);
    if (await file.exists()) await file.delete();
  }

  static Future<List<ImportedAlarmSound>> imported() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_importedKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final out = <ImportedAlarmSound>[];
      for (final item in decoded.map(ImportedAlarmSound.fromJson)) {
        if (item == null) continue;
        final file = await importedFile(item);
        if (await file.exists() && await file.length() > 0) out.add(item);
      }
      return out;
    } catch (e) {
      CorruptJsonQuarantine.preserve(where: 'alarm:imported-sounds', raw: raw);
      ErrorLog.instance.record(
        'alarm: imported sounds JSON unreadable',
        StackTrace.current,
        kind: 'alarm',
        where: 'alarm:imported-parse',
        errorType: '${e.runtimeType}',
      );
      return const [];
    }
  }

  static Future<File> importedFile(ImportedAlarmSound sound) async =>
      File('${(await dir()).path}/${sound.id}.${sound.ext}');

  static Future<ImportedAlarmSound?> importedById(String id) async =>
      (await imported()).where((s) => s.id == id).firstOrNull;

  /// اختيار صوت من الهاتف عبر SAF ونسخه لتخزين التطبيق حتى يرنّ
  /// دون إذن تخزين ودون اعتماد على بقاء الملف الأصلي.
  static Future<ImportedAlarmSound?> pickFromPhone() async {
    final picked = await Vault2Picker.pick(
      imagesOnly: false,
      multiple: false,
      mimeType: 'audio/*',
      maxBytes: maxImportedBytes,
    );
    if (picked.isEmpty) return null;
    final item = picked.first;
    try {
      if (item.size < minImportedBytes || item.size > maxImportedBytes) {
        throw const FormatException('size');
      }
      final dot = item.name.lastIndexOf('.');
      var ext = dot > 0 ? item.name.substring(dot + 1).toLowerCase() : '';
      if (!allowedExtensions.contains(ext)) {
        ext = switch (item.mime.toLowerCase()) {
          'audio/mpeg' || 'audio/mp3' => 'mp3',
          'audio/mp4' || 'audio/x-m4a' => 'm4a',
          'audio/aac' => 'aac',
          'audio/ogg' || 'application/ogg' => 'ogg',
          'audio/wav' || 'audio/x-wav' || 'audio/wave' => 'wav',
          'audio/flac' || 'audio/x-flac' => 'flac',
          _ => '',
        };
      }
      if (!allowedExtensions.contains(ext)) {
        throw const FormatException('type');
      }
      final directory = await dir();
      await directory.create(recursive: true);
      // معرّف لا يصطدم باستيراد في نفس الميلي ثانية فيكتب فوقه.
      var stamp = DateTime.now().millisecondsSinceEpoch;
      var id = 'phone_$stamp';
      while (await File('${directory.path}/$id.$ext').exists() ||
          (await importedById(id)) != null) {
        stamp++;
        id = 'phone_$stamp';
      }
      final target = File('${directory.path}/$id.$ext');
      await File(item.path).copy(target.path);
      if (await target.length() != item.size) {
        await target.delete();
        throw const FormatException('copy');
      }
      var name = dot > 0 ? item.name.substring(0, dot) : item.name;
      name = name.replaceAll(RegExp(r'[_-]+'), ' ').trim();
      // قصّ بالحروف لا بوحدات UTF-16 حتى لا ينكسر رمز تعبيري.
      if (name.runes.length > 60) {
        name = String.fromCharCodes(name.runes.take(60)).trim();
      }
      final sound = ImportedAlarmSound(
        id: id,
        name: name.isEmpty ? id : name,
        ext: ext,
        bytes: item.size,
      );
      final all = [...await imported(), sound];
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _importedKey,
        jsonEncode(all.map((s) => s.toJson()).toList()),
      );
      return sound;
    } finally {
      await Vault2Picker.cleanup(picked);
    }
  }

  static Future<void> deleteImported(String id) async {
    final all = await imported();
    final sound = all.where((s) => s.id == id).firstOrNull;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _importedKey,
      jsonEncode(all.where((s) => s.id != id).map((s) => s.toJson()).toList()),
    );
    if (sound != null) {
      final file = await importedFile(sound);
      if (await file.exists()) await file.delete();
    }
  }

  static Future<AlarmSoundAvailability> availability(String soundId) async {
    soundId = canonicalId(soundId);
    final catalogSound = byId(soundId);
    if (catalogSound != null) {
      if (catalogSound.bundled || await isDownloaded(catalogSound)) {
        return AlarmSoundAvailability.available;
      }
      return AlarmSoundAvailability.missingDownload;
    }
    final importedSound = await importedById(soundId);
    if (importedSound != null) {
      final file = await importedFile(importedSound);
      if (await file.exists() && await file.length() > 0) {
        return AlarmSoundAvailability.available;
      }
    }
    return AlarmSoundAvailability.missingImported;
  }

  static final _fallbackLogged = <String>{};

  /// مسار/مورد الصوت للنظام الأصلي. غياب تنزيل أو ملف هاتف
  /// (كاستعادة نسخة احتياطية على جهاز آخر: الأصوات نفسها لا
  /// تسافر) يرجع للمدمج حتى لا يكون المنبّه أخرس أبدًا،
  /// ويُسجَّل مرة لكل صوت في التشغيل بدل الرنين بالمدمج صامتًا
  /// عن السبب؛ الواجهة تُظهر الغياب أيضًا.
  static Future<Map<String, String>> nativeSource(String soundId) async {
    soundId = canonicalId(soundId);
    final catalogSound = byId(soundId);
    if (catalogSound != null) {
      if (catalogSound.bundled) {
        return {
          'kind': 'raw',
          'value': catalogSound.fileName.replaceAll('.mp3', ''),
        };
      }
      if (await isDownloaded(catalogSound)) {
        return {
          'kind': 'file',
          'value': (await catalogFile(catalogSound)).path,
        };
      }
    } else {
      final importedSound = await importedById(soundId);
      if (importedSound != null) {
        final file = await importedFile(importedSound);
        if (await file.exists() && await file.length() > 0) {
          return {'kind': 'file', 'value': file.path};
        }
      }
    }
    if (_fallbackLogged.add(soundId)) {
      ErrorLog.instance.record(
        'alarm: chosen sound unavailable, bundled fallback rings',
        StackTrace.current,
        kind: 'alarm',
        where: 'alarm:sound-fallback',
      );
    }
    return {'kind': 'raw', 'value': 'alarm_marimba_morning'};
  }
}
