import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
  static String nameOf(String id, [AppLocalizations? l10n]) {
    // صوت مستورد: الاسم اللي اختاره المستخدم نفسه (من ذاكرة
    // UserAdhanSounds بعد load)؛ قبل التحميل يرجع المعرّف كما هو.
    final user = UserAdhanSounds.cachedById(id);
    if (user != null) return user.name;
    return byId(id)?.nameFor(l10n ??
            lookupAppLocalizations(LocaleController.instance.locale.value)) ??
        id;
  }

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
    if (UserAdhanSounds.isUserId(id)) {
      return UserAdhanSounds.pathIfExists(id);
    }
    final dir = await _dir();
    final f = File('${dir.path}/$id.mp3');
    return await f.exists() ? f.path : null;
  }

  static Future<bool> isDownloaded(String id) async {
    if (isBundled(id)) return true;
    if (UserAdhanSounds.isUserId(id)) {
      // متاح فقط لو بياناته وملفه موجودان فعلًا على هذا الجهاز؛
      // اختيار مستورد من نسخة احتياطية بلا ملف يرجع للمدمج بصدق.
      await UserAdhanSounds.load();
      return UserAdhanSounds.cachedById(id) != null &&
          await UserAdhanSounds.pathIfExists(id) != null;
    }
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
    for (final u in await UserAdhanSounds.load()) {
      if (await UserAdhanSounds.pathIfExists(u.id) != null) out.add(u.id);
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

  /// حجم كل أصوات الأذان على الجهاز (بايت): المنزَّلة عند الطلب
  /// زائد المستوردة من المستخدم بحجم ملفاتها الفعلي.
  static Future<int> downloadedBytes() async {
    var total = 0;
    for (final s in all) {
      if (isBundled(s.id)) continue;
      if (await isDownloaded(s.id)) total += s.bytes;
    }
    return total + await UserAdhanSounds.totalBytes();
  }
}

/// سبب رفض استيراد صوت أذان من المستخدم؛ الواجهة تترجمه من ARB.
enum UserAdhanError {
  unsupportedType,
  tooLarge,
  tooSmall,
  tooMany,
  emptyName,
  notFound,
  copyFailed,
}

class UserAdhanException implements Exception {
  final UserAdhanError error;
  const UserAdhanException(this.error);

  @override
  String toString() => 'UserAdhanException($error)';
}

/// صوت أذان استورده المستخدم بنفسه من جهازه.
///
/// الملف يُنسخ إلى مجلد أصوات الأذان نفسه (`adhan/`) بمعرّف
/// `user_...` وامتداده الحقيقي، فيجده النظام الأصلي بجانب الأصوات
/// المنزَّلة ويشغّله للأذان والمعاينة بنفس المسار. البيانات الوصفية
/// (الاسم والحجم) في SharedPreferences تحت [UserAdhanSounds.prefsKey].
class UserAdhanSound {
  final String id;
  final String name;
  final String ext;
  final int bytes;
  final int addedMs;

  const UserAdhanSound({
    required this.id,
    required this.name,
    required this.ext,
    required this.bytes,
    required this.addedMs,
  });

  UserAdhanSound copyWith({String? name, int? bytes}) => UserAdhanSound(
    id: id,
    name: name ?? this.name,
    ext: ext,
    bytes: bytes ?? this.bytes,
    addedMs: addedMs,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'ext': ext,
    'bytes': bytes,
    'addedMs': addedMs,
  };

  static UserAdhanSound? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = '${raw['id'] ?? ''}';
    final name = '${raw['name'] ?? ''}'.trim();
    final ext = '${raw['ext'] ?? ''}'.toLowerCase();
    if (!UserAdhanSounds.isUserId(id) || name.isEmpty) return null;
    if (!UserAdhanSounds.allowedExtensions.contains(ext)) return null;
    return UserAdhanSound(
      id: id,
      name: name,
      ext: ext,
      bytes: (raw['bytes'] as num?)?.toInt() ?? 0,
      addedMs: (raw['addedMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// أصوات الأذان التي يستوردها المستخدم بنفسه.
///
/// قرار النسخة الاحتياطية (موثّق ومختبَر): ملفات الصوت المستوردة
/// وبياناتها الوصفية **لا تدخل النسخة الاحتياطية أبدًا** — المفتاح
/// مستبعد في backup_prefs.dart، والملفات نفسها خارج ما تصدّره
/// النسخة أصلًا. اختيار صوت مستورد لصلاة قد يبقى في النسخة كمعرّف
/// فقط؛ على جهاز بلا الملف يرجع الأذان للمدمج (AdhanSounds.resolvedId)
/// حتى يستورد المستخدم الصوت من جديد. وحقوق الصوت المستورد مسؤولية
/// المستخدم وحده (انظر NOTICE.md وشاشة التراخيص).
class UserAdhanSounds {
  UserAdhanSounds._();

  /// مفتاح البيانات الوصفية؛ مستبعد من النسخة الاحتياطية عمدًا.
  static const String prefsKey = 'user_adhan_sounds_v1';

  /// سقف حجم الملف الواحد: أذان كامل بجودة عالية أقل من ذلك بكثير،
  /// والسقف يمنع ملفًا ضخمًا من ابتلاع مساحة الجهاز بالخطأ.
  static const int maxBytes = 25 * 1024 * 1024;

  /// أقل من ذلك ليس تسجيل أذان حقيقيًا (ملف فارغ أو تالف غالبًا).
  static const int minBytes = 1024;

  static const int maxCount = 20;
  static const int maxNameLength = 60;

  /// صيغ يشغّلها MediaPlayer في النظام الأصلي بثقة.
  static const Set<String> allowedExtensions = {
    'mp3',
    'm4a',
    'aac',
    'ogg',
    'wav',
    'flac',
  };

  static const Map<String, String> _mimeToExt = {
    'audio/mpeg': 'mp3',
    'audio/mp3': 'mp3',
    'audio/mp4': 'm4a',
    'audio/x-m4a': 'm4a',
    'audio/aac': 'aac',
    'audio/ogg': 'ogg',
    'application/ogg': 'ogg',
    'audio/wav': 'wav',
    'audio/x-wav': 'wav',
    'audio/wave': 'wav',
    'audio/flac': 'flac',
    'audio/x-flac': 'flac',
  };

  static final RegExp _idPattern = RegExp(r'^user_[a-z0-9_]+$');

  static List<UserAdhanSound> _cache = const [];
  static bool _loaded = false;
  static int _counter = 0;

  static bool isUserId(String id) => _idPattern.hasMatch(id);

  /// للاختبارات: تصفير الذاكرة حتى لا تتسرب حالة بين الحالات.
  static void resetCacheForTest() {
    _cache = const [];
    _loaded = false;
  }

  static List<UserAdhanSound> get cached => List.unmodifiable(_cache);

  static UserAdhanSound? cachedById(String id) {
    for (final s in _cache) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// يتحقق من نوع الملف وحجمه ويرجع الامتداد المعتمد للتخزين.
  ///
  /// الامتداد من نوع MIME المعروف أولًا (اسم الملف قد يكذب)، وإلا من
  /// اسم الملف إن كان من الصيغ المسموحة. MIME غير صوتي صريح يُرفض
  /// حتى لو الامتداد يبدو صوتيًا، وMIME فارغ (بعض المزوّدات) يُقبل
  /// بالامتداد وحده.
  static String validateImport({
    required String fileName,
    required String mime,
    required int size,
  }) {
    if (size < minBytes) {
      throw const UserAdhanException(UserAdhanError.tooSmall);
    }
    if (size > maxBytes) {
      throw const UserAdhanException(UserAdhanError.tooLarge);
    }
    final cleanMime = mime.toLowerCase().split(';').first.trim();
    if (cleanMime.isNotEmpty &&
        !cleanMime.startsWith('audio/') &&
        cleanMime != 'application/ogg') {
      throw const UserAdhanException(UserAdhanError.unsupportedType);
    }
    final fromMime = _mimeToExt[cleanMime];
    if (fromMime != null) return fromMime;
    final dot = fileName.lastIndexOf('.');
    final ext = dot > 0 ? fileName.substring(dot + 1).toLowerCase().trim() : '';
    if (allowedExtensions.contains(ext)) return ext;
    throw const UserAdhanException(UserAdhanError.unsupportedType);
  }

  /// اسم عرض مبدئي من اسم الملف: بلا امتداد، وبلا شرطات سفلية.
  static String displayNameFromFile(String fileName, String fallback) {
    var base = fileName.split('/').last.split('\\').last.trim();
    final dot = base.lastIndexOf('.');
    if (dot >= 0) base = base.substring(0, dot);
    base = base.replaceAll(RegExp(r'[_\-]+'), ' ').trim();
    base = base.replaceAll(RegExp(r'\s+'), ' ');
    if (base.isEmpty) return fallback;
    return base.length > maxNameLength
        ? base.substring(0, maxNameLength).trim()
        : base;
  }

  static Future<Directory> _dir() => AdhanSounds._dir();

  static Future<File?> _fileIfExists(UserAdhanSound s) async {
    final dir = await _dir();
    final f = File('${dir.path}/${s.id}.${s.ext}');
    if (await f.exists() && await f.length() > 0) return f;
    return null;
  }

  /// مسار ملف صوت مستورد إن كان موجودًا فعلًا، وإلا null.
  static Future<String?> pathIfExists(String id) async {
    if (!isUserId(id)) return null;
    await load();
    final s = cachedById(id);
    if (s == null) return null;
    return (await _fileIfExists(s))?.path;
  }

  /// يقرأ البيانات الوصفية ويتحقق من وجود الملفات؛ ما اختفى ملفه
  /// يُحذف من القائمة (لا صوت وهمي في المنتقي) ويُحدَّث الحجم
  /// الفعلي من القرص. النتيجة تُحفظ في ذاكرة للقراءات المتزامنة
  /// (اسم الصوت في نص الإشعار والمعاينة).
  static Future<List<UserAdhanSound>> load({bool force = false}) async {
    if (_loaded && !force) return cached;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(prefsKey);
    var parsed = <UserAdhanSound>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          parsed = decoded
              .map(UserAdhanSound.fromJson)
              .whereType<UserAdhanSound>()
              .toList();
        }
      } catch (_) {
        // بيانات تالفة: قائمة فارغة بدل انهيار؛ الملفات اليتيمة
        // لا تُعرض ولا تُشغَّل لأن لا بيانات تربطها باختيار.
        parsed = [];
      }
    }
    final kept = <UserAdhanSound>[];
    var changed = false;
    final seen = <String>{};
    for (final s in parsed) {
      if (!seen.add(s.id)) {
        changed = true;
        continue;
      }
      final f = await _fileIfExists(s);
      if (f == null) {
        changed = true;
        continue;
      }
      final actual = await f.length();
      if (actual != s.bytes) changed = true;
      kept.add(s.copyWith(bytes: actual));
    }
    _cache = kept;
    _loaded = true;
    if (changed) await _persist(prefs);
    return cached;
  }

  static Future<void> _persist([SharedPreferences? prefs]) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    await p.setString(
      prefsKey,
      jsonEncode(_cache.map((s) => s.toJson()).toList()),
    );
  }

  /// يستورد ملفًا اختاره المستخدم (نسخة مؤقتة من منتقي النظام):
  /// تحقق، ثم نسخ إلى تخزين التطبيق، ثم تسجيل البيانات. أي فشل
  /// يمسح النسخة الجزئية ولا يترك صوتًا نصف مستورد.
  static Future<UserAdhanSound> importFile({
    required String sourcePath,
    required String originalName,
    required String mime,
    required String fallbackName,
  }) async {
    final existing = await load(force: true);
    if (existing.length >= maxCount) {
      throw const UserAdhanException(UserAdhanError.tooMany);
    }
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw const UserAdhanException(UserAdhanError.notFound);
    }
    final size = await source.length();
    final ext = validateImport(fileName: originalName, mime: mime, size: size);

    final dir = await _dir();
    await dir.create(recursive: true);
    String id;
    do {
      _counter++;
      id = 'user_${DateTime.now().millisecondsSinceEpoch}_$_counter';
    } while (cachedById(id) != null);
    final part = File('${dir.path}/$id.part');
    final target = File('${dir.path}/$id.$ext');
    try {
      await source.copy(part.path);
      if (await part.length() != size) {
        throw const UserAdhanException(UserAdhanError.copyFailed);
      }
      await part.rename(target.path);
    } catch (e) {
      if (await part.exists()) await part.delete();
      if (await target.exists()) await target.delete();
      if (e is UserAdhanException) rethrow;
      throw const UserAdhanException(UserAdhanError.copyFailed);
    }
    final sound = UserAdhanSound(
      id: id,
      name: displayNameFromFile(originalName, fallbackName),
      ext: ext,
      bytes: size,
      addedMs: DateTime.now().millisecondsSinceEpoch,
    );
    _cache = [..._cache, sound];
    try {
      await _persist();
    } catch (_) {
      _cache = _cache.where((s) => s.id != id).toList();
      if (await target.exists()) await target.delete();
      throw const UserAdhanException(UserAdhanError.copyFailed);
    }
    return sound;
  }

  static Future<UserAdhanSound> rename(String id, String newName) async {
    final name = newName.trim();
    if (name.isEmpty) {
      throw const UserAdhanException(UserAdhanError.emptyName);
    }
    await load(force: true);
    final s = cachedById(id);
    if (s == null) {
      throw const UserAdhanException(UserAdhanError.notFound);
    }
    final renamed = s.copyWith(
      name: name.length > maxNameLength
          ? name.substring(0, maxNameLength).trim()
          : name,
    );
    _cache = [for (final e in _cache) e.id == id ? renamed : e];
    await _persist();
    return renamed;
  }

  /// حذف صوت مستورد: الملف والبيانات معًا. اختيار صلاة يشير إليه
  /// يرجع للمدمج عند الجدولة حتى يختار المستخدم غيره.
  static Future<void> delete(String id) async {
    await load(force: true);
    final s = cachedById(id);
    _cache = _cache.where((e) => e.id != id).toList();
    await _persist();
    final dir = await _dir();
    final exts = <String>{if (s != null) s.ext, ...allowedExtensions};
    for (final ext in exts) {
      final f = File('${dir.path}/$id.$ext');
      if (await f.exists()) await f.delete();
    }
    final part = File('${dir.path}/$id.part');
    if (await part.exists()) await part.delete();
  }

  /// الحجم الفعلي لكل الأصوات المستوردة على الجهاز (بايت).
  static Future<int> totalBytes() async {
    var total = 0;
    for (final s in await load()) {
      final f = await _fileIfExists(s);
      if (f != null) total += await f.length();
    }
    return total;
  }
}
