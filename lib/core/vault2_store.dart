import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backup_crypto.dart';
import 'image_guard.dart';
import 'vault2_credential.dart';

export 'vault2_credential.dart';
import 'vault2_crypto.dart';
import 'vault2_envelope.dart';
import 'vault2_keystore.dart';
import 'vault2_models.dart';
import 'error_log.dart';

/// خطأ مفهوم للمستخدم من داخل الجيب.
class Vault2Exception implements Exception {
  final String message;
  const Vault2Exception(this.message);

  @override
  String toString() => message;
}

/// نتيجة إنشاء/تغيير رقم الجيب، مكتوبة النوع حتى تعرض الواجهة
/// سببًا واضحًا لكل حالة بدل رسالة واحدة غامضة.
enum Vault2SetupResult {
  success,
  invalidPin,
  weakPin,
  alreadyExists,
  orphanIndex,
  cryptoVerifyFailed,
  indexSaveFailed,
  locked,

  /// Keystore/الاشتقاق لم يردّ في المهلة: لم يُحفظ ظرف أضعف
  /// ولم يُبنَ فوق قائم، والمحاولة من جديد هي المخرج.
  timeout,

  /// Keystore فشل/مفتاحه مُبطَل: لم يُحفظ ظرف أضعف.
  keystoreUnavailable,
}

/// نتيجة فتح مكتوبة النوع: «رقم غلط» حالة واحدة فقط من حالات
/// الفشل، وباقي الحالات لا تُحسب محاولة خاطئة ولا تُقفل بعدّاد.
enum Vault2UnlockResult {
  success,
  wrongPin,
  timeout,
  keystoreUnavailable,
  corruptEnvelope,
  indexUnreadable,
  noVault,
}

/// «جيب الثعلب السري»: حسابات وملاحظات وملفات وكبسولات مشفّرة،
/// برقم سري من 6 أرقام أو بصمة.
///
/// إعادة بناء من الصفر بأمر أحمد (2026-12-17): الخزنة القديمة حُذفت
/// نهائيًا وبلا ترحيل، فبقايا مفاتيحها على الجهاز تُطهَّر عند أول فتح
/// للجيب ([purgeOldVaultRemnants]) ولا تُقرأ أبدًا. مفاتيح التخزين
/// vault2_* كما هي حتى لا يضيع محتوى vault2 الحالي على الجهاز،
/// ومجلداته السابقة تُتجاهل عند القراءة (الأدراج أربعة فقط).
class Vault2Store extends ChangeNotifier {
  Vault2Store._();
  static final Vault2Store instance = Vault2Store._();

  // --- مفاتيح التخزين ---
  static const String kPinHash = 'vault2_pin_hash';
  static const String kPinSalt = 'vault2_pin_salt';
  static const String kKekSalt = 'vault2_kek_salt';
  static const String kWrapped = 'vault2_dek_wrapped';

  /// الملح والمفتاح المغلّف في قيمة واحدة ذرية: كتابتهما منفصلين
  /// نافذة فقد عند الانقطاع بينهما. الحزمة أولًا، والمفاتيح المنفصلة
  /// بعدها للتوافق مع الرجوع لإصدار أقدم.
  static const String kKekBundle = 'vault2_kek_bundle_v1';
  static const String kIndex = 'vault2_index_v1';
  static const String kFails = 'vault2_fail_count';
  static const String kLockUntil = 'vault2_lock_until_ms';
  static const String kBio = 'vault2_biometric';

  /// طريقة القفل المختارة (تلميح واجهة فقط، ليست سرًّا):
  /// غيابها = خزنة قائمة برقم ٦ تفتح كما هي بلا مسح.
  static const String kCredMethod = 'vault2_credential_method_v1';
  static const String kSecureDek = 'vault2_dek_secure';

  /// ظرف v3 المقاوم لتخمين PIN دون اتصال (pepper داخل Keystore).
  /// بعد هجرة ناجحة تُحذف حزمة v1 نهائيًا: بقاؤها يبقي باب
  /// التخمين مفتوحًا ويلغي الحماية. الرجوع لإصدار أقدم بعد
  /// الهجرة لا يفتح الجيب (البيانات سليمة، والترقية تعيد الفتح).
  static const String kKekBundleV3 = 'vault2_kek_bundle_v3';

  /// ظرف v3 مرحلي أثناء الكتابة/التحقق قبل الترقية للرئيسي:
  /// انقطاع في المنتصف يبقي الرئيسي القديم صالحًا.
  static const String kKekBundleV3Pending = 'vault2_kek_bundle_v3_pending';

  /// DEK ملفوف بمفتاح بصمة Keystore (نص مشفر فقط في prefs).
  /// يحل محل DEK الصريح السابق في التخزين الآمن.
  static const String kBioWrapped = 'vault2_dek_bio_wrapped_v1';

  /// مواعيد إشعارات الكبسولات المجدولة (معرّفات ومواعيد فقط، بلا أي
  /// عنوان أو محتوى). البادئة vault2_ تُبقيها خارج النسخة الاحتياطية.
  static const String kCapsuleNotif = 'vault2_capsule_notif_v1';

  /// نسخة خام من فهرس لم يُفك بمفتاح صحيح: تُحفظ قبل أي كتابة
  /// جديدة فلا يضيع المحتوى أبدًا في مسار الاسترداد.
  static const String kIndexArchive = 'vault2_index_unreadable_archive_v1';

  /// علامات ترحيل القديمة السابقة: لم يعد لها كود، وتُمسح مع المسح
  /// الكامل حتى لا يبقى أثر.
  static const List<String> _deadMigrationKeys = [
    'vault2_legacy_migrated',
    'vault2_legacy_notes_migrated',
    'vault2_legacy_caps_migrated',
  ];

  /// كل مفاتيح الخزنة القديمة المحذوفة (prefs) — تطهير بلا قراءة.
  static const List<String> _oldVaultPrefKeys = [
    'thalab_vault_notes_json',
    'thalab_time_capsules_json',
    'vault_dek_salt_v1',
    'vault_dek_wrapped_v1',
    'vault_kek_bundle_v1',
    'vault_pin_hash_v2',
    'vault_pin_salt_v2',
    'vault_pin_code',
    'vault_biometric_enabled',
    'vault_fail_count',
    'vault_lock_until_ms',
    'vault_notes_count',
    'vault_capsules_count',
  ];

  /// مفاتيح القديمة في التخزين الآمن (مفتاح البصمة وأعلام القفل).
  static const List<String> _oldVaultSecureKeys = [
    'thalab_vault_dek_v1',
    'vault_fail_count',
    'vault_lock_until_ms',
  ];

  static const int maxFails = 5;
  static const int maxFileBytes = 40 * 1024 * 1024; // 40 ميجا

  /// سقف التصدير المشفر المستقل: الحمولة كلها (بما فيها بايتات
  /// الملفات base64) داخل ظرف واحد، فالملفات الضخمة تُرفض صراحة
  /// بدل فشل غامض عند الاستيراد.
  static const int maxExportBinaryBytes = 20 * 1024 * 1024;
  static const int _thumbCacheMax = 64;

  Uint8List? _key;
  List<Vault2Item> items = [];

  /// آخر سبب فتح آمن للتشخيص (رمز فقط، بلا أي سرّ أو محتوى).
  String lastUnlockDiagnostic = 'none';

  /// فهرس لم يُفك رغم صحة المفتاح: الدخول للاسترداد فقط،
  /// وحفظ الفهرس محجوب حتى يُؤرشف الخام صراحة.
  bool _indexUnreadable = false;
  bool get indexUnreadable => _indexUnreadable;
  final Map<String, Uint8List> _thumbs = {};

  bool get unlocked => _key != null;

  /// مهلة عمليات التخزين الآمن الانتقالية (حذف DEK صريح قديم):
  /// تعليقها كان يمنع الدخول بعد رقم صحيح، فهي أفضل جهد بمهلة
  /// وتُعاد في الفتح الناجح التالي إن لم تتم.
  static const Duration _secureTimeout = Duration(seconds: 10);

  /// تسلسل عمليات الإنشاء/الفتح/تغيير الرقم/المسح: فتح بالبصمة
  /// التلقائي وفتح بالرقم معًا كانا يتنافسان على Keystore
  /// والتفضيلات و_key (اشتقاقان متوازيان يبطئان بعضهما، وكتابتا
  /// ظرف تتقاطعان). الثاني ينتظر الأول بدل أن يفشل كرقم غلط،
  /// وكل عملية محدودة بمهلاتها فلا انتظار بلا نهاية.
  Future<void> _opTail = Future<void>.value();

  /// جيل القفل/المسح: فتح بصمة كان منتظرًا الموجّه أثناء قفل
  /// أو مسح لا يُكمل بعدهما فيبعث مفتاح جيب ممسوح/مقفل.
  int _generation = 0;

  /// هجرة v1→v3 الجارية بعد فتح ناجح: الفتح ينتظرها بميزانية
  /// قصيرة فقط ثم يدخل، وهي تكمل في الخلفية. كانت داخل الفتح
  /// بلا سقف مجموع: لفّ عالق + اشتقاق 310k + فك تحقق = عشرات
  /// الثواني من «جارٍ التحقق» رغم صحة الرقم، وكل فتح يعيدها.
  Future<void>? _maintenance;

  /// طلب هجرة وصل أثناء هجرة جارية (فتح ثانٍ بعد فشل تحقق
  /// الأولى مثلًا): يُحفظ ليُعاد بعد انتهائها بدل إهماله،
  /// فلا يبقى الجيب على v1 حتى فتح لاحق غير مضمون.
  ({SharedPreferences prefs, String pin, Uint8List dek, int epoch})?
  _pendingMigration;

