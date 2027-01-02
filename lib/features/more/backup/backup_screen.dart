import 'dart:async';
import 'dart:convert';
import 'dart:io';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/app_routes.dart';
import '../../../core/backup_crypto.dart';
import '../../../core/labelled_switch.dart';
import '../../../core/sensitive_clipboard.dart';
import '../../../core/locale_controller.dart';
import '../../../core/theme.dart';
import '../../../home_widgets/widget_snapshot_service.dart';
import '../../../core/backup_reminder.dart';

export '../../../core/backup_reminder.dart' show backupReminderNext;
import '../../../core/haptics.dart';
import '../../../core/rafiq_notifications_service.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';
import '../vault2/vault2_picker.dart';
import '../../../core/design/thalab_design.dart';
import '../../../core/error_log.dart';

/// اسم ملف النسخة المؤقت: بالثواني وأجزائها حتى لا تتصادم
/// نسختان في الدقيقة نفسها على الملف نفسه.
@visibleForTesting
String backupExportFileName(DateTime now, {bool encrypted = false}) {
  String p(int v) => v.toString().padLeft(2, '0');
  final millis = now.millisecond.toString().padLeft(3, '0');
  final suffix = encrypted ? '-encrypted' : '';
  return 'thalab-backup-${now.year}${p(now.month)}${p(now.day)}'
      '-${p(now.hour)}${p(now.minute)}${p(now.second)}-$millis$suffix.json';
}

/// قوة كلمة مرور النسخة 0..3 للعرض فقط: الطول وتنوع
/// الحروف والأرقام والرموز. لا تُحفظ ولا تُرسل لأي مكان.
@visibleForTesting
int backupPasswordStrength(String password) {
  if (password.length < BackupCrypto.minPasswordLength) return 0;
  var classes = 0;
  if (RegExp(r'[a-z]').hasMatch(password)) classes++;
  if (RegExp(r'[A-Z]').hasMatch(password)) classes++;
  if (RegExp(r'[0-9]').hasMatch(password)) classes++;
  if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) classes++;
  if (password.length >= 12 && classes >= 3) return 3;
  if (password.length >= 10 || classes >= 3) return 2;
  return 1;
}

enum _BackupView { home, create, ready, contents, restore, success }

