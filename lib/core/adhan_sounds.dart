import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import 'locale_controller.dart';

/// صوت أذان مدمج مرخّص: المعرّف = اسم الملف في
/// `assets/audio/adhan/<id>.mp3` (يُنسخ عند البناء إلى `res/raw`)،
/// ومعه الحجم والبصمة وبيانات النسب التي تُغذّي شاشة التراخيص و
/// NOTICE.md من مصدر واحد حتى لا يفترق الكود عن التوثيق.
class AdhanSound {
  final String id;
  final int bytes;
  final String sha256;

  /// أذان فجر فقط (فيه «الصلاة خير من النوم»): لا يُعرض ولا يُشغَّل
  /// لغير الفجر.
  final bool fajrOnly;

  /// صاحب التسجيل/المؤلف كما في صفحة المصدر.
  final String author;

  /// اسم الرخصة كما تحقّق منها في صفحة المصدر بتاريخ الحصول.
  final String license;
  final String licenseUrl;

  /// صفحة مصدر الملف (ويكيميديا كومنز أو Freesound).
  final String sourceUrl;

  /// هل استُخرج الصوت من ملف فيديو (مالمو) فوق التحويل المعتاد؟
  /// نص التعديلات نفسه موطّن في ARB ويُعرض في النسب (شرط بيانها
  /// في CC BY، وتُذكر في CC0 صدقًا أيضًا).
  final bool extractedFromVideo;

  const AdhanSound(
    this.id,
    this.bytes,
    this.sha256, {
    this.fajrOnly = false,
    required this.author,
    required this.license,
    required this.licenseUrl,
    required this.sourceUrl,
    this.extractedFromVideo = false,
  });

  /// اسم الصوت/المؤذن بلغة الواجهة (مفاتيح adhanSound*Name في ARB).
  String nameFor(AppLocalizations l10n) => switch (id) {
        'aaqib_azeez' => l10n.adhanSoundAaqibAzeezName,
        'beautiful_adhan' => l10n.adhanSoundBeautifulName,
        'prophet_mosque' => l10n.adhanSoundProphetMosqueName,
        'malmo_fajr' => l10n.adhanSoundMalmoFajrName,
        'makkah_haram' => l10n.adhanSoundMakkahHaramName,
        'galata_istanbul' => l10n.adhanSoundGalataName,
        'ternate_indonesia' => l10n.adhanSoundTernateName,
        _ => id,
      };

  /// وصف قصير بلغة الواجهة (مفاتيح adhanSound*Note في ARB).
  String noteFor(AppLocalizations l10n) => switch (id) {
        'aaqib_azeez' => l10n.adhanSoundAaqibAzeezNote,
        'beautiful_adhan' => l10n.adhanSoundBeautifulNote,
        'prophet_mosque' => l10n.adhanSoundProphetMosqueNote,
        'malmo_fajr' => l10n.adhanSoundMalmoFajrNote,
        'makkah_haram' => l10n.adhanSoundMakkahHaramNote,
        'galata_istanbul' => l10n.adhanSoundGalataNote,
        'ternate_indonesia' => l10n.adhanSoundTernateNote,
        _ => '',
      };

  /// نص النسب الكامل لشاشة التراخيص، مولّد من بيانات الكتالوج نفسها.
  String attributionText(AppLocalizations l10n) =>
      '${l10n.licensesAdhanAuthorLabel}: $author\n'
      '${l10n.licensesAdhanLicenseLabel}: $license\n$licenseUrl\n'
      '${l10n.licensesAdhanSourceLabel}: $sourceUrl\n'
      '${l10n.licensesAdhanChangesLabel}: '
      '${extractedFromVideo ? l10n.licensesAdhanChangesExtracted : l10n.licensesAdhanChangesConverted}';
}

/// أصوات الأذان المدمجة: سبعة تسجيلات مرخّصة موثقة (CC0 وCC BY 3.0
/// وCC BY 4.0 من ويكيميديا كومنز وFreesound، حُصل عليها وتُحقّق من
/// رخصتها في 2026-12-14 —
/// التفاصيل والبصمات الأصلية في NOTICE.md)، كلها داخل التطبيق وتعمل
/// بلا شبكة وبلا تنزيل، ولا يمكن حذف أيٍّ منها.
///
/// التسجيلات العشرة السابقة (من مواقع إسلامية مثل IslamWeb، رخصة
/// إعادة توزيعها غير موثقة) أُزيلت من الحزمة ومن مجلد التنزيل بقرار
/// أحمد في 2026-12-14؛ اختيار قديم محفوظ يُهاجَر للافتراضي المرخّص
/// مع إشعار مرة واحدة ([migrateLegacySelections])، وملفاتها المنزَّلة
/// على الجهاز تُحذف، ولا يُمسّ صوت استورده المستخدم أبدًا.
class AdhanSounds {
  /// الصوت الافتراضي — عاقب عزيز (CC0)، أذان عام مكتمل الألفاظ.
  static const String bundledId = 'aaqib_azeez';