  /// تنظيف ما بعد فتح جارٍ: فتح متكرر لا يعيد انتظاره ولا
  /// يكدّس نسخة ثانية خلفه.
  Future<void>? _cleanupInFlight;

  /// جيل إلغاء الهجرة: إنشاء/تغيير رقم/مسح يلغون هجرة جارية
  /// عند نقطة كتابتها التالية، فلا تروّج ظرفًا قديمًا فوق
  /// قرار أحدث ولا تبعث ظرفًا بعد مسح.
  int _maintenanceEpoch = 0;

  /// ميزانية انتظار الهجرة داخل الفتح قبل الدخول بدونها.
  /// غير ثابتة حتى تقصّرها الاختبارات فقط.
  static Duration migrationWaitBudget = const Duration(seconds: 6);

  /// ميزانية انتظار هجرة ملغاة قبل عملية كاتبة للظرف.
  static Duration maintenanceWaitBudget = const Duration(seconds: 10);

  /// ميزانية تنظيف ما بعد الفتح (لفّ بصمة/حذف DEK صريح قديم)
  /// قبل الدخول: يكمل في الخلفية إن تجاوزها، فلا يحبس دخولًا
  /// برقم صحيح خلف Keystore/تخزين آمن بطيء.
  static Duration cleanupWaitBudget = const Duration(milliseconds: 800);

  Future<T> _serialized<T>(
    Future<T> Function() op, {
    bool waitMaintenance = true,
  }) {
    final run = _opTail.then((_) async {
      if (waitMaintenance) await _awaitMaintenance();
      return op();
    });
    _opTail = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  /// انتظار هجرة جارية بميزانية: تجاوزها لا يلغيها، لكن
  /// نقاط كتابتها تتحقق من جيل الإلغاء فلا تكتب فوق قرار أحدث.
  Future<void> _awaitMaintenance() async {
    final maintenance = _maintenance;
    if (maintenance == null) return;
    await maintenance.timeout(maintenanceWaitBudget, onTimeout: () {});
  }

  /// للاختبارات: انتظار اكتمال هجرة الخلفية حتميًا.
  @visibleForTesting
  Future<void> debugWaitForMaintenance() async {
    var maintenance = _maintenance;
    while (maintenance != null) {
      await maintenance;
      maintenance = _maintenance;
    }
  }

  int get accountCount =>
      items.where((i) => i.kind == Vault2Kind.account).length;
  int get noteCount => items.where((i) => i.kind == Vault2Kind.note).length;
  int get photoCount => items.where((i) => i.kind == Vault2Kind.photo).length;
  int get fileCount => items.where((i) => i.kind == Vault2Kind.file).length;

  /// درج الملفات: صور وملفات معًا.
  int get filesDrawerCount => photoCount + fileCount;
  int get capsuleCount =>
      items.where((i) => i.kind == Vault2Kind.capsule).length;

  Vault2Item? itemById(String id) {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  /// تطهير بقايا الخزنة القديمة المحذوفة بأمر أحمد وبلا ترحيل:
  /// حذف مفاتيح فقط، بلا قراءة أي محتوى وبلا فك تشفير. آمن تكراره.
  static Future<void> purgeOldVaultRemnants() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in _oldVaultPrefKeys) {
      await prefs.remove(k);
    }
    for (final k in _oldVaultSecureKeys) {
      await _deleteSecureKey(k);
    }
  }

  /// حذف مفتاح تخزين آمن بمهلة وأفضل جهد: لا يرمي ولا يعلق،
  /// فتنظيف انتقالي عالق لا يحبس فتحًا صحيحًا ولا شاشة القفل.
  static Future<void> _deleteSecureKey(String key) async {
    try {
      const storage = FlutterSecureStorage();
      await storage.delete(key: key).timeout(_secureTimeout);
    } catch (e) {
      debugPrint('pocket secure delete $key: $e');
    }
  }

  /// يقرأ (الملح، المغلّف) من الحزمة الذرية، أو من المفاتيح المنفصلة
  /// لتثبيتات ما قبل الحزمة.
  static (String, String)? _readKekBundle(SharedPreferences prefs) {
    final raw = prefs.getString(kKekBundle);
    if (raw != null && raw.isNotEmpty) {
      try {
        final j = jsonDecode(raw);
        if (j is Map) {
          final salt = '${j['salt'] ?? ''}';
          final wrapped = '${j['wrapped'] ?? ''}';
          if (salt.isNotEmpty && wrapped.isNotEmpty) return (salt, wrapped);
        }
      } catch (e) {
        ErrorLog.instance.record(
          'vault: legacy key bundle unreadable',
          StackTrace.current,
          kind: 'vault',
          where: 'vault:legacy-keys-parse',
          errorType: '${e.runtimeType}',
        );
        // حزمة تالفة: نرجع للمفاتيح المنفصلة بدل القفل النهائي.
      }
    }
    final salt = prefs.getString(kKekSalt);
    final wrapped = prefs.getString(kWrapped);
    if (salt == null || wrapped == null) return null;
    return (salt, wrapped);
  }

  /// يكتب الحزمة الذرية أولًا، ثم المفاتيح المنفصلة للتوافق الرجعي.
  /// يعيد false لو رفض التخزين أي كتابة: نجاح مُعلن بلا حزمة
  /// محفوظة يعني جيبًا يختفي عند أول إغلاق.
  static Future<bool> _writeKekBundle(
    SharedPreferences prefs,
    String salt,
    String wrapped,
  ) async {
    final bundleOk = await prefs.setString(
      kKekBundle,
      jsonEncode(<String, String>{'salt': salt, 'wrapped': wrapped}),
    );
    if (!bundleOk) return false;
    final saltOk = await prefs.setString(kKekSalt, salt);
    final wrappedOk = await prefs.setString(kWrapped, wrapped);
    return saltOk && wrappedOk;
  }

  /// أي ظرف مفاتيح موجود (v3 رئيسي/مرحلي أو v1)؟ وجود خام حتى
  /// لو تالف يعني جيبًا قائمًا لا يُبنى فوقه جيب جديد.
  static bool _hasAnyBundle(SharedPreferences prefs) =>
      (prefs.getString(kKekBundleV3)?.isNotEmpty ?? false) ||
      (prefs.getString(kKekBundleV3Pending)?.isNotEmpty ?? false) ||
      _readKekBundle(prefs) != null;

  static bool _bytesEqual(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// يكتب ظرف v3 لنفس DEK بمرحلة آمنة: مرحلي، تحقق كامل بقراءة
  /// راجعة وفك pepper وDEK ومطابقته، ثم ترقية للرئيسي وحذف
  /// المرحلي وحزمة v1. أي فشل قبل الترقية يبقي القديم كما هو
  /// ويعيد false، فلا فقد ولا قفل نهائي من كتابة نصف ناجحة.
  /// يعيد false أيضًا حيث لا Keystore (غير أندرويد) فيرجع
  /// المستدعي لمسار v1 بدل كسر الإنشاء/الفتح.
  static Future<bool> _writeV3Bundle(
    SharedPreferences prefs,
    String pin,
    Uint8List dek, {
    bool Function()? shouldContinue,
  }) async {
    try {
      final pepper = Vault2Crypto.randomBytes(Vault2Envelope.pepperLen);
      final pepperWrapped = await Vault2Keystore.wrapPepper(pepper);
      if (pepperWrapped == null) return false;
      // اشتقاق PBKDF2 ‏310k مرة واحدة فقط: التحقق الراجع يستعمل
      // مفتاح اللف المحسوب هنا مع مطابقة pepper المفكوك من
      // Keystore، وهو مكافئ منطقيًا لإعادة الفتح كاملًا لأن
      // الاشتقاق حتمي وAAD من الظرف المقروء راجعًا نفسه. إعادة
      // الاشتقاق كانت تضاعف زمن الإنشاء/الهجرة بلا قوة إضافية.
      final (bundle, wrapKey) = await Vault2Envelope.createWithWrapKey(
        pin: pin,
        dek: dek,
        pepper: pepper,
        pepperWrappedB64: pepperWrapped,
      );
      final encoded = bundle.encode();
      // نقطة إلغاء الهجرة الخلفية: قرار أحدث (تغيير رقم/مسح)
      // صدر أثناء اللف/الاشتقاق، فلا كتابة فوقه. الفحص ونداء
      // الكتابة متجاوران بلا انتظار بينهما في عزل واحد.
      if (shouldContinue != null && !shouldContinue()) return false;
      if (!await prefs.setString(kKekBundleV3Pending, encoded)) {
        return false;
      }
      final readBack = Vault2Envelope.parse(
        prefs.getString(kKekBundleV3Pending),
      );
      final pepperBack = readBack == null
          ? null
          : await Vault2Keystore.unwrapPepper(readBack.pepperWrappedB64);
      final dekBack =
          (readBack == null ||
              pepperBack == null ||
              !_bytesEqual(pepperBack, pepper))
          ? null
          : Vault2Envelope.openWithWrapKey(bundle: readBack, wrapKey: wrapKey);
      if (dekBack == null || !_bytesEqual(dekBack, dek)) {
        await _removePendingIfOurs(prefs, encoded);
        return false;
      }
      if (shouldContinue != null && !shouldContinue()) {
        await _removePendingIfOurs(prefs, encoded);
        return false;
      }
      if (!await prefs.setString(kKekBundleV3, encoded)) {
        await _removePendingIfOurs(prefs, encoded);
        return false;
      }
      await _removePendingIfOurs(prefs, encoded);
      await _deleteLegacyBundle(prefs);
      return true;
    } on Vault2KeystoreUnavailableException {
      // Keystore موجود وفشل: لا تخفيض صامت لـv1، والمستدعي
      // يعرض السبب الدقيق ويبقي القديم عاملًا.
      rethrow;
    } on Vault2KeystoreTimeoutException {
      // مهلة ليست «لا Keystore»: المستدعي يقرر (إنشاء/تغيير رقم
      // يفشلان قابلًا للمحاولة بلا تخفيض v1، وهجرة عند فتح ناجح
      // تُؤجَّل للفتح التالي والفتح نفسه يتم).
      rethrow;
    } on TimeoutException {
      rethrow;
    } catch (e) {
      debugPrint('pocket v3 write: $e');
      return false;
    }
  }

  /// حذف المرحلي فقط إن كان مرحليّنا: هجرة خلفية ملغاة لا
  /// تمس مرحلي تغيير رقم أحدث كُتب فوقه أثناء انتظارها.
  static Future<void> _removePendingIfOurs(
    SharedPreferences prefs,
    String encoded,
  ) async {
    if (prefs.getString(kKekBundleV3Pending) == encoded) {
      await prefs.remove(kKekBundleV3Pending);
    }
  }

  /// حذف حزمة v1 القابلة للتخمين بعد ثبوت v3. لا يمس الفهرس
  /// ولا الملفات ولا أي محتوى.
  static Future<void> _deleteLegacyBundle(SharedPreferences prefs) async {
    await prefs.remove(kKekBundle);
    await prefs.remove(kKekSalt);
    await prefs.remove(kWrapped);
  }

  // ------------------------------------------------------------ مسارات
  Future<Directory> _rootDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/thalab_vault2');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> _blobFile(String id) async {
    final root = await _rootDir();
    final dir = Directory('${root.path}/files');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/$id.bin');
  }

