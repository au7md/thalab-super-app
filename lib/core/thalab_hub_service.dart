import 'dart:convert';

import '../features/more/focus/focus_stats.dart';
import 'backup_crypto.dart';
import 'backup_prefs.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import 'locale_controller.dart';
import 'tool_organization.dart';
import 'study_habits_logic.dart';
import 'user_gender.dart';
import 'vault_crypto.dart';

/// خدمة البيانات المركزية والتكامل بين أقسام التطبيق (رفيق، الإنتاجية، الدراسة، الأدوات)
///
/// تغييرات الباتش 1:
/// - العادات تُصفَّر تلقائياً كل يوم مع حفظ سجل آخر الأيام.
/// - عادات «القرآن» و«الأذكار» تكتمل تلقائياً عند قراءتها فعلاً من شاشات رفيق.
/// - تركيز اليوم (مرتبط بهدف التركيز اليومي) + تتبّع الأدوات المفضلة والأخيرة.
/// - نقاط الخبرة لا تُكرَّر بتبديل العادة (لا مزرعة نقاط).

/// نتيجة استيراد نسخة احتياطية، بدقة تكفي لرسالة صادقة في الواجهة.
/// في كل حالات الفشل لم يُكتب أي شيء: الفك والتحقق الكامل قبل الاستعادة.
enum BackupImportResult {
  success,

  /// ليس ملف نسخة من الثعلب، أو بنيته غير صالحة.
  invalidFile,

  /// نسخة مشفّرة ولم تُقدَّم كلمة مرور.
  passwordRequired,

  /// كلمة مرور خاطئة أو ملف مُعدَّل.
  wrongPasswordOrTampered,

  /// نسخة مشفّرة بإصدار/خوارزمية لا يعرفها هذا الإصدار.
  unsupportedEncrypted,
}

class ThalabHubService extends ChangeNotifier {
  ThalabHubService._();
  static final ThalabHubService instance = ThalabHubService._();

  /// نصوص العرض بلغة التطبيق الحالية (الخدمة بلا BuildContext؛
  /// تغيير اللغة يعيد بناء الواجهة فتُقرأ من جديد).
  AppLocalizations get _l10n =>
      lookupAppLocalizations(LocaleController.instance.locale.value);

  bool _loaded = false;
  Future<void>? _running;

  // --- الهوية الشخصية والتخصيص ---
  String userName = '';
  UserGender userGender = UserGender.male;
  String userAvatarId = 'fox_classic';
  // null = لم يُحفظ شيء بعد، فيظهر الافتراضي بلغة الواجهة؛
  // والقيمة المحفوظة (حتى الفارغة) بيانات مستخدم لا تُترجم.
  String? _userBio;
  String? _userFaculty;
  String get userBio => _userBio ?? _l10n.hubDefaultBio;
  set userBio(String value) => _userBio = value;
  String get userFaculty => _userFaculty ?? _l10n.hubDefaultFaculty;
  set userFaculty(String value) => _userFaculty = value;
  int dailyFocusGoalMinutes = 60;
  int dailyHabitsGoal = 3;

  // --- الإحصائيات والالتزام ---
  int khatmahRead = 0;
  int pomodoroCount = 0;
  int totalFocusMinutes = 0;
  int focusTodayMinutes = 0;

  /// سجل التركيز اليومي (يوم ← دقائق/جلسات) — يبدأ من أول جلسة بعد
  /// إدخاله، ولا يُوزَّع الماضي عليه. يدخل النسخة الاحتياطية عبر
  /// لقطة الإعدادات (بيانات إنجاز، لا أسرار). انظر focus_stats.dart.
  Map<String, FocusDay> focusHistory = {};
  int sadaqahDuaCount = 0;
  int streakDays = 1;
  int lifetimeHabitsDone = 0;
  String lastActiveDate = '';

  // --- البيانات الموحدة ---
  List<Map<String, dynamic>> habits = [];
  Map<String, int> habitHistory = {}; // yyyy-MM-dd -> عدد العادات المنجزة
  List<Map<String, dynamic>> subjects = [];
  Map<String, List<String>> schedule = {};
  List<Map<String, dynamic>> notes = [];
  List<Map<String, dynamic>> timeCapsules = [];

  /// عدد الملاحظات والكبسولات (رقم فقط، لا محتوى) يُحفظ لتبقى الأوسمة والعدّادات صحيحة والخزنة مقفولة.
  int vaultNoteCount = 0;
  int vaultCapsuleCount = 0;

  // --- تشفير محتوى الخزنة على الجهاز ---
  static const String _kNotes = 'thalab_vault_notes_json';
  static const String _kCapsules = 'thalab_time_capsules_json';
  static const String _kDekSalt = 'vault_dek_salt_v1';
  static const String _kDekWrapped = 'vault_dek_wrapped_v1';
  static const String _kSecureDek = 'thalab_vault_dek_v1';

  /// الملح والمغلّف في قيمة واحدة ذرية (نفس سبب vault2_kek_bundle_v1):
  /// كتابتهما منفصلين نافذة فقد عند الانقطاع بينهما.
  static const String _kKekBundle = 'vault_kek_bundle_v1';

  static (String, String)? _readVaultKekBundle(SharedPreferences prefs) {
    final raw = prefs.getString(_kKekBundle);
    if (raw != null && raw.isNotEmpty) {
      try {
        final j = jsonDecode(raw);
        if (j is Map) {
          final salt = '${j['salt'] ?? ''}';
          final wrapped = '${j['wrapped'] ?? ''}';
          if (salt.isNotEmpty && wrapped.isNotEmpty) return (salt, wrapped);
        }
      } catch (_) {
        // حزمة تالفة: نرجع للمفاتيح القديمة.
      }
    }
    final salt = prefs.getString(_kDekSalt);
    final wrapped = prefs.getString(_kDekWrapped);
    if (salt == null || wrapped == null) return null;
    return (salt, wrapped);
  }

