#!/usr/bin/env python3
"""Encrypt vault notes and time capsules at rest.

Key = PBKDF2-HMAC-SHA256(pin, salt) -> AES-256-GCM (see lib/core/vault_crypto.dart).
Legacy plaintext is migrated in place on the first unlock after the update, and
the write is verified before the plaintext copy in memory is dropped.
"""
import sys

HUB = 'lib/core/thalab_hub_service.dart'
SCREEN = 'lib/features/more/vault/vault_screen.dart'
PUBSPEC = 'pubspec.yaml'


def sub(path, old, new, count=1):
    s = open(path, encoding='utf-8').read()
    n = s.count(old)
    if n != count:
        print('FAIL %s: expected %d occurrence(s), found %d for %r' % (path, count, n, old[:80]))
        sys.exit(1)
    open(path, 'w', encoding='utf-8').write(s.replace(old, new))


# ------------------------------------------------------------------ pubspec
sub(PUBSPEC, "  image: ^4.2.0\n",
    "  image: ^4.2.0\n  pointycastle: ^3.9.1\n  flutter_secure_storage: ^9.2.2\n")

# ---------------------------------------------------------------------- hub
sub(HUB, "import 'dart:convert';\n\nimport 'package:flutter/foundation.dart';\nimport 'package:shared_preferences/shared_preferences.dart';\n",
    "import 'dart:convert';\nimport 'dart:typed_data';\n\nimport 'package:flutter/foundation.dart';\nimport 'package:flutter_secure_storage/flutter_secure_storage.dart';\nimport 'package:shared_preferences/shared_preferences.dart';\n\nimport 'vault_crypto.dart';\n")

sub(HUB, """  List<Map<String, dynamic>> notes = [];
  List<Map<String, dynamic>> timeCapsules = [];
""", """  List<Map<String, dynamic>> notes = [];
  List<Map<String, dynamic>> timeCapsules = [];

  // --- تشفير محتوى الخزنة على الجهاز ---
  static const String _kNotes = 'thalab_vault_notes_json';
  static const String _kCapsules = 'thalab_time_capsules_json';
  static const String _kDekSalt = 'vault_dek_salt_v1';
  static const String _kDekWrapped = 'vault_dek_wrapped_v1';
  static const String _kSecureDek = 'thalab_vault_dek_v1';

  Uint8List? _vaultKey;

  /// هل الخزنة مفتوحة الآن (المفتاح في الذاكرة)؟
  bool get vaultUnlocked => _vaultKey != null;

  /// فتح الخزنة بالرقم السري: يفك المفتاح ثم يقرأ الملاحظات والكبسولات.
  /// أول مرة بعد التحديث ينشئ مفتاحاً ويرحّل المحتوى القديم بلا فقد.
  Future<bool> unlockVault(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    Uint8List dek;
    final wrapped = prefs.getString(_kDekWrapped);
    final salt = prefs.getString(_kDekSalt);
    if (wrapped != null && salt != null) {
      final kek = VaultCrypto.deriveKey(pin, salt);
      final dekText = VaultCrypto.decryptText(wrapped, kek);
      final bytes = dekText == null ? null : VaultCrypto.b64ToBytes(dekText);
      if (bytes == null || bytes.length != VaultCrypto.keyLen) return false;
      dek = bytes;
    } else {
      dek = VaultCrypto.randomBytes(VaultCrypto.keyLen);
      final newSalt = VaultCrypto.newSalt();
      final kek = VaultCrypto.deriveKey(pin, newSalt);
      await prefs.setString(_kDekSalt, newSalt);
      await prefs.setString(
        _kDekWrapped,
        VaultCrypto.encryptText(VaultCrypto.bytesToB64(dek), kek),
      );
    }
    final okNotes = await _loadNotesWith(dek, prefs);
    final okCaps = await _loadCapsulesWith(dek, prefs);
    if (!okNotes || !okCaps) return false;
    _vaultKey = dek;
    notifyListeners();
    return true;
  }

  /// إعادة لفّ المفتاح برقم سري جديد (تغيير الرقم بدون فقد أي ملاحظة).
  Future<bool> rewrapVault(String newPin) async {
    final key = _vaultKey;
    if (key == null) return false;
    final prefs = await SharedPreferences.getInstance();
    final newSalt = VaultCrypto.newSalt();
    final kek = VaultCrypto.deriveKey(newPin, newSalt);
    await prefs.setString(_kDekSalt, newSalt);
    await prefs.setString(
      _kDekWrapped,
      VaultCrypto.encryptText(VaultCrypto.bytesToB64(key), kek),
    );
    return true;
  }

  /// قفل الخزنة: المفتاح والمحتوى يخرجان من الذاكرة.
  void lockVault() {
    _vaultKey = null;
    notes = [];
    timeCapsules = [];
    notifyListeners();
  }

  /// حفظ مفتاح الخزنة في التخزين الآمن (Android Keystore) لفتح البصمة.
  Future<void> storeVaultKeyForBiometrics() async {
    final key = _vaultKey;
    if (key == null) return;
    try {
      const storage = FlutterSecureStorage();
      await storage.write(
        key: _kSecureDek,
        value: VaultCrypto.bytesToB64(key),
      );
    } catch (e) {
      debugPrint('vault secure store: $e');
    }
  }

  /// حذف مفتاح البصمة (عند إيقاف البصمة أو تغيير الرقم).
  Future<void> clearVaultKeyForBiometrics() async {
    try {
      const storage = FlutterSecureStorage();
      await storage.delete(key: _kSecureDek);
    } catch (e) {
      debugPrint('vault secure clear: $e');
    }
  }

  /// فتح الخزنة بعد نجاح البصمة، بلا رقم سري.
  Future<bool> unlockWithStoredKey() async {
    try {
      const storage = FlutterSecureStorage();
      final v = await storage.read(key: _kSecureDek);
      if (v == null) return false;
      final dek = VaultCrypto.b64ToBytes(v);
      if (dek == null || dek.length != VaultCrypto.keyLen) return false;
      final prefs = await SharedPreferences.getInstance();
      final okNotes = await _loadNotesWith(dek, prefs);
      final okCaps = await _loadCapsulesWith(dek, prefs);
      if (!okNotes || !okCaps) return false;
      _vaultKey = dek;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('vault secure read: $e');
      return false;
    }
  }

  /// يقرأ الملاحظات ويفك تشفيرها، ويرحّل النص القديم مرة واحدة.
  Future<bool> _loadNotesWith(Uint8List key, SharedPreferences prefs) async {
    final raw = prefs.getString(_kNotes);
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
          _kNotes,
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
    await prefs.setString(_kNotes, enc);
    notes = filtered;
    return true;
  }

  Future<bool> _loadCapsulesWith(Uint8List key, SharedPreferences prefs) async {
    final raw = prefs.getString(_kCapsules);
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
    await prefs.setString(_kCapsules, enc);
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

  /// يحفظ الملاحظات مشفّرة. لا يكتب أبداً نصاً عادياً.
  Future<void> _saveNotes(SharedPreferences prefs) async {
    final key = _vaultKey;
    if (key == null) {
      debugPrint('vault save skipped: locked');
      return;
    }
    await prefs.setString(
      _kNotes,
      VaultCrypto.encryptText(jsonEncode(notes), key),
    );
  }

  Future<void> _saveCapsules(SharedPreferences prefs) async {
    final key = _vaultKey;
    if (key == null) {
      debugPrint('vault save skipped: locked');
      return;
    }
    await prefs.setString(
      _kCapsules,
      VaultCrypto.encryptText(jsonEncode(timeCapsules), key),
    );
  }
""")

