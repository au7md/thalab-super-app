import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'vault2_crypto.dart';
import 'vault2_models.dart';

/// خطأ مفهوم للمستخدم من داخل الخزنة الجديدة.
class Vault2Exception implements Exception {
  final String message;
  const Vault2Exception(this.message);

  @override
  String toString() => message;
}

/// نتيجة إنشاء/تغيير رقم الخزنة، مكتوبة النوع حتى تعرض الواجهة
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
}

/// خزنة الثعلب الجديدة: صور وملفات وملاحظات مشفّرة، مجلدات، ورقم سري من 6 أرقام.
///
/// مستقلّة تماماً عن الخزنة القديمة (ThalabHubService + vault_crypto):
/// - مفاتيح تخزين منفصلة (vault2_*) فلا يقرأ أو يكتب أي منهما في الآخر.
/// - مفتاح تشفير (DEK) خاص بها، ملفوف بالرقم السري الجديد.
/// - ملفات الصور والملفات مشفّرة على القرص داخل مجلد التطبيق.
/// أي فشل هنا لا يمسّ بيانات الخزنة القديمة، وأي فشل في الخزنة القديمة
/// لا يمنع فتح هذه.
class Vault2Store extends ChangeNotifier {
  Vault2Store._();
  static final Vault2Store instance = Vault2Store._();

  // --- مفاتيح التخزين (كلها مستقلة عن القديمة) ---
  static const String kPinHash = 'vault2_pin_hash';
  static const String kPinSalt = 'vault2_pin_salt';
  static const String kKekSalt = 'vault2_kek_salt';
  static const String kWrapped = 'vault2_dek_wrapped';

  /// الملح والمفتاح المغلّف في قيمة واحدة: كتابتهما مفتاحين منفصلين
  /// كانت نافذة فقد — انقطاع بينهما يترك ملحًا جديدًا مع مغلّف قديم
  /// فلا يفتح الرقم القديم ولا الجديد. الحزمة تُكتب أولًا دفعة واحدة،
  /// والمفاتيح القديمة تُحدَّث بعدها للتوافق مع الرجوع لإصدار أقدم.
  static const String kKekBundle = 'vault2_kek_bundle_v1';
  static const String kIndex = 'vault2_index_v1';
  static const String kFails = 'vault2_fail_count';
  static const String kLockUntil = 'vault2_lock_until_ms';
  static const String kBio = 'vault2_biometric';
  static const String kSecureDek = 'vault2_dek_secure';

  /// علامة أن كل ما في الخزنة القديمة اتنقل واتحقق منه.
  static const String kLegacyMigrated = 'vault2_legacy_migrated';
  static const String kLegacyNotesMigrated = 'vault2_legacy_notes_migrated';
  static const String kLegacyCapsMigrated = 'vault2_legacy_caps_migrated';

  static const int maxFails = 5;
  static const int maxFileBytes = 40 * 1024 * 1024; // 40 ميجا
  static const int _thumbCacheMax = 64;

  Uint8List? _key;
  List<Vault2Folder> folders = [];
  List<Vault2Item> items = [];
  final Map<String, Uint8List> _thumbs = {};

  bool get unlocked => _key != null;

  int get photoCount => items.where((i) => i.kind == Vault2Kind.photo).length;
  int get fileCount => items.where((i) => i.kind == Vault2Kind.file).length;
  int get noteCount => items.where((i) => i.kind == Vault2Kind.note).length;
  int get capsuleCount =>
      items.where((i) => i.kind == Vault2Kind.capsule).length;

