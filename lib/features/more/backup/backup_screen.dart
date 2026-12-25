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

import '../../../core/backup_crypto.dart';
import '../../../core/haptics.dart';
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

/// النسخ الاحتياطي بلغة «لوحة حية»: كارت حالة صادق (آخر نسخة
/// ووقتها وتشفيرها)، تصدير فعلي مشاركةً ملفًا أو نسخًا للحافظة
/// مع تشفير افتراضي بكلمة مرور، واستيراد فعلي من ملف الجهاز أو بلصق
/// المحتوى — وكل خطوة في كارت مستقل بسهم فتح.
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
  bool _encrypt = true;
  bool _showPassword = false;
  bool _busy = false;
  String? _lastInfo;
  Timer? _clipTimer;

  @override
  void initState() {
    super.initState();
    _loadLastBackup();
  }

  /// حالة آخر نسخة من التفضيلات (وقت وتشفير فقط، بلا محتوى):
  /// تظهر في كارت الحالة حتى يعرف المستخدم أين يقف فعلًا.
  Future<void> _loadLastBackup() async {
    final prefs = await SharedPreferences.getInstance();
    final atMs = prefs.getInt('last_backup_at_ms');
    if (atMs == null || !mounted) return;
    final at = DateTime.fromMillisecondsSinceEpoch(atMs);
    String p(int v) => v.toString().padLeft(2, '0');
    final encrypted = prefs.getBool('last_backup_encrypted') ?? false;
    final l10n = AppLocalizations.of(context);
    setState(
      () => _lastInfo =
          '${at.year}/${p(at.month)}/${p(at.day)} ${p(at.hour)}:${p(at.minute)}'
          '${encrypted ? ' • ${l10n.backupEncryptTitle}' : ''}',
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
      // وقت آخر نسخة وحالة تشفيرها فقط لويدجت النسخ الاحتياطي؛
      // لا محتوى ولا كلمة مرور تُحفظ.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('last_backup_at_ms', now.millisecondsSinceEpoch);
      await prefs.setBool('last_backup_encrypted', encrypted);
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
      setState(
        () => _lastInfo = l10n.backupLastInfo(
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
          (jsonLength / 1024).toStringAsFixed(1),
        ),
      );
    }
  }

  Future<void> _export({required bool share}) async {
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
    // التقط حالة التشفير قبل أي await: التسجيل والاسم يصفان
    // النسخة التي أُنشئت فعلًا لا حالة مبدّل قد تتغير أثناءها.
    final encrypted = _encrypt;
    setState(() => _busy = true);
    try {
      // المشفّرة تلفّ نفس حمولة العادية (من غير خزنة/أسرار)؛
      // كلمة المرور لا تُحفظ في أي مكان وتُمسح من الحقول بعد الإنشاء.
      final json = encrypted
          ? await _hub.exportEncryptedBackupJson(_passwordCtrl.text)
          : await _hub.exportBackupJson();
      if (encrypted && mounted) {
        // الخروج من الشاشة أثناء التشفير يخلّص المتحكمات في
        // dispose؛ مسحها بعدها يرمي على متحكم منتهٍ.
        _passwordCtrl.clear();
        _passwordConfirmCtrl.clear();
      }
      if (share) {
        // الملف المؤقت بيتكتب بس عند المشاركة، مش عند النسخ للحافظة،
        // ويُحذف دائمًا بعدها — نجاحًا أو إلغاءً أو فشلًا — فلا
        // تبقى نسخة (قد تكون غير مشفرة) في مجلد مؤقت.
        File? tempFile;
        try {
          final dir = await getTemporaryDirectory();
          tempFile = File(
            '${dir.path}/${backupExportFileName(DateTime.now(), encrypted: encrypted)}',
          );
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
        await Clipboard.setData(ClipboardData(text: json));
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

  Map<String, int> _summary(Object? decoded) {
    final m = decoded is Map ? decoded : <String, dynamic>{};
    final prefs = m['prefs'];
    var notes = 0;
    if (prefs is Map) {
      final raw = prefs['more_quick_notes_v1'];
      if (raw is String && raw.isNotEmpty) {
        try {
          final list = jsonDecode(raw);
          if (list is List) notes = list.length;
        } catch (e) {
          ErrorLog.instance.record(
            'backup summary: notes count decode failed',
            StackTrace.current,
            kind: 'backup',
            where: 'backup:notes-count-decode',
            errorType: '${e.runtimeType}',
          );
          notes = 0;
        }
      }
    }
    return {AppLocalizations.of(context).backupSummaryNotes: notes};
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

  /// يطلب كلمة مرور نسخة مشفّرة. يعيد null عند الإلغاء.
  /// كلمة المرور لا تُحفظ؛ الحقل يُمسح مع إغلاق الحوار.
  Future<String?> _askRestorePassword() async {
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
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: Text(l10n.backupRestoreAction),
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
      final password = await _askRestorePassword();
      if (password == null || !mounted) return;
      restorePassword = password;
      setState(() => _busy = true);
      try {
        // الفك كاملاً قبل أي خطوة استعادة؛ خطأ هنا = لا شيء تغيّر.
        // (للعرض والملخص فقط؛ الاستيراد يعيد الفك من الأصل.)
        raw = await BackupCrypto.decryptBackupJsonAsync(raw, password);
      } on BackupCryptoException catch (e) {
        if (mounted) setState(() => _busy = false);
        _toast(
          e.error == BackupCryptoError.unsupported
              ? l10n.backupUnsupportedEncrypted
              : e.error == BackupCryptoError.wrongPasswordOrTampered
              ? l10n.backupWrongPassword
              : l10n.backupNotThalab,
        );
        return;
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
        content: Text(
          l10n.backupRestoreBody(
            sum.entries.map((e) => '${e.key}: ${e.value}').join('\n'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: moreCornerReadable(ctx, MoreCornerColors.backup),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.backupRestoreAction),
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
    setState(() => _busy = false);
    if (done) {
      _pasteCtrl.clear();
      _toast(l10n.backupRestored);
    } else {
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoreCornerScaffold(
      title: l10n.backupTitle,
      // سماوي هوية النسخ: نفس لون بطاقته في «المزيد»،
      // والثعلب يحتفل مطمئنًا في الترويسة.
      accent: MoreCornerColors.backup,
      foxAsset: 'assets/images/onboarding/fox_celebrate.webp',
      children: [
        // كارت الحالة: آخر نسخة فعلية ووقتها، لا شعارًا عامًا.
        Container(
          decoration: moreCornerCardDecoration(
            context,
            accent: MoreCornerColors.backup,
            emphasized: true,
          ),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 14, 14),
          child: Row(
            children: [
              MoreCornerIcon(
                icon: _encrypt ? Icons.lock_rounded : Icons.cloud_done_rounded,
                accent: MoreCornerColors.backup,
                size: 54,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.backupDataSafe,
                      style: TextStyle(
                        fontSize: ThalabType.bodyLg,
                        fontWeight: ThalabType.heavy,
                        color: ThalabPalette.text(context),
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _lastInfo ?? l10n.backupNoneThisSession,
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
        ),
        moreCornerGap,
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 4),
          child: Text(
            l10n.backupIncludes +
                (_encrypt ? '' : l10n.backupUnencryptedWarning),
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontSize: ThalabType.bodySm,
              height: 1.6,
            ),
          ),
        ),
        moreCornerGap,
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
          trailing: Switch(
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
                Text(
                  l10n.backupEncryptedNote,
                  style: TextStyle(
                    color: ThalabPalette.muted(context),
                    fontSize: ThalabType.bodySm,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 12),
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
                  decoration: _passwordDecoration(
                    l10n.backupPasswordConfirmLabel,
                  ),
                ),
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
        ],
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
            onTap: _busy ? null : () => _export(share: false),
          ),
        ),
        MoreCornerSectionTitle(
          title: l10n.backupRestoreSection,
          icon: Icons.restore_rounded,
        ),
        Opacity(
          opacity: _busy ? 0.55 : 1,
          child: MoreCornerCard(
            icon: Icons.upload_file_rounded,
            accent: MoreCornerColors.backup,
            title: l10n.vaultAddFile,
            emphasized: true,
            onTap: _busy ? null : _importFromFile,
          ),
        ),
        moreCornerGap,
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 4),
          child: Text(
            l10n.backupRestoreHint,
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontSize: ThalabType.bodySm,
              height: 1.6,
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
            title: l10n.backupRestoreData,
            onTap: _busy ? null : _restore,
          ),
        ),
      ],
    );
  }
}
