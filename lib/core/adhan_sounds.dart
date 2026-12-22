import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import 'locale_controller.dart';
import 'muezzin_catalog.dart';
import 'corrupt_json_quarantine.dart';
import 'error_log.dart';

/// أصوات الأذان المتاحة أوفلاين: مؤذنون افتراضيون لكل فرض،
/// وتنبيه النظام، و14 تسجيل مؤذن
/// مدمجًا في res/raw رفعها أحمد بنفسه (12 لأي صلاة و2 للفجر
/// فقط، انظر MuezzinCatalog.bundled)، وأصوات يستوردها المستخدم.
///
/// أي اختيار محفوظ من إصدار سابق لا يطابق الافتراضي ولا صوتًا
/// مستوردًا (`user_*`) يُهاجَر للافتراضي عند أول جدولة/فتح لمركز
/// الإشعارات مع إشعار مرة واحدة ([migrateRemovedSelections])،
/// وملفات التسجيلات الأقدم المنزَّلة على الجهاز تُحذف
/// ([deleteLegacyFiles]). الصوت المستورد لا يُمسّ أبدًا: لا اختيار
/// ولا ملف ولا بيانات وصفية.
class AdhanSounds {
  /// اختيار «تنبيه النظام الافتراضي» — نغمة إشعار النظام القياسية.
  /// يبقى خيارًا صريحًا في المنتقي، لكنه لم يعد افتراضي أي فرض.
  static const String defaultId = 'default';

  /// المؤذن الافتراضي لكل فرض لمن لم يختر أبدًا (لا مفتاح محفوظ
  /// `prayer_muezzin_<فرض>`)، بقرار أحمد (2026-12-20): الفجر
  /// إسلام صبحي — فجر، الظهر مشاري العفاسي، العصر مشاري
  /// العفاسي، المغرب ناصر القطامي، العشاء مشاري العفاسي، بدل
  /// «تنبيه النظام الافتراضي». اختيار المستخدم القائم محترم
  /// دائمًا ما دام جائزًا لفرضه: الافتراضي يُقرأ فقط عند غياب
  /// المفتاح ولا يُكتب فوقه أبدًا، فمن اختار تنبيه النظام
  /// صراحة (`default` محفوظة) يبقى عليه، ومن لم يختر قط
  /// (جديد أو قديم) يأخذ مؤذن فرضه هذا. الاختيار المحفوظ
  /// الوحيد الذي يُهاجَر هو ما صار غير جائز لفرضه بعد فصل
  /// مؤذني الفجر عن العامين (انظر [migrateRemovedSelections]).
  static const Map<String, String> defaultMuezzinByPrayer = {
    'fajr': 'catalog_fajr_islam_sobhi',
    'dhuhr': 'catalog_afasy',
    'asr': 'catalog_afasy',
    'maghrib': 'catalog_nasser_qatami',
    'isha': 'catalog_afasy',
  };

  /// افتراضي فرض بعينه؛ مفتاح مجهول يرجع لتنبيه النظام.
  static String defaultMuezzinFor(String prayerKey) =>
      defaultMuezzinByPrayer[prayerKey] ?? defaultId;

  /// معرّفات التسجيلات المدمجة (معرّفات كتالوج المؤذنين نفسها،
  /// فاختيار محفوظ قديم لمؤذن صار مدمجًا يشتغل فورًا).
  static List<String> get bundledIds =>
      MuezzinCatalog.bundled.map((e) => e.id).toList();

  static bool isBundledId(String id) =>
      MuezzinCatalog.byId(id)?.isBundled ?? false;

  /// مفاتيح اختيار المؤذن لكل صلاة في SharedPreferences.
  static const List<String> prayerKeys = [
    'fajr',
    'dhuhr',
    'asr',
    'maghrib',
    'isha',
  ];

  /// معرّفات تسجيلات قديمة منزَّلة على الجهاز في إصدارات سابقة.
  /// تبقى هنا لحذف ملفاتها فقط، لا للتشغيل أبدًا.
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
  static const String migrationNoticeKey = 'adhan_removed_migration_notice_v2';

  /// للاختبارات فقط: مجلد بديل بدل مجلد دعم التطبيق.
  static Directory? testDirOverride;

  /// الاسم بلغة الواجهة الحالية؛ [l10n] صريح من الشاشات، وبدونه
  /// لغة التطبيق المحفوظة (خدمة الإشعارات بلا BuildContext).
  /// الصوت المستورد باسمه الذي اختاره المستخدم (من ذاكرة
  /// UserAdhanSounds بعد load)؛ قبل التحميل يرجع المعرّف كما هو.
  static String nameOf(String id, [AppLocalizations? l10n]) {
    final catalog = MuezzinCatalog.byId(id);
    if (catalog != null) {
      final loc =
          (l10n ??
                  lookupAppLocalizations(
                    LocaleController.instance.locale.value,
                  ))
              .localeName;
      return catalog.nameFor(loc.startsWith('ar'));
    }
    final user = UserAdhanSounds.cachedById(id);
    if (user != null) return user.name;
    if (id == defaultId) {
      return (l10n ??
              lookupAppLocalizations(LocaleController.instance.locale.value))
          .notifMuezzinDefaultName;
    }
    return id;
  }