  Future<File> _thumbFile(String id) async {
    final root = await _rootDir();
    final dir = Directory('${root.path}/thumbs');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/$id.bin');
  }

  static String _newId(String prefix) =>
      '$prefix-${DateTime.now().millisecondsSinceEpoch}-${Vault2Crypto.randomBytes(4).map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';

  // ------------------------------------------------------------ الحالة
  /// طريقة قفل الخزنة الحالية؛ القائمة بلا مفتاح = ٦ أرقام.
  Future<Vault2CredentialMethod> credentialMethod() async {
    final prefs = await _prefs;
    return Vault2CredentialMethod.fromStorage(prefs.getString(kCredMethod));
  }

  Future<bool> hasPin() async {
    final prefs = await _prefs;
    // إنشاء اكتمل في الخلفية بعد مهلة واجهة: لا كاش قديم.
    await prefs.reload().timeout(const Duration(seconds: 5), onTimeout: () {});
    return _hasAnyBundle(prefs);
  }

  /// فهرس محتوى موجود بلا حزمة مفاتيح: محتوى حقيقي فقد مفتاحه.
  /// الفهرس الفارغ تمامًا ليس يتيمًا: هو أثر إنشاء انقطع قبل
  /// كتابة الظرف، ولا محتوى فيه يضيع بإعادة الإنشاء فوقه.
  Future<bool> hasOrphanIndex() async {
    final prefs = await _prefs;
    if (_hasAnyBundle(prefs)) return false;
    final idx = prefs.getString(kIndex);
    return idx != null && idx.isNotEmpty && !_isEmptyIndexBlob(idx);
  }

  /// هل هذا فهرس فارغ قطعًا؟ طول النص المشفّر وحده يثبت أن
  /// النص الصريح لا يتسع لأي عنصر: طوله يساوي طول فهرس بلا
  /// عناصر كما يبنيه النموذج الحالي نفسه، لا رقمًا محفوظًا.
  static bool _isEmptyIndexBlob(String raw) {
    if (!Vault2Crypto.isEncrypted(raw)) return false;
    final bytes = Vault2Crypto.b64ToBytes(
      raw.substring(Vault2Crypto.prefix.length),
    );
    if (bytes == null) return false;
    final emptyPlain = utf8.encode(
      jsonEncode(Vault2Index(items: const <Vault2Item>[]).toJson()),
    );
    return bytes.length == Vault2Crypto.nonceLen + emptyPlain.length + 16;
  }

  /// حذف صريح للفهرس اليتيم فقط، بعد تأكيد المستخدم في شاشة
  /// الاسترداد. لا يمس أي مفتاح آخر.
  Future<void> deleteOrphanIndex() async {
    if (!await hasOrphanIndex()) return;
    final prefs = await _prefs;
    await prefs.remove(kIndex);
    notifyListeners();
  }

