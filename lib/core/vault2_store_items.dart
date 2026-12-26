part of 'vault2_store.dart';

// جزء من نفس مكتبة vault2_store.dart، فالدوال دي أعضاء في
// Vault2Store، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// إضافة وتعديل وحذف عناصر الخزنة (حسابات، ملاحظات، كبسولات، ملفات).
/// اتقصّ من vault2_store.dart زي ما هو، بلا أي تغيير.

extension Vault2StoreItems on Vault2Store {
  Future<Vault2Item> importBytes({
    required Uint8List bytes,
    required String name,
    String mime = '',
    bool preferPhoto = false,
  }) async {
    final key = _key;
    if (key == null) throw Vault2Exception(vaultL10n().vaultLockedError);
    if (bytes.isEmpty) throw Vault2Exception(vaultL10n().vaultFileEmpty);
    if (bytes.length > Vault2Store.maxFileBytes) {
      throw Vault2Exception(vaultL10n().vaultFileTooBig);
    }
    final id = Vault2Store._newId('i');
    final file = await _blobFile(id);
    final encrypted = await Vault2Crypto.encryptBytesAsync(bytes, key);
    final writeHook = Vault2Store.debugWriteHook;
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
    if (preferPhoto || Vault2Store._looksLikeImage(mime, name)) {
      final thumb = await Vault2Store._makeThumb(bytes);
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
    String tag = vaultTagAccountsCode,
  }) async {
    if (_key == null) return null;
    if (title.trim().isEmpty && user.trim().isEmpty && pass.isEmpty) {
      return null;
    }
    final item = Vault2Item(
      id: Vault2Store._newId('a'),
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
      tag: tag,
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
    String? tag,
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
            tag: tag,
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
      id: Vault2Store._newId('n'),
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
      id: Vault2Store._newId('c'),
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
}