  static Future<Directory> _dir() async {
    final override = testDirOverride;
    if (override != null) return override;
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}/adhan');
  }

  /// هل الصوت متاح للتشغيل على هذا الجهاز الآن؟ الافتراضي دايمًا،
  /// والمستورد فقط لو بياناته وملفه موجودان فعلًا؛ أي معرّف آخر
  /// (اختيار قديم مزال أو مجهول) غير متاح ويرجع للافتراضي.
  static Future<bool> isAvailable(String id) async {
    if (id == defaultId || isBundledId(id)) return true;
    if (MuezzinCatalog.isCatalogId(id)) {
      // تسجيل مدمج في res/raw متاح دائمًا أوفلاين.
      if (isBundledId(id)) return true;
      // مدخل كتالوج بلا ملف مربوط مستورد = غير متاح؛ لا تشغيل وهمي.
      final linked = await UserAdhanSounds.linkedToCatalog(id);
      return linked != null &&
          await UserAdhanSounds.pathIfExists(linked.id) != null;
    }
    if (UserAdhanSounds.isUserId(id)) {
      await UserAdhanSounds.load();
      return UserAdhanSounds.cachedById(id) != null &&
          await UserAdhanSounds.pathIfExists(id) != null;
    }
    return false;
  }

  /// كل الأصوات المتاحة على الجهاز: الافتراضي + المستوردة
  /// الموجودة ملفاتها فعلًا.
  static Future<Set<String>> available() async {
    final out = <String>{defaultId, ...bundledIds};
    for (final u in await UserAdhanSounds.load()) {
      if (await UserAdhanSounds.pathIfExists(u.id) != null) {
        out.add(u.id);
        if (u.catalogId != null) out.add(u.catalogId!);
      }
    }
    return out;
  }

  /// المعرّف اللي هيتشغّل فعلاً: المطلوب لو متاح، وإلا الافتراضي.
  /// لا يرمي أبدًا على معرّف قديم أو مجهول.
  static Future<String> resolvedId(String id) async {
    if (MuezzinCatalog.isCatalogId(id)) {
      if (isBundledId(id)) return id;
      final linked = await UserAdhanSounds.linkedToCatalog(id);
      if (linked != null &&
          await UserAdhanSounds.pathIfExists(linked.id) != null) {
        return linked.id;
      }
      return defaultId;
    }
    if (await isAvailable(id)) return id;
    return defaultId;
  }

  /// هجرة اختيارات المؤذن القديمة وغير الجائزة لفرضها: أي صلاة
  /// اختيارها المحفوظ مؤذن عام للفجر أو مؤذن فجر لغير الفجر
  /// (بعد فصل المجموعتين بقرار أحمد) يتحوّل لافتراضي فرضها،
  /// وأي اختيار ليس الافتراضي ولا مدمجًا حاليًا ولا صوتًا
  /// مستوردًا يتحوّل لملفه
  /// المستورد المربوط إن وُجد، وإلا للمؤذن الافتراضي لفرضها
  /// ([defaultMuezzinFor])،
  /// ويُضبط علم إشعار مرة واحدة يشرح السبب. اختيار «تنبيه النظام»
  /// والأصوات المستوردة من المستخدم لا تُمسّ أبدًا — حتى لو غاب
  /// ملف المستورد مؤقتًا، فالتشغيل وحده يرجع للافتراضي
  /// ([resolvedId]) بلا مسح للاختيار. يرجع عدد الصلوات المهاجَرة؛
  /// آمن للتكرار (ثاني مرة صفر بلا إشعار جديد).
  static Future<int> migrateRemovedSelections() async {
    final prefs = await SharedPreferences.getInstance();
    var migrated = 0;
    for (final key in prayerKeys) {
      final selected = prefs.getString('prayer_muezzin_$key');
      if (selected == null || selected == defaultId) continue;
      if (UserAdhanSounds.isUserId(selected)) continue;
      if (MuezzinCatalog.byId(selected) != null) {
        // مدخل قائم لكنه من مجموعة الفرض الآخر (عام محفوظ
        // للفجر من منتقي قديم كان يعرض الكل، أو مؤذن فجر
        // لغير الفجر): يُهاجَر لافتراضي الفرض مع إشعار مرة
        // واحدة، فلا يبقى اختيار لا يظهر في منتقي صلاته ولا
        // يُجدوَل مخالفًا لقرار الفصل. الجائز يبقى كما هو.
        if (MuezzinCatalog.allowedFor(selected, key)) continue;
        await prefs.setString('prayer_muezzin_$key', defaultMuezzinFor(key));
        migrated++;
        continue;
      }
      // اختيار لمدخل كتالوج محذوف (غير مدمج) أو تسجيل قديم مزال:
      // إن كان مربوطًا بملف استورده المستخدم وموجود فعلًا، ينتقل
      // الاختيار لملفه نفسه فيبقى صوته؛ وإلا المؤذن الافتراضي
      // لفرضها مع إشعار مرة واحدة. الملف المستورد لا يُحذف.
      String replacement = defaultMuezzinFor(key);
      if (MuezzinCatalog.isCatalogId(selected)) {
        final linked = await UserAdhanSounds.linkedToCatalog(selected);
        if (linked != null &&
            await UserAdhanSounds.pathIfExists(linked.id) != null) {
          replacement = linked.id;
        }
      }
      await prefs.setString('prayer_muezzin_$key', replacement);
      migrated++;
    }
    if (migrated > 0) {
      await prefs.setBool(migrationNoticeKey, true);
    }
    return migrated;
  }

  /// حذف ملفات التسجيلات القديمة المنزَّلة سابقًا على هذا الجهاز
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
    } catch (e) {
      ErrorLog.instance.record(
        'adhan: orphan sound file delete failed',
        StackTrace.current,
        kind: 'adhan',
        where: 'adhan:migrate-delete',
        errorType: '${e.runtimeType}',
      );
      // فشل الحذف لا يكسر الهجرة ولا الجدولة؛ الملفات اليتيمة لا
      // تُعرض ولا تُشغَّل لأن معرّفاتها خارج الاختيارات أصلًا.
    }
  }

  /// حجم أصوات الأذان على الجهاز (بايت): المستوردة من المستخدم فقط.
  static Future<int> importedBytes() => UserAdhanSounds.totalBytes();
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
/// `user_...` وامتداده الحقيقي، فيجده النظام الأصلي ويشغّله
/// للأذان والمعاينة بنفس المسار. البيانات الوصفية
/// (الاسم والحجم) في SharedPreferences تحت [UserAdhanSounds.prefsKey].
class UserAdhanSound {
  final String id;
  final String name;
  final String ext;
  final int bytes;
  final int addedMs;

