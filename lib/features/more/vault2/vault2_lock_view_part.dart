part of 'vault2_screen.dart';

/// واجهة قفل الجيب: لوحة الرقم السري ومفاتيحها وتحذير النسيان.
extension _Vault2LockViewPart on _Vault2ScreenState {
  Widget _buildLock(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_orphanIndex && !_hasPin) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(l10n.vaultTitle)),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.lock_reset_rounded, size: 56),
                const SizedBox(height: 16),
                Text(
                  l10n.vaultOrphanTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Text(l10n.vaultOrphanBody, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: Text(l10n.vaultOrphanKeep),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MoreSunny.ember,
                  ),
                  onPressed: _deleteOrphanFlow,
                  child: Text(l10n.vaultOrphanDelete),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final primary = Theme.of(context).colorScheme.primary;
    final creating = !_hasPin || _changing;
    final locked = _lockUntil != null;
    final remain =
        locked ? _lockUntil!.difference(DateTime.now()).inSeconds + 1 : 0;

    final title = locked
        ? l10n.vaultLockedRetryIn(remain)
        : creating
            ? (_first == null
                ? (_changing ? l10n.vaultNewPinLabel : l10n.vaultCreatePinTitle)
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
            if (creating && !_changing)
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 6, 28, 0),
                child: Text(
                  l10n.vaultForgotPinBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: MoreSunny.goldDeep,
                  ),
                ),
              ),
            if (_fails > 0 && !locked)
              Text(
                l10n.vaultFailedAttempts(_fails, Vault2Store.maxFails),
                style: const TextStyle(fontSize: 11, color: MoreSunny.goldDeep),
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

  Widget _iconKey(
    BuildContext context,
    IconData icon,
    VoidCallback? onTap,
    String? tooltip,
  ) {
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
}
