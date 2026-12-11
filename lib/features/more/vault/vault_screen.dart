import 'dart:async';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../core/pin_hash.dart';
import '../../../core/screen_secure.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/ui_kit.dart';
import '../vault2/vault2_screen.dart';

const _kPinHash = 'vault_pin_hash_v2';
const _kPinSalt = 'vault_pin_salt_v2';
const _kLegacyPin =
    'vault_pin_code'; // النسخة القديمة (نص عادي) تُرحَّل تلقائياً
const _kBio = 'vault_biometric_enabled';
const _kFails = 'vault_fail_count';
const _kLockUntil = 'vault_lock_until_ms';
const _maxFails = 5;

/// عدّاد المحاولات الخاطئة ومدة القفل في التخزين الآمن (Keystore) بدل
/// SharedPreferences العادية. مع ترحيل تلقائي من المكان القديم.
class _LockStore {
  static const _s = FlutterSecureStorage();

  static Future<int> getInt(SharedPreferences prefs, String key) async {
    try {
      final v = await _s.read(key: key).timeout(const Duration(seconds: 3));
      if (v != null) return int.tryParse(v) ?? 0;
    } catch (e) { debugPrint('vault_screen.dart: read secure-storage flag failed: $e'); }
    final old = prefs.getInt(key);
    if (old != null) {
      await setInt(prefs, key, old);
      await prefs.remove(key);
    }
    return old ?? 0;
  }

  static Future<void> setInt(SharedPreferences prefs, String key, int v) async {
    try {
      await _s.write(key: key, value: '$v').timeout(const Duration(seconds: 3));
      await prefs.remove(key);
    } catch (_) {
      await prefs.setInt(key, v); // لا نفقد الحماية إذا تعذّر التخزين الآمن
    }
  }

  static Future<void> clear(SharedPreferences prefs, String key) async {
    try {
      await _s.delete(key: key).timeout(const Duration(seconds: 3));
    } catch (e) { debugPrint('vault_screen.dart: delete secure-storage flag failed: $e'); }
    await prefs.remove(key);
  }
}

/// خزنة الثعلب: قفل PIN مُجزّأ (مملّح) + حماية من التخمين + بصمة + ملاحظات وحسابات وكبسولات زمن.
class SecureNotesVaultScreen extends StatefulWidget {
  const SecureNotesVaultScreen({super.key});

  @override
  State<SecureNotesVaultScreen> createState() => _SecureNotesVaultScreenState();
}