  /// مفاتيح اختيار المؤذن لكل صلاة في SharedPreferences.
  static const List<String> prayerKeys = [
    'fajr',
    'dhuhr',
    'asr',
    'maghrib',
    'isha',
  ];

  /// معرّفات التسجيلات العشرة المزالة (IslamWeb وغيرها، بلا رخصة
  /// إعادة توزيع موثقة). تبقى هنا للهجرة فقط، لا للتشغيل أبدًا.
  static const Set<String> legacyIds = {
    'haram',
    'nour_maghribi',
    'abdul_basit',
    'mustafa_ismail',
    'fajr_kuwait',
    'mishary_afasy',
    'nasser_qatami',
    'fajr_egypt',
    'hamad_daghreeri',
    'hamza_majali',
  };

  /// علم إشعار الهجرة: يُضبط عند هجرة اختيار قديم ويُمسح بعد عرض
  /// الإشعار مرة واحدة في مركز الإشعارات.
  static const String migrationNoticeKey = 'adhan_licensed_migration_notice_v1';

  /// للاختبارات فقط: مجلد بديل بدل مجلد دعم التطبيق.
  static Directory? testDirOverride;

  static const String _cc0Url =
      'https://creativecommons.org/publicdomain/zero/1.0/';
  static const String _ccBy3Url =
      'https://creativecommons.org/licenses/by/3.0/';
  static const String _ccBy4Url =
      'https://creativecommons.org/licenses/by/4.0/';

  static const List<AdhanSound> all = [
    AdhanSound(
      'aaqib_azeez',
      1017449,
      'f50414b72d7a099031a87cc02470c591dd9cffb318f9a70d5c3276b99f8b755d',
      author: 'Aaqib Azeez (uploaded by Atcovi)',
      license: 'CC0 1.0 Universal Public Domain Dedication',
      licenseUrl: _cc0Url,
      sourceUrl:
          'https://commons.wikimedia.org/wiki/File:The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3',
    ),
    AdhanSound(
      'beautiful_adhan',
      1843071,
      '7225ca9e238a028bc73c513955d5d76c0417be42daf50ef113768c34b222d81d',
      author: 'Adam-synagda',
      license: 'CC0 1.0 Universal Public Domain Dedication',
      licenseUrl: _cc0Url,
      sourceUrl: 'https://commons.wikimedia.org/wiki/File:Beautiful_adhan.ogg',
    ),
    AdhanSound(
      'prophet_mosque',
      2230890,
      '01c5f0c8157a9fcccdce72ac65b31c6b9a1869580a0ace9384144260563c0a1c',
      author: 'ejaz215',
      license: 'Creative Commons Attribution 3.0 (CC BY 3.0)',
      licenseUrl: _ccBy3Url,
      sourceUrl:
          'https://commons.wikimedia.org/wiki/File:33937_ejaz215_call-to-prayer-from-the-prophet-s-mo.ogg',
    ),
    AdhanSound(
      'malmo_fajr',
      2971652,
      '45b6fa7061c5e8b961ff3eeaa57dc70fa35ff540c28fa5059fbcd8772a9e2ff9',
      fajrOnly: true,
      author: 'Islamic Center Malmö (muezzin: Besim Azemi)',
      license: 'Creative Commons Attribution 3.0 (CC BY 3.0)',
      licenseUrl: _ccBy3Url,
      sourceUrl:
          'https://commons.wikimedia.org/wiki/File:Eid_al-Fitr_Fajr_azan_at_Malm%C3%B6_Mosque_-_19_August_2012.webm',
      extractedFromVideo: true,
    ),
    AdhanSound(
      'makkah_haram',
      2365798,
      '8340d99084e556dd5c7f349e9f48fe7ecc7718a3c0675b036370812b3b5b6f8a',
      author: 'Seyfula Islam',
      license: 'Creative Commons Attribution 3.0 (CC BY 3.0)',
      licenseUrl: _ccBy3Url,
      sourceUrl:
          'https://commons.wikimedia.org/wiki/File:Adhan,_Great_Mosque_of_Mecca_-_Jan_21,_2013.webm',
      extractedFromVideo: true,
    ),
    AdhanSound(
      'galata_istanbul',
      3078627,
      '76b02c8767048b245587b561860ad7649320aafb0eb959e2a92c6df404951911',
      // تسجيل ليلي رمضاني (~3 فجرًا): للفجر فقط احتياطًا حتى
      // يُسمع كاملًا على جهاز ويُحسم وجود «الصلاة خير من النوم».
      fajrOnly: true,
      author: 'RTB45 (Freesound)',
      license: 'Creative Commons Attribution 4.0 (CC BY 4.0)',
      licenseUrl: _ccBy4Url,
      sourceUrl: 'https://freesound.org/people/RTB45/sounds/705292/',
    ),
    AdhanSound(
      'ternate_indonesia',
      4136900,
      '803fd2709e9479800efd0fe6c520e6831c572d0c75febdd9607bd7fb8c2f9091',
      author: 'RTB45 (Freesound)',
      license: 'Creative Commons Attribution 4.0 (CC BY 4.0)',
      licenseUrl: _ccBy4Url,
      sourceUrl: 'https://freesound.org/people/RTB45/sounds/255761/',
    ),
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

  /// كل أصوات الكتالوج مدمجة في التطبيق (res/raw): متاحة دايماً
  /// ومينفعش تتحذف، ولا تنزيل لها من الشبكة أصلًا.
  static bool isBundled(String id) => byId(id) != null;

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
    return null;
  }