/// النسخ الاحتياطي بالتصور المعتمد (2026-12-26): رئيسية بحالة
/// آخر نسخة الحقيقية، إنشاء بتشفير افتراضي وقوة كلمة مرور،
/// نسخة جاهزة للمشاركة أو النسخ، محتوى النسخة جوه وبرّه،
/// استعادة من ملف أو لصق بملخص وتأكيد قبل أي تغيير، وتذكير
/// شهري اختياري. كل خطوة شاشة واحدة هادئة بهوية سماوية.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  /// سقف استيراد ملف النسخة: النسخة JSON تفضيلات بلا وسائط،
  /// فـ10 ميجابايت أضعاف أي نسخة حقيقية، و50 كانت تسمح بملف
  /// يخنق الذاكرة وحقل النص معًا.
  static const int _maxImportBytes = 10 * 1024 * 1024;

  final _hub = ThalabHubService.instance;
  final _pasteCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _passwordConfirmCtrl = TextEditingController();
  _BackupView _view = _BackupView.home;
  bool _encrypt = true;
  bool _showPassword = false;
  bool _busy = false;
  bool _reminderOn = false;
  DateTime? _lastAt;
  bool _lastEncrypted = false;
  double? _lastSizeKb;
  String? _generatedJson;
  bool _generatedEncrypted = false;
  String? _generatedName;
  String? _lastSeenName;
  String? _lastSeenInfo;
  Timer? _clipTimer;

  @override
  void initState() {
    super.initState();
    _passwordCtrl.addListener(_onPasswordChanged);
    _loadState();
  }

  void _onPasswordChanged() {
    if (mounted && _view == _BackupView.create) setState(() {});
  }

  /// حالة آخر نسخة والتذكير وآخر ملف شوهد: وقت وحجم واسم
  /// فقط، بلا محتوى وبلا كلمة مرور.
  Future<void> _loadState() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final atMs = prefs.getInt('last_backup_at_ms');
    setState(() {
      _lastAt = atMs == null ? null : DateTime.fromMillisecondsSinceEpoch(atMs);
      _lastEncrypted = prefs.getBool('last_backup_encrypted') ?? false;
      _lastSizeKb = prefs.getDouble('last_backup_size_kb');
      _reminderOn = prefs.getBool('backup_reminder_enabled') ?? false;
      _lastSeenName = prefs.getString('backup_last_seen_name');
      _lastSeenInfo = prefs.getString('backup_last_seen_info');
    });
  }

  String _dateText(DateTime at) {
    String p(int v) => v.toString().padLeft(2, '0');
    return '${at.year}/${p(at.month)}/${p(at.day)} ${p(at.hour)}:${p(at.minute)}';
  }

  String _lastInfoText(AppLocalizations l10n) {
    final at = _lastAt;
    if (at == null) return l10n.backupNoneThisSession;
    final parts = <String>[_dateText(at)];
    if (_lastEncrypted) parts.add(l10n.backupEncryptedTag);
    if (_lastSizeKb != null) {
      parts.add(l10n.backupSizeKb(_lastSizeKb!.toStringAsFixed(1)));
    }
    return parts.join(' • ');
  }

  Future<void> _setReminder(bool on) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _reminderOn = on);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('backup_reminder_enabled', on);
    await RafiqNotificationsService.instance.syncBackupReminder(
      enabled: on,
      title: l10n.backupReminderTitle,
      body: l10n.backupReminderBody,
      nextAt: backupReminderNext(DateTime.now(), _lastAt),
    );
  }

  /// استيراد فعلي من ملف الجهاز: اختيار JSON ثم نفس مسار
  /// الاستعادة الآمن (كلمة مرور إن مشفرة + تأكيد قبل أي تغيير).
  Future<void> _importFromFile() async {
    if (_busy) return;
    var picked = const <Vault2PickedFile>[];
    try {
      picked = await Vault2Picker.pick(
        imagesOnly: false,
        multiple: false,
        maxBytes: _maxImportBytes,
      );
      if (picked.isEmpty || !mounted) return;
      final raw = await File(picked.first.path).readAsString();
      if (!mounted) return;
      // آخر ملف شوهد: اسم وحجم وتاريخ وتشفير فقط حتى يتعرف
      // عليه المستخدم، بلا محتوى وبلا مسار جهاز.
      final l10n = AppLocalizations.of(context);
      final info = <String>[
        _dateText(DateTime.now()),
        l10n.backupSizeKb((picked.first.size / 1024).toStringAsFixed(1)),
        if (BackupCrypto.isEncryptedBackupJson(raw)) l10n.backupEncryptedTag,
      ].join(' • ');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('backup_last_seen_name', picked.first.name);
      await prefs.setString('backup_last_seen_info', info);
      if (mounted) {
        setState(() {
          _lastSeenName = picked.first.name;
          _lastSeenInfo = info;
        });
      }
      // النص الخام يمر مباشرة للاستعادة، لا عبر حقل اللصق:
      // وضع ملف كامل في TextField كان يعيد تخطيطه ورسمه كله.
      await _restore(raw);
    } catch (e) {
      ErrorLog.instance.record(
        'backup import: read picked file failed',
        StackTrace.current,
        kind: 'backup',
        where: 'backup:import-file',
        errorType: '${e.runtimeType}',
      );
      // لا نعرض نص الاستثناء الخام (مسار/تفاصيل منصة) للمستخدم.
      if (mounted) {
        _toast(AppLocalizations.of(context).backupRestoreFailed);
      }
    } finally {
      await Vault2Picker.cleanup(picked);
    }
  }

  @override
  void dispose() {
    // مؤقّت مسح الحافظة مش بيتلغي هنا قصدًا: النسخة نص عادي،
    // ولازم تتمسح حتى لو المستخدم ساب الشاشة قبل الدقيقتين.
    _passwordCtrl.removeListener(_onPasswordChanged);
    _pasteCtrl.dispose();
    _passwordCtrl.dispose();
    _passwordConfirmCtrl.dispose();
    super.dispose();
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  /// تسجيل «آخر نسخة» بعد نجاح فعلي فقط: مشاركة أُلغيت أو
  /// نتيجة غير مؤكدة من المنصة لا تُحسب نسخة، ونسخ للحافظة
  /// يُحسب بعد كتابته لا قبلها. فشل كتابة الحالة نفسها يُسجَّل
  /// داخليًا ولا يحوّل نسخة نجحت فعلًا إلى رسالة فشل.
  Future<void> _recordLastBackup({
    required bool encrypted,
    required int jsonLength,
    required AppLocalizations l10n,
  }) async {
    final now = DateTime.now();
    try {
      // وقت آخر نسخة وحالة تشفيرها وحجمها فقط لويدجت النسخ
      // الاحتياطي؛ لا محتوى ولا كلمة مرور تُحفظ.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('last_backup_at_ms', now.millisecondsSinceEpoch);
      await prefs.setBool('last_backup_encrypted', encrypted);
      await prefs.setDouble('last_backup_size_kb', jsonLength / 1024);
    } catch (e) {
      ErrorLog.instance.record(
        'backup: recording last backup failed',
        StackTrace.current,
        kind: 'backup',
        where: 'backup:record-last',
        errorType: '${e.runtimeType}',
      );
      return;
    }
    Haptics.mediumImpact();
    if (mounted) {
      setState(() {
        _lastAt = now;
        _lastEncrypted = encrypted;
        _lastSizeKb = jsonLength / 1024;
      });
    }
    // التذكير الشهري يتحرك مع كل نسخة ناجحة حتى لا يزعج
    // بعد نسخة حديثة.
    if (_reminderOn) {
      await RafiqNotificationsService.instance.syncBackupReminder(
        enabled: true,
        title: l10n.backupReminderTitle,
        body: l10n.backupReminderBody,
        nextAt: backupReminderNext(now, now),
      );
    }
  }

  /// إنشاء النسخة فعليًا والانتقال لشاشة «نسختك جاهزة»:
  /// المحتوى في الذاكرة فقط حتى يشاركه المستخدم أو ينسخه،
  /// ولا يُسجَّل «آخر نسخة» قبل نجاح المشاركة أو النسخ.
  Future<void> _create() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    if (_encrypt) {
      if (_passwordCtrl.text.length < BackupCrypto.minPasswordLength) {
        _toast(l10n.backupPasswordTooShort);
        return;
      }
      if (_passwordCtrl.text != _passwordConfirmCtrl.text) {
        _toast(l10n.backupPasswordMismatch);
        return;
      }
    }
    final encrypted = _encrypt;
    setState(() => _busy = true);
    try {
      // المشفّرة تلفّ نفس حمولة العادية (من غير خزنة/أسرار)؛
      // كلمة المرور لا تُحفظ في أي مكان وتُمسح من الحقول بعد الإنشاء.
      final json = encrypted
          ? await _hub.exportEncryptedBackupJson(_passwordCtrl.text)
          : await _hub.exportBackupJson();
      if (encrypted && mounted) {
        _passwordCtrl.clear();
        _passwordConfirmCtrl.clear();
      }
      if (!mounted) return;
      setState(() {
        _generatedJson = json;
        _generatedEncrypted = encrypted;
        _generatedName = backupExportFileName(
          DateTime.now(),
          encrypted: encrypted,
        );
        _view = _BackupView.ready;
      });
    } catch (e) {
      ErrorLog.instance.record(
        'backup export failed',
        StackTrace.current,
        kind: 'backup',
        where: 'backup:export',
        errorType: '${e.runtimeType}',
      );
      // لا نعرض نص الاستثناء الخام (مسار/تفاصيل منصة) للمستخدم،
      // كما في مسار الاستيراد نفسه.
      _toast(l10n.backupCreateFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export({required bool share}) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final json = _generatedJson;
    if (json == null) {
      setState(() => _view = _BackupView.create);
      return;
    }
    final encrypted = _generatedEncrypted;
    setState(() => _busy = true);
    try {
      if (share) {
        // الملف المؤقت بيتكتب بس عند المشاركة، مش عند النسخ للحافظة،
        // ويُحذف دائمًا بعدها — نجاحًا أو إلغاءً أو فشلًا — فلا
        // تبقى نسخة (قد تكون غير مشفرة) في مجلد مؤقت.
        File? tempFile;
        try {
          final dir = await getTemporaryDirectory();
          tempFile = File('${dir.path}/${_generatedName!}');
          await tempFile.writeAsString(json, flush: true);
          final result = await Share.shareXFiles([
            XFile(tempFile.path),
          ], subject: l10n.backupShareSubject);
          // الإلغاء (dismissed) أو نتيجة لا تستطيع المنصة تأكيدها
          // (unavailable) لا تُسجَّل «آخر نسخة» ولا تُعرض كخطأ.
          if (result.status == ShareResultStatus.success) {
            await _recordLastBackup(
              encrypted: encrypted,
              jsonLength: json.length,
              l10n: l10n,
            );
          }
        } finally {
          if (tempFile != null) {
            try {
              if (await tempFile.exists()) await tempFile.delete();
            } catch (e) {
              // فشل الحذف لا يخفي نتيجة المشاركة ولا يحوّلها لفشل.
              ErrorLog.instance.record(
                'backup: deleting temp export file failed',
                StackTrace.current,
                kind: 'backup',
                where: 'backup:temp-delete',
                errorType: '${e.runtimeType}',
              );
            }
          }
        }
      } else {
        // نسخة غير مشفرة سر كامل: علم حساسية الحافظة حتى
        // لا تعرض معاينة النظام محتواها.
        if (encrypted) {
          await Clipboard.setData(ClipboardData(text: json));
        } else {
          await SensitiveClipboard.copy(json);
        }
        await _recordLastBackup(
          encrypted: encrypted,
          jsonLength: json.length,
          l10n: l10n,
        );
        _toast(l10n.backupCopied);
        _clipTimer?.cancel();
        _clipTimer = Timer(const Duration(minutes: 2), () async {
          // فشل الحافظة هنا لا يرمي خطأ غير مُمسك في مؤقّت.
          try {
            final cur = await Clipboard.getData(Clipboard.kTextPlain);
            if (cur?.text == json) {
              await Clipboard.setData(const ClipboardData(text: ''));
            }
          } catch (e) {
            ErrorLog.instance.record(
              'backup: clipboard clear failed',
              StackTrace.current,
              kind: 'backup',
              where: 'backup:clipboard-clear',
              errorType: '${e.runtimeType}',
            );
          }
        });
      }
    } catch (e) {
      ErrorLog.instance.record(
        'backup export failed',
        StackTrace.current,
        kind: 'backup',
        where: 'backup:export-file',
        errorType: '${e.runtimeType}',
      );
      _toast(l10n.backupCreateFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, int> _summary(Object? decoded) {
    final m = decoded is Map ? decoded : <String, dynamic>{};
    final prefs = m['prefs'];
    var alarms = 0;
    if (prefs is Map) {
      final raw = prefs['alarm_alarms_v1'];
      if (raw is String && raw.isNotEmpty) {
        try {
          final list = jsonDecode(raw);
          if (list is List) alarms = list.length;
        } catch (e) {
          ErrorLog.instance.record(
            'backup summary: alarms count decode failed',
            StackTrace.current,
            kind: 'backup',
            where: 'backup:alarms-count-decode',
            errorType: '${e.runtimeType}',
          );
          alarms = 0;
        }
      }
    }
    return {AppLocalizations.of(context).backupSummaryAlarms: alarms};
  }

  Object? jsonDecodeSafe(String s) {
    try {
      return jsonDecode(s);
    } catch (e) {
      ErrorLog.instance.record(
        'backup: pasted JSON unreadable',
        StackTrace.current,
        kind: 'backup',
        where: 'backup:json-parse',
        errorType: '${e.runtimeType}',
      );
      return null;
    }
  }

  /// يطلب كلمة مرور نسخة مشفّرة، ويعيد المحاولة داخل الحوار
  /// نفسه عند الخطأ بدل طرد المستخدم. يعيد null عند الإلغاء.
  /// كلمة المرور لا تُحفظ؛ الحقل يُمسح مع إغلاق الحوار.
  Future<String?> _askRestorePassword({String? error}) async {
    final l10n = AppLocalizations.of(context);
    final ctrl = TextEditingController();
    var show = false;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: ThalabPalette.card(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(l10n.backupRestorePasswordTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.backupEncryptedDetected),
              const SizedBox(height: 8),
              Text(
                l10n.backupRestorePasswordBody,
                style: TextStyle(color: ThalabPalette.muted(ctx), fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                autofocus: true,
                obscureText: !show,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onSubmitted: (v) => Navigator.pop(ctx, v),
                decoration: InputDecoration(
                  labelText: l10n.backupPasswordLabel,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: show
                        ? l10n.backupHidePassword
                        : l10n.backupShowPassword,
                    icon: Icon(
                      show
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                    ),
                    onPressed: () => setLocal(() => show = !show),
                  ),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(
                      color: ThalabPalette.readable(
                        ctx,
                        ThalabPalette.emberDeep,
                      ),
                      fontSize: ThalabType.bodySm,
                      fontWeight: ThalabType.bold,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: Text(l10n.backupOpenBackup),
            ),
          ],
        ),
      ),
    );
    ctrl.clear();
    ctrl.dispose();
    return result;
  }

  Future<void> _restore([String? rawOverride]) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    var raw = (rawOverride ?? _pasteCtrl.text).trim();
    if (raw.isEmpty) {
      _toast(l10n.backupPasteFirst);
      return;
    }
    // سقف اللصق نفس سقف الملف: لصق ضخم كان يمر بلا حد إلى
    // فك التشفير وjsonDecode فيخنق الذاكرة. طول النص وحدات
    // UTF-16، فهو سقف متحفظ لا يرفض أي نسخة حقيقية.
    if (raw.length > _maxImportBytes) {
      _toast(l10n.backupImportTooLarge);
      return;
    }
    // الظرف الأصلي وكلمة مروره يُمرَّران للاستيراد كما هما:
    // تمرير النص المفكوك وحده كان يجعل الاستيراد يظن النسخة
    // عادية فيسقط الحمولة الحساسة (أدوية/مصاريف) بصمت.
    final originalRaw = raw;
    String? restorePassword;
    if (BackupCrypto.isEncryptedBackupJson(raw)) {
      String? error;
      while (true) {
        final password = await _askRestorePassword(error: error);
        if (password == null || !mounted) return;
        restorePassword = password;
        setState(() => _busy = true);
        try {
          // الفك كاملاً قبل أي خطوة استعادة؛ خطأ هنا = لا شيء تغيّر.
          // (للعرض والملخص فقط؛ الاستيراد يعيد الفك من الأصل.)
          raw = await BackupCrypto.decryptBackupJsonAsync(raw, password);
          break;
        } on BackupCryptoException catch (e) {
          if (mounted) setState(() => _busy = false);
          if (e.error == BackupCryptoError.wrongPasswordOrTampered) {
            // كلمة غلط: نعيد السؤال داخل الحوار نفسه.
            error = l10n.backupWrongPassword;
            continue;
          }
          _toast(
            e.error == BackupCryptoError.unsupported
                ? l10n.backupUnsupportedEncrypted
                : l10n.backupNotThalab,
          );
          return;
        }
      }
      if (mounted) setState(() => _busy = false);
    }
    // فكّ واحد فقط: النص قد يصل 10MB، وكان يُفك ثلاث مرات
    // (ملخص + فحصان) فيخنق الذاكرة والواجهة معًا.
    final decoded = jsonDecodeSafe(raw);
    final sum = _summary(decoded);
    if (decoded is! Map || decoded['app'] != 'Thalab Super App') {
      _toast(l10n.backupNotThalab);
      return;
    }
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ThalabPalette.card(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(l10n.backupRestoreTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              sum.entries.map((e) => '${e.key}: ${e.value}').join('\n'),
              style: const TextStyle(
                fontSize: ThalabType.bodyLg,
                fontWeight: ThalabType.heavy,
              ),
            ),
            const SizedBox(height: 10),
            Text(l10n.backupRestoreReplace),
            const SizedBox(height: 8),
            Text(
              l10n.backupRestoreNoUndo,
              style: TextStyle(
                color: ThalabPalette.readable(ctx, ThalabPalette.emberDeep),
                fontWeight: ThalabType.bold,
                height: 1.55,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: ThalabPalette.readable(
                ctx,
                ThalabPalette.emberDeep,
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.backupRestoreNow),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final done = await _hub.importBackupJson(
      originalRaw,
      password: restorePassword,
    );
    if (!mounted) return;
    if (done) {
      // إعدادات النسخة تسري فورًا بلا إعادة تشغيل: الثيم
      // ولونه وخطه وحجم الخط وتقليل الحركة من متحكم الثيم،
      // واللغة من متحكمها، ثم لقطة ودجت طازجة بما استُعيد.
      await ThemeController.instance.load();
      await LocaleController.instance.load();
      await WidgetSnapshotService.push();
      if (!mounted) return;
      _pasteCtrl.clear();
      setState(() {
        _busy = false;
        _view = _BackupView.success;
      });
    } else {
      setState(() => _busy = false);
      _toast(l10n.backupRestoreFailed);
    }
  }

  InputDecoration _passwordDecoration(
    String label, {
    String? hint,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: ThalabPalette.card(context),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: ThalabPalette.border(context)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: ThalabPalette.border(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: moreCornerReadable(context, MoreCornerColors.backup),
          width: 1.6,
        ),
      ),
      suffixIcon: suffixIcon,
    );
  }

  Widget _statusCard(AppLocalizations l10n) {
    final has = _lastAt != null;
    return Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: MoreCornerColors.backup,
        emphasized: true,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 14, 14),
      child: Row(
        children: [
          MoreCornerIcon(
            icon: has ? Icons.cloud_done_rounded : Icons.cloud_upload_rounded,
            accent: MoreCornerColors.backup,
            size: 54,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  has ? l10n.backupDataSafe : l10n.backupFirstTitle,
                  style: TextStyle(
                    fontSize: ThalabType.bodyLg,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(context),
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  has ? _lastInfoText(l10n) : l10n.backupFirstBody,
                  style: TextStyle(
                    fontSize: ThalabType.bodySm,
                    color: ThalabPalette.muted(context),
                    height: ThalabType.captionLineHeight,
                  ),
                ),
              ],
            ),
          ),
          if (_busy)
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: moreCornerReadable(context, MoreCornerColors.backup),
              ),
            ),
        ],
      ),
    );
  }

  Widget _noteCard(IconData icon, String title, String body) {
    return Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: MoreCornerColors.backup,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 14, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MoreCornerIcon(icon: icon, accent: MoreCornerColors.backup),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: ThalabType.bodyLg,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(context),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: ThalabType.bodySm,
                    color: ThalabPalette.muted(context),
                    height: 1.55,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _homeChildren(AppLocalizations l10n) => [
    _statusCard(l10n),
    moreCornerGap,
    MoreCornerCard(
      icon: Icons.add_rounded,
      accent: MoreCornerColors.backup,
      title: l10n.backupCreateNew,
      subtitle: l10n.backupCreateNewSub,
      emphasized: true,
      onTap: _busy ? null : () => setState(() => _view = _BackupView.create),
    ),
    moreCornerGap,
    MoreCornerCard(
      icon: Icons.restore_rounded,
      accent: MoreCornerColors.backup,
      title: l10n.backupRestoreSection,
      subtitle: l10n.backupRestoreSub,
      onTap: _busy ? null : () => setState(() => _view = _BackupView.restore),
    ),
    moreCornerGap,
    MoreCornerCard(
      icon: Icons.receipt_long_rounded,
      accent: MoreCornerColors.backup,
      title: l10n.backupContentsTitle,
      subtitle: l10n.backupContentsSub,
      onTap: () => setState(() => _view = _BackupView.contents),
    ),
    if (_lastAt != null) ...[
      moreCornerGap,
      _noteCard(
        Icons.cloud_done_rounded,
        l10n.backupLastYours,
        _lastInfoText(l10n),
      ),
    ],
    moreCornerGap,
    MoreCornerSettingRow(
      icon: Icons.alarm_rounded,
      accent: MoreCornerColors.backup,
      title: l10n.backupReminderTitle,
      subtitle: l10n.backupReminderSub,
      onTap: () => _setReminder(!_reminderOn),
      trailing: LabelledSwitch(
        label: l10n.backupReminderTitle,
        value: _reminderOn,
        onChanged: (v) => _setReminder(v),
      ),
    ),
    moreCornerGap,
    Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 4),
      child: Text(
        l10n.backupOnYourDevice,
        style: TextStyle(
          color: ThalabPalette.muted(context),
          fontSize: ThalabType.bodySm,
          height: 1.6,
        ),
      ),
    ),
  ];

  Widget _strengthMeter(AppLocalizations l10n) {
    final strength = backupPasswordStrength(_passwordCtrl.text);
    final label = switch (strength) {
      0 => l10n.backupStrengthTooShort,
      1 => l10n.backupStrengthWeak,
      2 => l10n.backupStrengthMedium,
      _ => l10n.backupStrengthStrong,
    };
    final color = switch (strength) {
      0 || 1 => ThalabPalette.emberDeep,
      2 => ThalabPalette.goldDeep,
      _ => ThalabPalette.sageDeep,
    };
    return Semantics(
      liveRegion: true,
      label: '${l10n.backupStrengthTitle}: $label',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      color: i < strength
                          ? ThalabPalette.readable(context, color)
                          : ThalabPalette.border(context),
                    ),
                  ),
                ),
                if (i < 2) const SizedBox(width: 6),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${l10n.backupStrengthTitle}: $label',
            style: TextStyle(
              fontSize: ThalabType.bodySm,
              fontWeight: ThalabType.bold,
              color: ThalabPalette.text(context),
            ),
          ),
          Text(
            l10n.backupStrengthHint,
            style: TextStyle(
              fontSize: ThalabType.bodySm,
              color: ThalabPalette.muted(context),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _createChildren(AppLocalizations l10n) => [
    MoreCornerSettingRow(
      icon: _encrypt ? Icons.lock_rounded : Icons.lock_open_rounded,
      accent: MoreCornerColors.backup,
      title: l10n.backupEncryptTitle,
      subtitle: l10n.backupEncryptSubtitle,
      onTap: _busy
          ? null
          : () => setState(() {
              _encrypt = !_encrypt;
              if (!_encrypt) {
                _passwordCtrl.clear();
                _passwordConfirmCtrl.clear();
              }
            }),
      trailing: LabelledSwitch(
        label: l10n.backupEncryptTitle,
        value: _encrypt,
        onChanged: _busy
            ? null
            : (v) => setState(() {
                _encrypt = v;
                if (!v) {
                  _passwordCtrl.clear();
                  _passwordConfirmCtrl.clear();
                }
              }),
      ),
    ),
    if (_encrypt) ...[
      moreCornerGap,
      Container(
        decoration: moreCornerCardDecoration(
          context,
          accent: MoreCornerColors.backup,
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _passwordCtrl,
              obscureText: !_showPassword,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              decoration: _passwordDecoration(
                l10n.backupPasswordLabel,
                hint: l10n.backupPasswordHint,
                suffixIcon: IconButton(
                  tooltip: _showPassword
                      ? l10n.backupHidePassword
                      : l10n.backupShowPassword,
                  icon: Icon(
                    _showPassword
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                  ),
                  color: ThalabPalette.muted(context),
                  onPressed: () =>
                      setState(() => _showPassword = !_showPassword),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _passwordConfirmCtrl,
              obscureText: !_showPassword,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.done,
              decoration: _passwordDecoration(l10n.backupPasswordConfirmLabel),
            ),
            const SizedBox(height: 14),
            _strengthMeter(l10n),
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: ThalabPalette.readable(
                      context,
                      ThalabPalette.goldDeep,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.backupPasswordWarning,
                      style: TextStyle(
                        fontSize: ThalabType.bodySm,
                        fontWeight: ThalabType.bold,
                        color: ThalabPalette.text(context),
                        height: 1.55,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ] else ...[
      moreCornerGap,
      _noteCard(
        Icons.lock_open_rounded,
        l10n.backupUnencryptedTitle,
        l10n.backupUnencryptedWarning.trim(),
      ),
    ],
    moreCornerGap,
    Opacity(
      opacity: _busy ? 0.55 : 1,
      child: MoreCornerCard(
        icon: Icons.add_rounded,
        accent: MoreCornerColors.backup,
        title: l10n.backupCreateAction,
        emphasized: true,
        onTap: _busy ? null : _create,
      ),
    ),
  ];

  List<Widget> _readyChildren(AppLocalizations l10n) {
    final json = _generatedJson ?? '';
    return [
      _noteCard(
        Icons.folder_zip_rounded,
        _generatedName ?? l10n.backupReadyTitle,
        <String>[
          l10n.backupSizeKb((json.length / 1024).toStringAsFixed(1)),
          if (_generatedEncrypted) l10n.backupEncryptedTag,
        ].join(' • '),
      ),
      moreCornerGap,
      Opacity(
        opacity: _busy ? 0.55 : 1,
        child: MoreCornerCard(
          icon: Icons.share_rounded,
          accent: MoreCornerColors.backup,
          title: l10n.backupShareFile,
          emphasized: true,
          onTap: _busy ? null : () => _export(share: true),
        ),
      ),
      moreCornerGap,
      Opacity(
        opacity: _busy ? 0.55 : 1,
        child: MoreCornerCard(
          icon: Icons.copy_rounded,
          accent: MoreCornerColors.backup,
          title: l10n.backupCopyToClipboard,
          subtitle: l10n.backupClipboardClearNote,
          onTap: _busy ? null : () => _export(share: false),
        ),
      ),
      moreCornerGap,
      _noteCard(
        Icons.lightbulb_outline_rounded,
        l10n.backupSendWhereTitle,
        l10n.backupSendWhereBody,
      ),
      if (_lastAt != null) ...[
        moreCornerGap,
        _noteCard(
          Icons.cloud_done_rounded,
          l10n.backupLastRecorded,
          _lastInfoText(l10n),
        ),
      ],
      moreCornerGap,
      MoreCornerCard(
        icon: Icons.check_rounded,
        accent: MoreCornerColors.backup,
        title: l10n.backupDone,
        onTap: () => setState(() {
          _generatedJson = null;
          _view = _BackupView.home;
        }),
      ),
    ];
  }

  Widget _contentsList(String title, List<String> items, bool inside) {
    return Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: MoreCornerColors.backup,
        emphasized: inside,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                inside ? Icons.check_circle_rounded : Icons.cancel_rounded,
                size: 20,
                color: ThalabPalette.readable(
                  context,
                  inside ? ThalabPalette.sageDeep : ThalabPalette.emberDeep,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: ThalabType.bodyLg,
                  fontWeight: ThalabType.heavy,
                  color: ThalabPalette.text(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in items)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: ThalabPalette.border(context)),
                    color: ThalabPalette.card(context),
                  ),
                  child: Text(
                    item,
                    style: TextStyle(
                      fontSize: ThalabType.bodySm,
                      fontWeight: ThalabType.medium,
                      color: ThalabPalette.text(context),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _contentsChildren(AppLocalizations l10n) => [
    _contentsList(l10n.backupInsideTitle, [
      l10n.backupInsideProfile,
      l10n.backupInsideNotes,
      l10n.backupInsideAlarms,
      l10n.backupInsidePrayer,
      l10n.backupInsideAdhkar,
      l10n.backupInsideKhatma,
      l10n.backupInsideAppearance,
      l10n.backupInsidePlaylists,
    ], true),
    moreCornerGap,
    _contentsList(l10n.backupOutsideTitle, [
      l10n.backupOutsideVault,
      l10n.backupOutsideMedia,
    ], false),
    moreCornerGap,
    _noteCard(
      Icons.lock_rounded,
      l10n.backupOutsideVault,
      l10n.backupVaultOwnExport,
    ),
    moreCornerGap,
    _noteCard(
      Icons.phone_android_rounded,
      l10n.backupDeviceOnlyTitle,
      l10n.backupDeviceOnlyBody,
    ),
    moreCornerGap,
    MoreCornerCard(
      icon: Icons.lock_rounded,
      accent: MoreCornerColors.backup,
      title: l10n.backupVaultExportAction,
      subtitle: l10n.backupVaultExportSub,
      onTap: () => AppRoutes.push(context, AppRoute.vault2),
    ),
  ];

  List<Widget> _restoreChildren(AppLocalizations l10n) => [
    Opacity(
      opacity: _busy ? 0.55 : 1,
      child: MoreCornerCard(
        icon: Icons.upload_file_rounded,
        accent: MoreCornerColors.backup,
        title: l10n.backupPickFile,
        emphasized: true,
        onTap: _busy ? null : _importFromFile,
      ),
    ),
    moreCornerGap,
    Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 4),
      child: Text(
        l10n.backupOrPaste,
        style: TextStyle(
          color: ThalabPalette.muted(context),
          fontSize: ThalabType.bodySm,
          fontWeight: ThalabType.bold,
        ),
      ),
    ),
    moreCornerGap,
    Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: MoreCornerColors.backup,
      ),
      child: TextField(
        controller: _pasteCtrl,
        maxLines: 6,
        minLines: 4,
        style: TextStyle(
          fontSize: ThalabType.bodySm,
          fontFamily: 'monospace',
          color: ThalabPalette.text(context),
        ),
        decoration: InputDecoration(
          hintText: '{ "app": "Thalab Super App", ... }',
          hintStyle: TextStyle(color: ThalabPalette.muted(context)),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(14),
        ),
      ),
    ),
    moreCornerGap,
    Opacity(
      opacity: _busy ? 0.55 : 1,
      child: MoreCornerCard(
        icon: Icons.restore_rounded,
        accent: MoreCornerColors.backup,
        title: l10n.backupRestoreFromPaste,
        onTap: _busy ? null : _restore,
      ),
    ),
    if (_lastSeenName != null) ...[
      moreCornerGap,
      MoreCornerCard(
        icon: Icons.folder_zip_rounded,
        accent: MoreCornerColors.backup,
        title: l10n.backupLastSeenFile,
        subtitle: '$_lastSeenName\n${_lastSeenInfo ?? ''}',
        onTap: _busy ? null : _importFromFile,
      ),
    ],
    moreCornerGap,
    Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 4),
      child: Text(
        l10n.backupFileLimits,
        style: TextStyle(
          color: ThalabPalette.muted(context),
          fontSize: ThalabType.bodySm,
          height: 1.6,
        ),
      ),
    ),
    moreCornerGap,
    _noteCard(
      Icons.shield_rounded,
      l10n.backupNoChangeYetTitle,
      l10n.backupNoChangeYetBody,
    ),
  ];

  List<Widget> _successChildren(AppLocalizations l10n) => [
    _noteCard(
      Icons.check_circle_rounded,
      l10n.backupRestoredTitle,
      l10n.backupRestoredBody,
    ),
    moreCornerGap,
    _noteCard(
      Icons.cloud_upload_rounded,
      l10n.backupFirstTitle,
      l10n.backupFirstBody,
    ),
    moreCornerGap,
    MoreCornerCard(
      icon: Icons.add_rounded,
      accent: MoreCornerColors.backup,
      title: l10n.backupCreateNew,
      subtitle: l10n.backupCreateNewSub,
      emphasized: true,
      onTap: () => setState(() => _view = _BackupView.create),
    ),
    moreCornerGap,
    MoreCornerCard(
      icon: Icons.check_rounded,
      accent: MoreCornerColors.backup,
      title: l10n.backupDone,
      onTap: () => setState(() => _view = _BackupView.home),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (title, children) = switch (_view) {
      _BackupView.home => (l10n.backupTitle, _homeChildren(l10n)),
      _BackupView.create => (l10n.backupCreateTitle, _createChildren(l10n)),
      _BackupView.ready => (l10n.backupReadyTitle, _readyChildren(l10n)),
      _BackupView.contents => (
        l10n.backupContentsTitle,
        _contentsChildren(l10n),
      ),
      _BackupView.restore => (
        l10n.backupRestoreSection,
        _restoreChildren(l10n),
      ),
      _BackupView.success => (l10n.backupTitle, _successChildren(l10n)),
    };
    return PopScope(
      canPop: _view == _BackupView.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _view != _BackupView.home) {
          setState(() {
            if (_view == _BackupView.ready) _generatedJson = null;
            _view = _BackupView.home;
          });
        }
      },
      child: MoreCornerScaffold(
        title: title,
        // سماوي هوية النسخ: نفس لون بطاقته في «المزيد»،
        // والثعلب يحتفل مطمئنًا في الترويسة.
        accent: MoreCornerColors.backup,
        foxAsset: 'assets/images/onboarding/fox_celebrate.webp',
        children: children,
      ),
    );
  }
}
