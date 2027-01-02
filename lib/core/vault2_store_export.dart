part of 'vault2_store.dart';

// جزء من نفس مكتبة vault2_store.dart، فالدوال دي أعضاء في
// Vault2Store، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// قراءة البايتات والصور المصغّرة والتصدير والاستيراد المشفّر.
/// اتقصّ من vault2_store.dart زي ما هو، بلا أي تغيير.

extension Vault2StoreExport on Vault2Store {
  Future<void> _deleteBlobs(String id) async {
    try {
      final f = await _blobFile(id);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('pocket blob delete: $e');
    }
    try {
      final t = await _thumbFile(id);
      if (await t.exists()) await t.delete();
    } catch (e) {
      debugPrint('pocket thumb delete: $e');
    }
  }

  /// كنس بلوبات/مصغّرات يتيمة: حذف عنصر حفظ فهرسه ثم فشل
  /// حذف ملفه، أو إضافة انقطعت بين كتابة البلوب وحفظ الفهرس،
  /// يتركان ملفًا مشفّرًا بلا عنصر. يُكنس عند فتح ناجح بفهرس
  /// مقروء فقط — الفهرس غير المقروء (استرداد) عناصره مجهولة
  /// فلا يُمسّ ملف قد يخصّه. لا سباق إضافة: الفتح لم يرجع
  /// للواجهة بعد.
  Future<void> _sweepOrphanBlobs() async {
    if (_key == null || _indexUnreadable) return;
    final keep = {
      for (final i in items) i.id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_'),
    };
    try {
      final root = await _rootDir();
      for (final name in ['files', 'thumbs']) {
        final dir = Directory('${root.path}/$name');
        if (!await dir.exists()) continue;
        await for (final entry in dir.list()) {
          if (entry is! File) continue;
          final fileName = entry.path.split('/').last;
          if (!fileName.endsWith('.bin')) continue;
          final id = fileName.substring(0, fileName.length - 4);
          if (keep.contains(id)) continue;
          try {
            await entry.delete();
          } catch (e) {
            debugPrint('pocket orphan sweep: $e');
          }
        }
      }
    } catch (e) {
      debugPrint('pocket orphan sweep: $e');
    }
  }

  /// بايتات العنصر بعد فك التشفير، أو null لو الملف تالف/مفقود.
  Future<Uint8List?> readItemBytes(String id) async {
    final key = _key;
    if (key == null) return null;
    try {
      final f = await _blobFile(id);
      if (!await f.exists()) return null;
      // سقف قبل القراءة: بلوب منتفخ/معدّل لا يُبتلع كاملًا في الذاكرة.
      if (await f.length() >
          Vault2Store.maxFileBytes + Vault2Crypto.nonceLen + 16) {
        return null;
      }
      return await Vault2Crypto.decryptBytesAsync(await f.readAsBytes(), key);
    } catch (e) {
      debugPrint('pocket read blob: $e');
      return null;
    }
  }

  /// صورة مصغّرة (مفكوكة) مع كاش في الذاكرة.
  Future<Uint8List?> readThumb(String id) async {
    // فحص المفتاح قبل الكاش: خزنة مقفولة لا تسترجع مصغّرة مفكوكة
    // من الذاكرة ولو بقيت فيه بسباق قراءة جارية وقت القفل.
    final key = _key;
    if (key == null) return null;
    final cached = _thumbs[id];
    if (cached != null) return cached;
    try {
      final f = await _thumbFile(id);
      if (!await f.exists()) return null;
      if (await f.length() > 8 * 1024 * 1024) return null;
      final plain = Vault2Crypto.decryptBytes(await f.readAsBytes(), key);
      if (plain == null) return null;
      // قُفلت (أو أُعيد فتحها بمفتاح آخر) أثناء القراءة: لا كاش
      // ولا إرجاع لبايتات مفكوكة بعد القفل.
      if (!identical(_key, key)) return null;
      if (_thumbs.length >= Vault2Store._thumbCacheMax) {
        _thumbs.remove(_thumbs.keys.first);
      }
      _thumbs[id] = plain;
      return plain;
    } catch (e) {
      debugPrint('pocket read thumb: $e');
      return null;
    }
  }