# load: notes/capsules only through the key
sub(HUB, """    // الملاحظات (مع حذف المنتهية صلاحيتها)
    final rawNotes = prefs.getString('thalab_vault_notes_json');
    if (rawNotes != null && rawNotes.isNotEmpty) {
      final parsed = List<Map<String, dynamic>>.from(jsonDecode(rawNotes));
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      notes = parsed.where((n) {
        final exp = n['expiresAtMs'] as int?;
        return exp == null || exp > nowMs;
      }).toList();
      if (notes.length != parsed.length) {
        await prefs.setString('thalab_vault_notes_json', jsonEncode(notes));
      }
    }

    // كبسولات الزمن
    final rawCapsules = prefs.getString('thalab_time_capsules_json');
    if (rawCapsules != null && rawCapsules.isNotEmpty) {
      timeCapsules = List<Map<String, dynamic>>.from(jsonDecode(rawCapsules));
    }
""", """    // الملاحظات وكبسولات الزمن مشفّرة على الجهاز: لا تُقرأ إلا بعد فتح الخزنة.
    final key = _vaultKey;
    if (key == null) {
      notes = [];
      timeCapsules = [];
    } else {
      await _loadNotesWith(key, prefs);
      await _loadCapsulesWith(key, prefs);
    }
""")

# save sites
sub(HUB, "    notes.insert(0, note);\n    await prefs.setString('thalab_vault_notes_json', jsonEncode(notes));\n",
    "    notes.insert(0, note);\n    await _saveNotes(prefs);\n")
sub(HUB, "    notes[index]['pinned'] = !(notes[index]['pinned'] == true);\n    await prefs.setString('thalab_vault_notes_json', jsonEncode(notes));\n",
    "    notes[index]['pinned'] = !(notes[index]['pinned'] == true);\n    await _saveNotes(prefs);\n")
sub(HUB, "    notes.removeAt(index);\n    await prefs.setString('thalab_vault_notes_json', jsonEncode(notes));\n",
    "    notes.removeAt(index);\n    await _saveNotes(prefs);\n")
sub(HUB, """    await prefs.setString(
      'thalab_time_capsules_json',
      jsonEncode(timeCapsules),
    );
    notifyListeners();
  }

  Future<void> removeTimeCapsule(int index) async {
    final prefs = await SharedPreferences.getInstance();
    timeCapsules.removeAt(index);
    await prefs.setString(
      'thalab_time_capsules_json',
      jsonEncode(timeCapsules),
    );
    notifyListeners();
  }""", """    await _saveCapsules(prefs);
    notifyListeners();
  }

  Future<void> removeTimeCapsule(int index) async {
    final prefs = await SharedPreferences.getInstance();
    timeCapsules.removeAt(index);
    await _saveCapsules(prefs);
    notifyListeners();
  }""")