  /// هل الصوت متاح للتشغيل على هذا الجهاز الآن؟ المدمج دايماً،
  /// والمستورد فقط لو بياناته وملفه موجودان فعلًا؛ أي معرّف آخر
  /// (قديم مزال أو مجهول) غير متاح ويرجع للافتراضي.
  static Future<bool> isDownloaded(String id) async {
    if (isBundled(id)) return true;
    if (UserAdhanSounds.isUserId(id)) {
      await UserAdhanSounds.load();
      return UserAdhanSounds.cachedById(id) != null &&
          await UserAdhanSounds.pathIfExists(id) != null;
    }
    return false;
  }

  /// كل الأصوات المتاحة على الجهاز: المدمجة السبعة + المستوردة
  /// الموجودة ملفاتها فعلًا.
  static Future<Set<String>> downloaded() async {
    final out = <String>{for (final s in all) s.id};
    for (final u in await UserAdhanSounds.load()) {
      if (await UserAdhanSounds.pathIfExists(u.id) != null) out.add(u.id);
    }
    return out;
  }

  /// المعرّف اللي هيتشغّل فعلاً: المطلوب لو متاح، وإلا الافتراضي.
  static Future<String> resolvedId(String id) async {
    if (await isDownloaded(id)) return id;
    return bundledId;
  }

  /// مثل [resolvedId] مع حارس الفجر: صوت فجر فقط لا يُشغَّل لغير
  /// الفجر (اختيار وصل من نسخة احتياطية قديمة مثلًا) فيرجع
  /// للافتراضي العام بدل تشغيل «الصلاة خير من النوم» ظهرًا.
  static Future<String> resolvedForPrayer(String id, String prayerKey) async {
    final s = byId(id);
    if (s != null && s.fajrOnly && prayerKey != 'fajr') return bundledId;
    return resolvedId(id);
  }

  /// هجرة اختيارات المؤذن القديمة: أي صلاة اختيارها المحفوظ من
  /// التسجيلات العشرة المزالة يتحوّل للافتراضي المرخّص، وملفاتها
  /// المنزَّلة على الجهاز تُحذف، ويُضبط علم إشعار مرة واحدة يشرح
  /// السبب (حقوق). اختيار «تنبيه النظام» والأصوات المرخّصة
  /// والمستوردة من المستخدم لا تُمسّ أبدًا. يرجع عدد الصلوات
  /// المهاجَرة؛ آمن للتكرار (ثاني مرة صفر بلا إشعار جديد).
  static Future<int> migrateLegacySelections() async {
    final prefs = await SharedPreferences.getInstance();
    var migrated = 0;
    for (final key in prayerKeys) {
      final selected = prefs.getString('prayer_muezzin_$key');
      if (selected != null && legacyIds.contains(selected)) {
        await prefs.setString('prayer_muezzin_$key', bundledId);
        migrated++;
      }
    }
    if (migrated > 0) {
      await prefs.setBool(migrationNoticeKey, true);
    }
    return migrated;
  }

  /// حذف ملفات التسجيلات المزالة المنزَّلة سابقًا على هذا الجهاز
  /// (حقوق ومساحة)، حتى لو لم يكن أيٌّ منها مختارًا الآن. ملفات
  /// المستخدم المستوردة (user_*) لا تُمسّ. منفصلة عن هجرة
  /// الاختيار حتى لا يعلّق IO القرص تحميل الواجهة؛ تُستدعى معها
  /// عند الجدولة، وبعدها بلا انتظار في مركز الإشعارات.
  static Future<void> deleteLegacyFiles() async {
    try {
      final dir = await _dir();
      if (await dir.exists()) {
        for (final id in legacyIds) {
          for (final ext in ['mp3', 'part']) {
            final f = File('${dir.path}/$id.$ext');
            if (await f.exists()) await f.delete();
          }
        }
      }
    } catch (_) {
      // فشل الحذف لا يكسر الهجرة ولا الجدولة؛ الملفات اليتيمة لا
      // تُعرض ولا تُشغَّل لأن معرّفاتها خارج الكتالوج أصلًا.
    }
  }

  /// حجم أصوات الأذان على الجهاز (بايت): المستوردة من المستخدم
  /// فقط، فالمدمجة داخل التطبيق ولا تُحسب من مساحة الجهاز.
  static Future<int> downloadedBytes() => UserAdhanSounds.totalBytes();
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
