part of 'vault2_store.dart';

// جزء من نفس مكتبة vault2_store.dart، فالدوال دي أعضاء في
// Vault2Store، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// حفظ المفتاح للبصمة وتحميل/حفظ الفهرس.
/// اتقصّ من vault2_store.dart زي ما هو، بلا أي تغيير.

extension Vault2StoreKeys on Vault2Store {
  /// لفّ DEK بمفتاح بصمة Keystore وحفظ الملفوف فقط، ثم حذف
  /// DEK الصريح القديم من التخزين الآمن. فشل اللف يبقي القديم
  /// كما هو (لا كسر فتح قائم) ويعيد false.
  Future<bool> storeKeyForBiometrics({
    String? promptTitle,
    String? promptSubtitle,
    String? promptNegativeButton,
  }) async {
    final key = _key;
    if (key == null) return false;
    final generation = _generation;
    // لفّ البصمة أفضل جهد بعد فتح ناجح/عند التفعيل: مهلته تعيد
    // false ولا تحبس دخولًا برقم صحيح ولا تعلّق مفتاح التفعيل.
    String? wrapped;
    // انشغال Keystore لحظي (لفّ خلفي بعد الفتح، توليد مفتاح
    // أول مرة) كان يفشل التفعيل من أول محاولة؛ إعادة محدودة
    // بمهلة قصيرة، والفشل الحقيقي يبقى false كما كان.
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        wrapped = await Vault2Keystore.wrapDekForBiometric(
          key,
          title: promptTitle,
          subtitle: promptSubtitle,
          negativeButton: promptNegativeButton,
        );
        break;
      } on Vault2KeystoreTimeoutException {
        if (attempt == 2) return false;
        await Future<void>.delayed(const Duration(milliseconds: 800));
        if (generation != _generation) return false;
      } on Vault2KeystoreUnavailableException {
        return false;
      }
    }
    if (wrapped == null) return false;
    // قفل/مسح/إيقاف بصمة أثناء اللف الخلفي: لا بعث ملفوف
    // بعد قرار أحدث، واللف يُعاد عند الفتح الناجح التالي.
    if (generation != _generation) return false;
    final prefs = await _prefs;
    if (generation != _generation) return false;
    if (!await prefs.setString(Vault2Store.kBioWrapped, wrapped)) return false;
    await Vault2Store._deleteSecureKey(Vault2Store.kSecureDek);
    return true;
  }

  Future<void> clearKeyForBiometrics() async {
    final prefs = await _prefs;
    await prefs.remove(Vault2Store.kBioWrapped);
    await Vault2Store._deleteSecureKey(Vault2Store.kSecureDek);
  }

  // ------------------------------------------------------------ الفهرس

  Future<bool> _loadIndex(Uint8List key, SharedPreferences prefs) async {
    final raw = prefs.getString(Vault2Store.kIndex);
    if (raw == null || raw.isEmpty) {
      _indexUnreadable = false;
      items = [];
      return true;
    }
    final plain = await Vault2Crypto.decryptTextAsync(raw, key);
    if (plain == null) {
      // مفتاح صحيح وفهرس لا يُفك: استرداد بلا فقدان، الخام
      // يبقى كما هو وحفظ الفهرس محجوب حتى الأرشفة الصريحة.
      _indexUnreadable = true;
      items = [];
      return false;
    }
    _indexUnreadable = false;
    final idx = Vault2Index.parse(plain);
    // الانتهاء الذاتي يُنفَّذ عند أول فتح بعد الموعد: العنصر المنتهي
    // يُحذف من الفهرس وملفاته، ويُعاد حفظ الفهرس بلا أثر له.
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final expired = idx.items.where((i) => i.isExpiredAt(nowMs)).toList();
    items = idx.items.where((i) => !i.isExpiredAt(nowMs)).toList();
    if (expired.isNotEmpty) {
      for (final i in expired) {
        await _deleteBlobs(i.id);
      }
      await _saveIndex(prefs, key);
    }
    return true;
  }

  /// يكتب الفهرس مشفّراً، ويتحقق من إمكانية فكّه قبل الكتابة.
  /// أرشفة الفهرس الخام غير المقروء ثم السماح بفهرس جديد:
  /// الخام محفوظ كاملًا في مفتاح أرشيف، فلا فقدان أبدًا.
  Future<bool> archiveUnreadableIndex() async {
    if (!_indexUnreadable) return true;
    final prefs = await _prefs;
    final raw = prefs.getString(Vault2Store.kIndex);
    if (raw != null && raw.isNotEmpty) {
      if (!await prefs.setString(Vault2Store.kIndexArchive, raw)) return false;
    }
    _indexUnreadable = false;
    items = [];
    final key = _key;
    if (key != null) await _saveIndex(prefs, key);
    notifyListeners();
    return true;
  }

  Future<bool> _saveIndex(SharedPreferences prefs, Uint8List key) {
    // الكتابات متسلسلة بترتيب الطلب فالأحدث يفوز أخيرًا، لكن لقطة
    // النص تُلتقط متزامنًا عند الطلب: قفلٌ يصفّر items أثناء انتظار
    // كتابة في الطابور لا يجعلها تكتب فهرسًا فارغًا فوق الخزنة.
    // وحارس حقبة الصيانة يلغي كتابة منتظرة عبر مسح/إعداد جديد فلا
    // تبعث فهرسًا بعد حذفه ولا تكتب فوق فهرس خزنة لاحقة.
    final plain = jsonEncode(Vault2Index(items: List.of(items)).toJson());
    final epoch = _maintenanceEpoch;
    final run = _indexTail.then((_) async {
      if (_indexUnreadable) return false;
      if (epoch != _maintenanceEpoch) return false;
      try {
        final enc = await Vault2Crypto.encryptTextAsync(plain, key);
        if (await Vault2Crypto.decryptTextAsync(enc, key) == null) {
          return false;
        }
        if (epoch != _maintenanceEpoch) return false;
        return await prefs.setString(Vault2Store.kIndex, enc);
      } on TimeoutException {
        // فهرس ضخم عالق في isolate: فشل حفظ صريح قابل للمحاولة
        // بدل انتظار بلا نهاية في أي مسار.
        return false;
      }
    });
    _indexTail = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  Future<bool> saveIndex() async {
    final key = _key;
    if (key == null) return false;
    final prefs = await _prefs;
    final ok = await _saveIndex(prefs, key);
    notifyListeners();
    return ok;
  }

  // ------------------------------------------------------------ العناصر
}
