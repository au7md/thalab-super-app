part of 'thalab_hub_service.dart';

/// الخزنة والأقفال والملاحظات — اتقصّت من thalab_hub_service.dart زي ما هي.
extension ThalabHubVault on ThalabHubService {
  Future<bool> unlockVault(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    Uint8List dek;
    final bundle = ThalabHubService._readVaultKekBundle(prefs);
    if (bundle != null) {
      final (salt, wrapped) = bundle;
      final kek = await VaultCrypto.deriveKeyAsync(pin, salt);
      final dekText = VaultCrypto.decryptText(wrapped, kek);
      final bytes = dekText == null ? null : VaultCrypto.b64ToBytes(dekText);
      if (bytes == null || bytes.length != VaultCrypto.keyLen) return false;
      dek = bytes;
    } else {
      // محتوى مشفّر موجود بلا مفتاح مغلّف = مفتاح مفقود؛ إنشاء مفتاح
      // جديد فوقه يدمّره نهائيًا. نرفض الفتح ولا نكتب أي شيء.
      // النص العادي القديم يُرحَّل بالمفتاح الجديد بأمان؛ الخطر فقط
      // لو المحتوى مشفّر أصلًا بمفتاح مفقود.
      final hasEncryptedContent =
          VaultCrypto.isEncrypted(prefs.getString(ThalabHubService._kNotes)) ||
              VaultCrypto.isEncrypted(prefs.getString(ThalabHubService._kCapsules));
      if (hasEncryptedContent) return false;
      dek = VaultCrypto.randomBytes(VaultCrypto.keyLen);
      final newSalt = VaultCrypto.newSalt();
      final kek = await VaultCrypto.deriveKeyAsync(pin, newSalt);
      await ThalabHubService._writeVaultKekBundle(
        prefs,
        newSalt,
        VaultCrypto.encryptText(VaultCrypto.bytesToB64(dek), kek),
      );
    }
    final okNotes = await _loadNotesWith(dek, prefs);
    final okCaps = await _loadCapsulesWith(dek, prefs);
    if (!okNotes || !okCaps) return false;
    _vaultKey = dek;
    vaultNoteCount = notes.length;
    vaultCapsuleCount = timeCapsules.length;
    await prefs.setInt('vault_notes_count', vaultNoteCount);
    await prefs.setInt('vault_capsules_count', vaultCapsuleCount);
    _notify();
    return true;
  }

  Future<bool> rewrapVault(String newPin) async {
    final key = _vaultKey;
    if (key == null || ThalabHubService.isWeakVaultPin(newPin)) return false;
    final prefs = await SharedPreferences.getInstance();
    final newSalt = VaultCrypto.newSalt();
    final kek = await VaultCrypto.deriveKeyAsync(newPin, newSalt);
    final wrapped = VaultCrypto.encryptText(VaultCrypto.bytesToB64(key), kek);
    if (VaultCrypto.decryptText(wrapped, kek) != VaultCrypto.bytesToB64(key)) {
      return false;
    }
    await ThalabHubService._writeVaultKekBundle(prefs, newSalt, wrapped);
    return true;
  }

  Future<bool> setVaultPin(
    String pin,
    String pinSalt,
    String pinHash,
  ) async {
    // تعيين/تغيير فقط: الرقم الضعيف المكرّر مرفوض قبل أي كتابة،
    // فلا تتغيّر حالة الخزنة الحالية عند الرفض.
    if (ThalabHubService.isWeakVaultPin(pin)) return false;
    final prefs = await SharedPreferences.getInstance();
    final Uint8List dek;
    if (_vaultKey != null) {
      dek = _vaultKey!;
    } else {
      final bundle = ThalabHubService._readVaultKekBundle(prefs);
      if (bundle != null) {
        final kek = await VaultCrypto.deriveKeyAsync(pin, bundle.$1);
        final dekText = VaultCrypto.decryptText(bundle.$2, kek);
        final bytes = dekText == null ? null : VaultCrypto.b64ToBytes(dekText);
        if (bytes == null || bytes.length != VaultCrypto.keyLen) {
          return false;
        }
        dek = bytes;
      } else {
        final hasEncryptedContent =
            VaultCrypto.isEncrypted(prefs.getString(ThalabHubService._kNotes)) ||
                VaultCrypto.isEncrypted(prefs.getString(ThalabHubService._kCapsules));
        if (hasEncryptedContent) return false;
        dek = VaultCrypto.randomBytes(VaultCrypto.keyLen);
      }
    }
    final newSalt = VaultCrypto.newSalt();
    final kek = await VaultCrypto.deriveKeyAsync(pin, newSalt);
    final wrapped = VaultCrypto.encryptText(VaultCrypto.bytesToB64(dek), kek);
    if (VaultCrypto.decryptText(wrapped, kek) != VaultCrypto.bytesToB64(dek)) {
      return false;
    }
    await ThalabHubService._writeVaultKekBundle(
      prefs,
      newSalt,
      wrapped,
      pinSalt: pinSalt,
      pinHash: pinHash,
    );
    final okNotes = await _loadNotesWith(dek, prefs);
    final okCaps = await _loadCapsulesWith(dek, prefs);
    if (!okNotes || !okCaps) return false;
    _vaultKey = dek;
    vaultNoteCount = notes.length;
    vaultCapsuleCount = timeCapsules.length;
    await prefs.setInt('vault_notes_count', vaultNoteCount);
    await prefs.setInt('vault_capsules_count', vaultCapsuleCount);
    _notify();
    return true;
  }

