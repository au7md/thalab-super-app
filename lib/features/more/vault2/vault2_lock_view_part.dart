part of 'vault2_screen.dart';

/// شاشة قفل الخزنة القائمة برقم ٦ — بنفس هيكل ولوحة أرقام
/// الإعداد حرفيًا، لا شاشة قديمة منفصلة. نفس الرقم يفتح كما هو
/// بلا مسح ولا ترحيل، والبصمة ونسيان الرقم والقفل المؤقت هنا.
///
/// الفهرس اليتيم (محتوى بلا مفتاح) يظهر هنا صراحة: احتفاظ
/// ورجوع، أو حذف نهائي ثم إنشاء جديد — لا حذف صامت أبدًا.
extension _Vault2LockViewPart on _Vault2ScreenState {
  Widget _buildLock(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_orphanIndex && !_hasPin) return _buildOrphanLock(context);
    final locked = _lockUntil != null;
    final remain = locked
        ? _lockUntil!.difference(DateTime.now()).inSeconds.clamp(0, 9999)
        : 0;
    return _vaultShell(
      context,
      subtitle: l10n.vaultMethodPin6,
      bottomBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_bioEnabled) ...[
            _vaultPrimaryButton(
              context,
              label: l10n.vaultUnlockBiometric,
              icon: Icons.fingerprint,
              onPressed: locked || _busy ? null : _biometric,
            ),
            const SizedBox(height: 8),
          ],
          TextButton(
            onPressed: _forgotPinFlow,
            child: Text(l10n.vaultForgotPin),
          ),
        ],
      ),
      body: Column(
        children: [
          if (locked) ...[
            _vaultNotice(
              context,
              icon: Icons.timer_outlined,
              text: l10n.vaultLockedRetryIn(remain),
              warning: true,
            ),
            const SizedBox(height: 10),
          ] else if (_fails > 0) ...[
            _vaultNotice(
              context,
              icon: Icons.info_outline_rounded,
              text: l10n.vaultFailedAttempts(_fails, Vault2Store.maxFails),
            ),
            const SizedBox(height: 10),
          ],
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: ThalabPalette.accent(context).withValues(
                          alpha: ThalabPalette.isDark(context) ? 0.18 : 0.12,
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: ThalabPalette.border(context),
                        ),
                      ),
                      child: Icon(
                        Icons.lock_outline_rounded,
                        size: 28,
                        color: ThalabPalette.accentIcon(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.vaultEnterPinTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: ThalabPalette.text(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _vaultPill(
                      context,
                      label: l10n.vaultEncryptedOnDevice,
                      icon: Icons.shield_outlined,
                    ),
                    const SizedBox(height: 20),
                    if (_busy)
                      _vaultLoading(context, l10n.vaultVerifying)
                    else
                      _pinPad(context, Vault2CredentialMethod.pin6),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// محتوى مشفّر بلا مفتاح: شرح صريح وخياران فقط، بنفس بطاقات
  /// وأزرار النظام. لا إنشاء فوقه ولا حذف بلا تأكيد.
  Widget _buildOrphanLock(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _vaultShell(
      context,
      subtitle: l10n.vaultOrphanTitle,
      onBack: () => Navigator.of(context).maybePop(),
      bottomBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _vaultPrimaryButton(
            context,
            label: l10n.vaultOrphanKeep,
            icon: Icons.arrow_back_rounded,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(height: 8),
          _vaultGhostButton(
            context,
            label: l10n.vaultOrphanDelete,
            icon: Icons.delete_outline_rounded,
            danger: true,
            onPressed: _deleteOrphanFlow,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: _vaultCardDecoration(context),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color:
                              ThalabPalette.readable(
                                context,
                                ThalabPalette.gold,
                              ).withValues(
                                alpha: ThalabPalette.isDark(context)
                                    ? 0.18
                                    : 0.12,
                              ),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.key_off_outlined,
                          size: 28,
                          color: ThalabPalette.readable(
                            context,
                            ThalabPalette.gold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l10n.vaultOrphanTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: ThalabPalette.text(context),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.vaultOrphanBody,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.7,
                          color: ThalabPalette.muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
