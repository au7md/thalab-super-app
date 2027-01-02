part of 'vault2_screen.dart';

/// قفل الجيب: تهيئة ورقم سري وبصمة ونسيان الرقم ومسح وتصدير/استيراد.
/// لا ترحيل من القديمة المحذوفة — بقاياها تُطهَّر عند أول فتح.
extension _Vault2LockPart on _Vault2ScreenState {
  Future<void> _init() async {
    // قراءة الحالة وموجّه البصمة أولًا: التطهير/الكنس كانا
    // قبلهما بمهلتين 10+15 ثانية، فالموجّه يتأخر عشرات
    // الثواني أو لا يظهر أبدًا إن رمى التطهير/انتهت مهلته
    // (الاستثناء كان يقفز فوق نداء البصمة كله). التنظيف
    // خلفي الآن بأخطائه وحده، والحالة تُقرأ فورًا.
    unawaited(() async {
      try {
        // بقايا ملف مشاركة مفكوك من جلسة قُتلت أثناء/بعد
        // المشاركة (M-06): تُكنس أولًا قبل أي كنس بطيء حتى
        // لا تسبقها مشاركة جديدة في هذه الجلسة.
        await _store.clearExportTemp().timeout(const Duration(seconds: 5));
      } catch (e) {
        debugPrint('pocket export sweep: $e');
      }
      try {
        await Vault2Picker.sweepStale().timeout(const Duration(seconds: 10));
      } catch (e) {
        debugPrint('pocket picker sweep: $e');
      }
      try {
        // حذف القديمة بأمر أحمد وبلا ترحيل: تطهير بلا قراءة.
        await Vault2Store.purgeOldVaultRemnants().timeout(
          const Duration(seconds: 15),
        );
      } catch (e) {
        debugPrint('pocket purge: $e');
      }
    }());
    try {
      final has = await _store.hasPin();
      final orphan = await _store.hasOrphanIndex();
      final bio = await _store.biometricEnabled();
      final fails = await _store.failCount();
      final until = await _store.lockUntil();
      final autoLock = await _store.autoLockMinutes();
      final method = await _store.credentialMethod();
      if (!mounted) return;
      _setState(() {
        _hasPin = has;
        _orphanIndex = orphan;
        _bioEnabled = bio;
        _autoLockMinutes = autoLock;
        _credMethod = method;
        _chosenMethod = method;
        // أول فتح: اختيار طريقة الرمز قبل أي إدخال.
        _choosingMethod = !has && !orphan;
        _fails = fails;
        _lockUntil = until;
        _ready = true;
      });
      _startTicker();
      // موجّه البصمة التلقائي بموافقة صريحة فقط (العلم مفعّل).
      // ملفوف قديم وحده لا يعني موافقة، فلا موجّه ولا تفعيل ضمني.
      if (has && bio && until == null) {
        // بعد أول إطار واستقرار الانتقال: موجّه أثناء انتقال
        // الشاشة يلغيه النظام بصمت فلا يظهر.
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 350));
          if (mounted && !_unlocked) _biometric();
        });
      }
    } catch (e) {
      debugPrint('pocket init: $e');
      if (mounted) _setState(() => _ready = true);
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    if (_lockUntil == null) return;
    var querying = false;
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (!mounted) {
        t.cancel();
        return;
      }
      // انتهاء القفل يُسأل عنه المخزن (مرساة رتيبة M-04) لا
      // ساعة الحائط: تقديم ساعة الجهاز كان يخفي العدّاد
      // والقفل سارٍ، وتأخيرها كان يبقيه معروضًا بعد انتهائه.
      if (querying) return;
      querying = true;
      try {
        final until = await _store.lockUntil();
        if (!mounted) return;
        _setState(() => _lockUntil = until);
        if (until == null) t.cancel();
      } finally {
        querying = false;
      }
    });
  }

  /// قراءة عدّاد المحاولات والقفل من المخزن بعد محاولة رقم:
  /// التسجيل والفرض داخل المخزن (M-03)، والواجهة تعرض فقط.
  /// يُرجع موعد انتهاء القفل إن بدأ/استمر.
  Future<DateTime?> _refreshAttemptLock() async {
    final fails = await _store.failCount();
    final until = await _store.lockUntil();
    if (!mounted) return until;
    _setState(() {
      _fails = fails;
      _lockUntil = until;
    });
    _startTicker();
    return until;
  }

  Future<void> _biometric({int attempt = 0}) async {
    final l10n = AppLocalizations.of(context);
    // حارس موافقة: بلا تفعيل صريح لا موجّه بصمة أبدًا، حتى لو
    // بقي ملفوف قديم في التخزين من إعداد سابق.
    if (!_bioEnabled || _authBusy) return;
    _authBusy = true;
    try {
      // المسار الطبيعي: بصمة مربوطة تشفيريًا بفك DEK نفسه
      // (CryptoObject داخل Keystore)، بلا DEK صريح في أي تخزين.
      if (await _store.hasBiometricWrapped()) {
        final opened = await _store.unlockWithBiometric(
          title: l10n.vaultTitle,
          subtitle: l10n.vaultBiometricReason,
          negativeButton: l10n.commonCancel,
        );
        if (opened && mounted) {
          Haptics.mediumImpact();
          _setState(() {
            _unlocked = true;
            _drawerOpen = false;
          });
          _armAutoLock();
          unawaited(
            _syncCapsuleReminders()
                .timeout(const Duration(seconds: 10), onTimeout: () {})
                .catchError((Object e) {
                  ErrorLog.recordSwallowed(
                    e,
                    where: 'vault:capsule-reminder-sync',
                  );
                }),
          );
        } else if (mounted) {
          _toast(l10n.vaultEnterPinToOpen);
        }
        return;
      }
      // انتقالي فقط: DEK صريح قديم قبل الهجرة، يُهاجر ويُحذف
      // عند أول نجاح داخل unlockWithStoredKey.
      final can =
          await _localAuth.canCheckBiometrics ||
          await _localAuth.isDeviceSupported();
      if (!can) return;
      // مهلة حتى للمسار الانتقالي: موجّه نظام لا يردّ لا يترك
      // _authBusy معلّقًا (فيعطّل قفل الخلفية) بلا نهاية.
      final ok = await _localAuth
          .authenticate(
            localizedReason: l10n.vaultBiometricReason,
            options: const AuthenticationOptions(
              biometricOnly: true,
              stickyAuth: true,
            ),
          )
          .timeout(const Duration(seconds: 90));
      if (ok && mounted) {
        final opened = await _store.unlockWithStoredKey();
        if (opened && mounted) {
          Haptics.mediumImpact();
          _setState(() {
            _unlocked = true;
            _drawerOpen = false;
          });
          _armAutoLock();
          unawaited(
            _syncCapsuleReminders()
                .timeout(const Duration(seconds: 10), onTimeout: () {})
                .catchError((Object e) {
                  ErrorLog.recordSwallowed(
                    e,
                    where: 'vault:capsule-reminder-sync',
                  );
                }),
          );
        } else if (mounted) {
          _toast(l10n.vaultEnterPinToOpen);
        }
      }
    } on TimeoutException {
      if (mounted) _toast(l10n.vaultEnterPinToOpen);
    } on Vault2KeystoreTimeoutException {
      // انشغال/مهلة موجّه (موجّه سابق يغلق، Keystore مشغول):
      // إعادة محاولة قصيرة مرتين قبل الاستسلام للرقم، فلا
      // تختفي البصمة من دخول كامل بسبب انشغال لحظي. إلغاء
      // المستخدم نفسه يرجع false بلا استثناء فلا إعادة فوقه.
      if (attempt < 2 && mounted && !_unlocked) {
        _authBusy = false;
        await Future<void>.delayed(const Duration(milliseconds: 900));
        if (mounted && !_unlocked) return _biometric(attempt: attempt + 1);
        return;
      }
      if (mounted) _toast(l10n.vaultEnterPinToOpen);
    } catch (e) {
      debugPrint('pocket biometric: $e');
    } finally {
      _authBusy = false;
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          margin: const EdgeInsets.fromLTRB(18, 0, 18, 16),
        ),
      );
  }

  // ------------------------------------------------------------- الرقم السري
  /// طول الرقم الجاري إدخاله حسب الطريقة (٤/٥/٦).
  int get _pinEntryLength =>
      (_changing || !_hasPin ? _chosenMethod : _credMethod).pinLength;

  Future<void> _onDigit(String d) async {
    if (_lockUntil != null || _busy) return;
    final length = _pinEntryLength;
    if (length == 0 || _entered.length >= length) return;
    Haptics.selectionClick();
    _setState(() => _entered += d);
    if (_entered.length < length) return;
    await _submitPin();
  }

  /// إرسال سر مكتمل من أي طريقة (رقم/نمط/نص).
  Future<void> _submitCredential(String secret) async {
    _entered = secret;
    await _submitPin();
  }

  Future<void> _submitPin() async {
    final l10n = AppLocalizations.of(context);
    final pin = _entered;
    // قفل أثناء الانتظار (خلفية/خمول) يبطل تطبيق النتيجة:
    // لا فتح ولا تغيير ولا دخول إعداد يحدث في الخلفية.
    final epoch = _lockEpoch;
    _setState(() {
      _entered = '';
      _busy = true;
    });
    try {
      if (_verifyingCurrent) {
        // التحقق الحالي محاولة رقم كاملة: المخزن يسجّل فشلها
        // ويحجبها أثناء القفل كالفتح العادي (M-03).
        final result = await _store.unlockDetailed(pin);
        if (epoch != _lockEpoch) {
          // قُفلت أثناء التحقق: النجاح لا يفتح باب التغيير
          // بعد العودة، والمخزن الذي فتحه التحقق يُقفل،
          // والفشل/الحجب المسجَّل في المخزن يُعرض عدّاده.
          if (result == Vault2UnlockResult.wrongPin ||
              result == Vault2UnlockResult.lockedOut) {
            await _refreshAttemptLock();
          }
          _store.lock();
          return;
        }
        final ok =
            result == Vault2UnlockResult.success ||
            result == Vault2UnlockResult.indexUnreadable;
        if (!ok) {
          Haptics.heavyImpact();
          final until = await _refreshAttemptLock();
          _toast(
            result == Vault2UnlockResult.lockedOut || until != null
                ? l10n.vaultTooManyAttempts
                : l10n.vaultCurrentPinWrong,
          );
          return;
        }
        _autoLockTimer?.cancel();
        _setState(() {
          _verifyingCurrent = false;
          _changing = true;
          _choosingMethod = true;
          _first = null;
          _entered = '';
          _unlocked = false;
        });
        return;
      }
      if (!_hasPin || _changing) {
        if (!Vault2Credential.isValid(_chosenMethod, pin)) {
          Haptics.heavyImpact();
          _toast(l10n.vaultCodeInvalidExplain);
          return;
        }
        if (Vault2Credential.isWeak(_chosenMethod, pin)) {
          _setState(() => _first = null);
          Haptics.heavyImpact();
          _toast(l10n.vaultCodeWeakExplain);
          return;
        }
        if (_first == null) {
          _setState(() => _first = pin);
          _toast(l10n.vaultCodeReenter);
          return;
        }
        if (_first != pin) {
          _setState(() => _first = null);
          Haptics.heavyImpact();
          _toast(l10n.vaultCodeMismatch);
          return;
        }
        // سقف كلي للواجهة: مهما علّق مسار داخلي يعود الزر
        // ورسالة المهلة بدل «جارٍ التحقق» بلا نهاية.
        final result = _changing
            ? await _store
                  .changePinDetailed(pin, method: _chosenMethod)
                  .timeout(const Duration(seconds: 90))
            : await _store
                  .setupDetailed(pin, method: _chosenMethod)
                  .timeout(const Duration(seconds: 90));
        if (epoch != _lockEpoch) {
          // أُنشئ/غُيّر الرمز ثم قُفلت الشاشة أثناء الانتظار:
          // لا دخول في الخلفية، والحالة تعرف أن خزنة صارت
          // موجودة بطريقتها فالعودة لشاشة قفلها لا للإعداد.
          if (result == Vault2SetupResult.success && mounted) {
            _setState(() {
              _hasPin = true;
              _credMethod = _chosenMethod;
            });
          }
          _store.lock();
          return;
        }
        if (result != Vault2SetupResult.success) {
          _setState(() => _first = null);
          Haptics.heavyImpact();
          _toast(switch (result) {
            Vault2SetupResult.weakPin => l10n.vaultCodeWeakExplain,
            Vault2SetupResult.invalidPin => l10n.vaultCodeInvalidExplain,
            Vault2SetupResult.alreadyExists => l10n.vaultAlreadyExistsExplain,
            Vault2SetupResult.orphanIndex => l10n.vaultOrphanBody,
            Vault2SetupResult.cryptoVerifyFailed =>
              l10n.vaultCryptoVerifyFailed,
            Vault2SetupResult.indexSaveFailed =>
              l10n.vaultIndexSaveFailedExplain,
            Vault2SetupResult.timeout => l10n.vaultTimeoutRetry,
            Vault2SetupResult.keystoreUnavailable =>
              l10n.vaultKeystoreUnavailable,
            _ => l10n.vaultSetupFailed,
          });
          if (result == Vault2SetupResult.orphanIndex && mounted) {
            _setState(() => _orphanIndex = true);
          }
          return;
        }
        final created = !_changing;
        _setState(() {
          _hasPin = true;
          _changing = false;
          _choosingMethod = false;
          _credMethod = _chosenMethod;
          _drawerOpen = false;
          _first = null;
          _unlocked = true;
        });
        _armAutoLock();
        Haptics.mediumImpact();
        _toast(created ? l10n.vaultCreated : l10n.vaultPinChanged);
        // لفّ البصمة ومزامنة الإشعارات في الخلفية: الدخول تم،
        // فلا يبقى «جارٍ التحقق» خلف Keystore/إشعارات بطيئة.
        if (_bioEnabled) {
          unawaited(
            _store.storeKeyForBiometrics().catchError((Object e) {
              ErrorLog.recordSwallowed(e, where: 'vault:biometric-key-store');
              return false;
            }),
          );
        } else if (created && _bioWanted) {
          // اختيار البصمة في شاشة الإعداد: تفعيل حقيقي بعد
          // الإنشاء، وفشله يظهر ولا يُعلَّم مفعّلًا بلا مفتاح.
          unawaited(_toggleBio());
        }
        unawaited(
          _syncCapsuleReminders()
              .timeout(const Duration(seconds: 10), onTimeout: () {})
              .catchError((Object e) {
                ErrorLog.recordSwallowed(
                  e,
                  where: 'vault:capsule-reminder-sync',
                );
              }),
        );
        return;
      }

      final unlockResult = await _store
          .unlockDetailed(pin)
          .timeout(
            const Duration(seconds: 90),
            onTimeout: () => _store.unlocked
                ? Vault2UnlockResult.success
                : Vault2UnlockResult.timeout,
          );
      if (epoch != _lockEpoch) {
        // قُفلت أثناء الفتح: النجاح لا يفتح في الخلفية،
        // والرقم الغلط المؤكد سجّل المخزن فشله بنفسه (M-03)
        // فلا يفلت من العدّاد بالخلفية؛ الواجهة تقرأ فقط.
        if (unlockResult == Vault2UnlockResult.wrongPin ||
            unlockResult == Vault2UnlockResult.lockedOut) {
          await _refreshAttemptLock();
        }
        _store.lock();
        return;
      }
      if (unlockResult == Vault2UnlockResult.success ||
          unlockResult == Vault2UnlockResult.indexUnreadable) {
        if (unlockResult == Vault2UnlockResult.indexUnreadable) {
          _toast(l10n.vaultIndexUnreadable);
        }
        Haptics.mediumImpact();
        _setState(() {
          _unlocked = true;
          _drawerOpen = false;
          _fails = 0;
          _lockUntil = null;
        });
        _armAutoLock();
        unawaited(
          _syncCapsuleReminders()
              .timeout(const Duration(seconds: 10), onTimeout: () {})
              .catchError((Object e) {
                ErrorLog.recordSwallowed(
                  e,
                  where: 'vault:capsule-reminder-sync',
                );
              }),
        );
        return;
      }
      Haptics.heavyImpact();
      // غير الرقم الغلط: سبب دقيق، بلا عدّاد ولا قفل محاولات.
      // المحجوب بقفل سارٍ يعرض القفل ويحدّث العدّاد التنازلي.
      if (unlockResult != Vault2UnlockResult.wrongPin) {
        if (unlockResult == Vault2UnlockResult.lockedOut) {
          await _refreshAttemptLock();
          _toast(l10n.vaultTooManyAttempts);
          return;
        }
        _toast(switch (unlockResult) {
          Vault2UnlockResult.keystoreUnavailable =>
            l10n.vaultKeystoreUnavailable,
          Vault2UnlockResult.corruptEnvelope => l10n.vaultCorruptEnvelope,
          Vault2UnlockResult.timeout => l10n.vaultTimeoutRetry,
          _ => l10n.vaultSetupFailed,
        });
        return;
      }
      // المخزن سجّل الفشل بنفسه؛ الواجهة تقرأ النتيجة فقط.
      final until = await _refreshAttemptLock();
      if (!mounted) return;
      final fails = _fails;
      if (until != null) {
        _toast(l10n.vaultTooManyAttempts);
      } else {
        _toast(l10n.vaultWrongPinAttempts(Vault2Store.maxFails - fails));
      }
    } on Vault2KeystoreTimeoutException {
      // لم يردّ Keystore في المهلة: ليست محاولة خاطئة فلا عدّاد
      // ولا قفل محاولات، ورسالة واضحة وعودة لمحاولة جديدة.
      // _first يُصفَّر حتى يعيد إنشاء الرقم من أوله نظيفًا.
      if (mounted) {
        _setState(() => _first = null);
        _toast(l10n.vaultTimeoutRetry);
      }
    } on TimeoutException {
      // إنشاء/فتح قد يكتمل في الخلفية بعد المهلة: حدّث الحالة
      // فلا تبقى الواجهة في وضع إنشاء فوق خزنة منشأة برقمه.
      final has = await _store.hasPin().catchError((Object e) {
        ErrorLog.recordSwallowed(e, where: 'vault:has-pin-recheck');
        return _hasPin;
      });
      if (epoch != _lockEpoch) {
        // قُفلت أثناء الانتظار: اكتمال خلفي لا يفتح الواجهة.
        if (mounted && has) _setState(() => _hasPin = true);
        _store.lock();
        return;
      }
      if (mounted) {
        _setState(() {
          _first = null;
          if (has) _hasPin = true;
          if (_store.unlocked) _unlocked = true;
        });
        _toast(_store.unlocked ? l10n.vaultCreated : l10n.vaultTimeoutRetry);
      }
    } catch (e) {
      // أي خطأ غير متوقع: رسالة وحالة قابلة للمحاولة بدل خطأ
      // غير مُمسك يترك المستخدم بلا تفسير.
      debugPrint('pocket pin submit: $e');
      if (mounted) {
        _setState(() => _first = null);
        _toast(l10n.vaultSetupFailed);
      }
    } finally {
      if (mounted) _setState(() => _busy = false);
    }
  }

  Future<void> _changePinFlow() async {
    final l10n = AppLocalizations.of(context);
    if (_credMethod != Vault2CredentialMethod.pin6) {
      // التحقق بالطريقة الحالية نفسها ثم اختيار طريقة جديدة.
      _autoLockTimer?.cancel();
      _setState(() {
        _verifyingCurrent = true;
        _first = null;
        _entered = '';
        _unlocked = false;
      });
      return;
    }
    final epoch = _lockEpoch;
    final current = await _askPin(l10n.vaultCurrentPinLabel, maxLength: 6);
    if (current == null || current.isEmpty) return;
    final Vault2UnlockResult result;
    try {
      result = await _store.unlockDetailed(current);
    } on Vault2KeystoreTimeoutException {
      _toast(l10n.vaultTimeoutRetry);
      return;
    } on TimeoutException {
      _toast(l10n.vaultTimeoutRetry);
      return;
    }
    if (epoch != _lockEpoch) {
      // قُفلت الخزنة والحوار/التحقق جارٍ: نجاحه لا يفتح باب
      // التغيير بعد العودة بلا تحقق جديد، والفشل/الحجب
      // المسجَّل في المخزن (M-03) يُعرض عدّاده.
      if (result == Vault2UnlockResult.wrongPin ||
          result == Vault2UnlockResult.lockedOut) {
        await _refreshAttemptLock();
      }
      _store.lock();
      return;
    }
    final ok =
        result == Vault2UnlockResult.success ||
        result == Vault2UnlockResult.indexUnreadable;
    if (!ok) {
      final until = await _refreshAttemptLock();
      _toast(
        result == Vault2UnlockResult.lockedOut || until != null
            ? l10n.vaultTooManyAttempts
            : l10n.vaultCurrentPinWrong,
      );
      return;
    }
    if (!mounted) return;
    _autoLockTimer?.cancel();
    _setState(() {
      _changing = true;
      _choosingMethod = true;
      _first = null;
      _entered = '';
      _unlocked = false;
    });
  }

  /// نسيان الرقم: تحذير صريح أن القفل نهائي، والمسار الوحيد مسح
  /// كل شيء والبدء برقم جديد — لا التفاف ولا استرجاع.
  Future<void> _forgotPinFlow() async {
    final l10n = AppLocalizations.of(context);
    final wipe = await _vaultConfirmDialog(
      context,
      icon: Icons.lock_reset_rounded,
      title: l10n.vaultForgotPin,
      body: l10n.vaultForgotPinBody,
      confirmLabel: l10n.vaultWipeAll,
      danger: true,
    );
    if (wipe) await _wipeFlow();
  }

  Future<void> _wipeFlow() async {
    final l10n = AppLocalizations.of(context);
    final ok = await _vaultConfirmDialog(
      context,
      icon: Icons.delete_forever_outlined,
      title: l10n.vaultWipeTitle,
      body: l10n.vaultWipeBody,
      confirmLabel: l10n.vaultWipeConfirm,
      danger: true,
    );
    if (ok != true) return;
    _autoLockTimer?.cancel();
    final wipeComplete = await _store.wipe();
    // إلغاء إشعارات الكبسولات المجدولة نفسها، لا مفاتيحها فقط.
    if (mounted) {
      await RafiqNotificationsService.instance.syncPocketCapsuleReminders(
        const {},
        title: l10n.vaultKindCapsule,
        body: l10n.vaultCapsuleOpen,
      );
    }
    if (!mounted) return;
    // مسح جزئي فاشل لا يُعلن نجاحًا: الحالة تُعاد قراءتها
    // من المخزن فلا تظهر شاشة إنشاء فوق بقايا قائمة.
    if (!wipeComplete) {
      _toast(l10n.vaultDeleteFailed);
      await _init();
      return;
    }
    _setState(() {
      _hasPin = false;
      _unlocked = false;
      _changing = false;
      _first = null;
      _entered = '';
      _fails = 0;
      _lockUntil = null;
      _bioEnabled = false;
      _bioWanted = false;
      _autoLockMinutes = 3;
      _credMethod = Vault2CredentialMethod.pin6;
      _chosenMethod = Vault2CredentialMethod.pin6;
      _choosingMethod = true;
      _drawerOpen = false;
      _tab = 0;
      _clearSearch();
    });
    _toast(l10n.vaultWiped);
  }

  Future<void> _toggleBio() async {
    final l10n = AppLocalizations.of(context);
    final v = !_bioEnabled;
    final bool ok;
    // موجّه لفّ التفعيل يُخفي النشاط لحظيًا: بلا حارس كان قفل
    // الخلفية يقفل الخزنة تحت الموجّه ويبطل جيل اللفّ فيفشل
    // التفعيل رغم نجاح البصمة.
    _authBusy = true;
    try {
      ok = await _store.setBiometricEnabled(
        v,
        promptTitle: l10n.vaultTitle,
        promptSubtitle: l10n.vaultBiometricReason,
        promptNegativeButton: l10n.commonCancel,
      );
    } catch (e) {
      debugPrint('pocket toggle biometric: $e');
      if (mounted) _toast(l10n.vaultSetupFailed);
      return;
    } finally {
      _authBusy = false;
    }
    if (!mounted) return;
    if (!ok) {
      // لفّ Keystore فشل: لا علم مفعّل بلا مفتاح فعلي.
      _toast(l10n.vaultSetupFailed);
      return;
    }
    _setState(() => _bioEnabled = v);
    _toast(v ? l10n.vaultBiometricEnabled : l10n.vaultBiometricDisabled);
  }

  Future<void> _deleteOrphanFlow() async {
    final l10n = AppLocalizations.of(context);
    final ok = await _vaultConfirmDialog(
      context,
      icon: Icons.key_off_outlined,
      title: l10n.vaultOrphanDeleteTitle,
      body: l10n.vaultOrphanDeleteBody,
      confirmLabel: l10n.vaultOrphanDelete,
      danger: true,
    );
    if (ok != true) return;
    await _store.deleteOrphanIndex();
    if (!mounted) return;
    _setState(() {
      _orphanIndex = false;
      _hasPin = false;
      _choosingMethod = true;
      _first = null;
      _entered = '';
    });
    _toast(l10n.vaultOrphanDeleted);
  }

  // ------------------------------------------- تصدير/استيراد مشفر مستقل
  /// كلمة مرور التصدير/الاستيراد (8+ عند الإنشاء، مع تأكيد).
  Future<String?> _askExportPassword({required bool confirm}) async {
    final l10n = AppLocalizations.of(context);
    final pass = TextEditingController();
    final again = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: ThalabPalette.card(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(l10n.backupPasswordLabel),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: pass,
                obscureText: true,
                autofocus: true,
                decoration: _vaultFieldDecoration(
                  ctx,
                  label: l10n.backupPasswordLabel,
                  hint: confirm ? l10n.backupPasswordHint : null,
                  prefixIcon: Icons.password_rounded,
                ),
              ),
              if (confirm) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: again,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: l10n.backupPasswordConfirmLabel,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.backupPasswordWarning,
                  style: TextStyle(
                    fontSize: 12,
                    color: ThalabPalette.muted(ctx),
                  ),
                ),
              ],
            ],
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          actions: [
            Row(
              children: [
                Expanded(
                  child: _vaultGhostButton(
                    ctx,
                    label: l10n.commonCancel,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _vaultPrimaryButton(
                    ctx,
                    label: l10n.vaultConfirm,
                    onPressed: () {
                      if (confirm && pass.text.length < 8) {
                        _toast(l10n.backupPasswordTooShort);
                        return;
                      }
                      if (confirm && pass.text != again.text) {
                        _toast(l10n.backupPasswordMismatch);
                        return;
                      }
                      Navigator.pop(ctx, pass.text);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    pass.dispose();
    again.dispose();
    return value;
  }

  Future<void> _exportFlow() async {
    final l10n = AppLocalizations.of(context);
    final password = await _askExportPassword(confirm: true);
    if (password == null || password.isEmpty || !mounted) return;
    _setState(() => _busy = true);
    try {
      final envelope = await _store.exportPocketEncrypted(password);
      final path = await _store.exportTextToTemp(
        envelope,
        'thalab-pocket-export.json',
      );
      if (path == null) {
        _toast(l10n.vaultFilePrepareFailed);
        return;
      }
      _pauseLock = true;
      try {
        await Share.shareXFiles([XFile(path)], subject: l10n.vaultTitle);
      } finally {
        _pauseLock = false;
        _armAutoLock();
      }
    } catch (e) {
      ErrorLog.instance.record(
        'vault export failed: $e',
        StackTrace.current,
        kind: 'vault',
        where: 'vault:export',
        errorType: '${e.runtimeType}',
      );
      if (mounted) _toast(l10n.vaultFilePrepareFailed);
    } finally {
      // ملف الظرف المؤقت لا يبقى في الكاش بعد المشاركة (M-06).
      await _store.clearExportTemp();
      if (mounted) _setState(() => _busy = false);
    }
  }

  Future<void> _importFlow() async {
    final l10n = AppLocalizations.of(context);
    _pauseLock = true;
    var picked = const <Vault2PickedFile>[];
    try {
      picked = await Vault2Picker.pick(
        imagesOnly: false,
        multiple: false,
        // ظرف التصدير المشفر سقفه 32M حرف base64 في BackupCrypto.
        maxBytes: 40 * 1024 * 1024,
      );
      if (picked.isEmpty || !mounted) return;
      final envelope = await File(picked.first.path).readAsString();
      if (!mounted) return;
      final password = await _askExportPassword(confirm: false);
      if (password == null || password.isEmpty || !mounted) return;
      _setState(() => _busy = true);
      final count = await _store.importPocketEncrypted(envelope, password);
      await _syncCapsuleReminders().timeout(
        const Duration(seconds: 10),
        onTimeout: () {},
      );
      if (mounted) _toast(l10n.vaultImportedCount(count));
    } on BackupCryptoException {
      if (mounted) _toast(l10n.vaultWrongPin);
    } catch (e) {
      ErrorLog.instance.record(
        'vault pocket import failed: $e',
        StackTrace.current,
        kind: 'vault',
        where: 'vault:pocket-import',
        errorType: '${e.runtimeType}',
      );
      if (mounted) {
        _toast(e is Vault2PickerException ? e.message : l10n.vaultImportFailed);
      }
    } finally {
      await Vault2Picker.cleanup(picked);
      _pauseLock = false;
      _armAutoLock();
      if (mounted) _setState(() => _busy = false);
    }
  }
}
