part of 'vault2_store.dart';

// جزء من نفس مكتبة vault2_store.dart، فالدوال دي أعضاء في
// Vault2Store، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// فتح الخزنة: كلمة السر، التشخيص، والهجرة بعد الفتح.
/// اتقصّ من vault2_store.dart زي ما هو، بلا أي تغيير.

extension Vault2StoreUnlock on Vault2Store {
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

  /// فتح بنتيجة مميزة. محاولة ثانية أثناء فتح جارٍ تنضم له
  /// بدل أن تصطف خلفه في التسلسل فتتجاوز مهلة الواجهة وتُحسب
  /// فشلًا بينما الأولى تنجح في الخلفية.
  Future<Vault2UnlockResult> unlockDetailed(String rawPin) {
    final pin = Vault2Store.normalizePin(rawPin);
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
    // فرض القفل داخل المخزن (M-03): التأخير كان واجهة فقط،
    // والتحقق من الرقم الحالي عند تغييره بلا تسجيل فشل، فكل
    // مسار فتح بالرقم يمر هنا يُحجب أثناء القفل قبل اختبار
    // الرقم نفسه — حتى الصحيح — ولا تُحسب المحاولة المحجوبة.
    if (await lockUntil() != null) {
      return _diag(Vault2UnlockResult.lockedOut, 'locked_out');
    }
    var sawEnvelope = false;
    var sawCorrupt = false;
    var pepperOk = false;
    Object? v3Timeout;
    String? unavailableCode;
    var untested = false;
    Uint8List? recoveryDek;
    for (final bundleKey in const [
      Vault2Store.kKekBundleV3,
      Vault2Store.kKekBundleV3Pending,
    ]) {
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
      if (bundleKey == Vault2Store.kKekBundleV3Pending) {
        if (await prefs.setString(Vault2Store.kKekBundleV3, bundle.encode())) {
          await prefs.remove(Vault2Store.kKekBundleV3Pending);
        }
      } else {
        // مرحلي قديم برقم آخر لا يبقى صالحًا بجانب الرئيسي.
        await prefs.remove(Vault2Store.kKekBundleV3Pending);
      }
      await Vault2Store._deleteLegacyBundle(prefs);
      await _afterSuccessfulUnlock(prefs);
      return _diag(Vault2UnlockResult.success, 'v3_ok');
    }
    final bundle = Vault2Store._readKekBundle(prefs);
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
            if (prefs.getString(Vault2Store.kKekBundle) == null) {
              await Vault2Store._writeKekBundle(prefs, salt, wrapped);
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
      // كل ظرف اختُبر وفشل فك DEK: رقم غلط فعلًا وحده يُحسب،
      // والتسجيل هنا في المخزن لا في الواجهة (M-03).
      return _wrongPin(prefs);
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
    return _wrongPin(prefs);
  }

  /// رقم غلط مؤكد: يُسجَّل فشله في المخزن نفسه مرة واحدة لكل
  /// محاولة، أيًا كان المسار الذي وصل (فتح أو تحقق حالي).
  Future<Vault2UnlockResult> _wrongPin(SharedPreferences prefs) async {
    await _registerFail(prefs);
    return _diag(Vault2UnlockResult.wrongPin, 'wrong_pin');
  }
}