  void lockVault() {
    _vaultKey = null;
    notes = [];
    timeCapsules = [];
    _notify();
  }

  Future<void> storeVaultKeyForBiometrics() async {
    final key = _vaultKey;
    if (key == null) return;
    try {
      const storage = FlutterSecureStorage();
      await storage.write(
        key: ThalabHubService._kSecureDek,
        value: VaultCrypto.bytesToB64(key),
      );
    } catch (e) {
      debugPrint('vault secure store: $e');
    }
  }

  Future<void> clearVaultKeyForBiometrics() async {
    try {
      const storage = FlutterSecureStorage();
      await storage.delete(key: ThalabHubService._kSecureDek);
    } catch (e) {
      debugPrint('vault secure clear: $e');
    }
  }

  Future<bool> unlockWithStoredKey() async {
    try {
      const storage = FlutterSecureStorage();
      final v = await storage.read(key: ThalabHubService._kSecureDek);
      if (v == null) return false;
      final dek = VaultCrypto.b64ToBytes(v);
      if (dek == null || dek.length != VaultCrypto.keyLen) return false;
      final prefs = await SharedPreferences.getInstance();
      final okNotes = await _loadNotesWith(dek, prefs);
      final okCaps = await _loadCapsulesWith(dek, prefs);
      if (!okNotes || !okCaps) return false;
      _vaultKey = dek;
      vaultNoteCount = notes.length;
      vaultCapsuleCount = timeCapsules.length;
      await prefs.setInt('vault_notes_count', vaultNoteCount);
      await prefs.setInt('vault_capsules_count', vaultCapsuleCount);
      _notify();
      return true;
    } catch (e) {
      debugPrint('vault secure read: $e');
      return false;
    }
  }

  Future<bool> _loadNotesWith(Uint8List key, SharedPreferences prefs) async {
    final raw = prefs.getString(ThalabHubService._kNotes);
    if (raw == null || raw.isEmpty) {
      notes = [];
      return true;
    }
    if (VaultCrypto.isEncrypted(raw)) {
      final plain = VaultCrypto.decryptText(raw, key);
      if (plain == null) return false;
      final parsed = List<Map<String, dynamic>>.from(jsonDecode(plain));
      notes = _dropExpired(parsed);
      if (notes.length != parsed.length) {
        await prefs.setString(
          ThalabHubService._kNotes,
          VaultCrypto.encryptText(jsonEncode(notes), key),
        );
      }
      return true;
    }
    // ترحيل من النص العادي القديم: نشفّر ثم نتحقق قبل أن نطمئن.
    final parsed = List<Map<String, dynamic>>.from(jsonDecode(raw));
    final filtered = _dropExpired(parsed);
    final enc = VaultCrypto.encryptText(jsonEncode(filtered), key);
    if (VaultCrypto.decryptText(enc, key) == null) return false;
    await prefs.setString(ThalabHubService._kNotes, enc);
    notes = filtered;
    return true;
  }

  Future<bool> _loadCapsulesWith(Uint8List key, SharedPreferences prefs) async {
    final raw = prefs.getString(ThalabHubService._kCapsules);
    if (raw == null || raw.isEmpty) {
      timeCapsules = [];
      return true;
    }
    if (VaultCrypto.isEncrypted(raw)) {
      final plain = VaultCrypto.decryptText(raw, key);
      if (plain == null) return false;
      timeCapsules = List<Map<String, dynamic>>.from(jsonDecode(plain));
      return true;
    }
    final parsed = List<Map<String, dynamic>>.from(jsonDecode(raw));
    final enc = VaultCrypto.encryptText(jsonEncode(parsed), key);
    if (VaultCrypto.decryptText(enc, key) == null) return false;
    await prefs.setString(ThalabHubService._kCapsules, enc);
    timeCapsules = parsed;
    return true;
  }

