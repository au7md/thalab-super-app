part of 'vault2_store.dart';

// جزء من نفس مكتبة vault2_store.dart، فالدوال دي أعضاء في
// Vault2Store، والنداءات على أعضائه الخاصة مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// محو الخزنة بالكامل.
/// اتقصّ من vault2_store.dart زي ما هو، بلا أي تغيير.

extension Vault2StoreWipe on Vault2Store {
  /// مسح الجيب بالكامل: كل مفاتيحه وبصمته وملفاته ومواعيد إشعارات
  /// كبسولاته وبقايا القديمة وعلامات الترحيل الميتة — يصفّر كل شيء
  /// فيبدأ الجيب من إنشاء رقم جديد. إلغاء الإشعارات المجدولة نفسها
  /// مسؤولية الواجهة عبر خدمة الإشعارات (sync بقائمة فارغة).
  /// يعيد true إن اكتمل المسح كله (مفاتيح وملفات ومفاتيح
  /// Keystore)، وfalse إن بقيت بقايا: الواجهة لا تعلن نجاحًا
  /// كاملًا فوق مسح جزئي فاشل.
  Future<bool> wipe() {
    // إلغاء فوري لهجرة/لفّ بصمة/إكمال بصمة جارٍ قبل أن يبدأ
    // المسح المتسلسل، فلا يبعث أيٌّ منها ظرفًا أو ملفوفًا بعده.
    _maintenanceEpoch++;
    _generation++;
    return _serialized(_wipe);
  }

  Future<bool> _wipe() async {
    var complete = true;
    final prefs = await _prefs;
    for (final k in <String>[
      Vault2Store.kPinHash,
      Vault2Store.kPinSalt,
      Vault2Store.kKekSalt,
      Vault2Store.kWrapped,
      Vault2Store.kKekBundle,
      Vault2Store.kKekBundleV3,
      Vault2Store.kKekBundleV3Pending,
      Vault2Store.kBioWrapped,
      Vault2Store.kIndex,
      Vault2Store.kIndexArchive,
      Vault2Store.kFails,
      Vault2Store.kLockUntil,
      Vault2Store.kLockElapsedAnchorMs,
      Vault2Store.kLockElapsedUntilMs,
      Vault2Store.kLockDurationMs,
      Vault2Store.kBio,
      Vault2Store.kAutoLockMinutes,
      Vault2Store.kCredMethod,
      Vault2Store.kCapsuleNotif,
      ...Vault2Store._deadMigrationKeys,
    ]) {
      if (!await prefs.remove(k)) complete = false;
    }
    await Vault2Store.purgeOldVaultRemnants();
    await clearKeyForBiometrics();
    if (!await Vault2Keystore.deleteKeys()) complete = false;
    await clearExportTemp();
    try {
      final root = await _rootDir();
      if (await root.exists()) await root.delete(recursive: true);
      if (await root.exists()) complete = false;
    } catch (e) {
      debugPrint('pocket wipe dir: $e');
      complete = false;
    }
    _generation++;
    _key = null;
    items = [];
    _thumbs.clear();
    notifyListeners();
    return complete;
  }

  // ------------------------------------------------------------ الصور المصغّرة
}