# export: never silently drop the vault
sub(HUB, "      'notes': notes,\n      'timeCapsules': timeCapsules,\n",
    "      'vaultLocked': !vaultUnlocked,\n      if (vaultUnlocked) 'notes': notes,\n      if (vaultUnlocked) 'timeCapsules': timeCapsules,\n")

# import: only into an unlocked vault, always encrypted
sub(HUB, """      if (decoded['notes'] is List) {
        await prefs.setString(
          'thalab_vault_notes_json',
          jsonEncode(decoded['notes']),
        );
      }
      if (decoded['timeCapsules'] is List) {
        await prefs.setString(
          'thalab_time_capsules_json',
          jsonEncode(decoded['timeCapsules']),
        );
      }""", """      if (decoded['notes'] is List && vaultUnlocked) {
        notes = List<Map<String, dynamic>>.from(decoded['notes']);
        await _saveNotes(prefs);
      }
      if (decoded['timeCapsules'] is List && vaultUnlocked) {
        timeCapsules =
            List<Map<String, dynamic>>.from(decoded['timeCapsules']);
        await _saveCapsules(prefs);
      }""")

# ------------------------------------------------------------- vault screen
# lock on background: drop the key too
sub(SCREEN, """      if (_unlocked && mounted) setState(() => _unlocked = false);""",
    """      if (_unlocked && mounted) {
        setState(() => _unlocked = false);
        _hub.lockVault();
      }""")

# biometric: use the stored key
sub(SCREEN, """      if (ok && mounted) {
        Haptics.mediumImpact();
        setState(() => _unlocked = true);
      }""", """      if (ok && mounted) {
        final opened = await _hub.unlockWithStoredKey();
        if (opened && mounted) {
          Haptics.mediumImpact();
          setState(() => _unlocked = true);
        } else if (mounted) {
          _toast('اكتب الرقم السري لفتح الملاحظات المشفّرة');
        }
      }""")

# first-time pin creation: create the key as well
sub(SCREEN, """      } else if (_firstPinForCreate == pin) {
        await _storePin(pin);
        setState(() {
          _hasPin = true;
          _firstPinForCreate = null;
          _unlocked = true;
        });
        _toast('تم تعيين الرقم السري للخزنة ✓');""",
    """      } else if (_firstPinForCreate == pin) {
        final keptKey = _hub.vaultUnlocked;
        await _storePin(pin);
        final opened =
            keptKey ? await _hub.rewrapVault(pin) : await _hub.unlockVault(pin);
        if (!opened) {
          Haptics.heavyImpact();
          _toast('تعذّر تجهيز تشفير الخزنة، حاول مرة أخرى');
          return;
        }
        if (_bioEnabled) await _hub.storeVaultKeyForBiometrics();
        setState(() {
          _hasPin = true;
          _firstPinForCreate = null;
          _unlocked = true;
        });
        _toast('تم تعيين الرقم السري للخزنة ✓');""")

# unlock by pin
sub(SCREEN, """    if (await _verifyStored(pin)) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kFails, 0);
      setState(() {
        _fails = 0;
        _unlocked = true;
      });
      return;
    }""", """    if (await _verifyStored(pin)) {
      final opened = await _hub.unlockVault(pin);
      if (!opened) {
        Haptics.heavyImpact();
        _toast('تعذّر فتح المحتوى المشفّر. لم يُحذف شيء، حاول مرة أخرى.');
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kFails, 0);
      if (_bioEnabled) await _hub.storeVaultKeyForBiometrics();
      setState(() {
        _fails = 0;
        _unlocked = true;
      });
      return;
    }""")

# biometric toggle keeps the stored key in sync
sub(SCREEN, """    setState(() => _bioEnabled = !_bioEnabled);
    await prefs.setBool(_kBio, _bioEnabled);
    _toast(_bioEnabled ? 'تم تفعيل الفتح بالبصمة ✓' : 'تم إيقاف الفتح بالبصمة');""",
    """    setState(() => _bioEnabled = !_bioEnabled);
    await prefs.setBool(_kBio, _bioEnabled);
    if (_bioEnabled) {
      await _hub.storeVaultKeyForBiometrics();
    } else {
      await _hub.clearVaultKeyForBiometrics();
    }
    _toast(_bioEnabled ? 'تم تفعيل الفتح بالبصمة ✓' : 'تم إيقاف الفتح بالبصمة');""")

# pin reset copy stays true: notes are kept, the key is re-wrapped
sub(SCREEN, """          'سيُحذف الرقم الحالي وتقدر تضع رقماً جديداً. ملاحظاتك وكبسولاتك لا تتأثر.',""",
    """          'سيُحذف الرقم الحالي وتقدر تضع رقماً جديداً. ملاحظاتك وكبسولاتك لا تتأثر: المفتاح يُعاد لفّه على الرقم الجديد.',""")

print('patched: pubspec, hub, vault screen')
