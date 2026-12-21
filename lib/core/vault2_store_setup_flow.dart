part of 'vault2_store.dart';

// جزء من نفس مكتبة vault2_store.dart، فالدوال دي أعضاء في
// Vault2Store، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// إنشاء الخزنة (PIN) والتحقق من صحة الإعداد.
/// اتقصّ من vault2_store.dart زي ما هو، بلا أي تغيير.

extension Vault2StoreSetupFlow on Vault2Store {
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
      if (ok) await prefs.setBool(Vault2Store.kBio, true);
      return ok;
    }
    // إبطال لفّ بصمة خلفي جارٍ حتى لا يبعث ملفوفًا بعد الإيقاف.
    _generation++;
    await prefs.setBool(Vault2Store.kBio, false);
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
    final pin = Vault2Store.normalizePin(rawPin);
    if (!Vault2Credential.isValid(method, pin)) {
      return Vault2SetupResult.invalidPin;
    }
    if (Vault2Credential.isWeak(method, pin)) {
      return Vault2SetupResult.weakPin;
    }
    final prefs = await _prefs;
    if (Vault2Store._hasAnyBundle(prefs)) {
      return Vault2SetupResult.alreadyExists;
    }
    // فهرس محتوى موجود بلا مفتاح مغلّف = محتوى حقيقي فقد
    // مفتاحه؛ إنشاء مفتاح جديد فوقه يمسحه نهائيًا، فنرفض بدل
    // التدمير الصامت. الفهرس الفارغ وحده أثر إنشاء انقطع،
    // فيُزال ويُعاد الإنشاء بنفس الرقم بلا فقد أي محتوى.
    final existingIndex = prefs.getString(Vault2Store.kIndex);
    if (existingIndex != null && existingIndex.isNotEmpty) {
      if (!Vault2Store._isEmptyIndexBlob(existingIndex)) {
        return Vault2SetupResult.orphanIndex;
      }
      await prefs.remove(Vault2Store.kIndex);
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
      v3Ok = await Vault2Store._writeV3Bundle(prefs, pin, dek);
      if (!v3Ok && !await Vault2Store._writeLegacyBundle(prefs, pin, dek)) {
        return Vault2SetupResult.indexSaveFailed;
      }
    } on Vault2KeystoreUnavailableException {
      await prefs.remove(Vault2Store.kKekBundleV3Pending);
      return Vault2SetupResult.keystoreUnavailable;
    } on Vault2KeystoreTimeoutException {
      await prefs.remove(Vault2Store.kKekBundleV3Pending);
      return Vault2SetupResult.timeout;
    } on TimeoutException {
      await prefs.remove(Vault2Store.kKekBundleV3Pending);
      return Vault2SetupResult.timeout;
    }
    // تحقق أن الظرف وصل التخزين فعلًا قبل إعلان النجاح:
    // كتابة prefs غير مُثبّتة كانت تعني خزنة تختفي عند الإغلاق.
    await prefs.reload();
    if (!Vault2Store._hasAnyBundle(prefs)) {
      return Vault2SetupResult.indexSaveFailed;
    }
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
    await prefs.setString(Vault2Store.kCredMethod, method.storageValue);
    await prefs.setInt(Vault2Store.kFails, 0);
    await prefs.remove(Vault2Store.kLockUntil);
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
    await completer.future.timeout(
      Vault2Store.cleanupWaitBudget,
      onTimeout: () {},
    );
  }
}
