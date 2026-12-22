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

  Future<DateTime?> lockUntil() async {
    final prefs = await _prefs;
    final ms = prefs.getInt(Vault2Store.kLockUntil) ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    // قيمة تالفة/ساعة كانت متقدمة: سقف ساعة، لا قفل لأسابيع.
    if (ms <= nowMs || ms > nowMs + 3600000) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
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
