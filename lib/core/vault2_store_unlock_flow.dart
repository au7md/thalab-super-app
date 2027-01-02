part of 'vault2_store.dart';

// جزء من نفس مكتبة vault2_store.dart، فالدوال دي أعضاء في
// Vault2Store، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// فتح بالمفتاح المحفوظ أو بالبصمة، والقفل، وتغيير الـPIN، وعدّ المحاولات.
/// اتقصّ من vault2_store.dart زي ما هو، بلا أي تغيير.

extension Vault2StoreUnlockFlow on Vault2Store {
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
        await Vault2Store._writeV3Bundle(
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
            (pending.prefs.getString(Vault2Store.kKekBundleV3)?.isEmpty ??
                true)) {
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
    await prefs.setInt(Vault2Store.kFails, 0);
    await _clearAttemptLock(prefs);
    // التنظيف بميزانية انتظار: لفّ بصمة/حذف تخزين آمن بطيء
    // يكمل في الخلفية ولا يحبس دخولًا برقم صحيح، ويُعاد عند
    // الفتح الناجح التالي إن لم يتم.
    if (prefs.getBool(Vault2Store.kBio) == true) {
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
    await _sweepOrphanBlobs();
    notifyListeners();
  }

  /// يمسح هاش PIN القديم (SHA بسيط) من التثبيتات اللي اتعملت قبل
  /// التعديل. الحماية الحقيقية هي المفتاح المغلّف بـ PBKDF2 فقط.
  Future<void> _dropLegacyPinHash(SharedPreferences prefs) async {
    await prefs.remove(Vault2Store.kPinHash);
    await prefs.remove(Vault2Store.kPinSalt);
  }

  /// حذف DEK الصريح السابق من التخزين الآمن وحده، بلا مساس
  /// بملفوف البصمة الحالي.
  Future<void> _dropLegacySecureDek() =>
      Vault2Store._deleteSecureKey(Vault2Store.kSecureDek);

  /// فتح انتقالي بعد نجاح بصمة الواجهة القديمة: يقرأ DEK الصريح
  /// السابق مرة أخيرة ثم يهاجره فورًا للف المشروط بالبصمة
  /// ويحذف الصريح. المسار الطبيعي بعد الهجرة unlockWithBiometric.
  Future<bool> unlockWithStoredKey() =>
      _serialized(_unlockWithStoredKey, waitMaintenance: false);

  Future<bool> _unlockWithStoredKey() async {
    try {
      const storage = FlutterSecureStorage();
      final v = await storage
          .read(key: Vault2Store.kSecureDek)
          .timeout(Vault2Store._secureTimeout);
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
    return (prefs.getString(Vault2Store.kBioWrapped)?.isNotEmpty ?? false);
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
    final wrapped = prefs.getString(Vault2Store.kBioWrapped);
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
    final newPin = Vault2Store.normalizePin(rawNewPin);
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
        (prefs.getString(Vault2Store.kKekBundleV3)?.isNotEmpty ?? false) ||
        (prefs.getString(Vault2Store.kKekBundleV3Pending)?.isNotEmpty ?? false);
    // جيب v3 لا يرجع لـv1 أبدًا عند تغيير الرقم: فشل v3 يبقي
    // الرقم القديم عاملًا بدل تخفيض الحماية بصمت. والمهلة كذلك:
    // نتيجة مميزة قابلة للمحاولة، والقديم يبقى عاملًا (ومرحلي
    // مكتمل التحقق إن وُجد يبقى صالحًا بمعنى الانقطاع الموثّق).
    final bool ok;
    try {
      ok = hasV3
          ? await Vault2Store._writeV3Bundle(prefs, newPin, key)
          : await Vault2Store._writeV3Bundle(prefs, newPin, key) ||
                await Vault2Store._writeLegacyBundle(prefs, newPin, key);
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
    await prefs.setString(Vault2Store.kCredMethod, method.storageValue);
    if (prefs.getBool(Vault2Store.kBio) == true) {
      await _withinCleanupBudget(() async {
        await storeKeyForBiometrics();
      });
    }
    notifyListeners();
    return Vault2SetupResult.success;
  }

  /// تسجيل محاولة خاطئة داخل المخزن وحده (M-03): الواجهة
  /// تقرأ العداد والقفل ولا تسجّل بنفسها فلا يتضاعف العدّ.
  /// القفل بمرساة رتيبة وجدول متصاعد بسقف 30 دقيقة (M-04):
  /// تغيير ساعة الجهاز لا يقصّره.
  Future<int> _registerFail(SharedPreferences prefs) async {
    final fails = ((prefs.getInt(Vault2Store.kFails) ?? 0) + 1).clamp(0, 50);
    await prefs.setInt(Vault2Store.kFails, fails);
    final lock = Vault2Store.lockoutDurationForFails(fails);
    if (lock > Duration.zero) {
      await _anchorAttemptLock(
        prefs,
        lock.inMilliseconds,
        await Vault2Keystore.elapsedRealtimeMs(),
      );
    }
    return fails;
  }
}
