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
    this.sha256 = '',
    this.bytes = 0,
  });
  final String id;
  final String fileName;
  final bool bundled;
  final String sha256;
  final int bytes;

  /// تنبيه قرار متبقٍّ لأحمد (انظر docs/alarm-sounds/README.md):
  /// الرابط من main، فهو 404 قبل دمج هذه الوحدة وينكسر لو صار
  /// المستودع خاصًا. الفشل آمن: لا يُختار الصوت ويرنّ المدمج
  /// مع رسالة واضحة. لا استضافة بديلة مخترعة هنا.
  String get downloadUrl =>
      'https://raw.githubusercontent.com/au7md/thalab-super-app/main/docs/alarm-sounds/$fileName';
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

  /// خمسة أصوات منبّه حقيقية مولّدة داخل المشروع (لا هادئة ولا
  /// مجهولة الحقوق): أفضل ثلاثة مدمجة في APK (الرقمي الكلاسيكي
  /// والجرس المعدني المزدوج والطنين الثقيل)، والباقيان يُنزَّلان
  /// مرة واحدة من مستودع التطبيق ثم يبقيان دون اتصال.
  static const catalog = <AlarmSoundInfo>[
    AlarmSoundInfo(
      id: 'classic_digital',
      fileName: 'alarm_classic_digital.mp3',
      bundled: true,
      sha256:
          '2e89023754d2acd955633ca8a65d1ef352303764ac41ed1a3cb39ef925363b6f',
      bytes: 48946,
    ),
    AlarmSoundInfo(
      id: 'twin_bell',
      fileName: 'alarm_twin_bell.mp3',
      bundled: true,
      sha256:
          'bf370bdbd6fe022d92f9d91006fddb8cc8cadc9ed39541414f13121c514a1392',
      bytes: 48946,
    ),
    AlarmSoundInfo(
      id: 'rapid_beep',
      fileName: 'alarm_rapid_beep.mp3',
      bundled: false,
      sha256:
          '5be8f7a7d5c796f57f5724be8d89b70eb0fabd4f7a09937f0c15e2bdd310ff4e',
      bytes: 43930,
    ),
    AlarmSoundInfo(
      id: 'two_tone',
      fileName: 'alarm_two_tone.mp3',
      bundled: false,
      sha256:
          '74c2e6d7e715c33f2df00994c2aeaf0f7db42ef93558c9433a587e56dec138c0',
      bytes: 48946,
    ),
    AlarmSoundInfo(
      id: 'heavy_buzzer',
      fileName: 'alarm_heavy_buzzer.mp3',
      bundled: true,
      sha256:
          '2c16c2f175e189f88b0bcfbfa61fb99cbadaeb36d405da5ab6681b6e4f6226a1',
      bytes: 43930,
    ),
  ];

  static AlarmSoundInfo? byId(String id) =>
      catalog.where((s) => s.id == id).firstOrNull;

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
    return {'kind': 'raw', 'value': 'alarm_classic_digital'};
  }
}