  List<Map<String, dynamic>> _dropExpired(List<Map<String, dynamic>> parsed) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    return parsed.where((n) {
      final exp = n['expiresAtMs'] as int?;
      return exp == null || exp > nowMs;
    }).toList();
  }

  Future<void> _saveNotes(SharedPreferences prefs) async {
    final key = _vaultKey;
    if (key == null) {
      debugPrint('vault save skipped: locked');
      return;
    }
    await prefs.setString(
      ThalabHubService._kNotes,
      VaultCrypto.encryptText(jsonEncode(notes), key),
    );
    vaultNoteCount = notes.length;
    await prefs.setInt('vault_notes_count', vaultNoteCount);
  }

  Future<void> _saveCapsules(SharedPreferences prefs) async {
    final key = _vaultKey;
    if (key == null) {
      debugPrint('vault save skipped: locked');
      return;
    }
    await prefs.setString(
      ThalabHubService._kCapsules,
      VaultCrypto.encryptText(jsonEncode(timeCapsules), key),
    );
    vaultCapsuleCount = timeCapsules.length;
    await prefs.setInt('vault_capsules_count', vaultCapsuleCount);
  }

  Future<void> addNote(
    String title,
    String body, {
    String? tag,
    bool pinned = false,
    bool isSecretAccount = false,
    String? secretUser,
    String? secretPass,
    int? expiresInHours,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final note = <String, dynamic>{
      'id': '${now.millisecondsSinceEpoch}',
      'title': title.trim().isEmpty ? _l10n.hubQuickNoteTitle : title.trim(),
      'body': body.trim(),
      'tag': tag ?? _l10n.hubTagPersonal,
      'pinned': pinned,
      'isSecretAccount': isSecretAccount,
      'secretUser': secretUser ?? '',
      'secretPass': secretPass ?? '',
      'date': '${now.year}/${now.month}/${now.day}',
      if (expiresInHours != null && expiresInHours > 0)
        'expiresAtMs':
            now.add(Duration(hours: expiresInHours)).millisecondsSinceEpoch,
    };
    notes.insert(0, note);
    await _saveNotes(prefs);
    _notify();
  }

  Future<bool> updateNote(
    String id,
    String title,
    String body, {
    String? tag,
    bool isSecretAccount = false,
    String? secretUser,
    String? secretPass,
    int? expiresInHours,
  }) async {
    final i = notes.indexWhere((n) => '${n['id']}' == id);
    if (i < 0) return false;
    final prefs = await SharedPreferences.getInstance();
    final old = notes[i];
    final now = DateTime.now();
    final updated = <String, dynamic>{
      ...old,
      'title': title.trim().isEmpty ? _l10n.hubQuickNoteTitle : title.trim(),
      'body': body.trim(),
      'tag': tag ?? _l10n.hubTagPersonal,
      'isSecretAccount': isSecretAccount,
      'secretUser': secretUser ?? '',
      'secretPass': secretPass ?? '',
      'editedAt': '${now.year}/${now.month}/${now.day}',
    };
    updated.remove('expiresAtMs');
    if (expiresInHours != null && expiresInHours > 0) {
      updated['expiresAtMs'] =
          now.add(Duration(hours: expiresInHours)).millisecondsSinceEpoch;
    }
    notes[i] = updated;
    await _saveNotes(prefs);
    _notify();
    return true;
  }

  Future<void> wipeVault() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(ThalabHubService._kNotes);
    await prefs.remove(ThalabHubService._kCapsules);
    await prefs.remove(ThalabHubService._kDekSalt);
    await prefs.remove(ThalabHubService._kDekWrapped);
    await prefs.remove('vault_notes_count');
    await prefs.remove('vault_capsules_count');
    vaultNoteCount = 0;
    vaultCapsuleCount = 0;
    await clearVaultKeyForBiometrics();
    _vaultKey = null;
    notes = [];
    timeCapsules = [];
    _notify();
  }

  Future<void> toggleNotePin(int index) async {
    final prefs = await SharedPreferences.getInstance();
    notes[index]['pinned'] = !(notes[index]['pinned'] == true);
    await _saveNotes(prefs);
    _notify();
  }

  Future<void> removeNote(int index) async {
    final prefs = await SharedPreferences.getInstance();
    notes.removeAt(index);
    await _saveNotes(prefs);
    _notify();
  }

  Future<void> addTimeCapsule({
    required String title,
    required String message,
    required DateTime unlockDate,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    timeCapsules.insert(0, {
      'id': '${now.millisecondsSinceEpoch}',
      'title':
          title.trim().isEmpty ? _l10n.hubFutureMessageTitle : title.trim(),
      'message': message.trim(),
      'createdAt': '${now.year}/${now.month}/${now.day}',
      'unlockAtMs': unlockDate.millisecondsSinceEpoch,
      'unlockDateStr':
          '${unlockDate.year}/${unlockDate.month}/${unlockDate.day}',
    });
    await _saveCapsules(prefs);
    _notify();
  }

  Future<void> removeTimeCapsule(int index) async {
    final prefs = await SharedPreferences.getInstance();
    timeCapsules.removeAt(index);
    await _saveCapsules(prefs);
    _notify();
  }
}