  /// مدخل كتالوج مؤذنين مربوط بهذا الملف المستورد، إن وُجد.
  final String? catalogId;

  const UserAdhanSound({
    required this.id,
    required this.name,
    required this.ext,
    required this.bytes,
    required this.addedMs,
    this.catalogId,
  });

  UserAdhanSound copyWith({String? name, int? bytes}) => UserAdhanSound(
    id: id,
    name: name ?? this.name,
    ext: ext,
    bytes: bytes ?? this.bytes,
    addedMs: addedMs,
    catalogId: catalogId,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'ext': ext,
    'bytes': bytes,
    'addedMs': addedMs,
    if (catalogId != null) 'catalogId': catalogId!,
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
      // يُحفظ كما هو حتى لو كان مدخلًا محذوفًا من الكتالوج:
      // الهجرة تحتاجه لتصل الاختيار المعلّق بملفه المستورد.
      catalogId: () {
        final c = '${raw['catalogId'] ?? ''}'.trim();
        return c.isEmpty ? null : c;
      }(),
    );
  }
}

/// أصوات الأذان التي يستوردها المستخدم بنفسه.
///
/// قرار النسخة الاحتياطية (موثّق ومختبَر): ملفات الصوت المستوردة
/// وبياناتها الوصفية **لا تدخل النسخة الاحتياطية أبدًا** — المفتاح
/// مستبعد في backup_prefs.dart، والملفات نفسها خارج ما تصدّره
/// النسخة أصلًا. اختيار صوت مستورد لصلاة قد يبقى في النسخة كمعرّف
/// فقط؛ على جهاز بلا الملف يرجع الأذان لتنبيه النظام الافتراضي
/// (AdhanSounds.resolvedId)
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

  /// الملف المستورد المربوط بمدخل كتالوج، إن وُجد.
  static Future<UserAdhanSound?> linkedToCatalog(String catalogId) async {
    await load();
    for (final s in _cache) {
      if (s.catalogId == catalogId) return s;
    }
    return null;
  }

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
      } catch (e) {
        CorruptJsonQuarantine.preserve(
          where: 'adhan:parse-user-sounds',
          raw: raw,
        );
        ErrorLog.instance.record(
          'adhan: user sounds JSON unreadable',
          StackTrace.current,
          kind: 'adhan',
          where: 'adhan:parse-user-sounds',
          errorType: '${e.runtimeType}',
        );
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
    String? catalogId,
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
      // يُحفظ كما هو لتوافق الهجرة مع مداخل محذوفة من الكتالوج.
      catalogId: (catalogId ?? '').trim().isEmpty ? null : catalogId!.trim(),
    );
    _cache = [..._cache, sound];
    try {
      await _persist();
    } catch (e) {
      ErrorLog.instance.record(
        'adhan sounds: import rollback',
        StackTrace.current,
        kind: 'data',
        where: 'adhan:import-rollback',
        errorType: '${e.runtimeType}',
      );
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
  /// يرجع لتنبيه النظام الافتراضي عند الجدولة حتى يختار غيره.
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