  /// يكتب نسخة مؤقتة مفكوكة لمشاركتها مع تطبيق آخر (تُحذف من
  /// الكاش بعد المشاركة وعند القفل وقبل أي تصدير جديد، وبقايا
  /// جلسة مقتولة تُكنس عند تهيئة الخزنة — M-06).
  Future<String?> exportToTemp(String id) async {
    final item = itemById(id);
    if (item == null) return null;
    final bytes = await readItemBytes(id);
    if (bytes == null) return null;
    await clearExportTemp();
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}/thalab_vault2_export');
    if (!await dir.exists()) await dir.create(recursive: true);
    var safe = item.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    if (safe.isEmpty || safe == '.' || safe == '..') safe = 'thalab_file';
    // حد اسم الملف في أغلب الأنظمة 255 بايت؛ نقصّ مع إبقاء الامتداد.
    if (safe.length > 120) {
      final dot = safe.lastIndexOf('.');
      final ext = dot > 0 && safe.length - dot <= 10 ? safe.substring(dot) : '';
      safe = '${safe.substring(0, 120 - ext.length)}$ext';
    }
    final f = File('${dir.path}/$safe');
    await f.writeAsBytes(bytes, flush: true);
    return f.path;
  }

  /// يكتب نصًا (ظرف التصدير المشفر) في ملف مؤقت للمشاركة.
  Future<String?> exportTextToTemp(String text, String fileName) async {
    await clearExportTemp();
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}/thalab_vault2_export');
    if (!await dir.exists()) await dir.create(recursive: true);
    // اسم الملف من مستدعٍ داخلي ثابت، لكن دفاعًا: لا فواصل
    // مسارات ولا صعود لمجلد أعلى مهما وصل هنا مستقبلًا.
    var safeName = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    if (safeName.isEmpty || safeName == '.' || safeName == '..') {
      safeName = 'thalab-export.json';
    }
    final f = File('${dir.path}/$safeName');
    await f.writeAsString(text, flush: true);
    return f.path;
  }

  Future<void> clearExportTemp() async {
    try {
      final base = await getTemporaryDirectory();
      final dir = Directory('${base.path}/thalab_vault2_export');
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (e) {
      debugPrint('pocket clear export: $e');
    }
  }

  // ------------------------------------------------- تصدير/استيراد مستقل

  /// تصدير مشفر مستقل اختياري: ظرف واحد بكلمة مرور يختارها
  /// المستخدم (نفس تشفير النسخة الاحتياطية القوي PBKDF2 310k +
  /// AES-256-GCM)، وحمولته موسومة `thalab-pocket-export` فلا تُقبل
  /// كنسخة احتياطية عامة ولا العكس. كلمة المرور لا تُحفظ؛ نسيانها
  /// يعني التصدير غير قابل للاستعادة. الجيب لا يدخل النسخة العامة
  /// أبدًا — هذا مساره الوحيد للخروج، وبطلب صريح فقط.
  Future<String> exportPocketEncrypted(String password) async {
    if (_key == null) throw Vault2Exception(vaultL10n().vaultLockedError);
    var binaryBytes = 0;
    final out = <Map<String, dynamic>>[];
    for (final item in items) {
      final j = item.toJson();
      if (item.isBinary) {
        final bytes = await readItemBytes(item.id);
        if (bytes == null) {
          throw Vault2Exception(vaultL10n().vaultFilePrepareFailed);
        }
        binaryBytes += bytes.length;
        if (binaryBytes > Vault2Store.maxExportBinaryBytes) {
          throw Vault2Exception(vaultL10n().vaultFileTooBig);
        }
        j['bytesB64'] = base64Encode(bytes);
      }
      out.add(j);
    }
    final payload = jsonEncode(<String, dynamic>{
      'app': 'Thalab Super App',
      'format': 'thalab-pocket-export',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'items': out,
    });
    return BackupCrypto.encryptBackupJsonAsync(payload, password);
  }

  /// استيراد تصدير جيب مشفر إلى الجيب المفتوح: عناصر جديدة
  /// بمعرّفات جديدة (لا تصادم ملفات)، وأي فشل في المنتصف يرجع
  /// بالفهرس والملفات كما كانا. يُرجع عدد العناصر المستوردة.
  Future<int> importPocketEncrypted(String envelope, String password) async {
    final key = _key;
    if (key == null) throw Vault2Exception(vaultL10n().vaultLockedError);
    final plain = await BackupCrypto.decryptBackupJsonAsync(envelope, password);
    final decoded = jsonDecode(plain);
    if (decoded is! Map ||
        decoded['format'] != 'thalab-pocket-export' ||
        decoded['items'] is! List) {
      throw Vault2Exception(vaultL10n().vaultFilePrepareFailed);
    }
    final rawItems = decoded['items'] as List;
    // سقفا عدد وحجم: ظرف معدّل بآلاف العناصر الصغيرة كان يضخّم
    // الفهرس بلا حد رغم سقف حجم الظرف نفسه.
    if (rawItems.length > 10000) {
      throw Vault2Exception(vaultL10n().vaultFileTooBig);
    }
    final before = List<Vault2Item>.from(items);
    final writtenIds = <String>[];
    final imported = <Vault2Item>[];
    var binaryTotal = 0;
    try {
      for (final raw in rawItems) {
        if (raw is! Map) continue;
        final j = Map<String, dynamic>.from(raw);
        var item = Vault2Item.fromJson(j);
        if (item.id.isEmpty) continue;
        item = item.copyWith(id: Vault2Store._newId('x'));
        if (item.isBinary) {
          final b64 = j['bytesB64'];
          if (b64 is! String || b64.isEmpty) continue;
          final bytes = base64Decode(b64);
          if (bytes.length > Vault2Store.maxFileBytes) continue;
          binaryTotal += bytes.length;
          if (binaryTotal > Vault2Store.maxExportBinaryBytes) {
            throw Vault2Exception(vaultL10n().vaultFileTooBig);
          }
          final f = await _blobFile(item.id);
          await f.writeAsBytes(
            await Vault2Crypto.encryptBytesAsync(bytes, key),
            flush: true,
          );
          writtenIds.add(item.id);
          if (item.kind == Vault2Kind.photo) {
            final thumb = await Vault2Store._makeThumb(bytes);
            if (thumb != null) {
              final tf = await _thumbFile(item.id);
              await tf.writeAsBytes(
                Vault2Crypto.encryptBytes(thumb, key),
                flush: true,
              );
            }
          }
        }
        imported.add(item);
      }
      items = [...imported, ...items];
      if (!await saveIndex()) {
        throw Vault2Exception(vaultL10n().vaultIndexSaveFailedExplain);
      }
      return imported.length;
    } catch (e) {
      ErrorLog.instance.record(
        'vault: import failed, rolled back',
        StackTrace.current,
        kind: 'vault',
        where: 'vault:import-rollback',
        errorType: '${e.runtimeType}',
      );
      items = before;
      for (final id in writtenIds) {
        await _deleteBlobs(id);
      }
      notifyListeners();
      rethrow;
    }
  }

  // ------------------------------------------------------------ المسح
}
