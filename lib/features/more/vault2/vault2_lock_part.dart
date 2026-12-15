part of 'vault2_screen.dart';

/// قفل الخزنة: تهيئة ورقم سري وبصمة ونقل من الخزنة القديمة.
///
/// تقسيم ملفات فقط (phase4-batch4): نفس الحالة والمنطق حرفيًا،
/// بلا أي تغيير سلوك — الامتداد على حالة الشاشة نفسها.
extension _Vault2LockPart on _Vault2ScreenState {
  Future<void> _init() async {
    await Vault2Picker.sweepStale();
    await _hub.init();
    final prefs = await SharedPreferences.getInstance();
    final has = await _store.hasPin();
    final orphan = await _store.hasOrphanIndex();
    final bio = await _store.biometricEnabled();
    final fails = await _store.failCount();
    final until = await _store.lockUntil();
    final legacy = prefs.getInt(_kOldNotesCount) ?? 0;
    final legacyCaps = prefs.getInt(_kOldCapsCount) ?? 0;
    if (!mounted) return;
    _setState(() {
      _hasPin = has;
      _orphanIndex = orphan;
      _bioEnabled = bio;
      _fails = fails;
      _lockUntil = until;
      _legacyCount = legacy;
      _legacyCapsCount = legacyCaps;
      _ready = true;
    });
    _startTicker();
    if (has && bio && until == null) _biometric();
  }

