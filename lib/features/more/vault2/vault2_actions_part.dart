part of 'vault2_screen.dart';

/// إجراءات عناصر الخزنة بنظام «رفّ واحد»: إضافة وحسابات
/// وملاحظات ومشاركة وحذف، كلها بنفس الورقة والصفوف والحقول
/// والأزرار. مشاركة الحساب ممنوعة مقصودًا (سر لا يخرج)،
/// ومشاركة الملاحظة والكبسولة المفتوحة نصية تعمل، والملف/
/// الصورة نسخة مؤقتة تُمسح عند القفل.
extension _Vault2ActionsPart on _Vault2ScreenState {
  // ------------------------------------------------------------- الإضافة
  void _showAddSheet() {
    final l10n = AppLocalizations.of(context);
    _vaultSheet<void>(
      context,
      title: l10n.vaultAddToVault,
      icon: Icons.add_rounded,
      children: [
        _vaultHero(
          context,
          title: l10n.vaultAddWhatTitle,
          subtitle: l10n.vaultAddWhatSub,
        ),
        const SizedBox(height: 12),
        _vaultActionRow(
          context,
          icon: Icons.key_rounded,
          title: l10n.vaultAccountDataTitle,
          subtitle: l10n.vaultDrawerAccountsDesc,
          drawerTab: 0,
          onTap: () {
            Navigator.pop(context);
            _accountEditor();
          },
        ),
        const SizedBox(height: 8),
        _vaultActionRow(
          context,
          icon: Icons.sticky_note_2_rounded,
          title: l10n.vaultNewNote,
          subtitle: l10n.vaultDrawerNotesDesc,
          drawerTab: 1,
          onTap: () {
            Navigator.pop(context);
            _noteEditor();
          },
        ),
        const SizedBox(height: 8),
        _vaultActionRow(
          context,
          icon: Icons.photo_library_rounded,
          title: l10n.vaultAddPhoto,
          subtitle: l10n.vaultAddPhotoSub,
          drawerTab: 2,
          onTap: () {
            Navigator.pop(context);
            _pickAndImport(imagesOnly: true);
          },
        ),
        const SizedBox(height: 8),
        _vaultActionRow(
          context,
          icon: Icons.upload_file_rounded,
          title: l10n.vaultAddFile,
          subtitle: l10n.vaultAddFileSub,
          drawerTab: 2,
          onTap: () {
            Navigator.pop(context);
            _pickAndImport(imagesOnly: false);
          },
        ),
        const SizedBox(height: 8),
        _vaultActionRow(
          context,
          icon: Icons.lock_clock_rounded,
          title: l10n.vaultKindCapsule,
          subtitle: l10n.vaultCapsuleSub,
          drawerTab: 3,
          onTap: () {
            Navigator.pop(context);
            _addCapsuleSheet();
          },
        ),
        const SizedBox(height: 12),
        _vaultGhostButton(
          context,
          label: l10n.commonCancel,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }

  Future<void> _pickAndImport({required bool imagesOnly}) async {
    final l10n = AppLocalizations.of(context);
    if (_busy) return;
    _setState(() => _busy = true);
    _pauseLock = true;
    var picked = const <Vault2PickedFile>[];
    var skipped = 0;
    try {
      final result = await Vault2Picker.pickDetailed(
        imagesOnly: imagesOnly,
        // حد الجيب نفسه (40MB) يفرضه الطرف الأصلي لكل ملف
        // قبل النسخ وأثناءه، وميزانية إجمالية لنسخ الاختيار
        // كله في الكاش؛ ما فوق أي حد يُتخطى ويُعدّ لا يُقصّ
        // صامتًا ولا يُفشل بقية الملفات.
        maxBytes: Vault2Store.maxFileBytes,
        maxTotalBytes: 200 * 1024 * 1024,
      );
      picked = result.files;
      skipped = result.skipped;
      if (picked.isEmpty && skipped == 0) return;
      var ok = 0;
      final errors = <String>[];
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
            preferPhoto: imagesOnly,
          );
          ok++;
        } catch (e) {
          // نص الاستثناء الخام لا يصل للمستخدم: رسالة عامة
          // مترجمة، والتفاصيل في سجل الأخطاء.
          ErrorLog.instance.record(
            'vault import file failed: $e',
            StackTrace.current,
            kind: 'vault',
            where: 'vault:import-file',
            errorType: '${e.runtimeType}',
          );
          errors.add('${f.name}: ${l10n.vaultImportFailed}');
        }
      }
      if (!mounted) return;
      if (ok > 0) Haptics.mediumImpact();
      final parts = <String>[
        if (ok > 0) l10n.vaultImportedCount(ok),
        if (skipped > 0) l10n.vaultImportSkipped(skipped),
        if (errors.isNotEmpty) errors.first,
      ];
      if (parts.isNotEmpty) _toast(parts.join(' • '));
    } catch (e) {
      ErrorLog.instance.record(
        'vault import failed: $e',
        StackTrace.current,
        kind: 'vault',
        where: 'vault:import',
        errorType: '${e.runtimeType}',
      );
      if (mounted) {
        // رسالة المنتقي مترجمة أصلًا؛ غيرها عام مترجم.
        _toast(e is Vault2PickerException ? e.message : l10n.vaultImportFailed);
      }
    } finally {
      await Vault2Picker.cleanup(picked);
      _pauseLock = false;
      _armAutoLock();
      if (mounted) _setState(() => _busy = false);
    }
  }

