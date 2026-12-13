import 'dart:async';
import 'vault2_helpers.dart';
import 'dart:io';
import 'dart:typed_data';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/pin_hash.dart';
import '../../../core/screen_secure.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../../core/vault2_models.dart';
import '../../../core/vault2_search.dart';
import '../../../core/vault2_store.dart';
import '../../../l10n/app_localizations.dart';
import '../vault/vault_screen.dart';
import 'vault2_picker.dart';

// مفاتيح الخزنة القديمة (قراءة فقط، للاستيراد). لا نكتب فيها شيئاً هنا.
const String _kOldPinHash = 'vault_pin_hash_v2';
const String _kOldPinSalt = 'vault_pin_salt_v2';
const String _kOldPlainPin = 'vault_pin_code';
const String _kOldNotesCount = 'vault_notes_count';
const String _kOldCapsCount = 'vault_capsules_count';
const String _kOldNotesJson = 'thalab_vault_notes_json';
const String _kOldCapsJson = 'thalab_time_capsules_json';
const String _kOldDekSalt = 'vault_dek_salt_v1';
const String _kOldDekWrapped = 'vault_dek_wrapped_v1';
const String _kOldSecureDek = 'thalab_vault_dek_v1';

/// الخزنة الجديدة: صور وملفات وملاحظات مشفّرة، مجلدات، ورقم سري من 6 أرقام.
///
/// مستقلّة عن «خزنة الثعلب» القديمة تماماً: لا تقرأ مفاتيحها ولا تكتب فيها
/// إلا في مسار الاستيراد، وهو نسخ بلا أي حذف من القديم.
class Vault2Screen extends StatefulWidget {
  const Vault2Screen({super.key});

  @override
  State<Vault2Screen> createState() => _Vault2ScreenState();
}

