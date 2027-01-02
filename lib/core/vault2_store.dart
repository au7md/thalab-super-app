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
part 'vault2_store_setup.dart';
part 'vault2_store_setup_flow.dart';
part 'vault2_store_unlock.dart';
part 'vault2_store_unlock_flow.dart';
part 'vault2_store_keys.dart';
part 'vault2_store_items.dart';
part 'vault2_store_export.dart';
part 'vault2_store_wipe.dart';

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

  /// قفل محاولات سارٍ: الرقم لا يُختبر أصلًا ولا تُحسب المحاولة.
  lockedOut,
  timeout,
  keystoreUnavailable,
  corruptEnvelope,
  indexUnreadable,
  noVault,
}

/// «خزنة الثعلب السرية»: حسابات وملاحظات وملفات وكبسولات مشفّرة،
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

  /// موعد انتهاء قفل المحاولات بساعة الحائط: للعرض والتوافق
  /// مع قفل كتبه إصدار أقدم فقط، لا للفرض — تقديم ساعة الجهاز
  /// كان ينهي القفل فورًا وتأخيرها كان يلغيه كـ«قيمة تالفة»
  /// (M-04). الفرض بالمرساة الرتيبة أسفله.
  static const String kLockUntil = 'vault2_lock_until_ms';

  /// مرساة القفل الرتيبة: قراءة elapsedRealtime (منذ الإقلاع،
  /// شاملة النوم) لحظة بدء القفل وموعد انتهائه بها ومدته.
  /// تغيير ساعة الحائط لا يمسّها، ورجوعها عن المرساة يعني
  /// إعادة تشغيل فتُعاد المدة كاملة بدل تقصيرها. بادئة vault2_
  /// تُبقيها خارج النسخة الاحتياطية كسائر مفاتيح الخزنة.
  static const String kLockElapsedAnchorMs = 'vault2_lock_elapsed_anchor_ms';
  static const String kLockElapsedUntilMs = 'vault2_lock_elapsed_until_ms';
  static const String kLockDurationMs = 'vault2_lock_duration_ms';
  static const String kBio = 'vault2_biometric';

  /// مدة القفل التلقائي بالدقائق (تفضيل واجهة، ليس سرًّا).
  static const String kAutoLockMinutes = 'vault2_autolock_minutes';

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

  /// سقف مهلة قفل المحاولات (M-04): كان 30 ثانية × الجولات
  /// بسقف 5 دقائق، فتخمين PIN قصير يبقى سريعًا نسبيًا. الآن
  /// دقيقة تتضاعف كل 5 محاولات خاطئة إضافية (1، 2، 4، 8،
  /// 16) حتى سقف 30 دقيقة من المحاولة الثلاثين: بعدها كل
  /// محاولة خاطئة تعيد 30 دقيقة، فلا أكثر من محاولتين في
  /// الساعة، وهو أشدّ من قفل شاشة أندرويد المعتاد وأخفّ من
  /// قفل ساعة كاملة يعاقب صاحب الجهاز على نسيان عابر.
  static const Duration lockoutCap = Duration(minutes: 30);

  /// مهلة القفل بعد [fails] محاولة خاطئة متراكمة: صفر قبل
  /// [maxFails]، ثم الجدول الموثّق عند [lockoutCap].
  static Duration lockoutDurationForFails(int fails) {
    if (fails < maxFails) return Duration.zero;
    final rounds = fails ~/ maxFails;
    final minutes = 1 << (rounds - 1);
    return minutes >= lockoutCap.inMinutes
        ? lockoutCap
        : Duration(minutes: minutes);
  }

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

  /// تسلسل كتابات الفهرس وحدها: تعديلا عناصر متزامنان كانا
  /// يشفرّان ويكتبان بترتيب قد ينعكس، فتضيع إضافة أو يُبعث
  /// عنصر محذوف في الفهرس بعد حذف ملفاته فيصبح مكسورًا.
  Future<void> _indexTail = Future<void>.value();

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

  static String _newId(String prefix) =>
      '$prefix-${DateTime.now().millisecondsSinceEpoch}-${Vault2Crypto.randomBytes(4).map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';

  // ------------------------------------------------------------ الحالة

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

  Future<Vault2UnlockResult>? _unlockInFlight;
  String? _unlockInFlightPin;

  /// تطبيع أرقام عربية مشرقية/فارسية لآسكي: اختلاف لوحة
  /// مفاتيح الإنشاء عن الفتح لا يجعل الرقم الصحيح غلطًا.
  static String normalizePin(String pin) =>
      pin.replaceAllMapped(RegExp(r'[\u0660-\u0669\u06F0-\u06F9]'), (m) {
        final c = m.group(0)!.codeUnitAt(0);
        return '${c >= 0x06F0 ? c - 0x06F0 : c - 0x0660}';
      });

  /// خطّاف كتابة الملفات — للاختبارات فقط: بيسمح بمحاكاة فشل الكتابة/التحقق.
  /// الإنتاج بيسيبها null وبيستخدم [File.writeAsBytes] زي ما هو.
  @visibleForTesting
  static Future<void> Function(File file, Uint8List bytes)? debugWriteHook;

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
