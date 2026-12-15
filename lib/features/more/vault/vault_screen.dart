import 'dart:async';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'vault_lock_store.dart';

import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../core/pin_hash.dart';
import '../../../core/screen_secure.dart';
import '../../../core/theme.dart';
import '../../../l10n/app_localizations.dart';

import '../../../core/thalab_hub_service.dart';
import '../../../core/ui_kit.dart';
import '../vault2/vault2_screen.dart';
import '../../../core/design/thalab_design.dart';

// وسوم الملاحظات قيم مخزّنة في البيانات نفسها، فتفضل عربية كقيمة
// تخزين ولا تُترجم؛ العرض بس هو اللي بيتترجم عبر [_tagLabel].
const String _kTagAll = 'الكل';
const String _kTagPersonal = 'شخصي';
const String _kTagAccounts = 'حسابات';
const String _kTagStudy = 'دراسة';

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

/// الخزنة القديمة (ملاحظات/حسابات/كبسولات برقم 4 أرقام).
///
/// توحيد الخزنة (Task C): مدخل واحد فقط هو الخزنة الموحّدة
/// [Vault2Screen]. أي فتح افتراضي لهذه الشاشة (مسار قديم/رابط عميق)
/// يُحوَّل فورًا للموحّدة، بلا قراءة أو كتابة أو حذف أو ترحيل لأي
/// بيانات قديمة — الترحيل يبقى عرضًا صريحًا داخل الموحّدة برقم
/// القديمة، ونسخة القديمة لا تُحذف إلا بضغطة المستخدم بعد تحقق
/// النقل (انظر docs/NAVIGATION_MERGES.md).
///
/// الاستثناء الوحيد [legacyBackupAccess]: فتح صريح من داخل الخزنة
/// الموحّدة المفتوحة أصلًا لعرض نسخة القديمة الاحتياطية كما هي،
/// حتى لا يُقفل باب الوصول لبيانات لم تُرحَّل بعد. لا مدخل آخر يمرّره.
class SecureNotesVaultScreen extends StatefulWidget {
  final bool legacyBackupAccess;
  const SecureNotesVaultScreen({super.key, this.legacyBackupAccess = false});

  @override
  State<SecureNotesVaultScreen> createState() => _SecureNotesVaultScreenState();
}

