part of 'vault2_screen.dart';

/// واجهة قفل الجيب بلغة «لوحة حية»: ترويسة موحدة، كارت حالة
/// مستقل (ثعلب شفاف + قفل + تحذير النسيان)، نقاط الرقم، ولوحة
/// مفاتيح كبطاقات هادئة. لا بحث ولا عدّاد ولا أي أثر للمحتوى هنا.
extension _Vault2LockViewPart on _Vault2ScreenState {
  Widget _buildLock(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_orphanIndex && !_hasPin) {
      return MoreCornerScaffold(
        title: l10n.pocketTitle,
        children: [
          Container(
            decoration: moreCornerCardDecoration(
              context,
              accent: MoreCornerColors.vault,
              emphasized: true,
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const MoreCornerIcon(
                  icon: Icons.lock_reset_rounded,
                  accent: MoreCornerColors.vault,
                  size: 60,
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.vaultOrphanTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: ThalabType.title,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(context),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.vaultOrphanBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: ThalabType.bodySm,
                    color: ThalabPalette.muted(context),
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
          moreCornerGap,
          MoreCornerCard(
            icon: Icons.shield_rounded,
            accent: MoreCornerColors.vault,
            title: l10n.vaultOrphanKeep,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          moreCornerGap,
          MoreCornerCard(
            icon: Icons.delete_outline_rounded,
            accent: MoreCornerColors.vault,
            title: l10n.vaultOrphanDelete,
            emphasized: true,
            onTap: _deleteOrphanFlow,
          ),
        ],
      );
    }
    final creating = !_hasPin || _changing;
    final locked = _lockUntil != null;
    final remain = locked
        ? _lockUntil!.difference(DateTime.now()).inSeconds + 1
        : 0;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    final title = locked
        ? l10n.vaultLockedRetryIn(remain)
        : creating
        ? (_first == null
              ? (_changing ? l10n.vaultNewPinLabel : l10n.vaultCreatePinTitle)
              : l10n.vaultPinReenter)
        : l10n.vaultEnterPinTitle;

    return Scaffold(
      backgroundColor: ThalabPalette.background(context),
      body: SafeArea(
        child: Column(
          children: [
            MoreCornerHeader(title: l10n.pocketTitle),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 0),
              child: Container(
                decoration: moreCornerCardDecoration(
                  context,
                  accent: MoreCornerColors.vault,
                  emphasized: true,
                ),
                padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
                child: Row(
                  children: [
                    FoxMascot(
                      size: 58,
                      mood: locked ? FoxMood.sleepy : FoxMood.idle,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                locked
                                    ? Icons.lock_clock_rounded
                                    : Icons.lock_rounded,
                                size: 19,
                                color: moreCornerReadable(
                                  context,
                                  MoreCornerColors.vault,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: ThalabType.bodyLg,
                                    fontWeight: ThalabType.heavy,
                                    color: ThalabPalette.text(context),
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            Vault2Pin.ruleHint(),
                            style: TextStyle(
                              fontSize: ThalabType.captionLg,
                              color: ThalabPalette.muted(context),
                              height: 1.5,
                            ),
                          ),
                          if (_fails > 0 && !locked)
                            Text(
                              l10n.vaultFailedAttempts(
                                _fails,
                                Vault2Store.maxFails,
                              ),
                              style: TextStyle(
                                fontSize: ThalabType.captionLg,
                                fontWeight: ThalabType.bold,
                                color: ThalabPalette.readable(
                                  context,
                                  ThalabPalette.goldDeep,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (creating && !_changing)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 20, 0),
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
                        l10n.vaultForgotPinBody,
                        style: TextStyle(
                          fontSize: ThalabType.captionLg,
                          height: 1.55,
                          color: ThalabPalette.muted(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            SizedBox(
              height: 30,
              child: _busy
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: moreCornerReadable(
                              context,
                              MoreCornerColors.vault,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.vaultVerifying,
                          style: TextStyle(
                            fontSize: ThalabType.bodySm,
                            color: ThalabPalette.muted(context),
                          ),
                        ),
                      ],
                    )
                  : null,
            ),
            Semantics(
              liveRegion: true,
              label: title,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  Vault2Pin.length,
                  (i) => AnimatedContainer(
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    width: i < _entered.length ? 16 : 14,
                    height: i < _entered.length ? 16 : 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _entered.length
                          ? moreCornerReadable(context, MoreCornerColors.vault)
                          : Colors.transparent,
                      border: Border.all(
                        color: i < _entered.length
                            ? moreCornerReadable(
                                context,
                                MoreCornerColors.vault,
                              )
                            : ThalabPalette.border(context),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 36),
                child: GridView.count(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 14,
                  childAspectRatio: 1.55,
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
                      (_hasPin && _bioEnabled)
                          ? l10n.vaultUnlockBiometric
                          : null,
                    ),
                    _pinKey(context, '0', () => _onDigit('0')),
                    _iconKey(context, Icons.backspace_outlined, () {
                      if (_entered.isNotEmpty) {
                        _setState(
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
                    : () => _setState(() {
                        _changing = false;
                        _first = null;
                        _entered = '';
                        _unlocked = _store.unlocked;
                        if (_unlocked) _armAutoLock();
                      }),
                child: Text(l10n.vaultCancelPinChange),
              )
            else if (_hasPin)
              TextButton(
                onPressed: _busy ? null : _forgotPinFlow,
                child: Text(l10n.vaultForgotPinShort),
              )
            else
              const SizedBox(height: 8),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  /// مفتاح رقم كبطاقة مستقلة من لغة اللوحة، بضغطة هادئة.
  Widget _pinKey(BuildContext context, String label, VoidCallback onTap) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            decoration: moreCornerCardDecoration(
              context,
              accent: MoreCornerColors.vault,
              radius: 20,
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 21,
                fontWeight: ThalabType.heavy,
                color: ThalabPalette.text(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _iconKey(
    BuildContext context,
    IconData icon,
    VoidCallback? onTap,
    String? tooltip,
  ) {
    if (onTap == null) {
      // خانة فارغة بنفس مقاس المفاتيح، بلا أثر بصري أو دلالي.
      return const ExcludeSemantics(child: SizedBox.expand());
    }
    return Semantics(
      button: true,
      label: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            decoration: moreCornerCardDecoration(
              context,
              accent: MoreCornerColors.vault,
              radius: 20,
            ),
            alignment: Alignment.center,
            child: Icon(
              icon,
              size: 27,
              color: moreCornerReadable(context, MoreCornerColors.vault),
            ),
          ),
        ),
      ),
    );
  }
}