  Future<DateTime?> lockUntil() async {
    final prefs = await _prefs;
    final ms = prefs.getInt(kLockUntil) ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    // قيمة تالفة/ساعة كانت متقدمة: سقف ساعة، لا قفل لأسابيع.
    if (ms <= nowMs || ms > nowMs + 3600000) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<int> failCount() async {
    final prefs = await _prefs;
    return prefs.getInt(kFails) ?? 0;
  }

  Future<bool> biometricEnabled() async {
    final prefs = await _prefs;
    return prefs.getBool(kBio) ?? false;
  }

  /// تفعيل البصمة ينجح فقط لو لُفّ DEK فعليًا بمفتاح Keystore؛
  /// فشل اللف يعيد false ولا يُحفظ علم مفعّل بلا مفتاح.
  Future<bool> setBiometricEnabled(
    bool on, {
    String? promptTitle,
    String? promptSubtitle,
    String? promptNegativeButton,
  }) async {
    final prefs = await _prefs;
    if (on) {
      // لا تفعيل بلا بصمة قوية مسجّلة فعلًا: اللفّ وحده ينجح
      // حتى بلا بصمة، ثم الموجّه لا يظهر عند الدخول التالي
      // ويبدو التفعيل كذبًا. null = لا قناة/لا دليل، فيمضي
      // المسار كما كان على غير أندرويد.
      final status = await Vault2Keystore.biometricStatus();
      // الرفض القاطع فقط حيث لا بصمة قوية مسجّلة/لا عتاد.
      // «unavailable» الغامضة (نشاط يُعاد إنشاؤه، تحديث أمان،
      // عتاد مشغول لحظيًا) كانت ترفض تفعيلًا سليمًا على جهاز
      // أحمد برسالة «تعذّر تجهيز الخزنة» رغم بصمته المسجّلة؛
      // اللفّ نفسه بمفتاح قوي هو الحكم بعدها، فلا تخفيض أمان.
      if (status == 'none_enrolled' || status == 'no_hardware') {
        return false;
      }
      final ok = await storeKeyForBiometrics(
        promptTitle: promptTitle,
        promptSubtitle: promptSubtitle,
        promptNegativeButton: promptNegativeButton,
      );
      if (ok) await prefs.setBool(kBio, true);
      return ok;
    }
    // إبطال لفّ بصمة خلفي جارٍ حتى لا يبعث ملفوفًا بعد الإيقاف.
    _generation++;
    await prefs.setBool(kBio, false);
    await clearKeyForBiometrics();
    return true;
  }

  // ------------------------------------------------------------ الإنشاء والفتح
  /// أول مرة: ينشئ مفتاحاً جديداً ويغلّفه بالرقم السري.
  Future<bool> setup(String pin) async =>
      await setupDetailed(pin) == Vault2SetupResult.success;

  Future<Vault2SetupResult> setupDetailed(
    String pin, {
    Vault2CredentialMethod method = Vault2CredentialMethod.pin6,
  }) {
    // إنشاء جديد يلغي أي هجرة خلفية من جيب سابق عند كتابتها.
    _maintenanceEpoch++;
    return _serialized(() => _setupDetailed(pin, method));
  }

  Future<Vault2SetupResult> _setupDetailed(
    String rawPin,
    Vault2CredentialMethod method,
  ) async {
    final pin = normalizePin(rawPin);
    if (!Vault2Credential.isValid(method, pin)) {
      return Vault2SetupResult.invalidPin;
    }
    if (Vault2Credential.isWeak(method, pin)) {
      return Vault2SetupResult.weakPin;
    }
    final prefs = await _prefs;
    if (_hasAnyBundle(prefs)) {
      return Vault2SetupResult.alreadyExists;
    }
    // فهرس محتوى موجود بلا مفتاح مغلّف = محتوى حقيقي فقد
    // مفتاحه؛ إنشاء مفتاح جديد فوقه يمسحه نهائيًا، فنرفض بدل
    // التدمير الصامت. الفهرس الفارغ وحده أثر إنشاء انقطع،
    // فيُزال ويُعاد الإنشاء بنفس الرقم بلا فقد أي محتوى.
    final existingIndex = prefs.getString(kIndex);
    if (existingIndex != null && existingIndex.isNotEmpty) {
      if (!_isEmptyIndexBlob(existingIndex)) {
        return Vault2SetupResult.orphanIndex;
      }
      await prefs.remove(kIndex);
    }

    // الظرف أولًا والفهرس بعده: انقطاع بعد الظرف يترك جيبًا
    // فارغًا يفتح بنفس الرقم (غياب الفهرس = فارغ عند الفتح)،
    // بينما الفهرس أولًا كان يترك يتيمًا يحجب الإنشاء والفتح.
    // v3 أولًا حيث توفر Keystore، وv1 احتياطًا فقط حيث لا
    // يتوفر حتى لا ينكسر الإنشاء على غير أندرويد. المهلة
    // استثناء: Keystore موجود لكنه لم يردّ، فلا ظرف v1 أضعف
    // بصمت ولا نصف جيب؛ يُنظَّف المرحلي حتى تعيد المحاولة
    // التالية الإنشاء من الصفر بنفس الرقم.
    final dek = Vault2Crypto.randomBytes(Vault2Crypto.keyLen);
    final bool v3Ok;
    try {
      v3Ok = await _writeV3Bundle(prefs, pin, dek);
      if (!v3Ok && !await _writeLegacyBundle(prefs, pin, dek)) {
        return Vault2SetupResult.indexSaveFailed;
      }
    } on Vault2KeystoreUnavailableException {
      await prefs.remove(kKekBundleV3Pending);
      return Vault2SetupResult.keystoreUnavailable;
    } on Vault2KeystoreTimeoutException {
      await prefs.remove(kKekBundleV3Pending);
      return Vault2SetupResult.timeout;
    } on TimeoutException {
      await prefs.remove(kKekBundleV3Pending);
      return Vault2SetupResult.timeout;
    }
    // تحقق أن الظرف وصل التخزين فعلًا قبل إعلان النجاح:
    // كتابة prefs غير مُثبّتة كانت تعني خزنة تختفي عند الإغلاق.
    await prefs.reload();
    if (!_hasAnyBundle(prefs)) return Vault2SetupResult.indexSaveFailed;
    _key = dek;
    _indexUnreadable = false;
    items = [];
    // فهرس فارغ أفضل جهد بعد ثبوت الظرف: فشله لا يلغي جيبًا
    // يفتح برقمه، وأول حفظ محتوى يكتبه كاملًا.
    if (!await _saveIndex(prefs, dek)) {
      debugPrint('pocket setup: empty index save deferred');
    }
    await _dropLegacyPinHash(prefs);
    // بقايا DEK صريح من جيب سابق (مسح ناقص/استعادة غريبة) لا
    // علاقة لها بهذا الجيب الجديد وتُحذف، فلا يبقى سرّ صريح
    // ولا يحاول المسار الانتقالي فتح الفهرس الجديد بمفتاح قديم.
    // بميزانية انتظار: تخزين آمن عالق لا يحبس دخول جيب منشأ.
    await _withinCleanupBudget(_dropLegacySecureDek);
    await prefs.setString(kCredMethod, method.storageValue);
    await prefs.setInt(kFails, 0);
    await prefs.remove(kLockUntil);
    notifyListeners();
    return Vault2SetupResult.success;
  }

  /// انتظار تنظيف أفضل-جهد بميزانية: تجاوزها يدخل بالمستخدم
  /// والتنظيف يكمل في الخلفية ويُعاد عند الفتح الناجح التالي.
  Future<void> _withinCleanupBudget(
    Future<void> Function() startCleanup,
  ) async {
    if (_cleanupInFlight != null) return;
    final completer = Completer<void>();
    _cleanupInFlight = completer.future;
    () async {
      try {
        await startCleanup();
      } catch (e) {
        debugPrint('pocket cleanup deferred: $e');
      } finally {
        if (identical(_cleanupInFlight, completer.future)) {
          _cleanupInFlight = null;
        }
        completer.complete();
      }
    }();
    await completer.future.timeout(cleanupWaitBudget, onTimeout: () {});
  }

  /// حزمة v1 القديمة: احتياط إنشاء/تغيير حيث لا Keystore فقط.
  static Future<bool> _writeLegacyBundle(
    SharedPreferences prefs,
    String pin,
    Uint8List dek,
  ) async {
    final kekSalt = Vault2Crypto.newSalt();
    final kek = await Vault2Crypto.deriveKeyAsync(pin, kekSalt);
    final dekB64 = Vault2Crypto.bytesToB64(dek);
    final wrapped = Vault2Crypto.encryptText(dekB64, kek);
    if (Vault2Crypto.decryptText(wrapped, kek) != dekB64) return false;
    return _writeKekBundle(prefs, kekSalt, wrapped);
  }

  /// فتح بالرقم السري. يفشل بهدوء لو الرقم غلط (لا حذف ولا تعديل).
  /// ترتيب المحاولة: v3 رئيسي ثم مرحلي ثم v1. نجاح v1 يهاجر
  /// فورًا لـv3 (نفس DEK والمحتوى) ويحذف v1 بعد التحقق الكامل؛
  /// فشل الهجرة لا يمنع الفتح ويُعاد في الفتح الناجح التالي.
  /// يرمي [Vault2KeystoreTimeoutException]/[TimeoutException]
  /// لو لم يردّ Keystore/الاشتقاق في المهلة: ليست محاولة خاطئة
  /// فلا تُحسب في قفل المحاولات، والبيانات لا تُمسّ.
  Future<bool> unlock(String pin) async {
    final r = await unlockDetailed(pin);
    return r == Vault2UnlockResult.success ||
        r == Vault2UnlockResult.indexUnreadable;
  }

  Future<Vault2UnlockResult>? _unlockInFlight;
  String? _unlockInFlightPin;

  /// تطبيع أرقام عربية مشرقية/فارسية لآسكي: اختلاف لوحة
  /// مفاتيح الإنشاء عن الفتح لا يجعل الرقم الصحيح غلطًا.
  static String normalizePin(String pin) =>
      pin.replaceAllMapped(RegExp(r'[\u0660-\u0669\u06F0-\u06F9]'), (m) {
        final c = m.group(0)!.codeUnitAt(0);
        return '${c >= 0x06F0 ? c - 0x06F0 : c - 0x0660}';
      });

  /// فتح بنتيجة مميزة. محاولة ثانية أثناء فتح جارٍ تنضم له
  /// بدل أن تصطف خلفه في التسلسل فتتجاوز مهلة الواجهة وتُحسب
  /// فشلًا بينما الأولى تنجح في الخلفية.
  Future<Vault2UnlockResult> unlockDetailed(String rawPin) {
    final pin = normalizePin(rawPin);
    final inFlight = _unlockInFlight;
    // انضمام لنفس الرقم فقط: رقم مختلف يصطف ولا يرث نتيجة غيره.
    if (inFlight != null && _unlockInFlightPin == pin) return inFlight;
    final run = _serialized(() => _unlock(pin), waitMaintenance: false);
    _unlockInFlight = run;
    _unlockInFlightPin = pin;
    run.then<void>(
      (_) {
        if (identical(_unlockInFlight, run)) _unlockInFlight = null;
      },
      onError: (_) {
        if (identical(_unlockInFlight, run)) _unlockInFlight = null;
      },
    );
    return run;
  }

  Vault2UnlockResult _diag(Vault2UnlockResult r, String code) {
    lastUnlockDiagnostic = code;
    debugPrint('pocket unlock: $code');
    return r;
  }

  Future<Vault2UnlockResult> _unlock(String pin) async {
    final prefs = await _prefs;
    await prefs.reload().timeout(const Duration(seconds: 5), onTimeout: () {});
    var sawEnvelope = false;
    var sawCorrupt = false;
    var pepperOk = false;
    Object? v3Timeout;
    String? unavailableCode;
    var untested = false;
    Uint8List? recoveryDek;
    for (final bundleKey in const [kKekBundleV3, kKekBundleV3Pending]) {
      final raw = prefs.getString(bundleKey);
      if (raw == null || raw.isEmpty) continue;
      sawEnvelope = true;
      final bundle = Vault2Envelope.parse(raw);
      if (bundle == null) {
        sawCorrupt = true;
        untested = true;
        continue;
      }
      final Uint8List? pepper;
      final Uint8List? dek;
      try {
        pepper = await Vault2Keystore.unwrapPepper(bundle.pepperWrappedB64);
        if (pepper == null) {
          unavailableCode = 'pepper_unavailable';
          untested = true;
          continue;
        }
        pepperOk = true;
        dek = await Vault2Envelope.open(
          pin: pin,
          bundle: bundle,
          pepper: pepper,
        );
      } on Vault2KeystoreUnavailableException catch (e) {
        unavailableCode = e.code;
        untested = true;
        continue;
      } on Vault2KeystoreTimeoutException catch (e) {
        v3Timeout = e;
        untested = true;
        continue;
      } on TimeoutException catch (e) {
        v3Timeout = e;
        untested = true;
        continue;
      } catch (e) {
        // ملح/صيغة تالفة داخل الاشتقاق: ظرف غير مختبَر، لا رقم غلط.
        sawCorrupt = true;
        untested = true;
        continue;
      }
      if (dek == null) continue;
      final loaded = await _loadIndex(dek, prefs);
      if (!loaded) {
        // جرّب الأظرف الباقية: قد تحمل DEK المطابق للفهرس.
        // لا ترقية ولا حذف بديل قبل إثبات تطابق الفهرس.
        recoveryDek ??= dek;
        continue;
      }
      _key = dek;
      if (bundleKey == kKekBundleV3Pending) {
        if (await prefs.setString(kKekBundleV3, bundle.encode())) {
          await prefs.remove(kKekBundleV3Pending);
        }
      } else {
        // مرحلي قديم برقم آخر لا يبقى صالحًا بجانب الرئيسي.
        await prefs.remove(kKekBundleV3Pending);
      }
      await _deleteLegacyBundle(prefs);
      await _afterSuccessfulUnlock(prefs);
      return _diag(Vault2UnlockResult.success, 'v3_ok');
    }
    final bundle = _readKekBundle(prefs);
    if (bundle != null) {
      sawEnvelope = true;
      final (salt, wrapped) = bundle;
      try {
        final kek = await Vault2Crypto.deriveKeyAsync(pin, salt);
        final dekText = Vault2Crypto.decryptText(wrapped, kek);
        final dek = dekText == null ? null : Vault2Crypto.b64ToBytes(dekText);
        if (dek != null && dek.length == Vault2Crypto.keyLen) {
          final loaded = await _loadIndex(dek, prefs);
          if (!loaded) {
            recoveryDek ??= dek;
          } else {
            _key = dek;
            if (prefs.getString(kKekBundle) == null) {
              await _writeKekBundle(prefs, salt, wrapped);
            }
            // هجرة خلفية بلا انتظار داخل الفتح: الدخول فوري.
            _startMigration(prefs, pin, dek);
            await _afterSuccessfulUnlock(prefs);
            return _diag(Vault2UnlockResult.success, 'v1_ok');
          }
        }
      } on TimeoutException {
        untested = true;
        v3Timeout ??= TimeoutException('derive');
      } catch (e) {
        ErrorLog.instance.record(
          'vault: key test decrypt failed',
          StackTrace.current,
          kind: 'vault',
          where: 'vault:key-test',
          errorType: '${e.runtimeType}',
        );
        sawCorrupt = true;
        untested = true;
      }
    }
    if (recoveryDek != null) {
      _key = recoveryDek;
      _indexUnreadable = true;
      items = [];
      await _afterSuccessfulUnlock(prefs);
      return _diag(Vault2UnlockResult.indexUnreadable, 'index_unreadable');
    }
    // لا شيء فتح: السبب الدقيق، لا «رقم غلط» لكل شيء.
    if (!sawEnvelope) {
      return _diag(Vault2UnlockResult.noVault, 'no_envelope');
    }
    if (!untested && (pepperOk || bundle != null)) {
      // كل ظرف اختُبر وفشل فك DEK: رقم غلط فعلًا وحده يُحسب.
      return _diag(Vault2UnlockResult.wrongPin, 'wrong_pin');
    }
    if (v3Timeout != null) {
      return _diag(Vault2UnlockResult.timeout, 'keystore_timeout');
    }
    if (unavailableCode != null) {
      return _diag(
        Vault2UnlockResult.keystoreUnavailable,
        'keystore_$unavailableCode',
      );
    }
    if (sawCorrupt) {
      return _diag(Vault2UnlockResult.corruptEnvelope, 'corrupt_envelope');
    }
    return _diag(Vault2UnlockResult.wrongPin, 'wrong_pin');
  }

  /// هجرة خلفية وحيدة: محاولة ثانية أثناء جريانها تنضم لها
  /// بدل كتابة ظرفين متنافسين، وإلغاؤها بجيل أحدث يوقفها عند
  /// نقطة كتابتها التالية بلا مساس بالظرف القائم.
  /// يعيد مستقبل الهجرة إن بدأت الآن، وnull إن كانت جارية
  /// أصلًا فلا يعيد الفتح انتظار ميزانيتها مرة ثانية.
  Future<void>? _startMigration(
    SharedPreferences prefs,
    String pin,
    Uint8List dek,
  ) {
    final epoch = _maintenanceEpoch;
    if (_maintenance != null) {
      _pendingMigration = (prefs: prefs, pin: pin, dek: dek, epoch: epoch);
      return null;
    }
    final completer = Completer<void>();
    _maintenance = completer.future;
    () async {
      try {
        await _writeV3Bundle(
          prefs,
          pin,
          dek,
          shouldContinue: () => epoch == _maintenanceEpoch,
        );
      } on Vault2KeystoreTimeoutException {
        debugPrint('pocket v3 migration deferred: keystore timeout');
      } on TimeoutException {
        debugPrint('pocket v3 migration deferred: derive timeout');
      } catch (e) {
        debugPrint('pocket v3 migration deferred: $e');
      } finally {
        if (identical(_maintenance, completer.future)) {
          _maintenance = null;
        }
        completer.complete();
        final pending = _pendingMigration;
        _pendingMigration = null;
        if (pending != null &&
            pending.epoch == _maintenanceEpoch &&
            (pending.prefs.getString(kKekBundleV3)?.isEmpty ?? true)) {
          _startMigration(pending.prefs, pending.pin, pending.dek);
        }
      }
    }();
    return completer.future;
  }

  /// ما بعد أي فتح ناجح: تطهير هاش قديم، تصفير قفل المحاولات،
  /// وإعادة لف DEK للبصمة بالمفتاح المشروط بها إن كانت مفعلة
  /// (يهاجر DEK الصريح القديم ويحذفه عند نجاح اللف).
  Future<void> _afterSuccessfulUnlock(SharedPreferences prefs) async {
    await _dropLegacyPinHash(prefs);
    await prefs.setInt(kFails, 0);
    await prefs.remove(kLockUntil);
    // التنظيف بميزانية انتظار: لفّ بصمة/حذف تخزين آمن بطيء
    // يكمل في الخلفية ولا يحبس دخولًا برقم صحيح، ويُعاد عند
    // الفتح الناجح التالي إن لم يتم.
    if (prefs.getBool(kBio) == true) {
      await _withinCleanupBudget(() async {
        await storeKeyForBiometrics();
      });
    } else {
      // بصمة غير مفعّلة: لا مسار شرعي يحتاج DEK الصريح القديم،
      // وبقاؤه يلغي حماية v3 (من يقرأ التخزين الآمن يفتح بلا PIN).
      // يُحذف عند أول فتح ناجح. أما والبصمة مفعّلة وفشل اللف
      // فيبقى مؤقتًا كمسار انتقالي حتى ينجح اللف.
      await _withinCleanupBudget(_dropLegacySecureDek);
    }
    notifyListeners();
  }

  /// يمسح هاش PIN القديم (SHA بسيط) من التثبيتات اللي اتعملت قبل
  /// التعديل. الحماية الحقيقية هي المفتاح المغلّف بـ PBKDF2 فقط.
  Future<void> _dropLegacyPinHash(SharedPreferences prefs) async {
    await prefs.remove(kPinHash);
    await prefs.remove(kPinSalt);
  }

  /// حذف DEK الصريح السابق من التخزين الآمن وحده، بلا مساس
  /// بملفوف البصمة الحالي.
  Future<void> _dropLegacySecureDek() => _deleteSecureKey(kSecureDek);

  /// فتح انتقالي بعد نجاح بصمة الواجهة القديمة: يقرأ DEK الصريح
  /// السابق مرة أخيرة ثم يهاجره فورًا للف المشروط بالبصمة
  /// ويحذف الصريح. المسار الطبيعي بعد الهجرة unlockWithBiometric.
  Future<bool> unlockWithStoredKey() =>
      _serialized(_unlockWithStoredKey, waitMaintenance: false);

  Future<bool> _unlockWithStoredKey() async {
    try {
      const storage = FlutterSecureStorage();
      final v = await storage.read(key: kSecureDek).timeout(_secureTimeout);
      if (v == null) return false;
      final dek = Vault2Crypto.b64ToBytes(v);
      if (dek == null || dek.length != Vault2Crypto.keyLen) return false;
      final prefs = await _prefs;
      await _loadIndex(dek, prefs);
      _key = dek;
      await _afterSuccessfulUnlock(prefs);
      return true;
    } catch (e) {
      debugPrint('pocket secure read: $e');
      return false;
    }
  }

  /// هل يوجد DEK ملفوف بمفتاح البصمة المشروط؟
  Future<bool> hasBiometricWrapped() async {
    final prefs = await _prefs;
    return (prefs.getString(kBioWrapped)?.isNotEmpty ?? false);
  }

  /// فتح بالبصمة مربوطًا تشفيريًا بفك DEK نفسه (CryptoObject):
  /// لا DEK صريح في أي تخزين، ونجاح موجّه النظام وحده يفكّه.
  /// مهلة موجّه البصمة ترمي [Vault2KeystoreTimeoutException]
  /// فيعرض المستدعي مسار الرقم بدل انتظار بلا نهاية.
  ///
  /// انتظار الموجّه نفسه خارج التسلسل قصدًا: موجّه عالق/غير
  /// معروض كان سيحبس فتح الرقم خلفه حتى المهلة. الإكمال فقط
  /// (تحميل الفهرس وما بعد الفتح) متسلسل، وبحارس جيل يلغي
  /// الإكمال لو قُفل الجيب أو مُسح أثناء انتظار الموجّه. فتح
  /// رقم ناجح في المنتصف آمن: نفس DEK ونفس الفهرس.
  Future<bool> unlockWithBiometric({
    required String title,
    required String subtitle,
    required String negativeButton,
  }) async {
    final generation = _generation;
    final prefs = await _prefs;
    final wrapped = prefs.getString(kBioWrapped);
    if (wrapped == null || wrapped.isEmpty) return false;
    final Uint8List? dek;
    try {
      dek = await Vault2Keystore.unwrapDekWithBiometric(
        wrapped,
        title: title,
        subtitle: subtitle,
        negativeButton: negativeButton,
      );
    } on Vault2KeystoreUnavailableException {
      return false;
    }
    if (dek == null) return false;
    final unlockedDek = dek;
    return _serialized(() async {
      if (generation != _generation) return false;
      await _loadIndex(unlockedDek, prefs);
      _key = unlockedDek;
      await _afterSuccessfulUnlock(prefs);
      return true;
    }, waitMaintenance: false);
  }

  void lock() {
    _generation++;
    // أي نسخة مشاركة/تصدير صريحة في الكاش تتمسح مع القفل.
    clearExportTemp();
    _key = null;
    _indexUnreadable = false;
    items = [];
    _thumbs.clear();
    notifyListeners();
  }

  /// تغيير الرقم: يعيد لفّ نفس المفتاح برقم جديد، فلا يُعاد تشفير
  /// أي ملف.
  Future<bool> changePin(String newPin) async =>
      await changePinDetailed(newPin) == Vault2SetupResult.success;

  Future<Vault2SetupResult> changePinDetailed(
    String newPin, {
    Vault2CredentialMethod method = Vault2CredentialMethod.pin6,
  }) {
    // تغيير الرقم يلغي هجرة خلفية برقم قديم عند كتابتها.
    _maintenanceEpoch++;
    return _serialized(() => _changePinDetailed(newPin, method));
  }

  Future<Vault2SetupResult> _changePinDetailed(
    String rawNewPin,
    Vault2CredentialMethod method,
  ) async {
    final newPin = normalizePin(rawNewPin);
    final key = _key;
    if (key == null) return Vault2SetupResult.locked;
    if (!Vault2Credential.isValid(method, newPin)) {
      return Vault2SetupResult.invalidPin;
    }
    if (Vault2Credential.isWeak(method, newPin)) {
      return Vault2SetupResult.weakPin;
    }
    final prefs = await _prefs;
    final hasV3 =
        (prefs.getString(kKekBundleV3)?.isNotEmpty ?? false) ||
        (prefs.getString(kKekBundleV3Pending)?.isNotEmpty ?? false);
    // جيب v3 لا يرجع لـv1 أبدًا عند تغيير الرقم: فشل v3 يبقي
    // الرقم القديم عاملًا بدل تخفيض الحماية بصمت. والمهلة كذلك:
    // نتيجة مميزة قابلة للمحاولة، والقديم يبقى عاملًا (ومرحلي
    // مكتمل التحقق إن وُجد يبقى صالحًا بمعنى الانقطاع الموثّق).
    final bool ok;
    try {
      ok = hasV3
          ? await _writeV3Bundle(prefs, newPin, key)
          : await _writeV3Bundle(prefs, newPin, key) ||
                await _writeLegacyBundle(prefs, newPin, key);
    } on Vault2KeystoreUnavailableException {
      return Vault2SetupResult.keystoreUnavailable;
    } on Vault2KeystoreTimeoutException {
      return Vault2SetupResult.timeout;
    } on TimeoutException {
      return Vault2SetupResult.timeout;
    }
    if (!ok) {
      return Vault2SetupResult.indexSaveFailed;
    }
    await _dropLegacyPinHash(prefs);
    await prefs.setString(kCredMethod, method.storageValue);
    if (prefs.getBool(kBio) == true) {
      await _withinCleanupBudget(() async {
        await storeKeyForBiometrics();
      });
    }
    notifyListeners();
    return Vault2SetupResult.success;
  }

  /// تسجيل محاولة خاطئة؛ يُرجع عدد المحاولات الحالي.
  Future<int> registerFail() async {
    final prefs = await _prefs;
    final fails = ((prefs.getInt(kFails) ?? 0) + 1).clamp(0, 50);
    await prefs.setInt(kFails, fails);
    if (fails >= maxFails) {
      final rounds = fails ~/ maxFails;
      final until = DateTime.now().add(Duration(seconds: 30 * rounds));
      await prefs.setInt(kLockUntil, until.millisecondsSinceEpoch);
    }
    return fails;
  }

  /// لفّ DEK بمفتاح بصمة Keystore وحفظ الملفوف فقط، ثم حذف
  /// DEK الصريح القديم من التخزين الآمن. فشل اللف يبقي القديم
  /// كما هو (لا كسر فتح قائم) ويعيد false.
  Future<bool> storeKeyForBiometrics({
    String? promptTitle,
    String? promptSubtitle,
    String? promptNegativeButton,
  }) async {
    final key = _key;
    if (key == null) return false;
    final generation = _generation;
    // لفّ البصمة أفضل جهد بعد فتح ناجح/عند التفعيل: مهلته تعيد
    // false ولا تحبس دخولًا برقم صحيح ولا تعلّق مفتاح التفعيل.
    String? wrapped;
    // انشغال Keystore لحظي (لفّ خلفي بعد الفتح، توليد مفتاح
    // أول مرة) كان يفشل التفعيل من أول محاولة؛ إعادة محدودة
    // بمهلة قصيرة، والفشل الحقيقي يبقى false كما كان.
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        wrapped = await Vault2Keystore.wrapDekForBiometric(
          key,
          title: promptTitle,
          subtitle: promptSubtitle,
          negativeButton: promptNegativeButton,
        );
        break;
      } on Vault2KeystoreTimeoutException {
        if (attempt == 2) return false;
        await Future<void>.delayed(const Duration(milliseconds: 800));
        if (generation != _generation) return false;
      } on Vault2KeystoreUnavailableException {
        return false;
      }
    }
    if (wrapped == null) return false;
    // قفل/مسح/إيقاف بصمة أثناء اللف الخلفي: لا بعث ملفوف
    // بعد قرار أحدث، واللف يُعاد عند الفتح الناجح التالي.
    if (generation != _generation) return false;
    final prefs = await _prefs;
    if (generation != _generation) return false;
    if (!await prefs.setString(kBioWrapped, wrapped)) return false;
    await _deleteSecureKey(kSecureDek);
    return true;
  }

  Future<void> clearKeyForBiometrics() async {
    final prefs = await _prefs;
    await prefs.remove(kBioWrapped);
    await _deleteSecureKey(kSecureDek);
  }

  // ------------------------------------------------------------ الفهرس
  Future<bool> _loadIndex(Uint8List key, SharedPreferences prefs) async {
    final raw = prefs.getString(kIndex);
    if (raw == null || raw.isEmpty) {
      _indexUnreadable = false;
      items = [];
      return true;
    }
    final plain = await Vault2Crypto.decryptTextAsync(raw, key);
    if (plain == null) {
      // مفتاح صحيح وفهرس لا يُفك: استرداد بلا فقدان، الخام
      // يبقى كما هو وحفظ الفهرس محجوب حتى الأرشفة الصريحة.
      _indexUnreadable = true;
      items = [];
      return false;
    }
    _indexUnreadable = false;
    final idx = Vault2Index.parse(plain);
    // الانتهاء الذاتي يُنفَّذ عند أول فتح بعد الموعد: العنصر المنتهي
    // يُحذف من الفهرس وملفاته، ويُعاد حفظ الفهرس بلا أثر له.
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final expired = idx.items.where((i) => i.isExpiredAt(nowMs)).toList();
    items = idx.items.where((i) => !i.isExpiredAt(nowMs)).toList();
    if (expired.isNotEmpty) {
      for (final i in expired) {
        await _deleteBlobs(i.id);
      }
      await _saveIndex(prefs, key);
    }
    return true;
  }

  /// يكتب الفهرس مشفّراً، ويتحقق من إمكانية فكّه قبل الكتابة.
  /// أرشفة الفهرس الخام غير المقروء ثم السماح بفهرس جديد:
  /// الخام محفوظ كاملًا في مفتاح أرشيف، فلا فقدان أبدًا.
  Future<bool> archiveUnreadableIndex() async {
    if (!_indexUnreadable) return true;
    final prefs = await _prefs;
    final raw = prefs.getString(kIndex);
    if (raw != null && raw.isNotEmpty) {
      if (!await prefs.setString(kIndexArchive, raw)) return false;
    }
    _indexUnreadable = false;
    items = [];
    final key = _key;
    if (key != null) await _saveIndex(prefs, key);
    notifyListeners();
    return true;
  }

  Future<bool> _saveIndex(SharedPreferences prefs, Uint8List key) async {
    if (_indexUnreadable) return false;
    try {
      final plain = jsonEncode(Vault2Index(items: items).toJson());
      final enc = await Vault2Crypto.encryptTextAsync(plain, key);
      if (await Vault2Crypto.decryptTextAsync(enc, key) == null) {
        return false;
      }
      return await prefs.setString(kIndex, enc);
    } on TimeoutException {
      // فهرس ضخم عالق في isolate: فشل حفظ صريح قابل للمحاولة
      // بدل انتظار بلا نهاية في أي مسار.
      return false;
    }
  }

  Future<bool> saveIndex() async {
    final key = _key;
    if (key == null) return false;
    final prefs = await _prefs;
    final ok = await _saveIndex(prefs, key);
    notifyListeners();
    return ok;
  }

  // ------------------------------------------------------------ العناصر
  /// خطّاف كتابة الملفات — للاختبارات فقط: بيسمح بمحاكاة فشل الكتابة/التحقق.
  /// الإنتاج بيسيبها null وبيستخدم [File.writeAsBytes] زي ما هو.
  @visibleForTesting
  static Future<void> Function(File file, Uint8List bytes)? debugWriteHook;

  Future<Vault2Item> importBytes({
    required Uint8List bytes,
    required String name,
    String mime = '',
    bool preferPhoto = false,
  }) async {
    final key = _key;
    if (key == null) throw Vault2Exception(vaultL10n().vaultLockedError);
    if (bytes.isEmpty) throw Vault2Exception(vaultL10n().vaultFileEmpty);
    if (bytes.length > maxFileBytes) {
      throw Vault2Exception(vaultL10n().vaultFileTooBig);
    }
    final id = _newId('i');
    final file = await _blobFile(id);
    final encrypted = await Vault2Crypto.encryptBytesAsync(bytes, key);
    final writeHook = debugWriteHook;
    if (writeHook != null) {
      await writeHook(file, encrypted);
    } else {
      await file.writeAsBytes(encrypted, flush: true);
    }
    // تحقق فعلي بعد الكتابة. للملفات الصغيرة نفكّ ونقارن الحجم فعلياً،
    // وللكبيرة نتحقق من طول المشفّر فقط حتى لا نستهلك ذاكرة مضاعفة.
    var verified = true;
    if (bytes.length <= 8 * 1024 * 1024) {
      Uint8List? check;
      try {
        check = await Vault2Crypto.decryptBytesAsync(
          await file.readAsBytes(),
          key,
        );
      } catch (e) {
        ErrorLog.instance.record(
          'vault2 write verify: decrypt failed',
          StackTrace.current,
          kind: 'vault',
          where: 'vault2:write-verify-decrypt',
          errorType: '${e.runtimeType}',
        );
        check = null;
      }
      verified = check != null && check.length == bytes.length;
    } else {
      try {
        final size = await file.length();
        verified = size == bytes.length + Vault2Crypto.nonceLen + 16;
      } catch (e) {
        ErrorLog.instance.record(
          'vault2 write verify: size check failed',
          StackTrace.current,
          kind: 'vault',
          where: 'vault2:write-verify-size',
          errorType: '${e.runtimeType}',
        );
        verified = false;
      }
    }
    if (!verified) {
      ErrorLog.instance.record(
        'vault2 write verify failed',
        StackTrace.current,
        kind: 'vault',
        where: 'vault2:write-verify-failed',
        errorType: 'verify-mismatch',
      );
      try {
        await file.delete();
      } catch (e) {
        ErrorLog.instance.record(
          'vault2 cleanup after failed write',
          StackTrace.current,
          kind: 'vault',
          where: 'vault2:cleanup-after-failed-write',
          errorType: '${e.runtimeType}',
        );
      }
      throw Vault2Exception(vaultL10n().vaultFileEncryptVerifyFailed);
    }

    var kind = Vault2Kind.file;
    if (preferPhoto || _looksLikeImage(mime, name)) {
      final thumb = await _makeThumb(bytes);
      if (thumb != null) {
        try {
          final tf = await _thumbFile(id);
          await tf.writeAsBytes(
            Vault2Crypto.encryptBytes(thumb, key),
            flush: true,
          );
          kind = Vault2Kind.photo;
        } catch (e) {
          // مصغّرة فاشلة لا تُسقط الملف نفسه ولا تترك بلوبًا يتيمًا:
          // يبقى ملفًا عاديًا بلا مصغّرة.
          debugPrint('pocket thumb write: $e');
        }
      }
    }

    final item = Vault2Item(
      id: id,
      kind: kind,
      name: name.trim().isEmpty ? vaultL10n().vaultKindFile : name.trim(),
      mime: mime,
      size: bytes.length,
      addedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    final before = List<Vault2Item>.from(items);
    items = [item, ...items];
    if (!await saveIndex()) {
      items = before;
      await _deleteBlobs(id);
      notifyListeners();
      throw Vault2Exception(vaultL10n().vaultIndexSaveFailedFileNotAdded);
    }
    return item;
  }

  /// حساب سري: مستخدم وكلمة سر (وملاحظة اختيارية وانتهاء اختياري)
  /// داخل الفهرس المشفّر فقط.
  Future<Vault2Item?> addAccount({
    required String title,
    required String user,
    required String pass,
    String note = '',
    int expiresAtMs = 0,
    bool pinned = false,
  }) async {
    if (_key == null) return null;
    if (title.trim().isEmpty && user.trim().isEmpty && pass.isEmpty) {
      return null;
    }
    final item = Vault2Item(
      id: _newId('a'),
      kind: Vault2Kind.account,
      name: title.trim().isEmpty
          ? vaultL10n().vaultAccountDataTitle
          : title.trim(),
      addedAtMs: DateTime.now().millisecondsSinceEpoch,
      text: note.trim(),
      pinned: pinned,
      secretUser: user.trim(),
      secretPass: pass,
      expiresAtMs: expiresAtMs,
    );
    return _insert(item);
  }

  Future<bool> updateAccount(
    String id, {
    required String title,
    required String user,
    required String pass,
    String note = '',
    int expiresAtMs = 0,
  }) async {
    final i = items.indexWhere((x) => x.id == id);
    if (i < 0) return false;
    final before = items[i];
    items = [
      for (final x in items)
        if (x.id == id)
          x.copyWith(
            name: title.trim().isEmpty
                ? vaultL10n().vaultAccountDataTitle
                : title.trim(),
            text: note.trim(),
            secretUser: user.trim(),
            secretPass: pass,
            expiresAtMs: expiresAtMs,
          )
        else
          x,
    ];
    if (!await saveIndex()) {
      items = [for (final x in items) x.id == id ? before : x];
      notifyListeners();
      return false;
    }
    return true;
  }

  Future<Vault2Item?> addNote(
    String title,
    String body, {
    String tag = vaultTagPersonalCode,
    bool pinned = false,
    int expiresAtMs = 0,
  }) async {
    if (_key == null) return null;
    if (title.trim().isEmpty && body.trim().isEmpty) return null;
    final item = Vault2Item(
      id: _newId('n'),
      kind: Vault2Kind.note,
      name: title.trim().isEmpty ? vaultL10n().hubQuickNoteTitle : title.trim(),
      addedAtMs: DateTime.now().millisecondsSinceEpoch,
      text: body.trim(),
      tag: tag,
      pinned: pinned,
      expiresAtMs: expiresAtMs,
    );
    return _insert(item);
  }

  /// كبسولة زمن: رسالة لنفسك تُفتح في موعد محدد وتنبّه عند حلوله.
  Future<Vault2Item?> addCapsule(
    String title,
    String body, {
    required int openAtMs,
  }) async {
    if (_key == null) return null;
    if (title.trim().isEmpty && body.trim().isEmpty) return null;
    final item = Vault2Item(
      id: _newId('c'),
      kind: Vault2Kind.capsule,
      name: title.trim().isEmpty
          ? vaultL10n().hubFutureMessageTitle
          : title.trim(),
      addedAtMs: DateTime.now().millisecondsSinceEpoch,
      text: body.trim(),
      openAtMs: openAtMs,
    );
    return _insert(item);
  }

  Future<Vault2Item?> _insert(Vault2Item item) async {
    final before = List<Vault2Item>.from(items);
    items = [item, ...items];
    if (!await saveIndex()) {
      items = before;
      notifyListeners();
      return null;
    }
    return item;
  }

  Future<bool> updateNote(
    String id, {
    String? title,
    String? body,
    String? tag,
    bool? pinned,
    int? expiresAtMs,
  }) async {
    final i = items.indexWhere((x) => x.id == id);
    if (i < 0) return false;
    final before = items[i];
    final t = (title ?? before.name).trim();
    items = [
      for (final x in items)
        if (x.id == id)
          x.copyWith(
            name: t.isEmpty ? vaultL10n().hubQuickNoteTitle : t,
            text: body?.trim(),
            tag: tag,
            pinned: pinned,
            expiresAtMs: expiresAtMs,
          )
        else
          x,
    ];
    if (!await saveIndex()) {
      items = [for (final x in items) x.id == id ? before : x];
      notifyListeners();
      return false;
    }
    return true;
  }

  Future<bool> togglePin(String id) async {
    final item = itemById(id);
    if (item == null) return false;
    return updateNote(id, pinned: !item.pinned);
  }

  Future<bool> deleteItem(String id) async {
    final before = List<Vault2Item>.from(items);
    items = items.where((i) => i.id != id).toList();
    _thumbs.remove(id);
    if (!await saveIndex()) {
      items = before;
      notifyListeners();
      return false;
    }
    await _deleteBlobs(id);
    return true;
  }

  Future<void> _deleteBlobs(String id) async {
    try {
      final f = await _blobFile(id);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('pocket blob delete: $e');
    }
    try {
      final t = await _thumbFile(id);
      if (await t.exists()) await t.delete();
    } catch (e) {
      debugPrint('pocket thumb delete: $e');
    }
  }

  /// بايتات العنصر بعد فك التشفير، أو null لو الملف تالف/مفقود.
  Future<Uint8List?> readItemBytes(String id) async {
    final key = _key;
    if (key == null) return null;
    try {
      final f = await _blobFile(id);
      if (!await f.exists()) return null;
      // سقف قبل القراءة: بلوب منتفخ/معدّل لا يُبتلع كاملًا في الذاكرة.
      if (await f.length() > maxFileBytes + Vault2Crypto.nonceLen + 16) {
        return null;
      }
      return await Vault2Crypto.decryptBytesAsync(await f.readAsBytes(), key);
    } catch (e) {
      debugPrint('pocket read blob: $e');
      return null;
    }
  }

  /// صورة مصغّرة (مفكوكة) مع كاش في الذاكرة.
  Future<Uint8List?> readThumb(String id) async {
    final cached = _thumbs[id];
    if (cached != null) return cached;
    final key = _key;
    if (key == null) return null;
    try {
      final f = await _thumbFile(id);
      if (!await f.exists()) return null;
      if (await f.length() > 8 * 1024 * 1024) return null;
      final plain = Vault2Crypto.decryptBytes(await f.readAsBytes(), key);
      if (plain == null) return null;
      if (_thumbs.length >= _thumbCacheMax) {
        _thumbs.remove(_thumbs.keys.first);
      }
      _thumbs[id] = plain;
      return plain;
    } catch (e) {
      debugPrint('pocket read thumb: $e');
      return null;
    }
  }

  /// يكتب نسخة مؤقتة مفكوكة لمشاركتها مع تطبيق آخر (تُحذف من
  /// الكاش عند القفل أو قبل أي تصدير جديد).
  Future<String?> exportToTemp(String id) async {
    final item = itemById(id);
    if (item == null) return null;
    final bytes = await readItemBytes(id);
    if (bytes == null) return null;
    await clearExportTemp();
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}/thalab_vault2_export');
    if (!await dir.exists()) await dir.create(recursive: true);
    var safe = item.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    if (safe.isEmpty || safe == '.' || safe == '..') safe = 'thalab_file';
    // حد اسم الملف في أغلب الأنظمة 255 بايت؛ نقصّ مع إبقاء الامتداد.
    if (safe.length > 120) {
      final dot = safe.lastIndexOf('.');
      final ext = dot > 0 && safe.length - dot <= 10 ? safe.substring(dot) : '';
      safe = '${safe.substring(0, 120 - ext.length)}$ext';
    }
    final f = File('${dir.path}/$safe');
    await f.writeAsBytes(bytes, flush: true);
    return f.path;
  }

  /// يكتب نصًا (ظرف التصدير المشفر) في ملف مؤقت للمشاركة.
  Future<String?> exportTextToTemp(String text, String fileName) async {
    await clearExportTemp();
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}/thalab_vault2_export');
    if (!await dir.exists()) await dir.create(recursive: true);
    final f = File('${dir.path}/$fileName');
    await f.writeAsString(text, flush: true);
    return f.path;
  }

  Future<void> clearExportTemp() async {
    try {
      final base = await getTemporaryDirectory();
      final dir = Directory('${base.path}/thalab_vault2_export');
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('pocket clear export: $e');
    }
  }

  // ------------------------------------------------- تصدير/استيراد مستقل
  /// تصدير مشفر مستقل اختياري: ظرف واحد بكلمة مرور يختارها
  /// المستخدم (نفس تشفير النسخة الاحتياطية القوي PBKDF2 310k +
  /// AES-256-GCM)، وحمولته موسومة `thalab-pocket-export` فلا تُقبل
  /// كنسخة احتياطية عامة ولا العكس. كلمة المرور لا تُحفظ؛ نسيانها
  /// يعني التصدير غير قابل للاستعادة. الجيب لا يدخل النسخة العامة
  /// أبدًا — هذا مساره الوحيد للخروج، وبطلب صريح فقط.
  Future<String> exportPocketEncrypted(String password) async {
    if (_key == null) throw Vault2Exception(vaultL10n().vaultLockedError);
    var binaryBytes = 0;
    final out = <Map<String, dynamic>>[];
    for (final item in items) {
      final j = item.toJson();
      if (item.isBinary) {
        final bytes = await readItemBytes(item.id);
        if (bytes == null) {
          throw Vault2Exception(vaultL10n().vaultFilePrepareFailed);
        }
        binaryBytes += bytes.length;
        if (binaryBytes > maxExportBinaryBytes) {
          throw Vault2Exception(vaultL10n().vaultFileTooBig);
        }
        j['bytesB64'] = base64Encode(bytes);
      }
      out.add(j);
    }
    final payload = jsonEncode(<String, dynamic>{
      'app': 'Thalab Super App',
      'format': 'thalab-pocket-export',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'items': out,
    });
    return BackupCrypto.encryptBackupJsonAsync(payload, password);
  }

  /// استيراد تصدير جيب مشفر إلى الجيب المفتوح: عناصر جديدة
  /// بمعرّفات جديدة (لا تصادم ملفات)، وأي فشل في المنتصف يرجع
  /// بالفهرس والملفات كما كانا. يُرجع عدد العناصر المستوردة.
  Future<int> importPocketEncrypted(String envelope, String password) async {
    final key = _key;
    if (key == null) throw Vault2Exception(vaultL10n().vaultLockedError);
    final plain = await BackupCrypto.decryptBackupJsonAsync(envelope, password);
    final decoded = jsonDecode(plain);
    if (decoded is! Map ||
        decoded['format'] != 'thalab-pocket-export' ||
        decoded['items'] is! List) {
      throw Vault2Exception(vaultL10n().vaultFilePrepareFailed);
    }
    final rawItems = decoded['items'] as List;
    // سقفا عدد وحجم: ظرف معدّل بآلاف العناصر الصغيرة كان يضخّم
    // الفهرس بلا حد رغم سقف حجم الظرف نفسه.
    if (rawItems.length > 10000) {
      throw Vault2Exception(vaultL10n().vaultFileTooBig);
    }
    final before = List<Vault2Item>.from(items);
    final writtenIds = <String>[];
    final imported = <Vault2Item>[];
    var binaryTotal = 0;
    try {
      for (final raw in rawItems) {
        if (raw is! Map) continue;
        final j = Map<String, dynamic>.from(raw);
        var item = Vault2Item.fromJson(j);
        if (item.id.isEmpty) continue;
        item = item.copyWith(id: _newId('x'));
        if (item.isBinary) {
          final b64 = j['bytesB64'];
          if (b64 is! String || b64.isEmpty) continue;
          final bytes = base64Decode(b64);
          if (bytes.length > maxFileBytes) continue;
          binaryTotal += bytes.length;
          if (binaryTotal > maxExportBinaryBytes) {
            throw Vault2Exception(vaultL10n().vaultFileTooBig);
          }
          final f = await _blobFile(item.id);
          await f.writeAsBytes(
            await Vault2Crypto.encryptBytesAsync(bytes, key),
            flush: true,
          );
          writtenIds.add(item.id);
          if (item.kind == Vault2Kind.photo) {
            final thumb = await _makeThumb(bytes);
            if (thumb != null) {
              final tf = await _thumbFile(item.id);
              await tf.writeAsBytes(
                Vault2Crypto.encryptBytes(thumb, key),
                flush: true,
              );
            }
          }
        }
        imported.add(item);
      }
      items = [...imported, ...items];
      if (!await saveIndex()) {
        throw Vault2Exception(vaultL10n().vaultIndexSaveFailedExplain);
      }
      return imported.length;
    } catch (e) {
      ErrorLog.instance.record(
        'vault: import failed, rolled back',
        StackTrace.current,
        kind: 'vault',
        where: 'vault:import-rollback',
        errorType: '${e.runtimeType}',
      );
      items = before;
      for (final id in writtenIds) {
        await _deleteBlobs(id);
      }
      notifyListeners();
      rethrow;
    }
  }

  // ------------------------------------------------------------ المسح
  /// مسح الجيب بالكامل: كل مفاتيحه وبصمته وملفاته ومواعيد إشعارات
  /// كبسولاته وبقايا القديمة وعلامات الترحيل الميتة — يصفّر كل شيء
  /// فيبدأ الجيب من إنشاء رقم جديد. إلغاء الإشعارات المجدولة نفسها
  /// مسؤولية الواجهة عبر خدمة الإشعارات (sync بقائمة فارغة).
  Future<void> wipe() {
    // إلغاء فوري لهجرة/لفّ بصمة/إكمال بصمة جارٍ قبل أن يبدأ
    // المسح المتسلسل، فلا يبعث أيٌّ منها ظرفًا أو ملفوفًا بعده.
    _maintenanceEpoch++;
    _generation++;
    return _serialized(_wipe);
  }

  Future<void> _wipe() async {
    final prefs = await _prefs;
    for (final k in <String>[
      kPinHash,
      kPinSalt,
      kKekSalt,
      kWrapped,
      kKekBundle,
      kKekBundleV3,
      kKekBundleV3Pending,
      kBioWrapped,
      kIndex,
      kIndexArchive,
      kFails,
      kLockUntil,
      kBio,
      kCredMethod,
      kCapsuleNotif,
      ..._deadMigrationKeys,
    ]) {
      await prefs.remove(k);
    }
    await purgeOldVaultRemnants();
    await clearKeyForBiometrics();
    await Vault2Keystore.deleteKeys();
    await clearExportTemp();
    try {
      final root = await _rootDir();
      if (await root.exists()) await root.delete(recursive: true);
    } catch (e) {
      debugPrint('pocket wipe dir: $e');
    }
    _generation++;
    _key = null;
    items = [];
    _thumbs.clear();
    notifyListeners();
  }

  // ------------------------------------------------------------ الصور المصغّرة
  static bool _looksLikeImage(String mime, String name) {
    if (mime.startsWith('image/')) return true;
    final lower = name.toLowerCase();
    for (final ext in const <String>[
      '.jpg',
      '.jpeg',
      '.png',
      '.webp',
      '.bmp',
      '.gif',
    ]) {
      if (lower.endsWith(ext)) return true;
    }
    return false;
  }

  static Future<Uint8List?> _makeThumb(Uint8List bytes) async {
    try {
      return await compute(_thumbJob, bytes);
    } catch (e) {
      debugPrint('pocket thumb: $e');
      return null;
    }
  }

  static Uint8List? _thumbJob(Uint8List bytes) {
    if (!imageWithinPixelBudget(bytes, maxPixels: 60000000)) return null;
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    var w = decoded.width;
    var h = decoded.height;
    if (w <= 0 || h <= 0) return null;
    const target = 420;
    if (w > target || h > target) {
      if (w >= h) {
        h = (h * target / w).round();
        w = target;
      } else {
        w = (w * target / h).round();
        h = target;
      }
    }
    final small = img.copyResize(decoded, width: w, height: h);
    return Uint8List.fromList(img.encodeJpg(small, quality: 72));
  }
}