class _SecureNotesVaultScreenState extends State<SecureNotesVaultScreen>
    with WidgetsBindingObserver {
  final _hub = ThalabHubService.instance;
  final _localAuth = LocalAuthentication();

  bool _ready = false;
  bool _hasPin = false;
  bool _unlocked = false;
  bool _busy = false; // التحقق من الرقم جارٍ (خارج خيط الواجهة)
  bool _changingPin = false; // تغيير الرقم بعد إثبات الهوية والخزنة مفتوحة
  Timer? _clipTimer;
  bool _authBusy = false; // نافذة البصمة/قفل الهاتف مفتوحة: لا نقفل الخزنة بسببها
  bool _bioEnabled = false;
  String _entered = '';
  String? _firstPinForCreate; // في إنشاء PIN جديد: نطلب التأكيد
  int _fails = 0;
  DateTime? _lockUntil;
  Timer? _lockTicker;
  int _tab = 0;
  String _tag = 'الكل';
  String _query = '';
  final Set<String> _revealed = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ScreenSecure.enabled().then((on) {
      if (on) ScreenSecure.apply(true);
    });
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lockTicker?.cancel();
    _clipTimer?.cancel();
    ScreenSecure.apply(false);
    // الخروج من الشاشة يقفل الخزنة ويمسح المحتوى من الذاكرة (يتأخر حتى انتهاء البناء).
    final hub = _hub;
    Future.microtask(hub.lockVault);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // عند إخفاء التطبيق نقفل الخزنة فوراً.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      // نافذة البصمة نفسها تجعل التطبيق inactive: تجاهلها وإلا ضاع المفتاح أثناء تغيير الرقم.
      if (_authBusy) return;
      if ((_unlocked || _changingPin) && mounted) {
        setState(() {
          _unlocked = false;
          _changingPin = false;
          _firstPinForCreate = null;
          _revealed.clear();
        });
        _hub.lockVault();
      }
    }
  }

  Future<void> _init() async {
    await _hub.init();
    final prefs = await SharedPreferences.getInstance();
    final ms = await _LockStore.getInt(prefs, _kLockUntil);
    final fails = await _LockStore.getInt(prefs, _kFails);
    if (!mounted) return;
    setState(() {
      _hasPin = prefs.getString(_kPinHash) != null ||
          prefs.getString(_kLegacyPin) != null;
      _bioEnabled = prefs.getBool(_kBio) ?? false;
      _fails = fails;
      _lockUntil = ms > DateTime.now().millisecondsSinceEpoch
          ? DateTime.fromMillisecondsSinceEpoch(ms)
          : null;
      _ready = true;
    });
    _startTicker();
    if (_hasPin && _bioEnabled && _lockUntil == null) _biometric();
  }

  void _startTicker() {
    _lockTicker?.cancel();
    if (_lockUntil == null) return;
    _lockTicker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      if (_lockUntil != null && DateTime.now().isAfter(_lockUntil!)) {
        setState(() => _lockUntil = null);
        t.cancel();
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _biometric() async {
    if (_authBusy) return;
    _authBusy = true;
    try {
      final can = await _localAuth.canCheckBiometrics ||
          await _localAuth.isDeviceSupported();
      if (!can) return;
      final ok = await _localAuth.authenticate(
        localizedReason: 'افتح خزنة الثعلب',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      if (ok && mounted) {
        final opened = await _hub.unlockWithStoredKey();
        if (opened && mounted) {
          Haptics.mediumImpact();
          setState(() => _unlocked = true);
        } else if (mounted) {
          _toast('اكتب الرقم السري لفتح الملاحظات المشفّرة');
        }
      }
    } catch (e) {
      debugPrint('Biometric auth failed: $e');
    } finally {
      _authBusy = false;
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  // ------------------------------------------------------------ PIN logic
  Future<bool> _verifyStored(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final hash = prefs.getString(_kPinHash);
    if (hash != null) {
      return PinHash.verifyAsync(pin, prefs.getString(_kPinSalt) ?? '', hash);
    }
    // ترحيل من النسخة القديمة
    final legacy = prefs.getString(_kLegacyPin);
    if (legacy != null && legacy == pin) {
      await _storePin(pin);
      return true;
    }
    return false;
  }

  Future<void> _storePin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final salt = PinHash.newSalt();
    await prefs.setString(_kPinSalt, salt);
    await prefs.setString(_kPinHash, await PinHash.hashPinAsync(pin, salt));
    await prefs.remove(_kLegacyPin);
    await _LockStore.setInt(prefs, _kFails, 0);
  }

  Future<void> _onDigit(String d) async {
    if (_lockUntil != null || _busy) return;
    if (_entered.length >= 4) return;
    Haptics.selectionClick();
    setState(() => _entered += d);
    if (_entered.length < 4) return;

    final pin = _entered;
    setState(() {
      _entered = '';
      _busy = true;
    });
    try {
      await _handlePin(pin);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handlePin(String pin) async {
    if (!_hasPin || _changingPin) {
      // إنشاء PIN: إدخال ثم تأكيد
      if (_firstPinForCreate == null) {
        setState(() => _firstPinForCreate = pin);
        _toast('أعد إدخال الرقم للتأكيد');
      } else if (_firstPinForCreate == pin) {
        final keptKey = _hub.vaultUnlocked;
        // الترتيب مهم: نلفّ المفتاح أولاً، ولا نكتب الرقم الجديد إلا بعد نجاحه.
        final opened =
            keptKey ? await _hub.rewrapVault(pin) : await _hub.unlockVault(pin);
        if (!opened) {
          Haptics.heavyImpact();
          _toast('تعذّر تجهيز تشفير الخزنة، حاول مرة أخرى');
          return;
        }
        await _storePin(pin);
        if (_bioEnabled) await _hub.storeVaultKeyForBiometrics();
        setState(() {
          _hasPin = true;
          _changingPin = false;
          _firstPinForCreate = null;
          _unlocked = true;
        });
        _toast('تم تعيين الرقم السري للخزنة ✓');
      } else {
        setState(() => _firstPinForCreate = null);
        Haptics.heavyImpact();
        _toast('الرقمان غير متطابقين، ابدأ من جديد');
      }
      return;
    }

    if (await _verifyStored(pin)) {
      final opened = await _hub.unlockVault(pin);
      if (!opened) {
        Haptics.heavyImpact();
        _toast('تعذّر فتح المحتوى المشفّر. لم يُحذف شيء، حاول مرة أخرى.');
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      await _LockStore.setInt(prefs, _kFails, 0);
      if (_bioEnabled) await _hub.storeVaultKeyForBiometrics();
      setState(() {
        _fails = 0;
        _unlocked = true;
      });
      return;
    }

    Haptics.heavyImpact();
    final prefs = await SharedPreferences.getInstance();
    _fails++;
    await _LockStore.setInt(prefs, _kFails, _fails);
    if (_fails >= _maxFails) {
      // مدة القفل تتضاعف مع كل مجموعة محاولات خاطئة (30 ث، 60 ث، ...)
      final rounds = (_fails ~/ _maxFails);
      final until = DateTime.now().add(Duration(seconds: 30 * rounds));
      await _LockStore.setInt(prefs, _kLockUntil, until.millisecondsSinceEpoch);
      setState(() => _lockUntil = until);
      _startTicker();
      _toast('محاولات كثيرة، الخزنة مقفولة مؤقتاً');
    } else {
      _toast('الرقم السري غير صحيح (${_maxFails - _fails} محاولات متبقية)');
    }
  }

  /// تغيير الرقم والخزنة مفتوحة: يلزم إثبات هوية الجهاز (بصمة أو قفل الهاتف)،
  /// وإن لم يكن الجهاز يدعم ذلك يُطلب الرقم الحالي. لا شيء يُحذف قبل نجاح الرقم الجديد.
  Future<void> _changePin() async {
    var proven = false;
    _authBusy = true;
    try {
      final can = await _localAuth.canCheckBiometrics ||
          await _localAuth.isDeviceSupported();
      if (can) {
        proven = await _localAuth.authenticate(
          localizedReason: 'أكّد هويتك لتغيير رقم الخزنة',
          options: const AuthenticationOptions(
            biometricOnly: false,
            stickyAuth: true,
          ),
        );
      } else {
        proven = await _askCurrentPin();
      }
    } catch (e) {
      debugPrint('change pin auth: $e');
      _authBusy = false;
      proven = await _askCurrentPin();
    } finally {
      _authBusy = false;
    }
    if (!proven || !mounted) return;
    if (!_hub.vaultUnlocked) {
      // المفتاح لم يعد في الذاكرة (قُفلت الخزنة أثناء الإثبات): نرجع لشاشة القفل.
      setState(() => _unlocked = false);
      _toast('انقفلت الخزنة، افتحها من جديد ثم غيّر الرقم');
      return;
    }
    setState(() {
      _changingPin = true;
      _firstPinForCreate = null;
      _unlocked = false; // شاشة إدخال الرقم الجديد؛ المفتاح باقٍ في الذاكرة
    });
  }

  Future<bool> _askCurrentPin() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الرقم السري الحالي'),
        content: TextField(
          controller: c,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 4,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    final good = await _verifyStored(c.text);
    if (!good) _toast('الرقم غير صحيح');
    return good;
  }

  /// نسيت الرقم: المحتوى مشفّر بمفتاح مشتق من الرقم، فلا يوجد التفاف عليه.
  /// الطريق الوحيد مسح الخزنة بالكامل بعد تأكيد صريح.
  Future<void> _forgotPinDialog() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نسيت الرقم السري؟'),
        content: const Text(
          'لا يمكن استرجاع الرقم، وملاحظاتك مشفّرة به. الخيار الوحيد هو مسح الخزنة بالكامل (كل الملاحظات والكبسولات) ثم البدء برقم جديد. لا يمكن التراجع.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('مسح كل شيء'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _hub.wipeVault();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kPinHash);
    await prefs.remove(_kPinSalt);
    await prefs.remove(_kLegacyPin);
    await prefs.remove(_kBio);
    await _LockStore.clear(prefs, _kFails);
    await _LockStore.clear(prefs, _kLockUntil);
    if (!mounted) return;
    setState(() {
      _hasPin = false;
      _unlocked = false;
      _bioEnabled = false;
      _fails = 0;
      _lockUntil = null;
      _firstPinForCreate = null;
    });
    _toast('تم مسح الخزنة. أنشئ رقماً جديداً');
  }

  Future<void> _toggleBio() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _bioEnabled = !_bioEnabled);
    await prefs.setBool(_kBio, _bioEnabled);
    if (_bioEnabled) {
      await _hub.storeVaultKeyForBiometrics();
    } else {
      await _hub.clearVaultKeyForBiometrics();
    }
    _toast(_bioEnabled ? 'تم تفعيل الفتح بالبصمة ✓' : 'تم إيقاف الفتح بالبصمة');
  }

  // ------------------------------------------------------------------ UI
  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (!_unlocked) return _buildLock(context);
    return _buildVault(context);
  }

  Widget _buildLock(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final creating = !_hasPin || _changingPin;
    final locked = _lockUntil != null;
    final remain =
        locked ? _lockUntil!.difference(DateTime.now()).inSeconds + 1 : 0;

    final title = locked
        ? 'مقفولة مؤقتاً، حاول بعد $remain ث'
        : creating
            ? (_firstPinForCreate == null
                ? 'أنشئ رقماً سرياً (4 أرقام)'
                : 'أعد إدخال الرقم للتأكيد')
            : 'أدخل الرقم السري';

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('خزنة الثعلب')),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 12),
            FoxMascot(size: 84, mood: locked ? FoxMood.sleepy : FoxMood.idle),
            const SizedBox(height: 14),
            Icon(
              locked ? Icons.lock_clock_rounded : Icons.lock_rounded,
              color: primary,
              size: 30,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 18,
              child: _busy
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'جارٍ التحقق...',
                          style: TextStyle(
                            fontSize: 12,
                            color: thalabMuted(context),
                          ),
                        ),
                      ],
                    )
                  : null,
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                4,
                (i) => Container(
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _entered.length ? primary : Colors.transparent,
                    border: Border.all(color: primary, width: 2),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: GridView.count(
                  crossAxisCount: 3,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 16,
                  childAspectRatio: 1.45,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final d in [
                      '1',
                      '2',
                      '3',
                      '4',
                      '5',
                      '6',
                      '7',
                      '8',
                      '9',
                    ])
                      _pinKey(context, d, () => _onDigit(d)),
                    _iconKey(
                      context,
                      (_hasPin && _bioEnabled)
                          ? Icons.fingerprint_rounded
                          : Icons.circle_outlined,
                      (_hasPin && _bioEnabled && !locked) ? _biometric : null,
                    ),
                    _pinKey(context, '0', () => _onDigit('0')),
                    _iconKey(context, Icons.backspace_outlined, () {
                      if (_entered.isNotEmpty) {
                        setState(
                          () => _entered = _entered.substring(
                            0,
                            _entered.length - 1,
                          ),
                        );
                      }
                    }),
                  ],
                ),
              ),
            ),
            if (_changingPin)
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _changingPin = false;
                          _firstPinForCreate = null;
                          _unlocked = _hub.vaultUnlocked;
                        }),
                child: const Text('إلغاء تغيير الرقم'),
              )
            else if (_hasPin)
              TextButton(
                onPressed: _busy ? null : _forgotPinDialog,
                child: const Text('نسيت الرقم؟'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _pinKey(BuildContext context, String label, VoidCallback onTap) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).cardColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      onPressed: onTap,
      child: Text(
        label,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _iconKey(BuildContext context, IconData icon, VoidCallback? onTap) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(
        icon,
        size: 30,
        color: onTap == null
            ? Colors.transparent
            : Theme.of(context).colorScheme.primary,
      ),
    );
  }

  Widget _buildVault(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: const Text('خزنة الثعلب'),
            actions: [
              IconButton(
                tooltip: 'قفل الخزنة',
                icon: Icon(Icons.lock_outline_rounded, color: primary),
                onPressed: () {
                  _hub.lockVault();
                  setState(() {
                    _unlocked = false;
                    _revealed.clear();
                  });
                },
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'bio') _toggleBio();
                  if (v == 'pin') _changePin();
                  if (v == 'vault2') {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const Vault2Screen(),
                      ),
                    );
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'bio',
                    child: Text(
                      _bioEnabled
                          ? 'إيقاف الفتح بالبصمة'
                          : 'تفعيل الفتح بالبصمة',
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'pin',
                    child: Text('تغيير الرقم السري'),
                  ),
                  const PopupMenuItem(
                    value: 'vault2',
                    child: Text('الخزنة الجديدة (صور وملفات)'),
                  ),
                ],
              ),
            ],
          ),
          floatingActionButton: _tab == 0
              ? FloatingActionButton.extended(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  onPressed: _openAddNote,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('إضافة'),
                )
              : FloatingActionButton.extended(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  onPressed: _openAddCapsule,
                  icon: const Icon(Icons.hourglass_top_rounded),
                  label: const Text('كبسولة جديدة'),
                ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: Center(
                          child: Text('🔐 الملاحظات (${_hub.notes.length})'),
                        ),
                        selected: _tab == 0,
                        showCheckmark: false,
                        selectedColor: primary,
                        onSelected: (_) => setState(() => _tab = 0),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: Center(
                          child: Text('⏳ كبسولة (${_hub.timeCapsules.length})'),
                        ),
                        selected: _tab == 1,
                        showCheckmark: false,
                        selectedColor: primary,
                        onSelected: (_) => setState(() => _tab = 1),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _tab == 0 ? _notesView(context) : _capsulesView(context),
              ),
            ],
          ),
        );
      },
    );
  }

  // --------------------------------------------------------------- notes
  Widget _notesView(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final tags = ['الكل', 'شخصي', 'حسابات', 'دراسة'];
    final q = _query.trim().toLowerCase();
    final items = <MapEntry<int, Map<String, dynamic>>>[];
    for (var i = 0; i < _hub.notes.length; i++) {
      final n = _hub.notes[i];
      final tagOk = _tag == 'الكل' || (n['tag'] ?? 'شخصي') == _tag;
      final queryOk = q.isEmpty ||
          '${n['title']}'.toLowerCase().contains(q) ||
          '${n['body']}'.toLowerCase().contains(q);
      if (tagOk && queryOk) items.add(MapEntry(i, n));
    }
    items.sort(
      (a, b) => ((b.value['pinned'] == true) ? 1 : 0).compareTo(
        (a.value['pinned'] == true) ? 1 : 0,
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
      children: [
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: 'ابحث في ملاحظاتك...',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: Theme.of(context).cardColor,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            for (final t in tags)
              ChoiceChip(
                label: Text(t),
                selected: _tag == t,
                showCheckmark: false,
                selectedColor: primary,
                labelStyle: TextStyle(
                  color: _tag == t
                      ? Colors.white
                      : Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.bold,
                ),
                onSelected: (_) => setState(() => _tag = t),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 30),
            child: FoxEmptyState(
              mood: FoxMood.happy,
              title: 'الخزنة فارغة حالياً',
              subtitle: 'احفظ ملاحظاتك أو بيانات الحسابات المهمة هنا.',
            ),
          ),
        for (final e in items) _noteCard(context, e.key, e.value),
      ],
    );
  }

  Widget _noteCard(BuildContext context, int index, Map<String, dynamic> n) {
    final primary = Theme.of(context).colorScheme.primary;
    final id = '${n['id'] ?? index}';
    final isAccount = n['isSecretAccount'] == true;
    final revealed = _revealed.contains(id);
    final exp = n['expiresAtMs'] as int?;
    final expText = exp == null
        ? null
        : 'ينتهي خلال ${((exp - DateTime.now().millisecondsSinceEpoch) / 3600000).ceil()} س';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: primary.withValues(alpha: n['pinned'] == true ? 0.5 : 0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (n['pinned'] == true)
                Icon(Icons.push_pin_rounded, size: 16, color: primary),
              if (n['pinned'] == true) const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${n['title']}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                '${n['tag'] ?? 'شخصي'}',
                style: TextStyle(color: primary, fontSize: 11),
              ),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'pin') await _hub.toggleNotePin(index);
                  if (v == 'edit') _openAddNote(editIndex: index);
                  if (v == 'del') await _confirmDeleteNote(index);
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'pin',
                    child: Text(
                      n['pinned'] == true ? 'إلغاء التثبيت' : 'تثبيت',
                    ),
                  ),
                  const PopupMenuItem(value: 'edit', child: Text('تعديل')),
                  const PopupMenuItem(value: 'del', child: Text('حذف')),
                ],
              ),
            ],
          ),
          if ('${n['body']}'.isNotEmpty) ...[
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() {
                revealed ? _revealed.remove(id) : _revealed.add(id);
              }),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      revealed ? '${n['body']}' : '••••••••••••',
                      maxLines: revealed ? null : 1,
                      style: TextStyle(
                        fontSize: 13,
                        color: thalabMuted(context),
                        letterSpacing: revealed ? 0 : 2,
                      ),
                    ),
                  ),
                  Icon(
                    revealed
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    size: 16,
                    color: thalabMuted(context),
                  ),
                ],
              ),
            ),
          ],
          if (isAccount) ...[
            const SizedBox(height: 8),
            _secretRow(context, 'المستخدم', '${n['secretUser']}', false, id),
            _secretRow(
              context,
              'كلمة المرور',
              '${n['secretPass']}',
              true,
              id,
              revealed: revealed,
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                '${n['date'] ?? ''}',
                style: TextStyle(fontSize: 11, color: thalabMuted(context)),
              ),
              if (expText != null) ...[
                const SizedBox(width: 8),
                Text(
                  expText,
                  style: const TextStyle(fontSize: 11, color: Colors.orange),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _secretRow(
    BuildContext context,
    String label,
    String value,
    bool isPass,
    String id, {
    bool revealed = false,
  }) {
    final shown =
        (isPass && !revealed) ? '••••••••' : (value.isEmpty ? '—' : value);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: TextStyle(fontSize: 12, color: thalabMuted(context)),
          ),
          Expanded(
            child: Text(
              shown,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          if (isPass)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: revealed ? 'إخفاء' : 'إظهار',
              icon: Icon(
                revealed
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                size: 18,
              ),
              onPressed: () => setState(() {
                revealed ? _revealed.remove(id) : _revealed.add(id);
              }),
            ),
          if (value.isNotEmpty)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'نسخ',
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                Haptics.lightImpact();
                _toast('تم نسخ $label ✓ (يُمسح من الحافظة بعد 30 ث)');
                _clipTimer?.cancel();
                _clipTimer = Timer(const Duration(seconds: 30), () async {
                  final cur = await Clipboard.getData(Clipboard.kTextPlain);
                  if (cur?.text == value) {
                    await Clipboard.setData(const ClipboardData(text: ''));
                  }
                });
              },
            ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteNote(int index) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الملاحظة؟'),
        content: const Text('لا يمكن التراجع عن الحذف.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true) await _hub.removeNote(index);
  }

  void _openAddNote({int? editIndex}) {
    final old = editIndex == null ? null : _hub.notes[editIndex];
    final title =
        TextEditingController(text: old == null ? '' : '${old['title']}');
    final body =
        TextEditingController(text: old == null ? '' : '${old['body']}');
    final user = TextEditingController(
      text: old == null ? '' : '${old['secretUser'] ?? ''}',
    );
    final pass = TextEditingController(
      text: old == null ? '' : '${old['secretPass'] ?? ''}',
    );
    String tag = old == null ? 'شخصي' : '${old['tag'] ?? 'شخصي'}';
    bool isAccount = old != null && old['isSecretAccount'] == true;
    int? expiry;
    final oldExp = old?['expiresAtMs'] as int?;
    if (oldExp != null) {
      final left =
          ((oldExp - DateTime.now().millisecondsSinceEpoch) / 3600000).ceil();
      expiry = left <= 1 ? 1 : (left <= 24 ? 24 : 168);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'العنوان'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: body,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'المحتوى'),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final t in ['شخصي', 'حسابات', 'دراسة'])
                      ChoiceChip(
                        label: Text(t),
                        selected: tag == t,
                        onSelected: (_) => setS(() {
                          tag = t;
                          if (t == 'حسابات') isAccount = true;
                        }),
                      ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('بيانات حساب (مستخدم وكلمة مرور)'),
                  value: isAccount,
                  onChanged: (v) => setS(() => isAccount = v),
                ),
                if (isAccount) ...[
                  TextField(
                    controller: user,
                    decoration: const InputDecoration(
                      labelText: 'اسم المستخدم',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: pass,
                    decoration: const InputDecoration(labelText: 'كلمة المرور'),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final h in <int?>[null, 1, 24, 168])
                      ChoiceChip(
                        label: Text(
                          h == null
                              ? 'بدون تدمير ذاتي'
                              : h == 168
                                  ? 'تدمير بعد أسبوع'
                                  : 'تدمير بعد $h س',
                        ),
                        selected: expiry == h,
                        onSelected: (_) => setS(() => expiry = h),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      if (title.text.trim().isEmpty &&
                          body.text.trim().isEmpty) {
                        return;
                      }
                      if (old != null) {
                        await _hub.updateNote(
                          '${old['id']}',
                          title.text,
                          body.text,
                          tag: tag,
                          isSecretAccount: isAccount,
                          secretUser: user.text.trim(),
                          secretPass: pass.text,
                          expiresInHours: expiry,
                        );
                      } else {
                        await _hub.addNote(
                          title.text,
                          body.text,
                          tag: tag,
                          isSecretAccount: isAccount,
                          secretUser: user.text.trim(),
                          secretPass: pass.text,
                          expiresInHours: expiry,
                        );
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child:
                        Text(old == null ? 'حفظ في الخزنة' : 'حفظ التعديلات'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ capsules
  Widget _capsulesView(BuildContext context) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final caps = _hub.timeCapsules;
    if (caps.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 30),
        child: FoxEmptyState(
          mood: FoxMood.studying,
          title: 'كبسولة الزمن',
          subtitle:
              'اكتب رسالة لنفسك في المستقبل، وتُفتح في التاريخ الذي تحدده.',
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
      itemCount: caps.length,
      itemBuilder: (ctx, i) {
        final c = caps[i];
        final unlockAt = (c['unlockAtMs'] as num?)?.toInt() ?? 0;
        final open = now >= unlockAt;
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: open ? 'إظهار / إخفاء الرسالة' : null,
                onPressed: open
                    ? () => setState(() {
                          final k = 'cap_${c['id']}';
                          _revealed.contains(k)
                              ? _revealed.remove(k)
                              : _revealed.add(k);
                        })
                    : null,
                icon: Icon(
                  open
                      ? (_revealed.contains('cap_${c['id']}')
                          ? Icons.visibility_off_rounded
                          : Icons.mark_email_read_rounded)
                      : Icons.hourglass_bottom_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${c['title']}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      !open
                          ? 'تُفتح في ${c['unlockDateStr']}'
                          : (_revealed.contains('cap_${c['id']}')
                              ? '${c['message']}'
                              : 'مفتوحة. اضغط لإظهار الرسالة'),
                      style: TextStyle(
                        fontSize: 12,
                        color: thalabMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.redAccent,
                ),
                onPressed: () async {
                  if (!open) {
                    _toast('لا يمكن حذف كبسولة قبل موعد فتحها');
                    return;
                  }
                  await _hub.removeTimeCapsule(i);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _openAddCapsule() {
    final title = TextEditingController();
    final msg = TextEditingController();
    DateTime? date;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: const InputDecoration(labelText: 'العنوان'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: msg,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'رسالتك لنفسك'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month_rounded),
                label: Text(
                  date == null
                      ? 'اختر تاريخ الفتح'
                      : '${date!.year}/${date!.month}/${date!.day}',
                ),
                onPressed: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: now.add(const Duration(days: 30)),
                    firstDate: now.add(const Duration(days: 1)),
                    lastDate: now.add(const Duration(days: 365 * 10)),
                  );
                  if (d != null) setS(() => date = d);
                },
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    if (date == null || msg.text.trim().isEmpty) return;
                    await _hub.addTimeCapsule(
                      title: title.text,
                      message: msg.text,
                      unlockDate: date!,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('حفظ الكبسولة'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