  static Future<void> _writeVaultKekBundle(
    SharedPreferences prefs,
    String salt,
    String wrapped, {
    String? pinSalt,
    String? pinHash,
  }) async {
    // الحزمة قد تحمل ملح/بصمة الرقم أيضًا: تغيير الرقم كان 4 كتابات
    // (ملح DEK، مغلّف، ملح الرقم، بصمته) وكل انقطاع بينها قفل نهائي.
    // كتابة واحدة هنا هي نقطة الالتزام، والباقي توافق رجعي فقط.
    final bundle = <String, String>{'salt': salt, 'wrapped': wrapped};
    if (pinSalt != null && pinHash != null) {
      bundle['pinSalt'] = pinSalt;
      bundle['pinHash'] = pinHash;
    } else {
      // حافظ على بيانات الرقم الحالية إن وُجدت.
      final raw = prefs.getString(_kKekBundle);
      if (raw != null) {
        try {
          final j = jsonDecode(raw);
          if (j is Map && j['pinSalt'] != null && j['pinHash'] != null) {
            bundle['pinSalt'] = '${j['pinSalt']}';
            bundle['pinHash'] = '${j['pinHash']}';
          }
        } catch (_) {}
      }
    }
    await prefs.setString(_kKekBundle, jsonEncode(bundle));
    await prefs.setString(_kDekSalt, salt);
    await prefs.setString(_kDekWrapped, wrapped);
    if (bundle['pinSalt'] != null) {
      await prefs.setString('vault_pin_salt_v2', bundle['pinSalt']!);
      await prefs.setString('vault_pin_hash_v2', bundle['pinHash']!);
    }
  }