  void _startTicker() {
    _ticker?.cancel();
    if (_lockUntil == null) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_lockUntil != null && DateTime.now().isAfter(_lockUntil!)) {
        _setState(() => _lockUntil = null);
        t.cancel();
      } else {
        _setState(() {});
      }
    });
  }

  Future<void> _biometric() async {
    final l10n = AppLocalizations.of(context);
    if (_authBusy) return;
    _authBusy = true;
    try {
      final can = await _localAuth.canCheckBiometrics ||
          await _localAuth.isDeviceSupported();
      if (!can) return;
      final ok = await _localAuth.authenticate(
        localizedReason: l10n.vaultBiometricReason,
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      if (ok && mounted) {
        final opened = await _store.unlockWithStoredKey();
        if (opened && mounted) {
          Haptics.mediumImpact();
          _setState(() => _unlocked = true);
          await _maybeOfferMigration();
        } else if (mounted) {
          _toast(l10n.vaultEnterPinToOpen);
        }
      }
    } catch (e) {
      debugPrint('vault2 biometric: $e');
    } finally {
      _authBusy = false;
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  // ------------------------------------------------------------- الرقم السري
  Future<void> _onDigit(String d) async {
    if (_lockUntil != null || _busy) return;
    if (_entered.length >= Vault2Pin.length) return;
    Haptics.selectionClick();
    _setState(() => _entered += d);
    if (_entered.length < Vault2Pin.length) return;
    await _submitPin();
  }

  Future<void> _submitPin() async {
    final l10n = AppLocalizations.of(context);
    final pin = _entered;
    _setState(() {
      _entered = '';
      _busy = true;
    });
    try {
      if (!_hasPin || _changing) {
        // رفض فوري مع شرح قبل طلب التأكيد، لا بعد إدخالين.
        if (!Vault2Pin.isValid(pin)) {
          Haptics.heavyImpact();
          _toast(l10n.vaultPinInvalidExplain);
          return;
        }
        if (Vault2Pin.isWeak(pin)) {
          _setState(() => _first = null);
          Haptics.heavyImpact();
          _toast(l10n.vaultPinWeakExplain);
          return;
        }
        if (_first == null) {
          _setState(() => _first = pin);
          _toast(l10n.vaultPinReenter);
          return;
        }
        if (_first != pin) {
          _setState(() => _first = null);
          Haptics.heavyImpact();
          _toast(l10n.vaultPinMismatch);
          return;
        }
        final result = _changing
            ? await _store.changePinDetailed(pin)
            : await _store.setupDetailed(pin);
        if (result != Vault2SetupResult.success) {
          _setState(() => _first = null);
          Haptics.heavyImpact();
          _toast(switch (result) {
            Vault2SetupResult.weakPin => l10n.vaultPinWeakExplain,
            Vault2SetupResult.invalidPin => l10n.vaultPinInvalidExplain,
            Vault2SetupResult.alreadyExists => l10n.vaultAlreadyExistsExplain,
            Vault2SetupResult.orphanIndex => l10n.vaultOrphanBody,
            Vault2SetupResult.cryptoVerifyFailed =>
              l10n.vaultCryptoVerifyFailed,
            Vault2SetupResult.indexSaveFailed =>
              l10n.vaultIndexSaveFailedExplain,
            _ => l10n.vaultSetupFailed,
          });
          if (result == Vault2SetupResult.orphanIndex && mounted) {
            _setState(() => _orphanIndex = true);
          }
          return;
        }
        if (_bioEnabled) await _store.storeKeyForBiometrics();
        final created = !_changing;
        _setState(() {
          _hasPin = true;
          _changing = false;
          _first = null;
          _unlocked = true;
        });
        Haptics.mediumImpact();
        _toast(created ? l10n.vaultCreated : l10n.vaultPinChanged);
        if (created) await _maybeOfferMigration();
        return;
      }

      final ok = await _store.unlock(pin);
      if (ok) {
        Haptics.mediumImpact();
        _setState(() {
          _unlocked = true;
          _fails = 0;
          _lockUntil = null;
        });
        await _maybeOfferMigration();
        return;
      }
      Haptics.heavyImpact();
      final fails = await _store.registerFail();
      final until = await _store.lockUntil();
      if (!mounted) return;
      _setState(() {
        _fails = fails;
        _lockUntil = until;
      });
      _startTicker();
      if (until != null) {
        _toast(l10n.vaultTooManyAttempts);
      } else {
        _toast(l10n.vaultWrongPinAttempts(Vault2Store.maxFails - fails));
      }
    } finally {
      if (mounted) _setState(() => _busy = false);
    }
  }

  Future<void> _changePinFlow() async {
    final l10n = AppLocalizations.of(context);
    final current = await _askPin(l10n.vaultCurrentPinLabel, maxLength: 6);
    if (current == null || current.isEmpty) return;
    final ok = await _store.unlock(current);
    if (!ok) {
      _toast(l10n.vaultCurrentPinWrong);
      return;
    }
    if (!mounted) return;
    _setState(() {
      _changing = true;
      _first = null;
      _entered = '';
      _unlocked = false;
    });
    _toast(l10n.vaultNewPinLabel);
  }

  Future<void> _wipeFlow() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultWipeTitle),
        content: Text(l10n.vaultWipeBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: MoreSunny.ember),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.vaultWipeConfirm),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store.wipe();
    if (!mounted) return;
    _setState(() {
      _hasPin = false;
      _unlocked = false;
      _changing = false;
      _first = null;
      _entered = '';
      _fails = 0;
      _lockUntil = null;
      _bioEnabled = false;
      _tab = 0;
      _folder = '';
    });
    _toast(l10n.vaultWiped);
  }

  Future<void> _toggleBio() async {
    final l10n = AppLocalizations.of(context);
    final v = !_bioEnabled;
    _setState(() => _bioEnabled = v);
    await _store.setBiometricEnabled(v);
    _toast(v ? l10n.vaultBiometricEnabled : l10n.vaultBiometricDisabled);
  }

  Future<void> _deleteOrphanFlow() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultOrphanDeleteTitle),
        content: Text(l10n.vaultOrphanDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: MoreSunny.ember),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.vaultOrphanDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store.deleteOrphanIndex();
    if (!mounted) return;
    _setState(() {
      _orphanIndex = false;
      _hasPin = false;
      _first = null;
      _entered = '';
    });
    _toast(l10n.vaultOrphanDeleted);
  }

  // ------------------------------------------------------------- النقل من القديمة
  /// يعرض النقل مرة واحدة بعد الفتح، لو فيه محتوى قديم لسه ما اتنقلش.
  Future<void> _maybeOfferMigration() async {
    final l10n = AppLocalizations.of(context);
    if (_migrationOffered || !mounted) return;
    _migrationOffered = true;
    final prefs = await SharedPreferences.getInstance();
    final hasOld = prefs.getString(_kOldNotesJson) != null ||
        prefs.getString(_kOldCapsJson) != null;
    if (!hasOld) return;
    if (await _store.legacyMigrated()) return;
    final notes = prefs.getInt(_kOldNotesCount) ?? 0;
    final caps = prefs.getInt(_kOldCapsCount) ?? 0;
    if (notes == 0 && caps == 0) return;
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultLegacyMigrateTitle),
        content: Text(l10n.vaultLegacyOfferBody(notes, caps)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.vaultLater),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.vaultMigrateNow),
          ),
        ],
      ),
    );
    if (ok == true) await _migrateLegacyFlow();
  }

  /// نقل كل شيء: يفتح القديمة برقمها، يفك كل عنصر، يشفّره بالمفتاح الجديد،
  /// ويتحقق من كل عنصر بعد إعادة القراءة. لا يكتب ولا يحذف من القديمة.
  Future<void> _migrateLegacyFlow() async {
    final l10n = AppLocalizations.of(context);
    if (_busy) return;
    final prefs = await SharedPreferences.getInstance();
    final hash = prefs.getString(_kOldPinHash);
    final plain = prefs.getString(_kOldPlainPin);
    if (hash == null && plain == null) {
      _toast(l10n.vaultNoLegacy);
      return;
    }
    final pin = await _askPin(l10n.vaultLegacyPinLabel, maxLength: 4);
    if (pin == null || pin.isEmpty) return;

    var pinOk = false;
    if (hash != null) {
      pinOk = await PinHash.verifyAsync(
        pin,
        prefs.getString(_kOldPinSalt) ?? '',
        hash,
      );
    } else {
      pinOk = plain == pin;
    }
    if (!pinOk) {
      _toast(l10n.vaultLegacyPinWrong);
      return;
    }

    _setState(() => _busy = true);
    final wasOpen = _hub.vaultUnlocked;
    try {
      final opened = await _hub.unlockVault(pin);
      if (!opened) {
        _toast(l10n.vaultLegacyOpenFailed);
        return;
      }
      final notes = <Map<String, dynamic>>[
        for (final n in _hub.notes) Map<String, dynamic>.from(n),
      ];
      final caps = <Map<String, dynamic>>[
        for (final c in _hub.timeCapsules) Map<String, dynamic>.from(c),
      ];
      final report = await _store.migrateLegacy(notes: notes, capsules: caps);
      if (!wasOpen) _hub.lockVault();
      if (!mounted) return;
      _setState(() {
        _legacyCount = 0;
        _legacyCapsCount = 0;
      });
      await _showMigrationReport(report);
    } finally {
      if (mounted) _setState(() => _busy = false);
    }
  }

  Future<void> _showMigrationReport(Vault2MigrationReport r) async {
    final l10n = AppLocalizations.of(context);
    if (!mounted) return;
    final ok = r.ok;
    final body = ok
        ? l10n.vaultMigrationSuccessBody(
            r.verified,
            r.notesFound,
            r.capsulesFound,
          )
        : r.failures.isEmpty
            ? l10n.vaultMigrationFailureBody(
                r.error ?? l10n.vaultMigrationFailed,
                r.verified,
              )
            : l10n.vaultMigrationFailureBodyWithFailures(
                r.error ?? l10n.vaultMigrationFailed,
                r.verified,
                r.failed,
              );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          ok
              ? l10n.vaultMigrationSuccessTitle
              : l10n.vaultMigrationFailureTitle,
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(body),
              if (r.failures.isNotEmpty) ...[
                const SizedBox(height: 10),
                for (final f in r.failures.take(6))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('• $f', style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.vaultOk),
          ),
        ],
      ),
    );
  }

  /// فتح نسخة الخزنة القديمة الاحتياطية كما هي، من داخل الخزنة
  /// الموحّدة المفتوحة فقط. هذا هو المدخل الصريح الوحيد للقديمة:
  /// أي فتح افتراضي آخر لها يُحوَّل للموحّدة (توحيد الخزنة، Task C).
  Future<void> _openOldVault() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SecureNotesVaultScreen(legacyBackupAccess: true),
      ),
    );
    if (mounted) _setState(() {});
  }

  /// حذف نسخة الخزنة القديمة بعد ما يتأكد إن كل حاجة اتنقلت.
  Future<void> _deleteOldCopyFlow() async {
    final l10n = AppLocalizations.of(context);
    final migrated = await _store.legacyMigrated();
    final prefs = await SharedPreferences.getInstance();
    final notes = prefs.getInt(_kOldNotesCount) ?? 0;
    final caps = prefs.getInt(_kOldCapsCount) ?? 0;
    if (!mounted) return;
    if (!migrated) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.vaultNotYetTitle),
          content: Text(l10n.vaultDeleteLegacyBlockedBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.vaultOk),
            ),
          ],
        ),
      );
      return;
    }
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultDeleteLegacyTitle),
        content: Text(l10n.vaultDeleteLegacyBody(notes, caps)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.vaultKeepIt),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: MoreSunny.ember),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.vaultDeleteLegacyConfirm),
          ),
        ],
      ),
    );
    if (ok != true) return;
    for (final k in const <String>[
      _kOldNotesJson,
      _kOldCapsJson,
      _kOldDekSalt,
      _kOldDekWrapped,
      _kOldPinHash,
      _kOldPinSalt,
      _kOldPlainPin,
      _kOldNotesCount,
      _kOldCapsCount,
    ]) {
      await prefs.remove(k);
    }
    try {
      const storage = FlutterSecureStorage();
      await storage.delete(key: _kOldSecureDek);
    } catch (e) {
      debugPrint('old vault secure delete: $e');
    }
    _hub.lockVault();
    if (!mounted) return;
    _setState(() {
      _legacyCount = 0;
      _legacyCapsCount = 0;
    });
    _toast(l10n.vaultLegacyDeleted);
  }
}