class _SecureNotesVaultScreenState extends State<SecureNotesVaultScreen>
    with WidgetsBindingObserver {
  /// نصوص الواجهة من ARB. لا نص عربي صلب في الشاشة بعد الترحيل.
  AppLocalizations get _l10n => AppLocalizations.of(context);

  /// تسمية الوسم للعرض من قيمة التخزين.
  String _tagLabel(String raw) => switch (raw) {
        _kTagAll => _l10n.vaultTagAll,
        _kTagPersonal => _l10n.vaultTagPersonal,
        _kTagAccounts => _l10n.vaultTagAccounts,
        _kTagStudy => _l10n.vaultTagStudy,
        _ => raw,
      };
  final _hub = ThalabHubService.instance;
  final _localAuth = LocalAuthentication();

  bool _ready = false;
  bool _hasPin = false;
  bool _unlocked = false;
  bool _busy = false; // التحقق من الرقم جارٍ (خارج خيط الواجهة)
  bool _changingPin = false; // تغيير الرقم بعد إثبات الهوية والخزنة مفتوحة
  Timer? _clipTimer;
  bool _authBusy =
      false; // نافذة البصمة/قفل الهاتف مفتوحة: لا نقفل الخزنة بسببها
  bool _bioEnabled = false;
  String _entered = '';
  String? _firstPinForCreate; // في إنشاء PIN جديد: نطلب التأكيد
  int _fails = 0;
  DateTime? _lockUntil;
  Timer? _lockTicker;
  int _tab = 0;
  String _tag = _kTagAll;
  String _query = '';
  final Set<String> _revealed = {};

  @override
  void initState() {
    super.initState();
    // تحويل للموحّدة: لا تهيئة ولا لمس لبيانات القديمة إطلاقًا.
    if (!widget.legacyBackupAccess) return;
    WidgetsBinding.instance.addObserver(this);
    ScreenSecure.enabled().then((on) {
      if (on) ScreenSecure.apply(true);
    });
    _init();
  }

  @override
  void dispose() {
    if (!widget.legacyBackupAccess) {
      super.dispose();
      return;
    }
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
    final ms = await VaultLockStore.getInt(prefs, _kLockUntil);
    final fails = await VaultLockStore.getInt(prefs, _kFails);
    if (!mounted) return;
    setState(() {
      _hasPin = ThalabHubService.vaultPinRecord(prefs) != null ||
          prefs.getString(_kPinHash) != null ||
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
        localizedReason: _l10n.vaultUnlockReason,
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
          _toast(_l10n.vaultEnterPinHint);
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
    final record = ThalabHubService.vaultPinRecord(prefs);
    if (record != null) {
      return PinHash.verifyAsync(pin, record.$1, record.$2);
    }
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
    await VaultLockStore.setInt(prefs, _kFails, 0);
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
      // إنشاء/تغيير فقط: الرقم المكرّر بالكامل سهل التخمين فيُرفض
      // فورًا؛ فتح خزنة برقم ضعيف موجود أصلًا لا يتأثر.
      if (ThalabHubService.isWeakVaultPin(pin)) {
        setState(() => _firstPinForCreate = null);
        Haptics.heavyImpact();
        _toast(_l10n.vaultWeakPin);
        return;
      }
      // إنشاء PIN: إدخال ثم تأكيد
      if (_firstPinForCreate == null) {
        setState(() => _firstPinForCreate = pin);
        _toast(_l10n.vaultReenterPin);
      } else if (_firstPinForCreate == pin) {
        // كتابة ذرية واحدة: مغلّف المفتاح وبصمة الرقم معًا، فلا حالة
        // ممزقة بينهما عند انقطاع الطاقة أو قتل التطبيق.
        final pinSalt = PinHash.newSalt();
        final pinHash = await PinHash.hashPinAsync(pin, pinSalt);
        final opened = await _hub.setVaultPin(pin, pinSalt, pinHash);
        if (!opened) {
          Haptics.heavyImpact();
          _toast(_l10n.vaultCryptoSetupFailed);
          return;
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_kLegacyPin);
        await VaultLockStore.setInt(prefs, _kFails, 0);
        if (_bioEnabled) await _hub.storeVaultKeyForBiometrics();
        setState(() {
          _hasPin = true;
          _changingPin = false;
          _firstPinForCreate = null;
          _unlocked = true;
        });
        _toast(_l10n.vaultPinSet);
      } else {
        setState(() => _firstPinForCreate = null);
        Haptics.heavyImpact();
        _toast(_l10n.vaultPinMismatch);
      }
      return;
    }

    if (await _verifyStored(pin)) {
      final opened = await _hub.unlockVault(pin);
      if (!opened) {
        Haptics.heavyImpact();
        _toast(_l10n.vaultOpenFailed);
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      await VaultLockStore.setInt(prefs, _kFails, 0);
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
    await VaultLockStore.setInt(prefs, _kFails, _fails);
    if (_fails >= _maxFails) {
      // مدة القفل تتضاعف مع كل مجموعة محاولات خاطئة (30 ث، 60 ث، ...)
      final rounds = (_fails ~/ _maxFails);
      final until = DateTime.now().add(Duration(seconds: 30 * rounds));
      await VaultLockStore.setInt(
          prefs, _kLockUntil, until.millisecondsSinceEpoch);
      setState(() => _lockUntil = until);
      _startTicker();
      _toast(_l10n.vaultTooManyAttempts);
    } else {
      _toast(_l10n.vaultWrongPinRemaining(_maxFails - _fails));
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
          localizedReason: _l10n.vaultConfirmIdentityReason,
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
      _toast(_l10n.vaultLockedChangePin);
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
        title: Text(_l10n.vaultCurrentPinTitle),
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
            child: Text(_l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_l10n.vaultConfirm),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    final good = await _verifyStored(c.text);
    if (!good) _toast(_l10n.vaultWrongPin);
    return good;
  }

  /// نسيت الرقم: المحتوى مشفّر بمفتاح مشتق من الرقم، فلا يوجد التفاف عليه.
  /// الطريق الوحيد مسح الخزنة بالكامل بعد تأكيد صريح.
  Future<void> _forgotPinDialog() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_l10n.vaultForgotPin),
        content: Text(
          _l10n.vaultForgotPinBody,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_l10n.commonCancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: MoreSunny.ember),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_l10n.vaultWipeAll),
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
    await VaultLockStore.clear(prefs, _kFails);
    await VaultLockStore.clear(prefs, _kLockUntil);
    if (!mounted) return;
    setState(() {
      _hasPin = false;
      _unlocked = false;
      _bioEnabled = false;
      _fails = 0;
      _lockUntil = null;
      _firstPinForCreate = null;
    });
    _toast(_l10n.vaultWiped);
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
    _toast(_bioEnabled ? _l10n.vaultBiometricOn : _l10n.vaultBiometricOff);
  }

  // ------------------------------------------------------------------ UI
  @override
  Widget build(BuildContext context) {
    // مدخل قديم افتراضي: تحويل مباشر للخزنة الموحّدة (مدخل واحد).
    if (!widget.legacyBackupAccess) return const Vault2Screen();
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
        ? _l10n.vaultLockedRetry(remain)
        : creating
            ? (_firstPinForCreate == null
                ? _l10n.vaultCreatePin
                : _l10n.vaultReenterPin)
            : _l10n.vaultEnterPin;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(_l10n.vaultTitle)),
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
                          _l10n.vaultVerifying,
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
                      (_hasPin && _bioEnabled)
                          ? _l10n.vaultOpenBiometric
                          : null,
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
                    }, _l10n.vaultDeletePin),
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
                child: Text(_l10n.vaultCancelPinChange),
              )
            else if (_hasPin)
              TextButton(
                onPressed: _busy ? null : _forgotPinDialog,
                child: Text(_l10n.vaultForgotPinShort),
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

  Widget _iconKey(BuildContext context, IconData icon, VoidCallback? onTap,
      String? tooltip) {
    return IconButton(
      tooltip: tooltip,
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
            title: Text(_l10n.vaultTitle),
            actions: [
              IconButton(
                tooltip: _l10n.vaultLockNow,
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
                          ? _l10n.vaultDisableBiometric
                          : _l10n.vaultEnableBiometric,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'pin',
                    child: Text(_l10n.vaultChangePin),
                  ),
                  PopupMenuItem(
                    value: 'vault2',
                    child: Text(_l10n.vaultNewVaultEntry),
                  ),
                ],
              ),
            ],
          ),
          floatingActionButton: _tab == 0
              ? FloatingActionButton.extended(
                  backgroundColor: primary,
                  foregroundColor: ThalabTheme.onAccent,
                  onPressed: _openAddNote,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(_l10n.commonAdd),
                )
              : FloatingActionButton.extended(
                  backgroundColor: primary,
                  foregroundColor: ThalabTheme.onAccent,
                  onPressed: _openAddCapsule,
                  icon: const Icon(Icons.hourglass_top_rounded),
                  label: Text(_l10n.vaultNewCapsule),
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
                          child: Text(_l10n.vaultNotesTab(_hub.notes.length)),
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
                          child: Text(
                              _l10n.vaultCapsulesTab(_hub.timeCapsules.length)),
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
    final tags = [
      _l10n.vaultTagAll,
      _l10n.vaultTagPersonal,
      _l10n.vaultTagAccounts,
      _l10n.vaultTagStudy
    ];
    final q = _query.trim().toLowerCase();
    final items = <MapEntry<int, Map<String, dynamic>>>[];
    for (var i = 0; i < _hub.notes.length; i++) {
      final n = _hub.notes[i];
      final tagOk = _tag == _l10n.vaultTagAll ||
          (n['tag'] ?? _l10n.vaultTagPersonal) == _tag;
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
            hintText: _l10n.vaultSearchHint,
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
                label: Text(_tagLabel(t)),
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
          Padding(
            padding: const EdgeInsets.only(top: 30),
            child: FoxEmptyState(
              mood: FoxMood.happy,
              title: _l10n.vaultEmptyTitle,
              subtitle: _l10n.vaultEmptySubtitle,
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
        : _l10n.vaultExpiresIn(
            ((exp - DateTime.now().millisecondsSinceEpoch) / 3600000).ceil());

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
                '${n['tag'] ?? _l10n.vaultTagPersonal}',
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
                      n['pinned'] == true
                          ? _l10n.vaultUnpin
                          : _l10n.vaultPinAction,
                    ),
                  ),
                  PopupMenuItem(
                      value: 'edit', child: Text(_l10n.vaultEditAction)),
                  PopupMenuItem(value: 'del', child: Text(_l10n.commonDelete)),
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
            _secretRow(
                context, _l10n.vaultUserLabel, '${n['secretUser']}', false, id),
            _secretRow(
              context,
              _l10n.vaultPasswordLabel,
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
                  style:
                      const TextStyle(fontSize: 11, color: MoreSunny.goldDeep),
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
              tooltip: revealed ? _l10n.vaultHide : _l10n.vaultShow,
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
              tooltip: _l10n.vaultCopy,
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                Haptics.lightImpact();
                _toast(_l10n.vaultCopied(label));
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
        title: Text(_l10n.vaultDeleteNoteTitle),
        content: Text(_l10n.vaultDeleteNoteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_l10n.commonCancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: MoreSunny.ember),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_l10n.commonDelete),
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
    String tag = old == null
        ? _l10n.vaultTagPersonal
        : '${old['tag'] ?? _l10n.vaultTagPersonal}';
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
                  decoration: InputDecoration(labelText: _l10n.vaultFieldTitle),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: body,
                  maxLines: 3,
                  decoration:
                      InputDecoration(labelText: _l10n.vaultContentLabel),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final t in [_kTagPersonal, _kTagAccounts, _kTagStudy])
                      ChoiceChip(
                        label: Text(_tagLabel(t)),
                        selected: tag == t,
                        onSelected: (_) => setS(() {
                          tag = t;
                          if (t == _kTagAccounts) isAccount = true;
                        }),
                      ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_l10n.vaultAccountDataTitle),
                  value: isAccount,
                  onChanged: (v) => setS(() => isAccount = v),
                ),
                if (isAccount) ...[
                  TextField(
                    controller: user,
                    decoration: InputDecoration(
                      labelText: _l10n.vaultUsernameLabel,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: pass,
                    decoration:
                        InputDecoration(labelText: _l10n.vaultPasswordLabel),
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
                              ? _l10n.vaultNoSelfDestruct
                              : h == 168
                                  ? _l10n.vaultDestroyWeek
                                  : _l10n.vaultDestroyAfter(h),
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
                      foregroundColor: ThalabTheme.onAccent,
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
                    child: Text(old == null
                        ? _l10n.vaultSaveNew
                        : _l10n.vaultSaveEdits),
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
      return Padding(
        padding: const EdgeInsets.only(top: 30),
        child: FoxEmptyState(
          mood: FoxMood.studying,
          title: _l10n.vaultCapsuleTitle,
          subtitle: _l10n.vaultCapsuleSubtitle,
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
                tooltip: open ? _l10n.vaultToggleMessage : null,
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
                          ? _l10n.vaultOpensAt(c['unlockDateStr']!)
                          : (_revealed.contains('cap_${c['id']}')
                              ? '${c['message']}'
                              : _l10n.vaultCapsuleOpenTap),
                      style: TextStyle(
                        fontSize: 12,
                        color: thalabMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: _l10n.vaultDeleteCapsule,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: MoreSunny.ember,
                ),
                onPressed: () async {
                  if (!open) {
                    _toast(_l10n.vaultCapsuleDeleteLocked);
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
                decoration: InputDecoration(labelText: _l10n.vaultFieldTitle),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: msg,
                maxLines: 4,
                decoration:
                    InputDecoration(labelText: _l10n.vaultMessageToSelf),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month_rounded),
                label: Text(
                  date == null
                      ? _l10n.vaultPickUnlockDate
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
                    foregroundColor: ThalabTheme.onAccent,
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
                  child: Text(_l10n.vaultSaveCapsule),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