  /// ملح/بصمة الرقم من الحزمة الذرية إن وُجدا (الشاشة تفضّلهما على
  /// المفاتيح القديمة المنفصلة).
  static (String, String)? vaultPinRecord(SharedPreferences prefs) {
    final raw = prefs.getString(_kKekBundle);
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw);
      if (j is Map) {
        final salt = '${j['pinSalt'] ?? ''}';
        final hash = '${j['pinHash'] ?? ''}';
        if (salt.isNotEmpty && hash.isNotEmpty) return (salt, hash);
      }
    } catch (_) {}
    return null;
  }

  /// رقم خزنة قديمة ضعيف: 4 أرقام مكرّرة كلها (0000 / 1111)، بنفس
  /// منطق Vault2Pin.isWeak في الخزنة الجديدة مضبوطًا على طول 4.
  /// يُرفض عند التعيين/التغيير فقط؛ رقم ضعيف موجود أصلًا يفضل يفتح
  /// الخزنة (unlockVault لا يفحصه) حتى لا يُقفل صاحبها برّه.
  static bool isWeakVaultPin(String pin) =>
      RegExp(r'^(\d)\1{3}$').hasMatch(pin);

  Uint8List? _vaultKey;

  /// هل الخزنة مفتوحة الآن (المفتاح في الذاكرة)؟
  bool get vaultUnlocked => _vaultKey != null;

  /// فتح الخزنة بالرقم السري: يفك المفتاح ثم يقرأ الملاحظات والكبسولات.
  /// أول مرة بعد التحديث ينشئ مفتاحاً ويرحّل المحتوى القديم بلا فقد.
  Future<bool> unlockVault(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    Uint8List dek;
    final bundle = _readVaultKekBundle(prefs);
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
          VaultCrypto.isEncrypted(prefs.getString(_kNotes)) ||
              VaultCrypto.isEncrypted(prefs.getString(_kCapsules));
      if (hasEncryptedContent) return false;
      dek = VaultCrypto.randomBytes(VaultCrypto.keyLen);
      final newSalt = VaultCrypto.newSalt();
      final kek = await VaultCrypto.deriveKeyAsync(pin, newSalt);
      await _writeVaultKekBundle(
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
    notifyListeners();
    return true;
  }

  /// إعادة لفّ المفتاح برقم سري جديد (تغيير الرقم بدون فقد أي ملاحظة).
  Future<bool> rewrapVault(String newPin) async {
    final key = _vaultKey;
    if (key == null || isWeakVaultPin(newPin)) return false;
    final prefs = await SharedPreferences.getInstance();
    final newSalt = VaultCrypto.newSalt();
    final kek = await VaultCrypto.deriveKeyAsync(newPin, newSalt);
    final wrapped = VaultCrypto.encryptText(VaultCrypto.bytesToB64(key), kek);
    if (VaultCrypto.decryptText(wrapped, kek) != VaultCrypto.bytesToB64(key)) {
      return false;
    }
    await _writeVaultKekBundle(prefs, newSalt, wrapped);
    return true;
  }

  /// تعيين/تغيير الرقم في كتابة ذرية واحدة: مغلّف DEK وملح/بصمة
  /// الرقم معًا. الشاشة تحسب البصمة وتمرّرها؛ لا كتابة منفصلة بعدها.
  Future<bool> setVaultPin(
    String pin,
    String pinSalt,
    String pinHash,
  ) async {
    // تعيين/تغيير فقط: الرقم الضعيف المكرّر مرفوض قبل أي كتابة،
    // فلا تتغيّر حالة الخزنة الحالية عند الرفض.
    if (isWeakVaultPin(pin)) return false;
    final prefs = await SharedPreferences.getInstance();
    final Uint8List dek;
    if (_vaultKey != null) {
      dek = _vaultKey!;
    } else {
      final bundle = _readVaultKekBundle(prefs);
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
            VaultCrypto.isEncrypted(prefs.getString(_kNotes)) ||
                VaultCrypto.isEncrypted(prefs.getString(_kCapsules));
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
    await _writeVaultKekBundle(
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
    notifyListeners();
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
      vaultNoteCount = notes.length;
      vaultCapsuleCount = timeCapsules.length;
      await prefs.setInt('vault_notes_count', vaultNoteCount);
      await prefs.setInt('vault_capsules_count', vaultCapsuleCount);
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
      _kCapsules,
      VaultCrypto.encryptText(jsonEncode(timeCapsules), key),
    );
    vaultCapsuleCount = timeCapsules.length;
    await prefs.setInt('vault_capsules_count', vaultCapsuleCount);
  }

  // --- الأدوات ---
  List<String> favoriteTools = [];
  List<String> recentTools = [];

  /// مفتاح يوم مرتّب (2026-12-04).
  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> init({bool force = false}) {
    if (_loaded && !force) {
      return Future<void>.value();
    }
    return _running ??= _load().whenComplete(() => _running = null);
  }

  /// إعادة قراءة كل شيء (تُستدعى عند العودة من شاشة أو فتح التبويب).
  Future<void> refresh() => init(force: true);

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();

    userName = (prefs.getString('user_name') ?? '').trim();
    final storedGender = prefs.getString('user_gender');
    userGender = UserGender.fromStorage(storedGender);
    if (UserGender.needsMigration(storedGender)) {
      // ترحيل القيمة العربية القديمة للرمز الثابت مرة واحدة.
      await prefs.setString('user_gender', userGender.storageValue);
    }
    userAvatarId = prefs.getString('user_avatar_id') ?? 'fox_classic';
    _userBio = prefs.getString('user_bio');
    _userFaculty = prefs.getString('user_faculty');
    dailyFocusGoalMinutes = prefs.getInt('daily_focus_goal_min') ?? 60;
    dailyHabitsGoal = prefs.getInt('daily_habits_goal') ?? 3;

    khatmahRead = prefs.getInt('khatmah_pages_read') ?? 0;
    pomodoroCount = prefs.getInt('pomodoro_count') ?? 0;
    totalFocusMinutes =
        prefs.getInt('total_focus_minutes') ?? (pomodoroCount * 25);
    sadaqahDuaCount = prefs.getInt('sadaqah_dua_count') ?? 0;
    lifetimeHabitsDone = prefs.getInt('thalab_lifetime_habits') ?? 0;

    final now = DateTime.now();
    final today = dayKey(now);

    // سلسلة الالتزام اليومية (Streak)
    final todayKey = _legacyKey(now);
    // أمس بتقويم حائطي: طرح 24 ساعة عبر توقيت صيفي يزيح اليوم.
    final yesterdayKey = _legacyKey(DateTime(now.year, now.month, now.day - 1));
    lastActiveDate = prefs.getString('thalab_last_active_date') ?? '';
    streakDays = prefs.getInt('thalab_streak_days') ?? 1;
    if (lastActiveDate != todayKey) {
      if (lastActiveDate == yesterdayKey) {
        streakDays++;
      } else if (lastActiveDate.isNotEmpty) {
        streakDays = 1;
      }
      lastActiveDate = todayKey;
      await prefs.setString('thalab_last_active_date', todayKey);
      await prefs.setInt('thalab_streak_days', streakDays);
    }

    // تركيز اليوم
    if ((prefs.getString('thalab_focus_today_date') ?? '') != today) {
      focusTodayMinutes = 0;
      await prefs.setString('thalab_focus_today_date', today);
      await prefs.setInt('thalab_focus_today_min', 0);
    } else {
      focusTodayMinutes = prefs.getInt('thalab_focus_today_min') ?? 0;
    }

    // سجل التركيز اليومي + بذر دقائق اليوم المعروفة عند أول تشغيل
    // (عدد جلسات اليوم قبل السجل غير معروف فلا يُخترع: جلسات=0).
    focusHistory = decodeFocusHistory(
      prefs.getString('focus_history_v1_json'),
    );
    if (focusHistory.isEmpty && focusTodayMinutes > 0) {
      focusHistory = {
        today: FocusDay(minutes: focusTodayMinutes),
      };
      await prefs.setString(
        'focus_history_v1_json',
        encodeFocusHistory(focusHistory),
      );
    }

    // سجل العادات
    habitHistory = parseHabitHistory(
      prefs.getString('thalab_habit_history_json'),
    );

    // العادات
    final rawHabits = prefs.getString('thalab_habits_v2_json');
    if (rawHabits != null && rawHabits.isNotEmpty) {
      // محصّن: عنصر تالف يُسقَط وحده بدل إيقاع الخدمة كلها.
      habits = parseHabits(rawHabits);
    } else {
      habits = [
        {
          'title': _l10n.hubDefaultHabitAdhkar,
          'done': false,
          'route': 'adhkar'
        },
        {'title': _l10n.hubDefaultHabitQuran, 'done': false, 'route': 'quran'},
        {
          'title': _l10n.hubDefaultHabitFocus,
          'done': false,
          'route': 'pomodoro'
        },
      ];
      await _saveHabits(prefs);
    }

    // تصفير العادات مع بداية يوم جديد (مع حفظ حصيلة اليوم السابق)
    final habitsDate = prefs.getString('thalab_habits_date') ?? '';
    if (habitsDate != today) {
      if (habitsDate.isNotEmpty) {
        habitHistory[habitsDate] = completedHabitsCount;
        for (final h in habits) {
          h['done'] = false;
        }
        await _saveHabits(prefs);
      }
      await prefs.setString('thalab_habits_date', today);
    }
    _trimHistory();
    await _saveHistory(prefs);

    // خط الأساس لقراءة القرآن اليوم
    if ((prefs.getString('thalab_quran_base_date') ?? '') != today) {
      await prefs.setString('thalab_quran_base_date', today);
      await prefs.setInt('thalab_quran_base_pages', khatmahRead);
      await prefs.setInt(
        'thalab_quran_base_last',
        prefs.getInt('quran_last_page') ?? 1,
      );
    }
    await _syncAutoHabits(prefs, today);

    // المواد الدراسية (محصّنة: اسم فارغ/أنواع غريبة لا توقّع الشاشة)
    subjects = parseSubjects(prefs.getString('student_subjects_json'));

    // الجدول الأسبوعي: مفاتيح رمزية ثابتة (sat..fri)؛ المفاتيح العربية
    // القديمة تُرحَّل مرة واحدة وتُحفظ بالرموز.
    final rawSched = prefs.getString('student_schedule_json');
    schedule = parseSchedule(rawSched);
    if (rawSched != null &&
        rawSched.isNotEmpty &&
        jsonEncode(schedule) != rawSched) {
      await prefs.setString('student_schedule_json', jsonEncode(schedule));
    }

    vaultNoteCount = prefs.getInt('vault_notes_count') ?? 0;
    vaultCapsuleCount = prefs.getInt('vault_capsules_count') ?? 0;
    // الملاحظات وكبسولات الزمن مشفّرة على الجهاز: لا تُقرأ إلا بعد فتح الخزنة.
    final key = _vaultKey;
    if (key == null) {
      notes = [];
      timeCapsules = [];
    } else {
      await _loadNotesWith(key, prefs);
      await _loadCapsulesWith(key, prefs);
    }

    // الأدوات المفضلة والأخيرة (القواعد في ToolOrganization)
    favoriteTools = ToolOrganization.normalizeFavorites(
      prefs.getStringList(ToolOrganization.favoritesKey) ?? const <String>[],
    );
    recentTools = ToolOrganization.normalizeRecents(
      prefs.getStringList(ToolOrganization.recentsKey) ?? const <String>[],
    );

    _loaded = true;
    notifyListeners();
  }

  String _legacyKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  void _trimHistory() {
    if (habitHistory.length <= 60) {
      return;
    }
    final keys = habitHistory.keys.toList()..sort();
    for (final k in keys.take(habitHistory.length - 60)) {
      habitHistory.remove(k);
    }
  }

  Future<void> _saveHistory(SharedPreferences prefs) async {
    await prefs.setString(
      'thalab_habit_history_json',
      jsonEncode(habitHistory),
    );
  }

  /// يُكمل عادات القرآن والأذكار تلقائياً عندما يحدث النشاط فعلاً (لا يُلغي أي عادة).
  Future<void> _syncAutoHabits(SharedPreferences prefs, String today) async {
    final basePages = prefs.getInt('thalab_quran_base_pages') ?? khatmahRead;
    final baseLast = prefs.getInt('thalab_quran_base_last') ?? 1;
    final lastNow = prefs.getInt('quran_last_page') ?? 1;
    final quranToday = khatmahRead > basePages || lastNow != baseLast;

    final adhkarToday = (prefs.getString('adhkar_progress_date') != null) &&
        ((prefs.getInt('adhkar_completed_today') ?? 0) > 0) &&
        _isTodayAdhkarDate(prefs.getString('adhkar_progress_date') ?? '');

    var changed = false;
    for (final h in habits) {
      if (h['done'] == true) {
        continue;
      }
      final route = h['route'];
      if ((route == 'quran' && quranToday) ||
          (route == 'adhkar' && adhkarToday)) {
        h['done'] = true;
        lifetimeHabitsDone++;
        changed = true;
      }
    }
    if (changed) {
      await _saveHabits(prefs);
      await prefs.setInt('thalab_lifetime_habits', lifetimeHabitsDone);
    }
  }

  /// شاشة الأذكار تحفظ تاريخها بصيغة غير مرتّبة؛ نقبل الصيغتين.
  bool _isTodayAdhkarDate(String saved) {
    final now = DateTime.now();
    return saved == dayKey(now) || saved == _legacyKey(now);
  }

  // --- نظام المستويات والألقاب (Gamification & XP) ---
  int get totalXp {
    return (totalFocusMinutes * 2) +
        (khatmahRead * 5) +
        (lifetimeHabitsDone * 20) +
        (streakDays * 15) +
        (pomodoroCount * 10);
  }

  int get userLevel => (totalXp ~/ 250) + 1;

  double get levelProgress => (totalXp % 250) / 250.0;

  int get xpToNextLevel => 250 - (totalXp % 250);

  String get userRankTitle {
    final lvl = userLevel;
    final isFemale = userGender.isFemale;
    if (lvl >= 10) {
      return isFemale ? _l10n.hubRankLegendFemale : _l10n.hubRankLegendMale;
    }
    if (lvl >= 6) {
      return isFemale ? _l10n.hubRankAchieverFemale : _l10n.hubRankAchieverMale;
    }
    if (lvl >= 3) {
      return isFemale ? _l10n.hubRankStriverFemale : _l10n.hubRankStriverMale;
    }
    return isFemale ? _l10n.hubRankExplorerFemale : _l10n.hubRankExplorerMale;
  }

  // --- الأوسمة والشارات المفتوحة ---
  List<Map<String, dynamic>> get badgesList => [
        {
          'id': 'first_step',
          'title': _l10n.hubBadgeFirstStepTitle,
          'desc': _l10n.hubBadgeFirstStepDesc,
          'icon': '🚀',
          'unlocked': pomodoroCount >= 1 || lifetimeHabitsDone >= 1,
        },
        {
          'id': 'focus_master',
          'title': _l10n.hubBadgeFocusMasterTitle,
          'desc': _l10n.hubBadgeFocusMasterDesc,
          'icon': '🧠',
          'unlocked': totalFocusMinutes >= 120,
        },
        {
          'id': 'quran_companion',
          'title': _l10n.hubBadgeQuranCompanionTitle,
          'desc': _l10n.hubBadgeQuranCompanionDesc,
          'icon': '📖',
          'unlocked': khatmahRead >= 20,
        },
        {
          'id': 'vault_keeper',
          'title': _l10n.hubBadgeVaultKeeperTitle,
          'desc': _l10n.hubBadgeVaultKeeperDesc,
          'icon': '🔐',
          'unlocked': vaultNoteCount >= 3,
        },
        {
          'id': 'streak_3',
          'title': _l10n.hubBadgeStreakTitle,
          'desc': _l10n.hubBadgeStreakDesc,
          'icon': '🔥',
          'unlocked': streakDays >= 3,
        },
        {
          'id': 'scholar',
          'title': _l10n.hubBadgeScholarTitle,
          'desc': _l10n.hubBadgeScholarDesc,
          'icon': '🎓',
          'unlocked': subjects.isNotEmpty,
        },
      ];

  int get unlockedBadgesCount =>
      badgesList.where((b) => b['unlocked'] == true).length;

  /// إحصائيات سريعة للوحة القيادة
  int get completedHabitsCount => habits.where((h) => h['done'] == true).length;
  double get habitsProgress =>
      habits.isEmpty ? 0.0 : completedHabitsCount / habits.length;

  double get focusTodayProgress => dailyFocusGoalMinutes <= 0
      ? 0.0
      : (focusTodayMinutes / dailyFocusGoalMinutes).clamp(0.0, 1.0);

  /// جلسات التركيز المكتملة اليوم (من السجل اليومي).
  int get focusSessionsToday =>
      focusHistory[dayKey(DateTime.now())]?.sessions ?? 0;

  int get focusWeekMinutes =>
      focusMinutesLastDays(focusHistory, DateTime.now(), 7);

  int get focusWeekSessions =>
      focusSessionsLastDays(focusHistory, DateTime.now(), 7);

  /// سلسلة أيام التركيز المتتالية (غير سلسلة نشاط التطبيق العامة).
  int get focusStreakDays => focusCurrentStreak(focusHistory, DateTime.now());

  int get focusLongestStreakDays => focusLongestStreak(focusHistory);

  int get focusBestDayMinutesValue => focusBestDayMinutes(focusHistory);

  List<MapEntry<DateTime, FocusDay>> focusLast7Days() =>
      focusLastDays(focusHistory, DateTime.now(), 7);

  /// هل عادة التركيز موجودة/مكتملة اليوم؟ (ربط الجلسة بالعادة موجود
  /// أصلًا في completeFocusSession لكنه لم يكن يظهر في شاشة التركيز.)
  bool get hasFocusHabit => habits.any((h) => h['route'] == 'pomodoro');
  bool get focusHabitDoneToday =>
      habits.any((h) => h['route'] == 'pomodoro' && h['done'] == true);

  int get totalStudyTargetMinutes => subjects.fold<int>(
      0, (sum, s) => sum + (((s['target'] as num?)?.toInt() ?? 0) * 60));

  int get totalStudyDoneMinutes => subjects.fold<int>(
        0,
        (sum, s) => sum + ((s['doneMinutes'] as num?)?.toInt() ?? 0),
      );

  double get studyProgress => totalStudyTargetMinutes == 0
      ? 0.0
      : (totalStudyDoneMinutes / totalStudyTargetMinutes).clamp(0.0, 1.0);

  /// عدد العادات المنجزة في آخر [days] يوم (آخر عنصر = اليوم)،
  /// بتقويم حائطي لا يزيحه توقيت صيفي.
  List<MapEntry<DateTime, int>> habitsLastDays(int days) => habitLastDays(
        history: habitHistory,
        todayDoneCount: completedHabitsCount,
        days: days,
        now: DateTime.now(),
      );

  /// سلسلة أيام العادات: أيام متتالية أُنجزت فيها عادة على الأقل.
  int get habitStreak => habitStreakDays(
        history: habitHistory,
        todayDoneCount: completedHabitsCount,
        now: DateTime.now(),
      );

  /// تسجيل إتمام جلسة بومودورو (أو إنهاء مبكر بدقائق كاملة منقضية).
  ///
  /// إعادة التحميل أولًا تصلح عبور منتصف الليل: قبلها كانت دقائق أمس
  /// في الذاكرة تُضاف لليوم وتُكتب بتاريخ اليوم، والعادات لا تتصفّر.
  /// [countsForHabit] للإنهاء المبكر القصير: تُحسب الدقائق ولا تُكمل
  /// العادة (انظر focusEarlyFinishCountsForHabit). [at] لاستعادة جلسة
  /// انتهت أثناء إغلاق التطبيق: تُسجَّل في يوم انتهائها الفعلي.
  Future<void> completeFocusSession({
    required int minutes,
    String? linkedSubjectName,
    bool countsForHabit = true,
    DateTime? at,
  }) async {
    await init(force: true);
    final prefs = await SharedPreferences.getInstance();
    final when = at ?? DateTime.now();
    final credited = minutes < 0 ? 0 : minutes;
    // جلسة انتهت أمس واكتُشفت اليوم: تُسجَّل في يومها ولا تلوّث
    // دقائق اليوم ولا عادة اليوم.
    final isToday = dayKey(when) == dayKey(DateTime.now());
    pomodoroCount++;
    totalFocusMinutes += credited;
    if (isToday) focusTodayMinutes += credited;
    focusHistory = recordFocusSession(
      focusHistory,
      at: when,
      minutes: credited,
    );
    await prefs.setInt('pomodoro_count', pomodoroCount);
    await prefs.setInt('total_focus_minutes', totalFocusMinutes);
    if (isToday) {
      await prefs.setString('thalab_focus_today_date', dayKey(when));
      await prefs.setInt('thalab_focus_today_min', focusTodayMinutes);
    }
    await prefs.setString(
      'focus_history_v1_json',
      encodeFocusHistory(focusHistory),
    );

    var habitsChanged = false;
    if (countsForHabit && isToday) {
      for (final h in habits) {
        if (h['route'] == 'pomodoro' && h['done'] != true) {
          h['done'] = true;
          lifetimeHabitsDone++;
          habitsChanged = true;
        }
      }
    }
    if (habitsChanged) {
      await _saveHabits(prefs);
      await prefs.setInt('thalab_lifetime_habits', lifetimeHabitsDone);
    }

    if (linkedSubjectName != null && linkedSubjectName.isNotEmpty) {
      final idx = subjects.indexWhere((s) => s['name'] == linkedSubjectName);
      if (idx != -1) {
        final currentMin = (subjects[idx]['doneMinutes'] as int?) ?? 0;
        final newMin = currentMin + credited;
        subjects[idx]['doneMinutes'] = newMin;
        subjects[idx]['done'] = newMin ~/ 60;
        await _saveSubjects(prefs);
      }
    }

    notifyListeners();
  }

  // --- إدارة الملف الشخصي الموسع ---
  Future<void> updateProfileExtended({
    required String name,
    required UserGender gender,
    required String avatarId,
    required String bio,
    required String faculty,
    required int focusGoalMin,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    userName = name.trim();
    userGender = gender;
    userAvatarId = avatarId;
    userBio = bio.trim();
    userFaculty = faculty.trim();
    dailyFocusGoalMinutes = focusGoalMin.clamp(15, 480);

    await prefs.setString('user_name', userName);
    await prefs.setString('user_gender', userGender.storageValue);
    await prefs.setString('user_avatar_id', userAvatarId);
    await prefs.setString('user_bio', userBio);
    await prefs.setString('user_faculty', userFaculty);
    await prefs.setInt('daily_focus_goal_min', dailyFocusGoalMinutes);
    notifyListeners();
  }

  Future<void> updateProfile(String name, UserGender gender) async {
    await updateProfileExtended(
      name: name,
      gender: gender,
      avatarId: userAvatarId,
      bio: userBio,
      faculty: userFaculty,
      focusGoalMin: dailyFocusGoalMinutes,
    );
  }

  Future<void> incrementDua() async {
    final prefs = await SharedPreferences.getInstance();
    sadaqahDuaCount++;
    await prefs.setInt('sadaqah_dua_count', sadaqahDuaCount);
    notifyListeners();
  }

  // --- إدارة العادات ---
  Future<void> addHabit(String title, {String? route}) async {
    if (title.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    habits.add({
      'title': title.trim(),
      'done': false,
      'route': knownHabitRoutes.contains(route) ? route : null,
    });
    await _saveHabits(prefs);
    notifyListeners();
  }

  Future<void> toggleHabit(int index, bool value) async {
    if (index < 0 || index >= habits.length) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final was = habits[index]['done'] == true;
    habits[index]['done'] = value;
    if (value && !was) {
      lifetimeHabitsDone++;
    }
    if (!value && was && lifetimeHabitsDone > 0) {
      lifetimeHabitsDone--;
    }
    await _saveHabits(prefs);
    await prefs.setInt('thalab_lifetime_habits', lifetimeHabitsDone);
    notifyListeners();
  }

  Future<void> removeHabit(int index) async {
    if (index < 0 || index >= habits.length) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    habits.removeAt(index);
    await _saveHabits(prefs);
    notifyListeners();
  }

  Future<void> _saveHabits(SharedPreferences prefs) async {
    await prefs.setString('thalab_habits_v2_json', jsonEncode(habits));
  }

  // --- إدارة المواد الدراسية ---
  Future<void> addSubject(String name, int targetHours) async {
    final prefs = await SharedPreferences.getInstance();
    subjects.add({
      'name': name.trim(),
      'target': targetHours.clamp(1, 300),
      'done': 0,
      'doneMinutes': 0,
    });
    await _saveSubjects(prefs);
    notifyListeners();
  }

  Future<void> adjustSubjectMinutes(int index, int deltaMinutes) async {
    if (index < 0 || index >= subjects.length) return;
    final prefs = await SharedPreferences.getInstance();
    final targetMin = (subjects[index]['target'] as int) * 60;
    final current = (subjects[index]['doneMinutes'] as int?) ?? 0;
    final updated = (current + deltaMinutes).clamp(0, targetMin);
    subjects[index]['doneMinutes'] = updated;
    subjects[index]['done'] = updated ~/ 60;
    await _saveSubjects(prefs);
    notifyListeners();
  }

  Future<void> removeSubject(int index) async {
    if (index < 0 || index >= subjects.length) return;
    final prefs = await SharedPreferences.getInstance();
    subjects.removeAt(index);
    await _saveSubjects(prefs);
    notifyListeners();
  }

  Future<void> _saveSubjects(SharedPreferences prefs) async {
    await prefs.setString('student_subjects_json', jsonEncode(subjects));
  }

  // --- إدارة الجدول الأسبوعي ---
  Future<void> addScheduleTask(String day, String task) async {
    if (!scheduleDayCodes.contains(day) || task.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    schedule.putIfAbsent(day, () => []);
    schedule[day] = sortScheduleTasks([...schedule[day]!, task.trim()]);
    await prefs.setString('student_schedule_json', jsonEncode(schedule));
    notifyListeners();
  }

  Future<void> removeScheduleTask(String day, int index) async {
    final tasks = schedule[day];
    if (tasks == null || index < 0 || index >= tasks.length) return;
    final prefs = await SharedPreferences.getInstance();
    tasks.removeAt(index);
    await prefs.setString('student_schedule_json', jsonEncode(schedule));
    notifyListeners();
  }

  // --- إدارة الملاحظات السرية ---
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
    notifyListeners();
  }

  /// تعديل ملاحظة موجودة (بالمعرّف) مع الإبقاء على التثبيت والتاريخ.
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
    notifyListeners();
    return true;
  }

  /// مسح الخزنة بالكامل (الملاحظات، الكبسولات، المفتاح المغلّف، مفتاح البصمة).
  /// هذا هو المسار الوحيد عند نسيان الرقم: المحتوى مشفّر ولا يوجد التفاف عليه.
  Future<void> wipeVault() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kNotes);
    await prefs.remove(_kCapsules);
    await prefs.remove(_kDekSalt);
    await prefs.remove(_kDekWrapped);
    await prefs.remove('vault_notes_count');
    await prefs.remove('vault_capsules_count');
    vaultNoteCount = 0;
    vaultCapsuleCount = 0;
    await clearVaultKeyForBiometrics();
    _vaultKey = null;
    notes = [];
    timeCapsules = [];
    notifyListeners();
  }

  Future<void> toggleNotePin(int index) async {
    final prefs = await SharedPreferences.getInstance();
    notes[index]['pinned'] = !(notes[index]['pinned'] == true);
    await _saveNotes(prefs);
    notifyListeners();
  }

  Future<void> removeNote(int index) async {
    final prefs = await SharedPreferences.getInstance();
    notes.removeAt(index);
    await _saveNotes(prefs);
    notifyListeners();
  }

  // --- كبسولة الزمن ---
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
    notifyListeners();
  }

  Future<void> removeTimeCapsule(int index) async {
    final prefs = await SharedPreferences.getInstance();
    timeCapsules.removeAt(index);
    await _saveCapsules(prefs);
    notifyListeners();
  }

  // --- الأدوات المفضلة والأخيرة ---
  // القواعد النقية في ToolOrganization؛ هنا التخزين والإشعار فقط.
  // قبل أي كتابة ننتظر التحميل: الفتح من البحث الشامل في رفيق قد
  // يسبق أول init، والكتابة فوق قوائم فارغة في الذاكرة كانت ستمسح
  // مفضلة/أخيرة محفوظة على الجهاز.
  Future<void> _ensureToolsLoaded() async {
    final running = _running;
    if (running != null) {
      await running;
    } else {
      await init();
    }
  }

  bool isFavoriteTool(String id) =>
      ToolOrganization.isFavorite(favoriteTools, id);

  Future<void> toggleFavoriteTool(String id) async {
    await _ensureToolsLoaded();
    favoriteTools = ToolOrganization.toggleFavorite(favoriteTools, id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(ToolOrganization.favoritesKey, favoriteTools);
    notifyListeners();
  }

  Future<void> registerToolUse(String id) async {
    await _ensureToolsLoaded();
    recentTools = ToolOrganization.registerRecent(recentTools, id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(ToolOrganization.recentsKey, recentTools);
    notifyListeners();
  }

  /// مسح «استخدمتها مؤخرًا» كلها بطلب صريح من المستخدم.
  Future<void> clearRecentTools() async {
    await _ensureToolsLoaded();
    recentTools = <String>[];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(ToolOrganization.recentsKey, recentTools);
    notifyListeners();
  }

  /// تصدير نسخة احتياطية كاملة بصيغة JSON.
  ///
  /// [includeSensitiveOptIn] للمسار المشفّر فقط: الحمولة الحساسة
  /// الاختيارية (دفتر دعائي/أدويتي بموافقة صريحة) لا تخرج في
  /// نسخة عادية أبدًا — انظر backup_prefs.
  Future<String> exportBackupJson({bool includeSensitiveOptIn = false}) async {
    await init(force: true);
    final qPrefs = await SharedPreferences.getInstance();
    final payload = {
      'app': 'Thalab Super App',
      'version': 3,
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': {
        'userName': userName,
        'userGender': userGender.storageValue,
        'userAvatarId': userAvatarId,
        'userBio': userBio,
        'userFaculty': userFaculty,
        'dailyFocusGoalMinutes': dailyFocusGoalMinutes,
      },
      'stats': {
        'khatmahRead': khatmahRead,
        'pomodoroCount': pomodoroCount,
        'totalFocusMinutes': totalFocusMinutes,
        'streakDays': streakDays,
        'lifetimeHabitsDone': lifetimeHabitsDone,
        'sadaqahDuaCount': sadaqahDuaCount,
      },
      'quran': {
        'completedPages':
            qPrefs.getStringList('quran_completed_pages') ?? <String>[],
        'bookmarks': qPrefs.getStringList('quran_bookmarks') ?? <String>[],
        'favSurahs': qPrefs.getStringList('quran_fav_surahs') ?? <String>[],
        'lastPage': qPrefs.getInt('quran_last_page') ?? 1,
      },
      'habits': habits,
      'habitHistory': habitHistory,
      'subjects': subjects,
      'schedule': schedule,
      // الخزنة (ملاحظات، حسابات، كبسولات) لا تدخل النسخة الاحتياطية العادية أبداً:
      // الملف نصي غير مشفّر ويمكن مشاركته، والخزنة مشفّرة برقمك فقط.
      'vaultExcluded': true,
      'favoriteTools': favoriteTools,
      // البند 10: كل إعدادات التطبيق (مواقيت، مؤذن، أذكار، ورد، مظهر، موقع...)
      // ما عدا أي مفتاح سرّي أو خاص بالخزنة.
      'prefs': backupSnapshotPrefs(qPrefs,
          includeSensitiveOptIn: includeSensitiveOptIn),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// تصدير نفس النسخة العادية مشفّرة بكلمة مرور المستخدم.
  ///
  /// التشفير يلفّ ناتج [exportBackupJson] نفسه، فاستبعاد الخزنة
  /// والأسرار (backup_prefs.dart) يسري على النسخة المشفّرة حرفيًا،
  /// ولا يوجد مسار تصدير موازٍ قد يتسرب منه سر. الاستثناء الوحيد
  /// المقصود: الحمولة الحساسة الاختيارية (دفتر دعائي/أدويتي) تدخل
  /// هنا فقط إن وافق صاحبها صراحةً في شاشتها. كلمة المرور لا
  /// تُخزَّن ولا تُسجَّل؛ نسيانها يعني النسخة غير قابلة للاستعادة.
  Future<String> exportEncryptedBackupJson(String password) async {
    final plain = await exportBackupJson(includeSensitiveOptIn: true);
    return BackupCrypto.encryptBackupJsonAsync(plain, password);
  }

  /// استيراد نسخة احتياطية كاملة من نص JSON (عادية أو مشفّرة).
  Future<bool> importBackupJson(String jsonStr, {String? password}) async =>
      (await importBackup(jsonStr, password: password)) ==
      BackupImportResult.success;

  /// استيراد بنتيجة مفصّلة للواجهة.
  ///
  /// النسخة المشفّرة تُفك بالكامل وتُتحقق بنية حمولتها قبل كتابة أي
  /// قيمة، فكلمة مرور خاطئة أو ملف مُعدَّل أو بنية فاسدة لا تترك
  /// استعادة جزئية. النسخ العادية القديمة تظل تُستورد كما هي.
  Future<BackupImportResult> importBackup(
    String jsonStr, {
    String? password,
  }) async {
    var plain = jsonStr;
    final wasEncrypted = BackupCrypto.isEncryptedBackupJson(jsonStr);
    if (wasEncrypted) {
      if (password == null || password.isEmpty) {
        return BackupImportResult.passwordRequired;
      }
      try {
        plain = await BackupCrypto.decryptBackupJsonAsync(jsonStr, password);
      } on BackupCryptoException catch (e) {
        return switch (e.error) {
          BackupCryptoError.wrongPasswordOrTampered =>
            BackupImportResult.wrongPasswordOrTampered,
          BackupCryptoError.unsupported =>
            BackupImportResult.unsupportedEncrypted,
          _ => BackupImportResult.invalidFile,
        };
      }
    }
    try {
      final decodedRaw = jsonDecode(plain);
      if (decodedRaw is! Map<String, dynamic> ||
          !_isValidBackupPayload(decodedRaw)) {
        return BackupImportResult.invalidFile;
      }
      final decoded = decodedRaw;

      final prefs = await SharedPreferences.getInstance();
      if (decoded['profile'] is Map) {
        final p = decoded['profile'] as Map;
        if (p['userName'] != null) {
          await prefs.setString('user_name', '${p['userName']}');
        }
        if (p['userGender'] != null) {
          // نسخة قديمة قد تحمل «ذكر»/«أنثى»؛ تُطبَّع للرمز الثابت.
          await prefs.setString(
            'user_gender',
            UserGender.fromStorage(p['userGender']).storageValue,
          );
        }
        if (p['userAvatarId'] != null) {
          await prefs.setString('user_avatar_id', '${p['userAvatarId']}');
        }
        if (p['userBio'] != null) {
          await prefs.setString('user_bio', '${p['userBio']}');
        }
        if (p['userFaculty'] != null) {
          await prefs.setString('user_faculty', '${p['userFaculty']}');
        }
        if (p['dailyFocusGoalMinutes'] is num) {
          await prefs.setInt(
            'daily_focus_goal_min',
            (p['dailyFocusGoalMinutes'] as num).toInt(),
          );
        }
      }
      if (decoded['stats'] is Map) {
        final s = decoded['stats'] as Map;
        Future<void> putInt(String k, String statKey) async {
          final v = s[statKey];
          if (v is num) {
            await prefs.setInt(k, v.toInt());
          }
        }

        await putInt('khatmah_pages_read', 'khatmahRead');
        await putInt('pomodoro_count', 'pomodoroCount');
        await putInt('total_focus_minutes', 'totalFocusMinutes');
        await putInt('thalab_streak_days', 'streakDays');
        await putInt('thalab_lifetime_habits', 'lifetimeHabitsDone');
        await putInt('sadaqah_dua_count', 'sadaqahDuaCount');
      }
      if (decoded['quran'] is Map) {
        final q = decoded['quran'] as Map;
        Future<void> putList(String k, String key) async {
          final v = q[key];
          if (v is List) {
            await prefs.setStringList(k, v.map((e) => '$e').toList());
          }
        }

        await putList('quran_completed_pages', 'completedPages');
        await putList('quran_bookmarks', 'bookmarks');
        await putList('quran_fav_surahs', 'favSurahs');
        final lp = q['lastPage'];
        if (lp is num) {
          await prefs.setInt('quran_last_page', lp.toInt().clamp(1, 604));
        }
        final done = q['completedPages'];
        if (done is List) {
          await prefs.setInt('khatmah_pages_read', done.length);
        }
      }
      if (decoded['habits'] is List) {
        await prefs.setString(
          'thalab_habits_v2_json',
          jsonEncode(decoded['habits']),
        );
      }
      if (decoded['habitHistory'] is Map) {
        await prefs.setString(
          'thalab_habit_history_json',
          jsonEncode(decoded['habitHistory']),
        );
      }
      if (decoded['subjects'] is List) {
        await prefs.setString(
          'student_subjects_json',
          jsonEncode(decoded['subjects']),
        );
      }
      if (decoded['schedule'] is Map) {
        await prefs.setString(
          'student_schedule_json',
          jsonEncode(decoded['schedule']),
        );
      }
      if (decoded['notes'] is List && vaultUnlocked) {
        notes = List<Map<String, dynamic>>.from(decoded['notes']);
        await _saveNotes(prefs);
      }
      if (decoded['timeCapsules'] is List && vaultUnlocked) {
        timeCapsules = List<Map<String, dynamic>>.from(decoded['timeCapsules']);
        await _saveCapsules(prefs);
      }
      if (decoded['favoriteTools'] is List) {
        await prefs.setStringList(
          ToolOrganization.favoritesKey,
          ToolOrganization.normalizeFavorites(
            (decoded['favoriteTools'] as List).map((e) => '$e'),
          ),
        );
      }
      // الإعدادات الكاملة (نسخة v3 وما بعدها). بتتطبّق بعد الحقول القديمة
      // عشان أحدث نسخة تكسب لو الملف فيه الاتنين.
      if (decoded['prefs'] is Map) {
        await restoreBackupPrefs(prefs, decoded['prefs'] as Map,
            allowSensitive: wasEncrypted);
        // لقطة الإعدادات قد تحمل قيمة الجنس العربية القديمة؛ تُطبَّع بعدها.
        final restoredGender = prefs.getString('user_gender');
        if (restoredGender != null) {
          await prefs.setString(
            'user_gender',
            UserGender.fromStorage(restoredGender).storageValue,
          );
        }
      }
      await init(force: true);
      return BackupImportResult.success;
    } catch (_) {
      return BackupImportResult.invalidFile;
    }
  }

  /// تحقق بنيوي كامل من حمولة النسخة قبل كتابة أي قيمة.
  ///
  /// الحقول الغائبة مقبولة (نسخ أقدم)، لكن الحاضر منها يجب أن يكون
  /// بالنوع المتوقع، وإلا رُفض الملف كله بدل استعادة نصف صالحة قد
  /// ترمي في المنتصف بعد كتابة جزء من البيانات.
  static bool _isValidBackupPayload(Map<String, dynamic> d) {
    if (d['app'] != 'Thalab Super App') return false;
    if (d['version'] != null && d['version'] is! num) return false;
    for (final k in const [
      'profile',
      'stats',
      'quran',
      'habitHistory',
      'schedule',
      'prefs'
    ]) {
      if (d[k] != null && d[k] is! Map) return false;
    }
    for (final k in const ['habits', 'subjects', 'favoriteTools']) {
      if (d[k] != null && d[k] is! List) return false;
    }
    // قوائم الخزنة القديمة تُحوَّل لـList<Map> عند الاستيراد،
    // فعناصرها يجب أن تكون خرائط فعلاً قبل أي كتابة.
    for (final k in const ['notes', 'timeCapsules']) {
      final v = d[k];
      if (v != null && (v is! List || v.any((e) => e is! Map))) return false;
    }
    final quran = d['quran'];
    if (quran is Map) {
      for (final k in const ['completedPages', 'bookmarks', 'favSurahs']) {
        if (quran[k] != null && quran[k] is! List) return false;
      }
    }
    // القيم المفردة الشاذة داخل الأقسام (إحصائية نصية مثلاً) يتخطاها
    // منطق الاستعادة بأمان كما كان، فلا نرفض نسخة قديمة بسببها.
    return true;
  }
}