  /// شرائح الانتهاء الذاتي الاختياري (حساب/ملاحظة) بشريحة النظام.
  Widget _expiryChips(
    BuildContext context,
    AppLocalizations l10n,
    int? hours,
    ValueChanged<int?> onPick,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _vaultChip(
          context,
          label: l10n.vaultNoSelfDestruct,
          selected: hours == null,
          onTap: () => onPick(null),
        ),
        for (final h in const [1, 24])
          _vaultChip(
            context,
            label: l10n.vaultDestroyAfter(h),
            selected: hours == h,
            onTap: () => onPick(h),
          ),
        _vaultChip(
          context,
          label: l10n.vaultDestroyWeek,
          selected: hours == 168,
          onTap: () => onPick(168),
        ),
      ],
    );
  }

  int? _expiryHoursOf(Vault2Item? item) {
    final exp = item?.expiresAtMs ?? 0;
    if (exp <= 0) return null;
    final leftMs = exp - DateTime.now().millisecondsSinceEpoch;
    if (leftMs <= 0) return null;
    final hours = (leftMs / 3600000).ceil();
    return hours <= 1 ? 1 : (hours <= 24 ? 24 : 168);
  }

  int _expiryMs(int? hours) => hours == null
      ? 0
      : DateTime.now().add(Duration(hours: hours)).millisecondsSinceEpoch;

  // ------------------------------------------------------------- الحسابات
  void _accountEditor({Vault2Item? existing}) {
    final l10n = AppLocalizations.of(context);
    final title = TextEditingController(text: existing?.name ?? '');
    final user = TextEditingController(text: existing?.secretUser ?? '');
    final pass = TextEditingController(text: existing?.secretPass ?? '');
    final note = TextEditingController(text: existing?.text ?? '');
    var expiry = _expiryHoursOf(existing);
    var showPass = false;
    String tag = vaultTagCode(existing?.tag ?? vaultTagAccountsCode);
    // المتحكمات تُحرَّر بعد إغلاق الورقة وانتهاء حركتها: بلا هذا
    // كانت تتسرب بمستمعيها ونص السر فيها مع كل فتح للمحرر.
    unawaited(
      _vaultSheet<void>(
        context,
        title: l10n.vaultAccountDataTitle,
        drawerTab: 0,
        children: [
          StatefulBuilder(
            builder: (ctx, setS) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: title,
                  decoration: _vaultFieldDecoration(
                    ctx,
                    label: l10n.vaultTitleLabel,
                    prefixIcon: Icons.key_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: user,
                  decoration: _vaultFieldDecoration(
                    ctx,
                    label: l10n.vaultUsernameLabel,
                    prefixIcon: Icons.person_outline_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pass,
                  obscureText: !showPass,
                  decoration: _vaultFieldDecoration(
                    ctx,
                    label: l10n.vaultPasswordLabel,
                    prefixIcon: Icons.password_rounded,
                    suffixIcon: IconButton(
                      tooltip: showPass ? l10n.vaultHide : l10n.vaultShow,
                      icon: Icon(
                        showPass
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                      ),
                      onPressed: () => setS(() => showPass = !showPass),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: note,
                  maxLines: 2,
                  decoration: _vaultFieldDecoration(
                    ctx,
                    label: l10n.vaultContentLabel,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in const [
                      vaultTagAccountsCode,
                      vaultTagStudyCode,
                      vaultTagPersonalCode,
                    ])
                      _vaultChip(
                        ctx,
                        label: vaultTagLabel(l10n, t),
                        selected: tag == t,
                        onTap: () => setS(() => tag = t),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                _expiryChips(ctx, l10n, expiry, (h) => setS(() => expiry = h)),
                const SizedBox(height: 14),
                _vaultPrimaryButton(
                  ctx,
                  label: existing == null ? l10n.commonSave : l10n.vaultUpdate,
                  icon: Icons.check_rounded,
                  onPressed: () async {
                    if (title.text.trim().isEmpty &&
                        user.text.trim().isEmpty &&
                        pass.text.isEmpty) {
                      return;
                    }
                    Navigator.pop(ctx);
                    final ok = existing == null
                        ? await _store.addAccount(
                                title: title.text,
                                user: user.text,
                                pass: pass.text,
                                note: note.text,
                                expiresAtMs: _expiryMs(expiry),
                                tag: tag,
                              ) !=
                              null
                        : await _store.updateAccount(
                            existing.id,
                            title: title.text,
                            user: user.text,
                            pass: pass.text,
                            note: note.text,
                            expiresAtMs: _expiryMs(expiry),
                            tag: tag,
                          );
                    if (mounted) {
                      _toast(
                        ok ? l10n.vaultNoteSaved : l10n.vaultNoteSaveFailed,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ).whenComplete(() {
        Future<void>.delayed(const Duration(milliseconds: 350), () {
          title.dispose();
          user.dispose();
          pass.dispose();
          note.dispose();
        });
      }),
    );
  }

  /// نسخ سر للحافظة يمسحها بعد 30 ثانية إن لم تتغير.
  Future<void> _copySecret(String label, String value) async {
    final l10n = AppLocalizations.of(context);
    if (value.isEmpty) return;
    // فشل الحافظة لا يرمي خطأ غير مُمسك ولا يدّعي نجاح النسخ.
    try {
      await SensitiveClipboard.copy(value);
    } catch (e) {
      ErrorLog.instance.record(
        'vault: clipboard copy failed',
        StackTrace.current,
        kind: 'vault',
        where: 'vault:copy-clipboard',
        errorType: '${e.runtimeType}',
      );
      return;
    }
    _toast(l10n.vaultCopied(label));
    _clipTimer?.cancel();
    _clipTimer = Timer(const Duration(seconds: 30), () async {
      try {
        final cur = await Clipboard.getData(Clipboard.kTextPlain);
        if (cur?.text == value) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      } catch (_) {}
    });
  }

  /// عرض حساب: المستخدم وكلمة السر مقنّعة حتى الإظهار، ونسخ لكلٍّ.
  void _openAccount(Vault2Item item) {
    final l10n = AppLocalizations.of(context);
    var revealed = false;
    _vaultSheet<void>(
      context,
      title: item.name,
      drawerTab: 0,
      children: [
        StatefulBuilder(
          builder: (ctx, setS) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (item.expiresAtMs > 0) ...[
                _vaultNotice(
                  ctx,
                  icon: Icons.timer_outlined,
                  text: _expiryLabel(l10n, item),
                  warning: true,
                ),
                const SizedBox(height: 12),
              ],
              _secretRow(
                ctx,
                l10n.vaultUserLabel,
                item.secretUser,
                item.secretUser,
                null,
              ),
              _secretRow(
                ctx,
                l10n.vaultPasswordLabel,
                revealed ? item.secretPass : '••••••••',
                item.secretPass,
                IconButton(
                  tooltip: revealed ? l10n.vaultHide : l10n.vaultShow,
                  icon: Icon(
                    revealed
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                  ),
                  onPressed: () => setS(() => revealed = !revealed),
                ),
              ),
              if (item.text.trim().isNotEmpty) ...[
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: _vaultCardDecoration(ctx),
                  child: Text(
                    item.text,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.7,
                      color: ThalabPalette.text(ctx),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Container(
                decoration: _vaultCardDecoration(ctx),
                child: Column(
                  children: [
                    _vaultActionRow(
                      ctx,
                      icon: Icons.timer_outlined,
                      title: l10n.vaultSelfDestructLabel,
                      subtitle: item.expiresAtMs > 0
                          ? _expiryLabel(l10n, item)
                          : l10n.vaultNoSelfDestruct,
                      drawerTab: 0,
                      onTap: () {
                        Navigator.pop(ctx);
                        _accountEditor(existing: item);
                      },
                    ),
                    Divider(
                      height: 1,
                      indent: 64,
                      color: ThalabPalette.border(ctx),
                    ),
                    _vaultActionRow(
                      ctx,
                      icon: Icons.label_outline_rounded,
                      title: l10n.vaultTagLabel,
                      subtitle: vaultTagLabel(
                        l10n,
                        vaultTagCode(
                          item.tag.isEmpty ? vaultTagAccountsCode : item.tag,
                        ),
                      ),
                      drawerTab: 0,
                      onTap: () {
                        Navigator.pop(ctx);
                        _accountEditor(existing: item);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.vaultClipboardClearsNote,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: ThalabPalette.muted(ctx),
                ),
              ),
              const SizedBox(height: 12),
              _vaultPrimaryButton(
                ctx,
                label: l10n.vaultEditAction,
                onPressed: () {
                  Navigator.pop(ctx);
                  _accountEditor(existing: item);
                },
              ),
              const SizedBox(height: 10),
              _vaultGhostButton(
                ctx,
                label: l10n.vaultDeleteFromVault,
                danger: true,
                onPressed: () {
                  Navigator.pop(ctx);
                  _confirmDelete(item);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _secretRow(
    BuildContext context,
    String label,
    String shown,
    String value,
    Widget? trailing,
  ) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: _vaultCardDecoration(context),
        padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: ThalabPalette.muted(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    shown.isEmpty ? '—' : shown,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: ThalabPalette.text(context),
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) trailing,
            IconButton(
              tooltip: l10n.vaultCopy,
              icon: const Icon(Icons.copy_rounded, size: 20),
              color: _drawerTint(context, 0),
              onPressed: value.isEmpty ? null : () => _copySecret(label, value),
            ),
          ],
        ),
      ),
    );
  }

  String _expiryLabel(AppLocalizations l10n, Vault2Item item) {
    final leftMs = item.expiresAtMs - DateTime.now().millisecondsSinceEpoch;
    final hours = leftMs <= 0 ? 0 : (leftMs / 3600000).ceil();
    return l10n.vaultExpiresIn(hours);
  }

  // ------------------------------------------------------------- الملاحظات
  void _noteEditor({Vault2Item? existing}) {
    final l10n = AppLocalizations.of(context);
    final title = TextEditingController(text: existing?.name ?? '');
    final body = TextEditingController(text: existing?.text ?? '');
    String tag = vaultTagCode(existing?.tag ?? vaultTagPersonalCode);
    var expiry = _expiryHoursOf(existing);
    unawaited(
      _vaultSheet<void>(
        context,
        title: existing == null ? l10n.vaultNewNote : l10n.vaultTabNotes,
        drawerTab: 1,
        children: [
          StatefulBuilder(
            builder: (ctx, setS) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: title,
                  decoration: _vaultFieldDecoration(
                    ctx,
                    label: l10n.vaultTitleLabel,
                    prefixIcon: Icons.sticky_note_2_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: body,
                  maxLines: 5,
                  decoration: _vaultFieldDecoration(
                    ctx,
                    label: l10n.vaultContentLabel,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in const [
                      vaultTagPersonalCode,
                      vaultTagAccountsCode,
                      vaultTagStudyCode,
                    ])
                      _vaultChip(
                        ctx,
                        label: vaultTagLabel(l10n, t),
                        selected: tag == t,
                        onTap: () => setS(() => tag = t),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                _expiryChips(ctx, l10n, expiry, (h) => setS(() => expiry = h)),
                const SizedBox(height: 14),
                _vaultPrimaryButton(
                  ctx,
                  label: existing == null ? l10n.commonSave : l10n.vaultUpdate,
                  icon: Icons.check_rounded,
                  onPressed: () async {
                    if (title.text.trim().isEmpty && body.text.trim().isEmpty) {
                      return;
                    }
                    Navigator.pop(ctx);
                    if (existing == null) {
                      final item = await _store.addNote(
                        title.text,
                        body.text,
                        tag: tag,
                        expiresAtMs: _expiryMs(expiry),
                      );
                      if (mounted) {
                        _toast(
                          item == null
                              ? l10n.vaultNoteSaveFailed
                              : l10n.vaultNoteSaved,
                        );
                      }
                    } else {
                      final ok = await _store.updateNote(
                        existing.id,
                        title: title.text,
                        body: body.text,
                        tag: tag,
                        expiresAtMs: _expiryMs(expiry),
                      );
                      if (mounted) {
                        _toast(ok ? l10n.vaultUpdated : l10n.vaultUpdateFailed);
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ).whenComplete(() {
        Future<void>.delayed(const Duration(milliseconds: 350), () {
          title.dispose();
          body.dispose();
        });
      }),
    );
  }

  /// سؤال رقم حالي في حوار النظام نفسه (تغيير رقم ٦ القائم).
  Future<String?> _askPin(String title, {int maxLength = 6}) async {
    final l10n = AppLocalizations.of(context);
    final c = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ThalabPalette.card(ctx),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: ThalabPalette.border(ctx)),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: ThalabPalette.text(ctx),
          ),
        ),
        content: TextField(
          controller: c,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: maxLength,
          autofocus: true,
          decoration: _vaultFieldDecoration(
            ctx,
            prefixIcon: Icons.password_rounded,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          Row(
            children: [
              Expanded(
                child: _vaultGhostButton(
                  ctx,
                  label: l10n.commonCancel,
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _vaultPrimaryButton(
                  ctx,
                  label: l10n.vaultConfirm,
                  onPressed: () => Navigator.pop(ctx, c.text),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    c.dispose();
    return value;
  }

  // ------------------------------------------------------------- عرض ومشاركة
  Future<void> _openPhoto(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    final bytes = await _store.readItemBytes(item.id);
    if (!mounted) return;
    if (bytes == null) {
      _toast(l10n.vaultPhotoDecryptFailed);
      return;
    }
    Navigator.of(context).push(
      ThalabPageRoute<void>(
        builder: (_) => Vault2PhotoViewer(
          item: item,
          bytes: bytes,
          onShare: () => _shareItem(item),
          onDelete: () => _confirmDelete(item),
        ),
      ),
    );
  }

  /// مشاركة تعمل لكل درج إلا الحساب: ملاحظة/كبسولة مفتوحة نصًا،
  /// وصورة/ملف نسخة مؤقتة مفكوكة تُمسح بعد المشاركة (M-06).
  Future<void> _shareItem(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    if (item.kind == Vault2Kind.account) return;
    _pauseLock = true;
    try {
      if (item.kind == Vault2Kind.note || item.kind == Vault2Kind.capsule) {
        final open =
            item.kind == Vault2Kind.note ||
            vaultCapsuleIsOpen(item, DateTime.now().millisecondsSinceEpoch);
        if (!open) {
          _toast(l10n.vaultCapsuleLockedUntil(vault2DayLabel(item.openAtMs)));
          return;
        }
        final text = item.text.trim().isEmpty
            ? item.name
            : '${item.name}\n\n${item.text.trim()}';
        await Share.share(text, subject: item.name);
        return;
      }
      final path = await _store.exportToTemp(item.id);
      if (path == null) {
        _toast(l10n.vaultFilePrepareFailed);
        return;
      }
      await Share.shareXFiles([XFile(path)], subject: item.name);
    } catch (e) {
      _toast(l10n.vaultShareFailed);
    } finally {
      // النسخة المفكوكة لا تبقى في الكاش بعد انتهاء المشاركة
      // (M-06)؛ القتل أثناءها يكنسه init الجلسة التالية.
      await _store.clearExportTemp();
      _pauseLock = false;
      _armAutoLock();
    }
  }

  Future<void> _confirmDelete(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    final ok = await _vaultConfirmDialog(
      context,
      icon: Icons.delete_outline_rounded,
      title: l10n.vaultDeleteTitle,
      body: l10n.vaultDeleteBody(item.name),
      confirmLabel: l10n.commonDelete,
      danger: true,
    );
    if (!ok) return;
    final done = await _store.deleteItem(item.id);
    if (done && item.kind == Vault2Kind.capsule) {
      await _syncCapsuleReminders();
    }
    if (!mounted) return;
    _toast(done ? l10n.vaultDeleted : l10n.vaultDeleteFailed);
  }

  Future<void> _itemActions(Vault2Item item) async {
    final l10n = AppLocalizations.of(context);
    final capsuleOpen =
        item.kind != Vault2Kind.capsule ||
        vaultCapsuleIsOpen(item, DateTime.now().millisecondsSinceEpoch);
    final tab = _tabOf(item);
    final action = await _vaultSheet<String>(
      context,
      title: item.name,
      drawerTab: tab,
      children: [
        Builder(
          builder: (ctx) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (item.kind != Vault2Kind.account && capsuleOpen) ...[
                _vaultActionRow(
                  ctx,
                  icon: Icons.ios_share_rounded,
                  title: l10n.vaultShareCopy,
                  subtitle: l10n.vaultShareCopySub,
                  drawerTab: tab,
                  onTap: () => Navigator.pop(ctx, 'share'),
                ),
                const SizedBox(height: 8),
              ],
              if (item.kind == Vault2Kind.account ||
                  item.kind == Vault2Kind.note) ...[
                _vaultActionRow(
                  ctx,
                  icon: Icons.edit_rounded,
                  title: l10n.vaultEditAction,
                  drawerTab: tab,
                  onTap: () => Navigator.pop(ctx, 'edit'),
                ),
                const SizedBox(height: 8),
              ],
              if (item.kind == Vault2Kind.note ||
                  item.kind == Vault2Kind.account) ...[
                _vaultActionRow(
                  ctx,
                  icon: Icons.push_pin_rounded,
                  title: item.pinned ? l10n.vaultUnpin : l10n.vaultPinTop,
                  drawerTab: tab,
                  onTap: () => Navigator.pop(ctx, 'pin'),
                ),
                const SizedBox(height: 8),
              ],
              _vaultActionRow(
                ctx,
                icon: Icons.delete_outline_rounded,
                title: l10n.commonDelete,
                danger: true,
                onTap: () => Navigator.pop(ctx, 'delete'),
              ),
            ],
          ),
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'share':
        await _shareItem(item);
      case 'edit':
        if (item.kind == Vault2Kind.account) {
          _accountEditor(existing: item);
        } else {
          _noteEditor(existing: item);
        }
      case 'pin':
        await _store.togglePin(item.id);
      case 'delete':
        await _confirmDelete(item);
    }
  }
}
