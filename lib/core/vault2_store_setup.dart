part of 'vault2_store.dart';

// جزء من نفس مكتبة vault2_store.dart، فالدوال دي أعضاء في
// Vault2Store، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// الإعداد: الحالة الأساسية، المسارات، والبيانات الوصفية للحساب.
/// اتقصّ من vault2_store.dart زي ما هو، بلا أي تغيير.

extension Vault2StoreSetup on Vault2Store {
  Future<T> _serialized<T>(
    Future<T> Function() op, {
    bool waitMaintenance = true,
  }) {
    final run = _opTail.then((_) async {
      if (waitMaintenance) await _awaitMaintenance();
      return op();
    });
    _opTail = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  /// انتظار هجرة جارية بميزانية: تجاوزها لا يلغيها، لكن
  /// نقاط كتابتها تتحقق من جيل الإلغاء فلا تكتب فوق قرار أحدث.
  Future<void> _awaitMaintenance() async {
    final maintenance = _maintenance;
    if (maintenance == null) return;
    await maintenance.timeout(
      Vault2Store.maintenanceWaitBudget,
      onTimeout: () {},
    );
  }

  /// للاختبارات: انتظار اكتمال هجرة الخلفية حتميًا.
  @visibleForTesting
  Future<void> debugWaitForMaintenance() async {
    var maintenance = _maintenance;
    while (maintenance != null) {
      await maintenance;
      maintenance = _maintenance;
    }
  }

  int get accountCount =>
      items.where((i) => i.kind == Vault2Kind.account).length;

  int get noteCount => items.where((i) => i.kind == Vault2Kind.note).length;

  int get photoCount => items.where((i) => i.kind == Vault2Kind.photo).length;

  int get fileCount => items.where((i) => i.kind == Vault2Kind.file).length;

  /// درج الملفات: صور وملفات معًا.
  int get filesDrawerCount => photoCount + fileCount;

  int get capsuleCount =>
      items.where((i) => i.kind == Vault2Kind.capsule).length;

  Vault2Item? itemById(String id) {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<Directory> _rootDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/thalab_vault2');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// معرّفات العناصر مولّدة داخليًا دائمًا ([_newId])، لكن
  /// الفهرس بيانات قابلة للعبث نظريًا: أي حرف خارج أبجدية
  /// المعرّفات (فواصل مسارات خصوصًا) يُستبدل حتى لا يخرج
  /// مسار البلوب/المصغّرة من مجلده أبدًا. المعرّفات الشرعية
  /// لا تتغير حرفًا.
  static String _safeBlobId(String id) {
    final safe = id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return safe.isEmpty ? '_' : safe;
  }

  Future<File> _blobFile(String id) async {
    final root = await _rootDir();
    final dir = Directory('${root.path}/files');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/${_safeBlobId(id)}.bin');
  }

  Future<File> _thumbFile(String id) async {
    final root = await _rootDir();
    final dir = Directory('${root.path}/thumbs');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/${_safeBlobId(id)}.bin');
  }

  /// طريقة قفل الخزنة الحالية؛ القائمة بلا مفتاح = ٦ أرقام.
  Future<Vault2CredentialMethod> credentialMethod() async {
    final prefs = await _prefs;
    return Vault2CredentialMethod.fromStorage(
      prefs.getString(Vault2Store.kCredMethod),
    );
  }

  Future<bool> hasPin() async {
    final prefs = await _prefs;
    // إنشاء اكتمل في الخلفية بعد مهلة واجهة: لا كاش قديم.
    await prefs.reload().timeout(const Duration(seconds: 5), onTimeout: () {});
    return Vault2Store._hasAnyBundle(prefs);
  }

  /// فهرس محتوى موجود بلا حزمة مفاتيح: محتوى حقيقي فقد مفتاحه.
  /// الفهرس الفارغ تمامًا ليس يتيمًا: هو أثر إنشاء انقطع قبل
  /// كتابة الظرف، ولا محتوى فيه يضيع بإعادة الإنشاء فوقه.
  Future<bool> hasOrphanIndex() async {
    final prefs = await _prefs;
    if (Vault2Store._hasAnyBundle(prefs)) return false;
    final idx = prefs.getString(Vault2Store.kIndex);
    return idx != null && idx.isNotEmpty && !Vault2Store._isEmptyIndexBlob(idx);
  }

  /// حذف صريح للفهرس اليتيم فقط، بعد تأكيد المستخدم في شاشة
  /// الاسترداد. لا يمس أي مفتاح آخر.
  Future<void> deleteOrphanIndex() async {
    if (!await hasOrphanIndex()) return;
    final prefs = await _prefs;
    await prefs.remove(Vault2Store.kIndex);
    notifyListeners();
  }

  /// موعد انتهاء قفل المحاولات للعرض والفرض معًا (M-04):
  /// يُحسب من المرساة الرتيبة لا من ساعة الحائط، فتقديم
  /// الساعة لا يقصّر القفل وتأخيرها لا يطيله ولا يلغيه.
  /// يعيد «الآن + المتبقي الرتيب» حتى تعرض الواجهة عدّادًا
  /// صحيحًا مهما كانت ساعة الجهاز، وnull إن لا قفل سارٍ.
  Future<DateTime?> lockUntil() async {
    final prefs = await _prefs;
    final wallUntilMs = prefs.getInt(Vault2Store.kLockUntil) ?? 0;
    final anchorMs = prefs.getInt(Vault2Store.kLockElapsedAnchorMs);
    final elapsedUntilMs = prefs.getInt(Vault2Store.kLockElapsedUntilMs);
    if (wallUntilMs <= 0 && anchorMs == null && elapsedUntilMs == null) {
      return null;
    }
    final capMs = Vault2Store.lockoutCap.inMilliseconds;
    // مدة القفل الأصلية مقصوصة للسقف: قيمة تالفة ضخمة لا
    // تصنع قفلًا لأسابيع، وغيابها يرجع لجدول عدد المحاولات.
    var durationMs = prefs.getInt(Vault2Store.kLockDurationMs) ?? 0;
    if (durationMs <= 0) {
      durationMs = Vault2Store.lockoutDurationForFails(
        prefs.getInt(Vault2Store.kFails) ?? 0,
      ).inMilliseconds;
    }
    durationMs = durationMs.clamp(0, capMs);
    final elapsedNowMs = await Vault2Keystore.elapsedRealtimeMs();
    if (anchorMs != null || elapsedUntilMs != null) {
      // قفل بمرساة رتيبة: ساعة الحائط لا تُقرأ أصلًا.
      if (elapsedNowMs == null || anchorMs == null || elapsedUntilMs == null) {
        // مرساة موجودة والعداد الرتيب لا يردّ (أو مرساة ناقصة
        // تالفة): إغلاق آمن بمدة القفل كاملة بدل فتح بقفل
        // لا يمكن التحقق منه. على أندرويد القناة تردّ دائمًا،
        // والمرساة لا تُكتب أصلًا حيث لا عداد رتيب.
        return DateTime.now().add(Duration(milliseconds: durationMs));
      }
      if (elapsedNowMs < anchorMs) {
        // العداد رجع عن المرساة: إعادة تشغيل (أو مرساة تالفة
        // مستقبلية). زمن الإطفاء لا يُعرف رتيبًا، فتُعاد مدة
        // القفل كاملة من الآن وتُرسى على الإقلاع الحالي:
        // إعادة التشغيل لا تقصّر القفل أبدًا، وكلفته على
        // صاحب الجهاز سقفها مدة قفل واحد.
        await _anchorAttemptLock(prefs, durationMs, elapsedNowMs);
        return DateTime.now().add(Duration(milliseconds: durationMs));
      }
      final remainingMs = elapsedUntilMs - elapsedNowMs;
      if (remainingMs <= 0) {
        await _clearAttemptLock(prefs);
        return null;
      }
      // موعد رتيب أبعد من مدة القفل/السقف قيمة تالفة: يُقصّ
      // المتبقي فلا يتجاوز قفلٌ واحد سقفه الموثّق.
      final clampedMs = remainingMs.clamp(
        0,
        durationMs > 0 ? durationMs : capMs,
      );
      return DateTime.now().add(Duration(milliseconds: clampedMs));
    }
    // قفل قديم بساعة حائط فقط (إصدار قبل M-04) أو حيث لا عداد
    // رتيب: المتبقي الحائطي مقصوصًا للسقف — موعد بعيد بساعة
    // مؤخرة لا يلغي القفل كما كان، بل يقصّه للسقف — ويُرحَّل
    // لمرساة رتيبة عند أول قراءة إن توفر العداد، فلا يعود
    // تغيير الساعة بعدها مؤثرًا. تقديم الساعة قبل الترحيل
    // نفسه لا يمكن كشفه بأثر رجعي.
    final wallRemainingMs = wallUntilMs - DateTime.now().millisecondsSinceEpoch;
    if (wallRemainingMs <= 0) return null;
    final remainingMs = wallRemainingMs.clamp(0, capMs);
    if (elapsedNowMs != null) {
      await _anchorAttemptLock(prefs, remainingMs, elapsedNowMs);
    }
    return DateTime.now().add(Duration(milliseconds: remainingMs));
  }

  /// يكتب قفل محاولات مدته [durationMs] بمرساة رتيبة عند
  /// [elapsedNowMs] (أو بلا مرساة حيث لا عداد رتيب)، وموعد
  /// حائط للعرض/التوافق. كتابة واحدة لكل مفتاح بلا سرّ فيها.
  Future<void> _anchorAttemptLock(
    SharedPreferences prefs,
    int durationMs,
    int? elapsedNowMs,
  ) async {
    await prefs.setInt(Vault2Store.kLockDurationMs, durationMs);
    await prefs.setInt(
      Vault2Store.kLockUntil,
      DateTime.now().millisecondsSinceEpoch + durationMs,
    );
    if (elapsedNowMs == null) {
      await prefs.remove(Vault2Store.kLockElapsedAnchorMs);
      await prefs.remove(Vault2Store.kLockElapsedUntilMs);
    } else {
      await prefs.setInt(Vault2Store.kLockElapsedAnchorMs, elapsedNowMs);
      await prefs.setInt(
        Vault2Store.kLockElapsedUntilMs,
        elapsedNowMs + durationMs,
      );
    }
  }

  /// يمسح قفل المحاولات وحده (موعد الحائط والمرساة والمدة)
  /// بلا مساس بعدّاد المحاولات: تصفير العدّاد قرار مسارات
  /// الفتح الناجح/الإنشاء وحدها.
  Future<void> _clearAttemptLock(SharedPreferences prefs) async {
    await prefs.remove(Vault2Store.kLockUntil);
    await prefs.remove(Vault2Store.kLockElapsedAnchorMs);
    await prefs.remove(Vault2Store.kLockElapsedUntilMs);
    await prefs.remove(Vault2Store.kLockDurationMs);
  }

  Future<int> failCount() async {
    final prefs = await _prefs;
    return prefs.getInt(Vault2Store.kFails) ?? 0;
  }

  Future<bool> biometricEnabled() async {
    final prefs = await _prefs;
    return prefs.getBool(Vault2Store.kBio) ?? false;
  }

  /// دقائق الخمول قبل القفل التلقائي: ١/٣/٥/١٠، والافتراضي ٣.
  /// قيمة غريبة في التخزين ترجع للافتراضي لا لقفل فوري/أبدي.
  Future<int> autoLockMinutes() async {
    final prefs = await _prefs;
    final v = prefs.getInt(Vault2Store.kAutoLockMinutes) ?? 3;
    return const [1, 3, 5, 10].contains(v) ? v : 3;
  }

  Future<void> setAutoLockMinutes(int minutes) async {
    if (!const [1, 3, 5, 10].contains(minutes)) return;
    final prefs = await _prefs;
    await prefs.setInt(Vault2Store.kAutoLockMinutes, minutes);
  }
}