class _Vault2ScreenState extends State<Vault2Screen>
    with WidgetsBindingObserver {
  final _store = Vault2Store.instance;
  final _hub = ThalabHubService.instance;
  final _localAuth = LocalAuthentication();

  bool _ready = false;
  bool _hasPin = false;
  bool _unlocked = false;
  bool _busy = false;
  bool _changing = false;
  bool _authBusy = false;
  // نافذة نظام مفتوحة (اختيار ملف/مشاركة): لا نقفل الخزنة بسببها.
  bool _pauseLock = false;
  bool _bioEnabled = false;
  String _entered = '';
  String? _first;
  int _fails = 0;
  DateTime? _lockUntil;
  Timer? _ticker;
  int _tab = 0; // 0 صور، 1 ملفات، 2 ملاحظات، 3 مجلدات
  String _folder = ''; // '' الكل، 'root' بدون مجلد، أو معرّف مجلد
  int _legacyCount = 0;
  int _legacyCapsCount = 0;
  bool _migrationOffered = false;
  // بحث داخل الخزنة المفتوحة فقط؛ يُمسح مع أي قفل حتى لا يبقى أثر
  // لما كان يبحث عنه المستخدم بعد إغلاق الخزنة.
  final _searchController = TextEditingController();
  String _query = '';

  void _clearSearch() {
    _query = '';
    _searchController.clear();
  }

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
    _ticker?.cancel();
    _searchController.dispose();
    ScreenSecure.apply(false);
    final store = _store;
    Future.microtask(() async {
      store.lock();
      await store.clearExportTemp();
    });
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (_authBusy || _pauseLock) return;
      if ((_unlocked || _changing) && mounted) {
        setState(() {
          _unlocked = false;
          _changing = false;
          _first = null;
          _entered = '';
          _clearSearch();
        });
        _store.lock();
      }
    }
  }

  Future<void> _init() async {
    await Vault2Picker.sweepStale();
    await _hub.init();
    final prefs = await SharedPreferences.getInstance();
    final has = await _store.hasPin();
    final bio = await _store.biometricEnabled();
    final fails = await _store.failCount();
    final until = await _store.lockUntil();
    final legacy = prefs.getInt(_kOldNotesCount) ?? 0;
    final legacyCaps = prefs.getInt(_kOldCapsCount) ?? 0;
    if (!mounted) return;
    setState(() {
      _hasPin = has;
      _bioEnabled = bio;
      _fails = fails;
      _lockUntil = until;
      _legacyCount = legacy;
      _legacyCapsCount = legacyCaps;
      _ready = true;
    });
    _startTicker();
    if (has && bio && until == null) _biometric();
  }

  void _startTicker() {
    _ticker?.cancel();
    if (_lockUntil == null) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_lockUntil != null && DateTime.now().isAfter(_lockUntil!)) {
        setState(() => _lockUntil = null);
        t.cancel();
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _biometric() async {
    final l10n = AppLocalizations.of(context);
    if (_authBusy) return;
    _authBusy = true;
    try {
      final can = await _localAuth.canCheckBiometrics ||
          await _localAuth.isDeviceSupported();
      if (!can) return;
      final ok = await _localAuth.authenticate(
        localizedReason: l10n.vaultBiometricReason,
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      if (ok && mounted) {
        final opened = await _store.unlockWithStoredKey();
        if (opened && mounted) {
          Haptics.mediumImpact();
          setState(() => _unlocked = true);
          await _maybeOfferMigration();
        } else if (mounted) {
          _toast(l10n.vaultEnterPinToOpen);
        }
      }
    } catch (e) {
      debugPrint('vault2 biometric: $e');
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

  // ------------------------------------------------------------- الرقم السري
  Future<void> _onDigit(String d) async {
    if (_lockUntil != null || _busy) return;
    if (_entered.length >= Vault2Pin.length) return;
    Haptics.selectionClick();
    setState(() => _entered += d);
    if (_entered.length < Vault2Pin.length) return;
    await _submitPin();
  }

  Future<void> _submitPin() async {
    final l10n = AppLocalizations.of(context);
    final pin = _entered;
    setState(() {
      _entered = '';
      _busy = true;
    });
    try {
      if (!_hasPin || _changing) {
        if (_first == null) {
          setState(() => _first = pin);
          _toast(l10n.vaultPinReenter);
          return;
        }
        if (_first != pin) {
          setState(() => _first = null);
          Haptics.heavyImpact();
          _toast(l10n.vaultPinMismatch);
          return;
        }
        final ok =
            _changing ? await _store.changePin(pin) : await _store.setup(pin);
        if (!ok) {
          Haptics.heavyImpact();
          _toast(l10n.vaultSetupFailed);
          return;
        }
        if (_bioEnabled) await _store.storeKeyForBiometrics();
        final created = !_changing;
        setState(() {
          _hasPin = true;
          _changing = false;
          _first = null;
          _unlocked = true;
        });
        Haptics.mediumImpact();
        _toast(created ? l10n.vaultCreated : l10n.vaultPinChanged);
        if (created) await _maybeOfferMigration();
        return;
      }

      final ok = await _store.unlock(pin);
      if (ok) {
        Haptics.mediumImpact();
        setState(() {
          _unlocked = true;
          _fails = 0;
          _lockUntil = null;
        });
        await _maybeOfferMigration();
        return;
      }
      Haptics.heavyImpact();
      final fails = await _store.registerFail();
      final until = await _store.lockUntil();
      if (!mounted) return;
      setState(() {
        _fails = fails;
        _lockUntil = until;
      });
      _startTicker();
      if (until != null) {
        _toast(l10n.vaultTooManyAttempts);
      } else {
        _toast(l10n.vaultWrongPinAttempts(Vault2Store.maxFails - fails));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePinFlow() async {
    final l10n = AppLocalizations.of(context);
    final current = await _askPin(l10n.vaultCurrentPinLabel, maxLength: 6);
    if (current == null || current.isEmpty) return;
    final ok = await _store.unlock(current);
    if (!ok) {
      _toast(l10n.vaultCurrentPinWrong);
      return;
    }
    if (!mounted) return;
    setState(() {
      _changing = true;
      _first = null;
      _entered = '';
      _unlocked = false;
    });
    _toast(l10n.vaultNewPinLabel);
  }

  Future<void> _wipeFlow() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultWipeTitle),
        content: Text(l10n.vaultWipeBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.vaultWipeConfirm),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store.wipe();
    if (!mounted) return;
    setState(() {
      _hasPin = false;
      _unlocked = false;
      _changing = false;
      _first = null;
      _entered = '';
      _fails = 0;
      _lockUntil = null;
      _bioEnabled = false;
      _tab = 0;
      _folder = '';
    });
    _toast(l10n.vaultWiped);
  }

  Future<void> _toggleBio() async {
    final l10n = AppLocalizations.of(context);
    final v = !_bioEnabled;
    setState(() => _bioEnabled = v);
    await _store.setBiometricEnabled(v);
    _toast(v ? l10n.vaultBiometricEnabled : l10n.vaultBiometricDisabled);
  }

  // ------------------------------------------------------------- النقل من القديمة
  /// يعرض النقل مرة واحدة بعد الفتح، لو فيه محتوى قديم لسه ما اتنقلش.
  Future<void> _maybeOfferMigration() async {
    final l10n = AppLocalizations.of(context);
    if (_migrationOffered || !mounted) return;
    _migrationOffered = true;
    final prefs = await SharedPreferences.getInstance();
    final hasOld = prefs.getString(_kOldNotesJson) != null ||
        prefs.getString(_kOldCapsJson) != null;
    if (!hasOld) return;
    if (await _store.legacyMigrated()) return;
    final notes = prefs.getInt(_kOldNotesCount) ?? 0;
    final caps = prefs.getInt(_kOldCapsCount) ?? 0;
    if (notes == 0 && caps == 0) return;
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultLegacyMigrateTitle),
        content: Text(l10n.vaultLegacyOfferBody(notes, caps)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.vaultLater),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.vaultMigrateNow),
          ),
        ],
      ),
    );
    if (ok == true) await _migrateLegacyFlow();
  }

  /// نقل كل شيء: يفتح القديمة برقمها، يفك كل عنصر، يشفّره بالمفتاح الجديد،
  /// ويتحقق من كل عنصر بعد إعادة القراءة. لا يكتب ولا يحذف من القديمة.
  Future<void> _migrateLegacyFlow() async {
    final l10n = AppLocalizations.of(context);
    if (_busy) return;
    final prefs = await SharedPreferences.getInstance();
    final hash = prefs.getString(_kOldPinHash);
    final plain = prefs.getString(_kOldPlainPin);
    if (hash == null && plain == null) {
      _toast(l10n.vaultNoLegacy);
      return;
    }
    final pin = await _askPin(l10n.vaultLegacyPinLabel, maxLength: 4);
    if (pin == null || pin.isEmpty) return;

    var pinOk = false;
    if (hash != null) {
      pinOk = await PinHash.verifyAsync(
        pin,
        prefs.getString(_kOldPinSalt) ?? '',
        hash,
      );
    } else {
      pinOk = plain == pin;
    }
    if (!pinOk) {
      _toast(l10n.vaultLegacyPinWrong);
      return;
    }

    setState(() => _busy = true);
    final wasOpen = _hub.vaultUnlocked;
    try {
      final opened = await _hub.unlockVault(pin);
      if (!opened) {
        _toast(l10n.vaultLegacyOpenFailed);
        return;
      }
      final notes = <Map<String, dynamic>>[
        for (final n in _hub.notes) Map<String, dynamic>.from(n),
      ];
      final caps = <Map<String, dynamic>>[
        for (final c in _hub.timeCapsules) Map<String, dynamic>.from(c),
      ];
      final report = await _store.migrateLegacy(notes: notes, capsules: caps);
      if (!wasOpen) _hub.lockVault();
      if (!mounted) return;
      setState(() {
        _legacyCount = 0;
        _legacyCapsCount = 0;
      });
      await _showMigrationReport(report);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showMigrationReport(Vault2MigrationReport r) async {
    final l10n = AppLocalizations.of(context);
    if (!mounted) return;
    final ok = r.ok;
    final body = ok
        ? l10n.vaultMigrationSuccessBody(
            r.verified, r.notesFound, r.capsulesFound)
        : r.failures.isEmpty
            ? l10n.vaultMigrationFailureBody(
                r.error ?? l10n.vaultMigrationFailed, r.verified)
            : l10n.vaultMigrationFailureBodyWithFailures(
                r.error ?? l10n.vaultMigrationFailed, r.verified, r.failed);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ok ? l10n.vaultMigrationSuccessTitle : l10n.vaultMigrationFailureTitle),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(body),
              if (r.failures.isNotEmpty) ...[
                const SizedBox(height: 10),
                for (final f in r.failures.take(6))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('• $f', style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.vaultOk),
          ),
        ],
      ),
    );
  }

  /// فتح الخزنة القديمة كما هي (نسخة احتياطية) من داخل الخزنة الموحّدة.
  Future<void> _openOldVault() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SecureNotesVaultScreen()),
    );
    if (mounted) setState(() {});
  }

  /// حذف نسخة الخزنة القديمة بعد ما يتأكد إن كل حاجة اتنقلت.
  Future<void> _deleteOldCopyFlow() async {
    final l10n = AppLocalizations.of(context);
    final migrated = await _store.legacyMigrated();
    final prefs = await SharedPreferences.getInstance();
    final notes = prefs.getInt(_kOldNotesCount) ?? 0;
    final caps = prefs.getInt(_kOldCapsCount) ?? 0;
    if (!mounted) return;
    if (!migrated) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.vaultNotYetTitle),
          content: Text(l10n.vaultDeleteLegacyBlockedBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.vaultOk),
            ),
          ],
        ),
      );
      return;
    }
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultDeleteLegacyTitle),
        content: Text(l10n.vaultDeleteLegacyBody(notes, caps)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.vaultKeepIt),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.vaultDeleteLegacyConfirm),
          ),
        ],
      ),
    );
    if (ok != true) return;
    for (final k in const <String>[
      _kOldNotesJson,
      _kOldCapsJson,
      _kOldDekSalt,
      _kOldDekWrapped,
      _kOldPinHash,
      _kOldPinSalt,
      _kOldPlainPin,
      _kOldNotesCount,
      _kOldCapsCount,
    ]) {
      await prefs.remove(k);
    }
    try {
      const storage = FlutterSecureStorage();
      await storage.delete(key: _kOldSecureDek);
    } catch (e) {
      debugPrint('old vault secure delete: $e');
    }
    _hub.lockVault();
    if (!mounted) return;
    setState(() {
      _legacyCount = 0;
      _legacyCapsCount = 0;
    });
    _toast(l10n.vaultLegacyDeleted);
  }

  // ------------------------------------------------------------- الإضافة
  void _showAddSheet() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: Text(l10n.vaultAddPhoto),
              subtitle: Text(l10n.vaultAddPhotoSub),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndImport(imagesOnly: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.upload_file_rounded),
              title: Text(l10n.vaultAddFile),
              subtitle: Text(l10n.vaultAddFileSub),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndImport(imagesOnly: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.sticky_note_2_rounded),
              title: Text(l10n.vaultNewNote),
              onTap: () {
                Navigator.pop(ctx);
                _noteEditor();
              },
            ),
            ListTile(
              leading: const Icon(Icons.lock_clock_rounded),
              title: Text(l10n.vaultKindCapsule),
              subtitle: Text(l10n.vaultCapsuleSub),
              onTap: () {
                Navigator.pop(ctx);
                _addCapsuleSheet();
              },
            ),
            ListTile(
              leading: const Icon(Icons.create_new_folder_rounded),
              title: Text(l10n.vaultNewFolder),
              onTap: () {
                Navigator.pop(ctx);
                _folderDialog();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndImport({required bool imagesOnly}) async {
    final l10n = AppLocalizations.of(context);
    if (_busy) return;
    setState(() => _busy = true);
    _pauseLock = true;
    var picked = const <Vault2PickedFile>[];
    try {
      picked = await Vault2Picker.pick(imagesOnly: imagesOnly);
      if (picked.isEmpty) return;
      var ok = 0;
      final errors = <String>[];
      final target = (_folder.isEmpty || _folder == 'root') ? '' : _folder;
      for (final f in picked) {
        try {
          final file = File(f.path);
          final len = await file.length();
          if (len > Vault2Store.maxFileBytes) {
            errors.add(l10n.vaultImportTooBig(f.name));
            continue;
          }
          final bytes = await file.readAsBytes();
          await _store.importBytes(
            bytes: bytes,
            name: f.name,
            mime: f.mime,
            folderId: target,
            preferPhoto: imagesOnly,
          );
          ok++;
        } catch (e) {
          errors.add('${f.name}: $e');
        }
      }
      if (!mounted) return;
      if (ok > 0) {
        Haptics.mediumImpact();
        _toast(l10n.vaultImportedCount(ok));
      }
      if (errors.isNotEmpty) _toast(errors.first);
    } catch (e) {
      if (mounted) _toast('$e');
    } finally {
      // النسخ الصريحة تُحذف مهما حدث أثناء الاستيراد.
      await Vault2Picker.cleanup(picked);
      _pauseLock = false;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _folderDialog() async {
    final l10n = AppLocalizations.of(context);
    final c = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultNewFolder),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.vaultFolderNameLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(l10n.vaultCreate),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    final f = await _store.addFolder(name);
    if (!mounted) return;
    if (f == null) {
      _toast(l10n.vaultFolderCreateFailed);
    } else {
      _toast(l10n.vaultFolderCreated);
    }
  }

  void _noteEditor({Vault2Item? existing}) {
    final l10n = AppLocalizations.of(context);
    final title = TextEditingController(text: existing?.name ?? '');
    final body = TextEditingController(text: existing?.text ?? '');
    // الوسم يُخزَّن رمزًا ثابتًا؛ الوسوم العربية القديمة تُطبَّع للرمز
    // حتى لا تنكسر الشارة المختارة عند تبديل لغة الواجهة.
    String tag = vaultTagCode(existing?.tag ?? vaultTagPersonalCode);
    showModalBottomSheet<void>(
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
                  decoration: InputDecoration(labelText: l10n.vaultTitleLabel),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: body,
                  maxLines: 5,
                  decoration: InputDecoration(labelText: l10n.vaultContentLabel),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final t in const [
                      vaultTagPersonalCode,
                      vaultTagAccountsCode,
                      vaultTagStudyCode,
                    ])
                      ChoiceChip(
                        label: Text(vaultTagLabel(l10n, t)),
                        selected: tag == t,
                        onSelected: (_) => setS(() => tag = t),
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
                      Navigator.pop(ctx);
                      if (existing == null) {
                        final item = await _store.addNote(
                          title.text,
                          body.text,
                          tag: tag,
                          folderId: (_folder.isEmpty || _folder == 'root')
                              ? ''
                              : _folder,
                        );
                        if (mounted) {
                          _toast(
                            item == null ? l10n.vaultNoteSaveFailed : l10n.vaultNoteSaved,
                          );
                        }
                      } else {
                        final ok = await _store.updateNote(
                          existing.id,
                          title: title.text,
                          body: body.text,
                          tag: tag,
                        );
                        if (mounted) {
                          _toast(ok ? l10n.vaultUpdated : l10n.vaultUpdateFailed);
                        }
                      }
                    },
                    child: Text(existing == null ? l10n.commonSave : l10n.vaultUpdate),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<String?> _askPin(String title, {int maxLength = 6}) async {
    final l10n = AppLocalizations.of(context);
    final c = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: maxLength,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(l10n.vaultConfirm),
          ),
        ],
      ),
    );
    return value;
  }

  // ------------------------------------------------------------- عرض العناصر
  Future<void> _openPhoto(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    final bytes = await _store.readItemBytes(item.id);
    if (!mounted) return;
    if (bytes == null) {
      _toast(l10n.vaultPhotoDecryptFailed);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Vault2PhotoViewer(
          item: item,
          bytes: bytes,
          onShare: () => _shareItem(item),
          onDelete: () => _confirmDelete(item),
        ),
      ),
    );
  }

  Future<void> _shareItem(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    final path = await _store.exportToTemp(item.id);
    if (path == null) {
      _toast(l10n.vaultFilePrepareFailed);
      return;
    }
    _pauseLock = true;
    try {
      await Share.shareXFiles([XFile(path)], subject: item.name);
    } catch (e) {
      _toast(l10n.vaultShareFailed);
    } finally {
      _pauseLock = false;
    }
  }

  Future<void> _confirmDelete(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultDeleteTitle),
        content: Text(l10n.vaultDeleteBody(item.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final done = await _store.deleteItem(item.id);
    if (!mounted) return;
    _toast(done ? l10n.vaultDeleted : l10n.vaultDeleteFailed);
  }

  Future<void> _itemActions(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.ios_share_rounded),
              title: Text(l10n.vaultShareCopy),
              subtitle: Text(l10n.vaultShareCopySub),
              onTap: () => Navigator.pop(ctx, 'share'),
            ),
            ListTile(
              leading: const Icon(Icons.drive_file_move_rounded),
              title: Text(l10n.vaultMoveToFolder),
              onTap: () => Navigator.pop(ctx, 'move'),
            ),
            if (item.kind == Vault2Kind.note)
              ListTile(
                leading: const Icon(Icons.push_pin_rounded),
                title: Text(item.pinned ? l10n.vaultUnpin : l10n.vaultPinTop),
                onTap: () => Navigator.pop(ctx, 'pin'),
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded,
                  color: Colors.redAccent),
              title: Text(l10n.commonDelete),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'share':
        await _shareItem(item);
        break;
      case 'move':
        await _moveDialog(item);
        break;
      case 'pin':
        await _store.togglePin(item.id);
        break;
      case 'delete':
        await _confirmDelete(item);
        break;
    }
  }

  Future<void> _moveDialog(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.vaultMoveToFolder),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'root'),
            child: Text(l10n.vaultNoFolder),
          ),
          for (final f in _store.folders)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, f.id),
              child: Text(f.name),
            ),
        ],
      ),
    );
    if (choice == null) return;
    final ok = await _store.moveItem(item.id, choice == 'root' ? '' : choice);
    if (!mounted) return;
    _toast(ok ? l10n.vaultMoved : l10n.vaultMoveFailed);
  }

  // ------------------------------------------------------------- الواجهة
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
    final l10n = AppLocalizations.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final creating = !_hasPin || _changing;
    final locked = _lockUntil != null;
    final remain =
        locked ? _lockUntil!.difference(DateTime.now()).inSeconds + 1 : 0;

    final title = locked
        ? l10n.vaultLockedRetryIn(remain)
        : creating
            ? (_first == null
                ? (_changing
                    ? l10n.vaultNewPinLabel
                    : l10n.vaultCreatePinTitle)
                : l10n.vaultPinReenter)
            : l10n.vaultEnterPinTitle;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.vaultTitle)),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            FoxMascot(size: 78, mood: locked ? FoxMood.sleepy : FoxMood.idle),
            const SizedBox(height: 12),
            Icon(
              locked ? Icons.lock_clock_rounded : Icons.lock_rounded,
              color: primary,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 6),
            Text(
              Vault2Pin.ruleHint(),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: thalabMuted(context)),
            ),
            if (_fails > 0 && !locked)
              Text(
                l10n.vaultFailedAttempts(_fails, Vault2Store.maxFails),
                style: const TextStyle(fontSize: 11, color: Colors.orange),
              ),
            const SizedBox(height: 8),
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
                          l10n.vaultVerifying,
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
                Vault2Pin.length,
                (i) => Container(
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _entered.length ? primary : Colors.transparent,
                    border: Border.all(color: primary, width: 2),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: GridView.count(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 16,
                  childAspectRatio: 1.6,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final d in const [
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
                      (_hasPin && _bioEnabled) ? l10n.vaultUnlockBiometric : null,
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
                    }, l10n.vaultDeleteDigit),
                  ],
                ),
              ),
            ),
            if (_changing)
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _changing = false;
                          _first = null;
                          _entered = '';
                          _unlocked = _store.unlocked;
                        }),
                child: Text(l10n.vaultCancelPinChange),
              )
            else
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
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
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
        size: 28,
        color: onTap == null
            ? Colors.transparent
            : Theme.of(context).colorScheme.primary,
      ),
    );
  }

  Widget _buildVault(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(l10n.vaultTitle),
            actions: [
              IconButton(
                tooltip: l10n.vaultLockTooltip,
                icon: Icon(Icons.lock_outline_rounded, color: primary),
                onPressed: () {
                  _store.lock();
                  setState(() {
                    _unlocked = false;
                    _entered = '';
                    _clearSearch();
                  });
                },
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'bio') _toggleBio();
                  if (v == 'pin') _changePinFlow();
                  if (v == 'old') _openOldVault();
                  if (v == 'migrate') _migrateLegacyFlow();
                  if (v == 'drop') _deleteOldCopyFlow();
                  if (v == 'wipe') _wipeFlow();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'bio',
                    child: Text(
                      _bioEnabled
                          ? l10n.vaultDisableBiometric
                          : l10n.vaultEnableBiometric,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'pin',
                    child: Text(l10n.vaultChangePin),
                  ),
                  PopupMenuItem(
                    value: 'migrate',
                    child: Text(l10n.vaultMigrateAllMenu),
                  ),
                  PopupMenuItem(
                    value: 'old',
                    child: Text(l10n.vaultOpenLegacyMenu),
                  ),
                  PopupMenuItem(
                    value: 'drop',
                    child: Text(l10n.vaultDeleteLegacyMenu),
                  ),
                  PopupMenuItem(
                    value: 'wipe',
                    child: Text(l10n.vaultWipeMenu),
                  ),
                ],
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: primary,
            foregroundColor: ThalabTheme.onAccent,
            onPressed: _busy ? null : _showAddSheet,
            icon: const Icon(Icons.add_rounded),
            label: Text(l10n.commonAdd),
          ),
          body: Column(
            children: [
              if (_legacyCount > 0 || _legacyCapsCount > 0) _legacyBanner(),
              _searchField(context),
              if (_query.trim().isEmpty) ...[
                _tabsRow(),
                if (_tab != 4) _folderRow(),
              ],
              Expanded(
                child: AnimatedSwitcher(
                  duration: ThalabMotion.effective(context, ThalabMotion.press),
                  switchInCurve: ThalabMotion.enter,
                  switchOutCurve: ThalabMotion.exit,
                  child: KeyedSubtree(
                    key: ValueKey<bool>(_query.trim().isNotEmpty),
                    child: _query.trim().isEmpty
                        ? _body()
                        : _searchResults(context),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// تنبيه واضح: فيه محتوى في الخزنة القديمة لسه ما اتنقلش.
  Widget _legacyBanner() {
    final l10n = AppLocalizations.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: primary.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.move_down_rounded, color: primary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.vaultLegacyBanner(_legacyCount, _legacyCapsCount),
              style: const TextStyle(fontSize: 12, height: 1.5),
            ),
          ),
          TextButton(
            onPressed: _busy ? null : _migrateLegacyFlow,
            child: Text(l10n.vaultMigrateAction),
          ),
        ],
      ),
    );
  }

  /// حقل البحث: يظهر داخل الخزنة المفتوحة فقط (لا وجود له في شاشة
  /// القفل)، والبحث نفسه في الذاكرة على الفهرس المفكوك أصلاً.
  Widget _searchField(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onChanged: (v) => setState(() => _query = v),
        decoration: InputDecoration(
          hintText: l10n.vaultSearchHint,
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: l10n.vaultSearchClear,
                  icon: const Icon(Icons.clear_rounded),
                  onPressed: () => setState(_clearSearch),
                ),
          filled: true,
          fillColor: Theme.of(context).cardColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }

  String _kindLabel(AppLocalizations l10n, Vault2Kind kind) => switch (kind) {
        Vault2Kind.photo => l10n.vaultKindPhoto,
        Vault2Kind.file => l10n.vaultKindFile,
        Vault2Kind.note => l10n.vaultKindNote,
        Vault2Kind.capsule => l10n.vaultKindCapsule,
      };

  IconData _kindIcon(Vault2Item item) => switch (item.kind) {
        Vault2Kind.photo => Icons.photo_library_rounded,
        Vault2Kind.file => _iconFor(item),
        Vault2Kind.note =>
          item.pinned ? Icons.push_pin_rounded : Icons.sticky_note_2_rounded,
        Vault2Kind.capsule => Icons.lock_clock_rounded,
      };

  void _openSearchResult(Vault2Item item) {
    switch (item.kind) {
      case Vault2Kind.photo:
        _openPhoto(item);
      case Vault2Kind.file:
        _itemActions(item);
      case Vault2Kind.note:
        _noteEditor(existing: item);
      case Vault2Kind.capsule:
        _openCapsule(
          item,
          vaultCapsuleIsOpen(item, DateTime.now().millisecondsSinceEpoch),
        );
    }
  }

  /// نتائج موحّدة من كل أنواع الخزنة. الكبسولة المقفولة لا يظهر منها
  /// إلا عنوانها وموعد فتحها — لا مقتطف من محتواها أبداً.
  Widget _searchResults(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now().millisecondsSinceEpoch;
    final results = searchVaultItems(
      _store.items,
      _query,
      nowMs: now,
      folderNames: {for (final f in _store.folders) f.id: f.name},
    );
    if (results.isEmpty) {
      return _empty(l10n.vaultSearchNoResults, l10n.vaultSearchNoResultsHint);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
          child: Semantics(
            liveRegion: true,
            child: Text(
              l10n.vaultSearchResultsCount(results.length),
              style: TextStyle(fontSize: 12, color: thalabMuted(context)),
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
            itemCount: results.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (c, i) {
              final item = results[i];
              final open = vaultCapsuleIsOpen(item, now);
              final detail = switch (item.kind) {
                Vault2Kind.note => item.text.trim(),
                Vault2Kind.capsule => open
                    ? item.text.trim()
                    : l10n.vaultCapsuleLockedUntil(
                        vault2DayLabel(item.openAtMs),
                      ),
                Vault2Kind.photo ||
                Vault2Kind.file =>
                  '${vault2SizeLabel(item.size)} • '
                      '${vault2DateLabel(item.addedAtMs)}',
              };
              return Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: Icon(
                    _kindIcon(item),
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    detail.isEmpty
                        ? _kindLabel(l10n, item.kind)
                        : '${_kindLabel(l10n, item.kind)} • $detail',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: thalabMuted(context)),
                  ),
                  onTap: () => _openSearchResult(item),
                  onLongPress: () => _itemActions(item),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _tabsRow() {
    final l10n = AppLocalizations.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final labels = [
      l10n.vaultTabPhotos,
      l10n.vaultTabFiles,
      l10n.vaultTabNotes,
      l10n.vaultTabCapsules,
      l10n.vaultTabFolders,
    ];
    final icons = [
      Icons.photo_library_rounded,
      Icons.insert_drive_file_rounded,
      Icons.sticky_note_2_rounded,
      Icons.lock_clock_rounded,
      Icons.folder_rounded,
    ];
    final counts = [
      _store.photoCount,
      _store.fileCount,
      _store.noteCount,
      _store.capsuleCount,
      _store.folders.length,
    ];
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
        itemCount: labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (c, i) => ChoiceChip(
          avatar: Icon(
            icons[i],
            size: 16,
            color: _tab == i ? Colors.white : primary,
          ),
          label: Text('${labels[i]} (${counts[i]})'),
          selected: _tab == i,
          showCheckmark: false,
          selectedColor: primary,
          labelStyle: TextStyle(
            color: _tab == i ? Colors.white : null,
            fontWeight: FontWeight.w700,
          ),
          onSelected: (_) => setState(() {
            _tab = i;
            if (i == 4) _folder = '';
          }),
        ),
      ),
    );
  }

  Widget _folderRow() {
    final l10n = AppLocalizations.of(context);
    final entries = <MapEntry<String, String>>[
      MapEntry<String, String>('', l10n.commonAll),
      MapEntry<String, String>('root', l10n.vaultNoFolder),
      for (final f in _store.folders) MapEntry<String, String>(f.id, f.name),
    ];
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
        itemCount: entries.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (c, i) {
          final e = entries[i];
          return ChoiceChip(
            label: Text(e.value),
            selected: _folder == e.key,
            onSelected: (_) => setState(() => _folder = e.key),
          );
        },
      ),
    );
  }

  bool _inFolder(Vault2Item i) {
    if (_folder.isEmpty) return true;
    if (_folder == 'root') return i.folderId.isEmpty;
    return i.folderId == _folder;
  }

  List<Vault2Item> _itemsOf(Vault2Kind kind) {
    final list =
        _store.items.where((i) => i.kind == kind && _inFolder(i)).toList();
    if (kind == Vault2Kind.note) {
      list.sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return b.addedAtMs.compareTo(a.addedAtMs);
      });
    } else if (kind == Vault2Kind.capsule) {
      return sortCapsulesForDisplay(
        list,
        DateTime.now().millisecondsSinceEpoch,
      );
    } else {
      list.sort((a, b) => b.addedAtMs.compareTo(a.addedAtMs));
    }
    return list;
  }

  Widget _body() {
    switch (_tab) {
      case 0:
        return _photosGrid(_itemsOf(Vault2Kind.photo));
      case 1:
        return _filesList(_itemsOf(Vault2Kind.file));
      case 2:
        return _notesList(_itemsOf(Vault2Kind.note));
      case 3:
        return _capsulesList(_itemsOf(Vault2Kind.capsule));
      default:
        return _foldersList();
    }
  }

  Widget _empty(String title, String subtitle) => FoxEmptyState(
        mood: FoxMood.idle,
        title: title,
        subtitle: subtitle,
      );

  Widget _photosGrid(List<Vault2Item> photos) {
    final l10n = AppLocalizations.of(context);
    if (photos.isEmpty) {
      return _empty(
          l10n.vaultEmptyPhotosTitle, l10n.vaultEmptyPhotosSub);
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: photos.length,
      itemBuilder: (c, i) {
        final item = photos[i];
        return GestureDetector(
          onTap: () => _openPhoto(item),
          onLongPress: () => _itemActions(item),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              color: Theme.of(context).cardColor,
              child: FutureBuilder<Uint8List?>(
                future: _store.readThumb(item.id),
                builder: (c, snap) {
                  final bytes = snap.data;
                  if (bytes == null) {
                    return const Center(
                      child: Icon(Icons.lock_rounded, size: 18),
                    );
                  }
                  return Image.memory(bytes, fit: BoxFit.cover);
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _filesList(List<Vault2Item> files) {
    final l10n = AppLocalizations.of(context);
    if (files.isEmpty) {
      return _empty(l10n.vaultEmptyFilesTitle, l10n.vaultEmptyFilesSub);
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      itemCount: files.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (c, i) {
        final item = files[i];
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primary
                  .withValues(alpha: 0.12),
              child: Icon(
                _iconFor(item),
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            title: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${vault2SizeLabel(item.size)} • ${vault2DateLabel(item.addedAtMs)}',
              style: TextStyle(fontSize: 11, color: thalabMuted(context)),
            ),
            onTap: () => _itemActions(item),
            onLongPress: () => _confirmDelete(item),
          ),
        );
      },
    );
  }

  Widget _notesList(List<Vault2Item> notes) {
    final l10n = AppLocalizations.of(context);
    if (notes.isEmpty) {
      return _empty(
        l10n.vaultEmptyNotesTitle,
        l10n.vaultEmptyNotesSub,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      itemCount: notes.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (c, i) {
        final item = notes[i];
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(
              item.pinned
                  ? Icons.push_pin_rounded
                  : Icons.sticky_note_2_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              item.text.trim().isEmpty
                  ? vault2DateLabel(item.addedAtMs)
                  : '${item.text.trim()}\n${vault2DateLabel(item.addedAtMs)}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: thalabMuted(context)),
            ),
            isThreeLine: item.text.trim().isNotEmpty,
            onTap: () => _noteEditor(existing: item),
            onLongPress: () => _itemActions(item),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------- الكبسولات

  Widget _capsulesList(List<Vault2Item> caps) {
    final l10n = AppLocalizations.of(context);
    if (caps.isEmpty) {
      return _empty(
        l10n.vaultEmptyCapsulesTitle,
        l10n.vaultEmptyCapsulesSub,
      );
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      itemCount: caps.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (c, i) {
        final item = caps[i];
        final open = vaultCapsuleIsOpen(item, now);
        final daysLeft = vaultCapsuleDaysLeft(item, now);
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(
              open ? Icons.mark_email_read_rounded : Icons.lock_clock_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              open
                  ? (item.text.trim().isEmpty ? l10n.vaultCapsuleOpen : item.text.trim())
                  : l10n.vaultCapsuleOpensOn(
                      vault2DayLabel(item.openAtMs),
                      daysLeft <= 1
                          ? l10n.vaultCapsuleOpensTomorrow
                          : l10n.vaultCapsuleOpensInDays(daysLeft),
                    ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: thalabMuted(context)),
            ),
            isThreeLine: open && item.text.trim().isNotEmpty,
            onTap: () => _openCapsule(item, open),
            onLongPress: () => _itemActions(item),
          ),
        );
      },
    );
  }

  Future<void> _openCapsule(Vault2Item item, bool open) async {
    final l10n = AppLocalizations.of(context);
    if (!open) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(item.name),
          content:
              Text(l10n.vaultCapsuleLockedBody(vault2DayLabel(item.openAtMs))),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.vaultOk),
            ),
          ],
        ),
      );
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item.name),
        content: SingleChildScrollView(
          child: Text(
            item.text.trim().isEmpty ? l10n.vaultCapsuleEmpty : item.text,
            style: const TextStyle(height: 1.7),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.vaultOk),
          ),
        ],
      ),
    );
  }

  void _addCapsuleSheet() {
    final l10n = AppLocalizations.of(context);
    final title = TextEditingController();
    final body = TextEditingController();
    var when = DateTime.now().add(const Duration(days: 30));
    showModalBottomSheet<void>(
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
                Text(
                  l10n.vaultKindCapsule,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: title,
                  decoration: InputDecoration(labelText: l10n.vaultTitleLabel),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: body,
                  maxLines: 5,
                  decoration: InputDecoration(labelText: l10n.vaultMessageLabel),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_rounded),
                  title: Text(l10n.vaultCapsuleOpensAtLabel),
                  subtitle: Text(vault2DayLabel(when.millisecondsSinceEpoch)),
                  trailing: TextButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: when,
                        firstDate: DateTime.now().add(const Duration(days: 1)),
                        lastDate: DateTime.now().add(
                          const Duration(days: 365 * 30),
                        ),
                      );
                      if (picked != null) setS(() => when = picked);
                    },
                    child: Text(l10n.vaultChoose),
                  ),
                ),
                const SizedBox(height: 10),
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
                      Navigator.pop(ctx);
                      final item = await _store.addCapsule(
                        title.text,
                        body.text,
                        openAtMs: when.millisecondsSinceEpoch,
                        folderId:
                            (_folder.isEmpty || _folder == 'root')
                                ? ''
                                : _folder,
                      );
                      if (mounted) {
                        _toast(
                          item == null ? l10n.vaultCapsuleSaveFailed : l10n.vaultCapsuleSaved,
                        );
                      }
                    },
                    child: Text(l10n.vaultSaveCapsule),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _foldersList() {
    final l10n = AppLocalizations.of(context);
    if (_store.folders.isEmpty) {
      return _empty(
          l10n.vaultEmptyFoldersTitle, l10n.vaultEmptyFoldersSub);
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      itemCount: _store.folders.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (c, i) {
        final f = _store.folders[i];
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(
              Icons.folder_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: Text(f.name),
            subtitle: Text(
              l10n.vaultFolderItemCount(_store.itemsInFolder(f.id)),
              style: TextStyle(fontSize: 11, color: thalabMuted(context)),
            ),
            onTap: () => setState(() {
              _folder = f.id;
              _tab = 0;
            }),
            trailing: PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'rename') {
                  final name = await _askText(l10n.vaultFolderNameLabel, f.name);
                  if (name != null && name.trim().isNotEmpty) {
                    await _store.renameFolder(f.id, name);
                  }
                } else if (v == 'delete') {
                  await _deleteFolderFlow(f);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'rename', child: Text(l10n.vaultRename)),
                PopupMenuItem(
                    value: 'delete', child: Text(l10n.vaultDeleteFolder)),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _deleteFolderFlow(Vault2Folder folder) async {
    final l10n = AppLocalizations.of(context);
    final count = _store.itemsInFolder(folder.id);
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.vaultDeleteFolderTitle(folder.name)),
        content: Text(
          count == 0
              ? l10n.vaultDeleteFolderEmptyBody
              : l10n.vaultDeleteFolderBody(count),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          if (count > 0)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'move'),
              child: Text(l10n.vaultMoveItemsToNoFolder),
            ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, 'delete'),
            child: Text(l10n.vaultDeleteEverything),
          ),
        ],
      ),
    );
    if (choice == null) return;
    final ok = await _store.deleteFolder(
      folder.id,
      deleteItems: choice == 'delete',
    );
    if (!mounted) return;
    if (!ok) {
      _toast(l10n.vaultFolderDeleteFailed);
      return;
    }
    setState(() {
      if (_folder == folder.id) _folder = '';
    });
    _toast(l10n.vaultFolderDeleted);
  }

  Future<String?> _askText(String label, [String initial = '']) async {
    final l10n = AppLocalizations.of(context);
    final c = TextEditingController(text: initial);
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(l10n.vaultDone),
          ),
        ],
      ),
    );
    return value;
  }

  IconData _iconFor(Vault2Item item) {
    final m = item.mime.toLowerCase();
    final n = item.name.toLowerCase();
    if (m.startsWith('image/')) return Icons.image_rounded;
    if (m.startsWith('video/')) return Icons.videocam_rounded;
    if (m.startsWith('audio/') ||
        n.endsWith('.mp3') ||
        n.endsWith('.m4a') ||
        n.endsWith('.wav')) {
      return Icons.audiotrack_rounded;
    }
    if (n.endsWith('.pdf')) return Icons.picture_as_pdf_rounded;
    if (n.endsWith('.doc') || n.endsWith('.docx')) {
      return Icons.description_rounded;
    }
    if (n.endsWith('.xls') || n.endsWith('.xlsx')) {
      return Icons.table_chart_rounded;
    }
    if (n.endsWith('.zip') || n.endsWith('.rar') || n.endsWith('.7z')) {
      return Icons.folder_zip_rounded;
    }
    return Icons.insert_drive_file_rounded;
  }


}

/// عارض صورة داخل الخزنة (يفكّها في الذاكرة فقط).