  Vault2Item? itemById(String id) {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  Vault2Folder? folderById(String id) {
    for (final f in folders) {
      if (f.id == id) return f;
    }
    return null;
  }

  int itemsInFolder(String folderId) =>
      items.where((i) => i.folderId == folderId).length;

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  /// يقرأ (الملح، المغلّف) من الحزمة الذرية، أو من المفاتيح القديمة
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
      } catch (_) {
        // حزمة تالفة: نرجع للمفاتيح القديمة بدل القفل النهائي.
      }
    }
    final salt = prefs.getString(kKekSalt);
    final wrapped = prefs.getString(kWrapped);
    if (salt == null || wrapped == null) return null;
    return (salt, wrapped);
  }

  /// يكتب الحزمة الذرية أولًا، ثم المفاتيح القديمة للتوافق الرجعي.
  static Future<void> _writeKekBundle(
    SharedPreferences prefs,
    String salt,
    String wrapped,
  ) async {
    await prefs.setString(
      kKekBundle,
      jsonEncode(<String, String>{'salt': salt, 'wrapped': wrapped}),
    );
    await prefs.setString(kKekSalt, salt);
    await prefs.setString(kWrapped, wrapped);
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
  Future<bool> hasPin() async {
    final prefs = await _prefs;
    return _readKekBundle(prefs) != null;
  }

  /// فهرس محتوى موجود بلا حزمة مفاتيح: محتوى حقيقي فقد مفتاحه.
  Future<bool> hasOrphanIndex() async {
    final prefs = await _prefs;
    if (_readKekBundle(prefs) != null) return false;
    final idx = prefs.getString(kIndex);
    return idx != null && idx.isNotEmpty;
  }

  /// حذف صريح للفهرس اليتيم فقط، بعد تأكيد المستخدم في شاشة
  /// الاسترداد. لا يمس الخزنة القديمة ولا أي مفتاح آخر.
  Future<void> deleteOrphanIndex() async {
    if (!await hasOrphanIndex()) return;
    final prefs = await _prefs;
    await prefs.remove(kIndex);
    notifyListeners();
  }

  Future<DateTime?> lockUntil() async {
    final prefs = await _prefs;
    final ms = prefs.getInt(kLockUntil) ?? 0;
    if (ms <= DateTime.now().millisecondsSinceEpoch) return null;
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

  Future<void> setBiometricEnabled(bool on) async {
    final prefs = await _prefs;
    await prefs.setBool(kBio, on);
    if (on) {
      await storeKeyForBiometrics();
    } else {
      await clearKeyForBiometrics();
    }
  }

  // ------------------------------------------------------------ الإنشاء والفتح
  /// أول مرة: ينشئ مفتاحاً جديداً ويغلّفه بالرقم السري. لا يمسّ أي بيانات قديمة.
  Future<bool> setup(String pin) async =>
      await setupDetailed(pin) == Vault2SetupResult.success;

  Future<Vault2SetupResult> setupDetailed(String pin) async {
    if (!Vault2Pin.isValid(pin)) return Vault2SetupResult.invalidPin;
    if (Vault2Pin.isWeak(pin)) return Vault2SetupResult.weakPin;
    final prefs = await _prefs;
    if (_readKekBundle(prefs) != null) {
      return Vault2SetupResult.alreadyExists;
    }
    // فهرس موجود بلا مفتاح مغلّف = محتوى حقيقي فقد مفتاحه؛ إنشاء
    // مفتاح جديد فوقه يمسحه نهائيًا، فنرفض بدل التدمير الصامت.
    final existingIndex = prefs.getString(kIndex);
    if (existingIndex != null && existingIndex.isNotEmpty) {
      return Vault2SetupResult.orphanIndex;
    }

    final dek = Vault2Crypto.randomBytes(Vault2Crypto.keyLen);
    final kekSalt = Vault2Crypto.newSalt();
    final kek = await Vault2Crypto.deriveKeyAsync(pin, kekSalt);
    final dekB64 = Vault2Crypto.bytesToB64(dek);
    final wrapped = Vault2Crypto.encryptText(dekB64, kek);
    if (Vault2Crypto.decryptText(wrapped, kek) != dekB64) {
      return Vault2SetupResult.cryptoVerifyFailed;
    }

    _key = dek;
    folders = [];
    items = [];
    if (!await _saveIndex(prefs, dek)) {
      _key = null;
      return Vault2SetupResult.indexSaveFailed;
    }
    await _writeKekBundle(prefs, kekSalt, wrapped);
    await _dropLegacyPinHash(prefs);
    await prefs.setInt(kFails, 0);
    await prefs.remove(kLockUntil);
    notifyListeners();
    return Vault2SetupResult.success;
  }

  /// فتح بالرقم السري. يفشل بهدوء لو الرقم غلط (لا حذف ولا تعديل).
  Future<bool> unlock(String pin) async {
    final prefs = await _prefs;
    final bundle = _readKekBundle(prefs);
    if (bundle == null) return false;
    final (salt, wrapped) = bundle;
    final kek = await Vault2Crypto.deriveKeyAsync(pin, salt);
    final dekText = Vault2Crypto.decryptText(wrapped, kek);
    final dek = dekText == null ? null : Vault2Crypto.b64ToBytes(dekText);
    if (dek == null || dek.length != Vault2Crypto.keyLen) return false;
    if (!await _loadIndex(dek, prefs)) return false;
    _key = dek;
    if (prefs.getString(kKekBundle) == null) {
      await _writeKekBundle(prefs, salt, wrapped);
    }
    await _dropLegacyPinHash(prefs);
    await prefs.setInt(kFails, 0);
    await prefs.remove(kLockUntil);
    notifyListeners();
    return true;
  }

  /// يمسح هاش PIN القديم (SHA بسيط) من التثبيتات اللي اتعملت قبل التعديل.
  /// الحماية الحقيقية هي المفتاح المغلّف بـ PBKDF2 فقط.
  Future<void> _dropLegacyPinHash(SharedPreferences prefs) async {
    await prefs.remove(kPinHash);
    await prefs.remove(kPinSalt);
  }

  /// فتح بعد نجاح البصمة (المفتاح محفوظ في Keystore).
  Future<bool> unlockWithStoredKey() async {
    try {
      const storage = FlutterSecureStorage();
      final v = await storage.read(key: kSecureDek);
      if (v == null) return false;
      final dek = Vault2Crypto.b64ToBytes(v);
      if (dek == null || dek.length != Vault2Crypto.keyLen) return false;
      final prefs = await _prefs;
      if (!await _loadIndex(dek, prefs)) return false;
      _key = dek;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('vault2 secure read: $e');
      return false;
    }
  }

  void lock() {
    // أي نسخة مشاركة صريحة في الكاش تتمسح مع القفل، لا عند الفتح الجاي.
    clearExportTemp();
    _key = null;
    folders = [];
    items = [];
    _thumbs.clear();
    notifyListeners();
  }

  /// تغيير الرقم: يعيد لفّ نفس المفتاح برقم جديد، فلا يُعاد تشفير أي ملف.
  Future<bool> changePin(String newPin) async =>
      await changePinDetailed(newPin) == Vault2SetupResult.success;

  Future<Vault2SetupResult> changePinDetailed(String newPin) async {
    final key = _key;
    if (key == null) return Vault2SetupResult.locked;
    if (!Vault2Pin.isValid(newPin)) return Vault2SetupResult.invalidPin;
    if (Vault2Pin.isWeak(newPin)) return Vault2SetupResult.weakPin;
    final prefs = await _prefs;
    final salt = Vault2Crypto.newSalt();
    final kek = await Vault2Crypto.deriveKeyAsync(newPin, salt);
    final dekB64 = Vault2Crypto.bytesToB64(key);
    final wrapped = Vault2Crypto.encryptText(dekB64, kek);
    if (Vault2Crypto.decryptText(wrapped, kek) != dekB64) {
      return Vault2SetupResult.cryptoVerifyFailed;
    }
    await _writeKekBundle(prefs, salt, wrapped);
    await _dropLegacyPinHash(prefs);
    if (prefs.getBool(kBio) == true) await storeKeyForBiometrics();
    notifyListeners();
    return Vault2SetupResult.success;
  }

  /// تسجيل محاولة خاطئة؛ يُرجع عدد المحاولات الحالي.
  Future<int> registerFail() async {
    final prefs = await _prefs;
    final fails = (prefs.getInt(kFails) ?? 0) + 1;
    await prefs.setInt(kFails, fails);
    if (fails >= maxFails) {
      final rounds = fails ~/ maxFails;
      final until = DateTime.now().add(Duration(seconds: 30 * rounds));
      await prefs.setInt(kLockUntil, until.millisecondsSinceEpoch);
    }
    return fails;
  }

  Future<void> clearFails() async {
    final prefs = await _prefs;
    await prefs.setInt(kFails, 0);
    await prefs.remove(kLockUntil);
  }

  Future<void> storeKeyForBiometrics() async {
    final key = _key;
    if (key == null) return;
    try {
      const storage = FlutterSecureStorage();
      await storage.write(
        key: kSecureDek,
        value: Vault2Crypto.bytesToB64(key),
      );
    } catch (e) {
      debugPrint('vault2 secure store: $e');
    }
  }

  Future<void> clearKeyForBiometrics() async {
    try {
      const storage = FlutterSecureStorage();
      await storage.delete(key: kSecureDek);
    } catch (e) {
      debugPrint('vault2 secure clear: $e');
    }
  }

  // ------------------------------------------------------------ الفهرس
  Future<bool> _loadIndex(Uint8List key, SharedPreferences prefs) async {
    final raw = prefs.getString(kIndex);
    if (raw == null || raw.isEmpty) {
      folders = [];
      items = [];
      return true;
    }
    final plain = Vault2Crypto.decryptText(raw, key);
    if (plain == null) return false;
    final idx = Vault2Index.parse(plain);
    folders = idx.folders;
    items = idx.items;
    return true;
  }

  /// يكتب الفهرس مشفّراً، ويتحقق من إمكانية فكّه قبل الكتابة.
  Future<bool> _saveIndex(SharedPreferences prefs, Uint8List key) async {
    final plain = jsonEncode(
      Vault2Index(folders: folders, items: items).toJson(),
    );
    final enc = Vault2Crypto.encryptText(plain, key);
    if (Vault2Crypto.decryptText(enc, key) == null) return false;
    await prefs.setString(kIndex, enc);
    return true;
  }

  Future<bool> saveIndex() async {
    final key = _key;
    if (key == null) return false;
    final prefs = await _prefs;
    final ok = await _saveIndex(prefs, key);
    notifyListeners();
    return ok;
  }

  // ------------------------------------------------------------ المجلدات
  Future<Vault2Folder?> addFolder(String name) async {
    final n = name.trim();
    if (n.isEmpty) return null;
    if (_key == null) return null;
    final folder = Vault2Folder(
      id: _newId('f'),
      name: n,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    folders = [...folders, folder];
    if (!await saveIndex()) {
      folders = folders.where((f) => f.id != folder.id).toList();
      notifyListeners();
      return null;
    }
    return folder;
  }

  Future<bool> renameFolder(String id, String name) async {
    final n = name.trim();
    if (n.isEmpty) return false;
    final i = folders.indexWhere((f) => f.id == id);
    if (i < 0) return false;
    final before = folders[i];
    folders = [
      for (final f in folders) f.id == id ? f.copyWith(name: n) : f,
    ];
    if (!await saveIndex()) {
      folders = [
        for (final f in folders) f.id == id ? before : f,
      ];
      notifyListeners();
      return false;
    }
    return true;
  }

  /// حذف مجلد. افتراضياً عناصره تنتقل للجذر (لا حذف بيانات بالغلط).
  Future<bool> deleteFolder(String id, {bool deleteItems = false}) async {
    final beforeFolders = List<Vault2Folder>.from(folders);
    final beforeItems = List<Vault2Item>.from(items);
    final toDelete = items.where((i) => i.folderId == id).toList();
    folders = folders.where((f) => f.id != id).toList();
    items = [
      for (final i in items)
        if (i.folderId != id)
          i
        else if (!deleteItems)
          i.copyWith(folderId: '')
        else
          i,
    ];
    if (deleteItems) {
      items = items.where((i) => i.folderId != id).toList();
    }
    if (!await saveIndex()) {
      folders = beforeFolders;
      items = beforeItems;
      notifyListeners();
      return false;
    }
    if (deleteItems) {
      for (final i in toDelete) {
        await _deleteBlobs(i.id);
      }
    }
    return true;
  }

  // ------------------------------------------------------------ العناصر
  Future<Vault2Item> importBytes({
    required Uint8List bytes,
    required String name,
    String mime = '',
    String folderId = '',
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
    await file.writeAsBytes(
      Vault2Crypto.encryptBytes(bytes, key),
      flush: true,
    );
    // تحقق فعلي بعد الكتابة. للملفات الصغيرة نفكّ ونقارن الحجم فعلياً،
    // وللملفات الكبيرة نتحقق من طول المشفّر فقط حتى لا نستهلك ذاكرة مضاعفة.
    var verified = true;
    if (bytes.length <= 8 * 1024 * 1024) {
      Uint8List? check;
      try {
        check = Vault2Crypto.decryptBytes(await file.readAsBytes(), key);
      } catch (_) {
        check = null;
      }
      verified = check != null && check.length == bytes.length;
    } else {
      try {
        final size = await file.length();
        verified = size == bytes.length + Vault2Crypto.nonceLen + 16;
      } catch (_) {
        verified = false;
      }
    }
    if (!verified) {
      try {
        await file.delete();
      } catch (_) {}
      throw Vault2Exception(vaultL10n().vaultFileEncryptVerifyFailed);
    }

    var kind = Vault2Kind.file;
    if (preferPhoto || _looksLikeImage(mime, name)) {
      final thumb = await _makeThumb(bytes);
      if (thumb != null) {
        final tf = await _thumbFile(id);
        await tf.writeAsBytes(
          Vault2Crypto.encryptBytes(thumb, key),
          flush: true,
        );
        kind = Vault2Kind.photo;
      }
    }

    final item = Vault2Item(
      id: id,
      kind: kind,
      name: name.trim().isEmpty ? vaultL10n().vaultKindFile : name.trim(),
      folderId: folderId,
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

  Future<Vault2Item?> addNote(
    String title,
    String body, {
    String tag = vaultTagPersonalCode,
    String folderId = '',
    bool pinned = false,
  }) async {
    if (_key == null) return null;
    if (title.trim().isEmpty && body.trim().isEmpty) return null;
    final item = Vault2Item(
      id: _newId('n'),
      kind: Vault2Kind.note,
      name: title.trim().isEmpty ? vaultL10n().hubQuickNoteTitle : title.trim(),
      folderId: folderId,
      addedAtMs: DateTime.now().millisecondsSinceEpoch,
      text: body.trim(),
      tag: tag,
      pinned: pinned,
    );
    final before = List<Vault2Item>.from(items);
    items = [item, ...items];
    if (!await saveIndex()) {
      items = before;
      notifyListeners();
      return null;
    }
    return item;
  }

  /// كبسولة زمن: رسالة لنفسك تُفتح في تاريخ محدد.
  Future<Vault2Item?> addCapsule(
    String title,
    String body, {
    required int openAtMs,
    String folderId = '',
  }) async {
    if (_key == null) return null;
    if (title.trim().isEmpty && body.trim().isEmpty) return null;
    final item = Vault2Item(
      id: _newId('c'),
      kind: Vault2Kind.capsule,
      name: title.trim().isEmpty
          ? vaultL10n().hubFutureMessageTitle
          : title.trim(),
      folderId: folderId,
      addedAtMs: DateTime.now().millisecondsSinceEpoch,
      text: body.trim(),
      openAtMs: openAtMs,
    );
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
    String? folderId,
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
            folderId: folderId,
          )
        else
          x,
    ];
    if (!await saveIndex()) {
      items = [
        for (final x in items) x.id == id ? before : x,
      ];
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

  Future<bool> moveItem(String id, String folderId) async {
    final i = items.indexWhere((x) => x.id == id);
    if (i < 0) return false;
    final before = items[i];
    items = [
      for (final x in items) x.id == id ? x.copyWith(folderId: folderId) : x,
    ];
    if (!await saveIndex()) {
      items = [
        for (final x in items) x.id == id ? before : x,
      ];
      notifyListeners();
      return false;
    }
    return true;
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
      debugPrint('vault2 blob delete: $e');
    }
    try {
      final t = await _thumbFile(id);
      if (await t.exists()) await t.delete();
    } catch (e) {
      debugPrint('vault2 thumb delete: $e');
    }
  }

  /// بايتات العنصر بعد فك التشفير، أو null لو الملف تالف/مفقود.
  Future<Uint8List?> readItemBytes(String id) async {
    final key = _key;
    if (key == null) return null;
    try {
      final f = await _blobFile(id);
      if (!await f.exists()) return null;
      return Vault2Crypto.decryptBytes(await f.readAsBytes(), key);
    } catch (e) {
      debugPrint('vault2 read blob: $e');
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
      final plain = Vault2Crypto.decryptBytes(await f.readAsBytes(), key);
      if (plain == null) return null;
      if (_thumbs.length >= _thumbCacheMax) {
        _thumbs.remove(_thumbs.keys.first);
      }
      _thumbs[id] = plain;
      return plain;
    } catch (e) {
      debugPrint('vault2 read thumb: $e');
      return null;
    }
  }

  /// يكتب نسخة مؤقتة مفكوكة لمشاركتها مع تطبيق آخر (تُحذف من الكاش لاحقاً).
  Future<String?> exportToTemp(String id) async {
    final item = itemById(id);
    if (item == null) return null;
    final bytes = await readItemBytes(id);
    if (bytes == null) return null;
    // نسخة صريحة واحدة في الكاش في أي وقت: امسح أي تصدير سابق أولًا.
    await clearExportTemp();
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}/thalab_vault2_export');
    if (!await dir.exists()) await dir.create(recursive: true);
    final safe = item.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final f = File('${dir.path}/$safe');
    await f.writeAsBytes(bytes, flush: true);
    return f.path;
  }

  Future<void> clearExportTemp() async {
    try {
      final base = await getTemporaryDirectory();
      final dir = Directory('${base.path}/thalab_vault2_export');
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('vault2 clear export: $e');
    }
  }

  // ------------------------------------------------------------ الترحيل
  /// هل اتنقلت كل عناصر الخزنة القديمة واتحقق منها؟
  Future<bool> legacyMigrated() async {
    final prefs = await _prefs;
    return prefs.getBool(kLegacyMigrated) ?? false;
  }

  /// نسخ ملاحظات الخزنة القديمة فقط (يُبقى للتوافق مع الاستدعاءات القديمة).
  Future<int> copyLegacyNotes(List<Map<String, dynamic>> legacyNotes) async {
    final r = await migrateLegacy(notes: legacyNotes, capsules: const []);
    return r.saved ? r.verified : 0;
  }

  /// ينقل كل عناصر الخزنة القديمة (ملاحظات + كبسولات) إلى الخزنة الموحّدة.
  ///
  /// خطوات صارمة، وأي فشل فيها لا يترك أثراً:
  /// 1. يبني العناصر من المحتوى المفكوك أصلاً من الخزنة القديمة.
  /// 2. يشفّرها داخل الفهرس بمفتاح الخزنة الجديد ويكتبه.
  /// 3. يعيد قراءة الفهرس من التخزين ويفكّه بالمفتاح الجديد، ويقارن كل عنصر
  ///    (النوع، العنوان، النص، الوسم، التثبيت، موعد الكبسولة) بالأصل حرفياً.
  /// 4. لو أي عنصر اختلف أو ضاع: يرجع الفهرس كما كان، ولا يضع علامة النقل.
  /// 5. لا يكتب ولا يحذف أي مفتاح من مفاتيح الخزنة القديمة إطلاقاً.
  Future<Vault2MigrationReport> migrateLegacy({
    required List<Map<String, dynamic>> notes,
    required List<Map<String, dynamic>> capsules,
  }) async {
    final key = _key;
    if (key == null) {
      return Vault2MigrationReport(
        saved: false,
        error: vaultL10n().vaultLockedError,
      );
    }
    final fresh = pendingLegacyItems(
      notes: notes,
      capsules: capsules,
      current: items,
    );
    final notesCount = fresh.where((i) => i.kind == Vault2Kind.note).length;
    final capsCount = fresh.where((i) => i.kind == Vault2Kind.capsule).length;
    if (fresh.isEmpty) {
      // مفيش جديد: لو القديمة فاضية أو كله متنقل قبل كده، نختم بالنقل.
      await _markMigrated(notesCount: 0, capsCount: 0);
      return const Vault2MigrationReport(saved: true);
    }

    final before = List<Vault2Item>.from(items);
    items = [...fresh, ...items];
    final prefs = await _prefs;
    if (!await _saveIndex(prefs, key)) {
      items = before;
      notifyListeners();
      return Vault2MigrationReport(
        saved: false,
        error: vaultL10n().vaultMigrationSaveIndexFailed,
      );
    }

    // التحقق: قراءة فعلية من التخزين وفك تشفير حقيقي بالمفتاح الجديد.
    final raw = prefs.getString(kIndex);
    final plain = raw == null ? null : Vault2Crypto.decryptText(raw, key);
    if (plain == null) {
      items = before;
      await _saveIndex(prefs, key);
      notifyListeners();
      return Vault2MigrationReport(
        saved: false,
        error: vaultL10n().vaultMigrationIndexUnreadable,
      );
    }
    final reread = Vault2Index.parse(plain);
    var verified = 0;
    final failures = <String>[];
    for (final src in fresh) {
      final matches =
          reread.items.where((x) => x.legacyId == src.legacyId).toList();
      if (matches.length != 1) {
        failures.add(vaultL10n().vaultMigrationItemMissing(src.name));
        continue;
      }
      final got = matches.first;
      final same = got.kind == src.kind &&
          got.name == src.name &&
          got.text == src.text &&
          got.tag == src.tag &&
          got.pinned == src.pinned &&
          got.openAtMs == src.openAtMs;
      if (!same) {
        failures.add(vaultL10n().vaultMigrationItemChanged(src.name));
      } else {
        verified++;
      }
    }

    if (failures.isNotEmpty) {
      // رجوع كامل: مفيش عناصر ناقصة ولا علامة نقل.
      items = before;
      await _saveIndex(prefs, key);
      notifyListeners();
      return Vault2MigrationReport(
        saved: false,
        verified: verified,
        notesFound: notesCount,
        capsulesFound: capsCount,
        failures: failures,
        error: vaultL10n().vaultMigrationVerifyFailed(failures.length),
      );
    }

    await _markMigrated(notesCount: notesCount, capsCount: capsCount);
    notifyListeners();
    return Vault2MigrationReport(
      saved: true,
      verified: verified,
      notesFound: notesCount,
      capsulesFound: capsCount,
    );
  }

  Future<void> _markMigrated({
    required int notesCount,
    required int capsCount,
  }) async {
    final prefs = await _prefs;
    await prefs.setBool(kLegacyMigrated, true);
    await prefs.setInt(
      kLegacyNotesMigrated,
      (prefs.getInt(kLegacyNotesMigrated) ?? 0) + notesCount,
    );
    await prefs.setInt(
      kLegacyCapsMigrated,
      (prefs.getInt(kLegacyCapsMigrated) ?? 0) + capsCount,
    );
  }

  // ------------------------------------------------------------ المسح
  /// مسح الخزنة الجديدة بالكامل. لا يمسّ الخزنة القديمة إطلاقاً.
  Future<void> wipe() async {
    final prefs = await _prefs;
    for (final k in <String>[
      kPinHash,
      kPinSalt,
      kKekSalt,
      kWrapped,
      kKekBundle,
      kIndex,
      kFails,
      kLockUntil,
      kBio,
    ]) {
      await prefs.remove(k);
    }
    await clearKeyForBiometrics();
    await clearExportTemp();
    try {
      final root = await _rootDir();
      if (await root.exists()) await root.delete(recursive: true);
    } catch (e) {
      debugPrint('vault2 wipe dir: $e');
    }
    _key = null;
    folders = [];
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
      debugPrint('vault2 thumb: $e');
      return null;
    }
  }

  static Uint8List? _thumbJob(Uint8List bytes) {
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

/// نتيجة نقل الخزنة القديمة: أعداد حقيقية من التحقق، مش تقديرات.
class Vault2MigrationReport {
  final bool saved;
  final int verified;
  final int notesFound;
  final int capsulesFound;
  final List<String> failures;
  final String? error;

  const Vault2MigrationReport({
    required this.saved,
    this.verified = 0,
    this.notesFound = 0,
    this.capsulesFound = 0,
    this.failures = const [],
    this.error,
  });

  int get failed => failures.length;
  bool get ok => saved && failed == 0;
}
