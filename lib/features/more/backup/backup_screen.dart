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
import '../../../core/theme.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../../core/design/thalab_design.dart';

/// النسخ الاحتياطي: تصدير كملف JSON ومشاركته، واستعادة بلصق محتوى الملف.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  final _hub = ThalabHubService.instance;
  final _pasteCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _passwordConfirmCtrl = TextEditingController();
  bool _encrypt = false;
  bool _showPassword = false;
  bool _busy = false;
  String? _lastInfo;
  Timer? _clipTimer;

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

  String _fileName({bool encrypted = false}) {
    final n = DateTime.now();
    String p(int v) => v.toString().padLeft(2, '0');
    final suffix = encrypted ? '-encrypted' : '';
    return 'thalab-backup-${n.year}${p(n.month)}${p(n.day)}-${p(n.hour)}${p(n.minute)}$suffix.json';
  }

  Future<void> _export({required bool share}) async {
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
    setState(() => _busy = true);
    try {
      // المشفّرة تلفّ نفس حمولة العادية (من غير خزنة/أسرار)؛
      // كلمة المرور لا تُحفظ في أي مكان وتُمسح من الحقول بعد الإنشاء.
      final json = _encrypt
          ? await _hub.exportEncryptedBackupJson(_passwordCtrl.text)
          : await _hub.exportBackupJson();
      if (_encrypt) {
        _passwordCtrl.clear();
        _passwordConfirmCtrl.clear();
      }
      // وقت آخر نسخة وحالة تشفيرها فقط لويدجت النسخ الاحتياطي؛
      // لا محتوى ولا كلمة مرور تُحفظ.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        'last_backup_at_ms',
        DateTime.now().millisecondsSinceEpoch,
      );
      await prefs.setBool('last_backup_encrypted', _encrypt);
      Haptics.mediumImpact();
      setState(
        () => _lastInfo = l10n.backupLastInfo(
          '${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}',
          (json.length / 1024).toStringAsFixed(1),
        ),
      );
      if (share) {
        // الملف المؤقت بيتكتب بس عند المشاركة، مش عند النسخ للحافظة.
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/${_fileName(encrypted: _encrypt)}');
        await file.writeAsString(json, flush: true);
        await Share.shareXFiles([
          XFile(file.path),
        ], subject: l10n.backupShareSubject);
      } else {
        await Clipboard.setData(ClipboardData(text: json));
        _toast(l10n.backupCopied);
        _clipTimer?.cancel();
        _clipTimer = Timer(const Duration(minutes: 2), () async {
          final cur = await Clipboard.getData(Clipboard.kTextPlain);
          if (cur?.text == json) {
            await Clipboard.setData(const ClipboardData(text: ''));
          }
        });
      }
    } catch (e) {
      _toast(l10n.backupCreateFailed('$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, int> _summary(String raw) {
    final decoded = jsonDecodeSafe(raw);
    final m = decoded is Map ? decoded : <String, dynamic>{};
    int len(String k) => (m[k] is List) ? (m[k] as List).length : 0;
    return {
      AppLocalizations.of(context).backupSummarySubjects: len('subjects'),
    };
  }

  Object? jsonDecodeSafe(String s) {
    try {
      return jsonDecode(s);
    } catch (_) {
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
          title: Text(l10n.backupRestorePasswordTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.backupEncryptedDetected),
              const SizedBox(height: 8),
              Text(
                l10n.backupRestorePasswordBody,
                style: TextStyle(color: thalabMuted(ctx), fontSize: 12),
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

  Future<void> _restore() async {
    final l10n = AppLocalizations.of(context);
    var raw = _pasteCtrl.text.trim();
    if (raw.isEmpty) {
      _toast(l10n.backupPasteFirst);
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
    final sum = _summary(raw);
    if (jsonDecodeSafe(raw) is! Map ||
        (jsonDecodeSafe(raw) as Map)['app'] != 'Thalab Super App') {
      _toast(l10n.backupNotThalab);
      return;
    }
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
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
            style: TextButton.styleFrom(foregroundColor: MoreSunny.ember),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.backupRestoreAction),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    final done =
        await _hub.importBackupJson(originalRaw, password: restorePassword);
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) {
      _pasteCtrl.clear();
      _toast(l10n.backupRestored);
    } else {
      _toast(l10n.backupRestoreFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final card = Theme.of(context).cardColor;
    final border = Theme.of(context).dividerColor;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.backupTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).colorScheme.primary,
                  Theme.of(context).colorScheme.secondary,
                ],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.cloud_done_rounded,
                  color: Colors.white,
                  size: 36,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.backupDataSafe,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _lastInfo ?? l10n.backupNoneThisSession,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.backupIncludes +
                (_encrypt ? '' : l10n.backupUnencryptedWarning),
            style: TextStyle(color: thalabMuted(context), fontSize: 12),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: SwitchListTile(
                    secondary: Icon(
                      _encrypt ? Icons.lock_rounded : Icons.lock_open_rounded,
                      color: primary,
                    ),
                    title: Text(
                      l10n.backupEncryptTitle,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      l10n.backupEncryptSubtitle,
                      style: const TextStyle(fontSize: 12),
                    ),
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
                if (_encrypt)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.backupEncryptedNote,
                          style: TextStyle(
                            color: thalabMuted(context),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _passwordCtrl,
                          obscureText: !_showPassword,
                          autofillHints: const [AutofillHints.newPassword],
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: l10n.backupPasswordLabel,
                            hintText: l10n.backupPasswordHint,
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              tooltip: _showPassword
                                  ? l10n.backupHidePassword
                                  : l10n.backupShowPassword,
                              icon: Icon(
                                _showPassword
                                    ? Icons.visibility_off_rounded
                                    : Icons.visibility_rounded,
                              ),
                              onPressed: () => setState(
                                () => _showPassword = !_showPassword,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _passwordConfirmCtrl,
                          obscureText: !_showPassword,
                          autofillHints: const [AutofillHints.newPassword],
                          textInputAction: TextInputAction.done,
                          decoration: InputDecoration(
                            labelText: l10n.backupPasswordConfirmLabel,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Semantics(
                          liveRegion: true,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                size: 18,
                                color: MoreSunny.ember,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  l10n.backupPasswordWarning,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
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
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: ThalabTheme.onAccent,
                  ),
                  onPressed: _busy ? null : () => _export(share: true),
                  icon: const Icon(Icons.share_rounded, size: 18),
                  label: Text(l10n.backupShareFile),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _export(share: false),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: Text(l10n.backupCopyToClipboard),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            l10n.backupRestoreSection,
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.backupRestoreHint,
            style: TextStyle(color: thalabMuted(context), fontSize: 12),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: TextField(
              controller: _pasteCtrl,
              maxLines: 6,
              minLines: 4,
              style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
              decoration: const InputDecoration(
                hintText: '{ "app": "Thalab Super App", ... }',
                border: InputBorder.none,
                contentPadding: EdgeInsets.all(14),
              ),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : _restore,
            icon: const Icon(Icons.restore_rounded, size: 18),
            label: Text(l10n.backupRestoreData),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
