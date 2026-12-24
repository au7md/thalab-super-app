part of 'vault2_screen.dart';

/// إعداد الخزنة المعتمد (محاكاة 2026-12-19): أول فتح اختيار
/// طريقة الرمز ٤/٥/٦/نمط/نص بدقة، ثم إدخال وتأكيد. الخزنة
/// القائمة برقم ٦ لا ترى هذه الشاشات وتفتح كما هي بلا مسح.
extension _Vault2SetupPart on _Vault2ScreenState {
  String _methodName(AppLocalizations l10n, Vault2CredentialMethod m) =>
      switch (m) {
        Vault2CredentialMethod.pin4 => l10n.vaultMethodPin4,
        Vault2CredentialMethod.pin5 => l10n.vaultMethodPin5,
        Vault2CredentialMethod.pin6 => l10n.vaultMethodPin6,
        Vault2CredentialMethod.pattern => l10n.vaultMethodPattern,
        Vault2CredentialMethod.text => l10n.vaultMethodText,
      };

  /// مؤشر خطوة الإعداد (١ اختيار، ٢ إدخال وتأكيد) في شريط
  /// الهيكل العلوي نفسه، لا شريط ثانٍ فوقه.
  Widget _stepIndicator(BuildContext context, int step) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 2; i++) ...[
          Container(
            width: 22,
            height: 5,
            decoration: BoxDecoration(
              color: i == step
                  ? ThalabPalette.accent(context)
                  : ThalabPalette.border(context),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          if (i == 0) const SizedBox(width: 6),
        ],
      ],
    );
  }

  Widget _buildMethodChoice(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final accent = ThalabPalette.accent(context);
    final options =
        <(Vault2CredentialMethod, String, String, String, int, bool)>[
          (
            Vault2CredentialMethod.pin4,
            l10n.vaultMethodPin4,
            l10n.vaultMethodPin4Desc,
            l10n.vaultStrengthMedium,
            2,
            false,
          ),
          (
            Vault2CredentialMethod.pin5,
            l10n.vaultMethodPin5,
            l10n.vaultMethodPin5Desc,
            l10n.vaultStrengthGood,
            3,
            false,
          ),
          (
            Vault2CredentialMethod.pin6,
            l10n.vaultMethodPin6,
            l10n.vaultMethodPin6Desc,
            l10n.vaultStrengthHigh,
            4,
            true,
          ),
          (
            Vault2CredentialMethod.pattern,
            l10n.vaultMethodPattern,
            l10n.vaultMethodPatternDesc,
            l10n.vaultStrengthGood,
            3,
            false,
          ),
          (
            Vault2CredentialMethod.text,
            l10n.vaultMethodText,
            l10n.vaultMethodTextDesc,
            l10n.vaultStrengthStrongest,
            5,
            false,
          ),
        ];
    return _vaultShell(
      context,
      subtitle: l10n.vaultSetupSubtitle,
      actions: [_stepIndicator(context, 0)],
      bottomBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _vaultPrimaryButton(
            context,
            label: l10n.vaultContinueWith(_methodName(l10n, _chosenMethod)),
            icon: Icons.arrow_forward_rounded,
            onPressed: () => _setState(() {
              _choosingMethod = false;
              _first = null;
              _entered = '';
            }),
          ),
          const SizedBox(height: 7),
          Text(
            l10n.vaultNextEnterConfirm,
            style: TextStyle(fontSize: 11, color: ThalabPalette.muted(context)),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                children: [
                  const SizedBox(height: 2),
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: accent.withValues(
                        alpha: ThalabPalette.isDark(context) ? 0.18 : 0.12,
                      ),
                      shape: BoxShape.circle,
                      border: Border.all(color: ThalabPalette.border(context)),
                    ),
                    child: Icon(
                      Icons.shield_outlined,
                      size: 27,
                      color: ThalabPalette.accentIcon(context),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    l10n.vaultChooseMethodTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: ThalabPalette.text(context),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    l10n.vaultChooseMethodSub,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.65,
                      color: ThalabPalette.muted(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Column(
                      children: [
                        for (final o in options) ...[
                          Expanded(child: _methodOption(context, o)),
                          if (o != options.last) const SizedBox(height: 8),
                        ],
                      ],
                    ),
                  ),
                  if (!_changing) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 9,
                      ),
                      decoration: _vaultCardDecoration(context),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: accent.withValues(
                                alpha: ThalabPalette.isDark(context)
                                    ? 0.18
                                    : 0.12,
                              ),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              Icons.fingerprint,
                              size: 21,
                              color: ThalabPalette.accentIcon(context),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.vaultUnlockBiometric,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: ThalabPalette.text(context),
                                  ),
                                ),
                                Text(
                                  l10n.vaultBioOptionalAfter,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: ThalabPalette.muted(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _bioWanted,
                            onChanged: (v) => _setState(() => _bioWanted = v),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  _vaultNotice(
                    context,
                    icon: Icons.warning_amber_rounded,
                    text: l10n.vaultForgotFinalWarn,
                    warning: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _methodOption(
    BuildContext context,
    (Vault2CredentialMethod, String, String, String, int, bool) o,
  ) {
    final l10n = AppLocalizations.of(context);
    final accent = ThalabPalette.accent(context);
    final selected = _chosenMethod == o.$1;
    final compact = MediaQuery.sizeOf(context).width < 356;
    final gap = compact ? 7.0 : 10.0;
    return Material(
      color: selected
          ? accent.withValues(alpha: 0.14)
          : ThalabPalette.card(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _setState(() => _chosenMethod = o.$1),
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? accent : ThalabPalette.border(context),
              width: 1.5,
            ),
          ),
          // مساحات ثابتة منفصلة: اختيار، معاينة، تفاصيل، ثم مسار
          // قوة مستقل بفاصل؛ لا تتشارك التفاصيل والقوة السطر نفسه.
          child: Row(
            children: [
              Container(
                width: 21,
                height: 21,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? accent : ThalabPalette.border(context),
                    width: 2,
                  ),
                ),
                child: selected
                    ? Center(
                        child: Container(
                          width: 11,
                          height: 11,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent,
                          ),
                        ),
                      )
                    : null,
              ),
              SizedBox(width: gap),
              SizedBox(
                width: compact ? 40 : 52,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _methodMini(context, o.$1),
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            o.$2,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: ThalabPalette.text(context),
                            ),
                          ),
                          if (o.$6) ...[
                            const SizedBox(width: 7),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                l10n.vaultRecommended,
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: ThalabPalette.onAccent(context),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      o.$3,
                      maxLines: 2,
                      softWrap: true,
                      style: TextStyle(
                        fontSize: compact ? 10.5 : 11,
                        height: 1.35,
                        color: ThalabPalette.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: gap),
              Container(
                width: 1,
                height: 44,
                color: ThalabPalette.border(context),
              ),
              SizedBox(width: gap),
              _strengthRail(context, o.$4, o.$5, compact: compact),
            ],
          ),
        ),
      ),
    );
  }

  /// مسار قوة ثابت العرض: اسم القوة على سطرين ومؤشر خمس
  /// درجات تحته، منفصل تمامًا عن اسم الطريقة وتفاصيلها.
  Widget _strengthRail(
    BuildContext context,
    String label,
    int level, {
    required bool compact,
  }) {
    final accent = ThalabPalette.accent(context);
    final width = compact ? 54.0 : 64.0;
    return SizedBox(
      width: width,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label.replaceFirst(' ', '\n'),
              maxLines: 2,
              softWrap: false,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.35,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 5; i++) ...[
                Container(
                  width: compact ? 5 : 6,
                  height: 4,
                  decoration: BoxDecoration(
                    color: i < level ? accent : ThalabPalette.border(context),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                if (i < 4) SizedBox(width: compact ? 1.5 : 2),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _methodMini(BuildContext context, Vault2CredentialMethod m) {
    final accent = ThalabPalette.accent(context);
    if (m.isPin) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < m.pinLength; i++) ...[
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.75),
              ),
            ),
            if (i < m.pinLength - 1) const SizedBox(width: 4),
          ],
        ],
      );
    }
    if (m == Vault2CredentialMethod.pattern) {
      const on = {0, 1, 4, 8};
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 5,
        runSpacing: 5,
        children: [
          for (var i = 0; i < 9; i++)
            Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on.contains(i) ? accent.withValues(alpha: 0.75) : null,
                border: Border.all(
                  color: on.contains(i)
                      ? accent
                      : ThalabPalette.border(context),
                  width: 2,
                ),
              ),
            ),
        ],
      );
    }
    return Text(
      'Aa••',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        letterSpacing: 1,
        color: accent,
      ),
    );
  }

  // ---------------------------------------------------------- الإدخال
  Widget _buildCredentialEntry(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settingUp = !_hasPin || _changing;
    final method = settingUp ? _chosenMethod : _credMethod;
    final title = _verifyingCurrent
        ? l10n.vaultCurrentPinLabel
        : settingUp
        ? (_first == null
              ? l10n.vaultEnterCodeTitle
              : l10n.vaultConfirmCodeTitle)
        : l10n.vaultEnterCodeTitle;
    final locked = _lockUntil != null;
    final remain = locked
        ? _lockUntil!.difference(DateTime.now()).inSeconds.clamp(0, 9999)
        : 0;
    return _vaultShell(
      context,
      subtitle: settingUp ? l10n.vaultSetupSubtitle : _methodName(l10n, method),
      actions: [if (settingUp) _stepIndicator(context, 1)],
      bottomBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (settingUp && _first == null)
            _vaultGhostButton(
              context,
              label: l10n.vaultChooseMethodTitle,
              icon: Icons.swap_horiz_rounded,
              onPressed: () => _setState(() {
                _choosingMethod = true;
                _entered = '';
              }),
            ),
          if (_changing || _verifyingCurrent)
            _vaultGhostButton(
              context,
              label: l10n.vaultCancelPinChange,
              icon: Icons.close_rounded,
              onPressed: () => _setState(() {
                // المتجر ما زال مفتوحًا في الذاكرة أثناء التغيير:
                // الإلغاء يعود للداخل بلا إعادة إدخال وبلا مسح.
                _changing = false;
                _verifyingCurrent = false;
                _choosingMethod = false;
                _first = null;
                _entered = '';
                _unlocked = _store.unlocked;
              }),
            ),
          if (!settingUp && !_verifyingCurrent) ...[
            if (_bioEnabled) ...[
              _vaultPrimaryButton(
                context,
                label: l10n.vaultUnlockBiometric,
                icon: Icons.fingerprint,
                onPressed: locked ? null : _biometric,
              ),
              const SizedBox(height: 8),
            ],
            TextButton(
              onPressed: _forgotPinFlow,
              child: Text(l10n.vaultForgotPin),
            ),
          ],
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
          ] else if (_fails > 0 && !settingUp) ...[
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
                        settingUp
                            ? Icons.shield_outlined
                            : Icons.lock_outline_rounded,
                        size: 28,
                        color: ThalabPalette.accentIcon(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: ThalabPalette.text(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _vaultPill(context, label: _methodName(l10n, method)),
                    const SizedBox(height: 20),
                    if (_busy)
                      _vaultLoading(context, l10n.vaultVerifying)
                    else
                      switch (method) {
                        Vault2CredentialMethod.pattern => _PatternPad(
                          hint: l10n.vaultDrawPatternHint,
                          onDone: locked ? (_) {} : _submitCredential,
                        ),
                        Vault2CredentialMethod.text => _TextCodeField(
                          hint: l10n.vaultTextCodeHint,
                          confirmLabel: l10n.vaultConfirm,
                          enabled: !locked,
                          onDone: _submitCredential,
                        ),
                        _ => _pinPad(context, method),
                      },
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// لوحة أرقام الخزنة الواحدة: نقاط في شريط بطاقة ومفاتيح
  /// بطاقات بنفس زاوية النظام، في الإعداد والقفل معًا.
  Widget _pinPad(BuildContext context, Vault2CredentialMethod method) {
    final l10n = AppLocalizations.of(context);
    final accent = ThalabPalette.accent(context);
    final locked = _lockUntil != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: _vaultCardDecoration(context),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < method.pinLength; i++) ...[
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: i < _entered.length ? 15 : 12,
                  height: i < _entered.length ? 15 : 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _entered.length
                        ? accent
                        : accent.withValues(alpha: 0.18),
                  ),
                ),
                if (i < method.pinLength - 1) const SizedBox(width: 12),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          ['', '0', '⌫'],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final d in row)
                Padding(
                  padding: const EdgeInsets.all(5),
                  child: SizedBox(
                    width: 74,
                    height: 56,
                    child: d.isEmpty
                        ? null
                        : Material(
                            color: ThalabPalette.card(context),
                            borderRadius: BorderRadius.circular(18),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: locked || _busy
                                  ? null
                                  : d == '⌫'
                                  ? () {
                                      if (_entered.isNotEmpty) {
                                        _setState(
                                          () => _entered = _entered.substring(
                                            0,
                                            _entered.length - 1,
                                          ),
                                        );
                                      }
                                    }
                                  : () => _onDigit(d),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: ThalabPalette.border(context),
                                  ),
                                ),
                                child: Center(
                                  child: d == '⌫'
                                      ? Semantics(
                                          label: l10n.vaultDeleteDigit,
                                          child: Icon(
                                            Icons.backspace_outlined,
                                            size: 22,
                                            color: ThalabPalette.muted(context),
                                          ),
                                        )
                                      : Text(
                                          d,
                                          style: TextStyle(
                                            fontSize: 21,
                                            fontWeight: FontWeight.w800,
                                            color: ThalabPalette.text(context),
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// شبكة نمط ٣×٣: تمرير الإصبع يصل النقاط بلا تكرار، ورفع
/// الإصبع يرسل النمط إن بلغ ٤ نقاط على الأقل.
class _PatternPad extends StatefulWidget {
  const _PatternPad({required this.hint, required this.onDone});

  final String hint;
  final ValueChanged<String> onDone;

  @override
  State<_PatternPad> createState() => _PatternPadState();
}

class _PatternPadState extends State<_PatternPad> {
  final List<int> _points = [];

  void _hit(Offset local, double size) {
    final cell = size / 3;
    final col = (local.dx / cell).floor().clamp(0, 2);
    final row = (local.dy / cell).floor().clamp(0, 2);
    final center = Offset(cell * (col + 0.5), cell * (row + 0.5));
    if ((local - center).distance > cell * 0.42) return;
    final point = row * 3 + col;
    if (!_points.contains(point)) {
      Haptics.selectionClick();
      setState(() => _points.add(point));
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = ThalabPalette.accent(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final size = (constraints.maxWidth - 20).clamp(0.0, 300.0);
            return Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: ThalabPalette.card(context),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: ThalabPalette.border(context)),
              ),
              child: GestureDetector(
                onPanStart: (d) {
                  _points.clear();
                  _hit(d.localPosition, size);
                },
                onPanUpdate: (d) => _hit(d.localPosition, size),
                onPanEnd: (_) {
                  if (_points.length >= Vault2Credential.patternMinPoints) {
                    widget.onDone(_points.join());
                  }
                  setState(_points.clear);
                },
                child: SizedBox(
                  width: size,
                  height: size,
                  child: CustomPaint(
                    painter: _PatternPainter(
                      points: List.of(_points),
                      accent: accent,
                      border: ThalabPalette.border(context),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        Text(
          widget.hint,
          style: TextStyle(fontSize: 12.5, color: ThalabPalette.muted(context)),
        ),
      ],
    );
  }
}

class _PatternPainter extends CustomPainter {
  const _PatternPainter({
    required this.points,
    required this.accent,
    required this.border,
  });

  final List<int> points;
  final Color accent;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 3;
    Offset center(int p) => Offset(cell * (p % 3 + 0.5), cell * (p ~/ 3 + 0.5));
    final line = Paint()
      ..color = accent.withValues(alpha: 0.65)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i < points.length; i++) {
      canvas.drawLine(center(points[i - 1]), center(points[i]), line);
    }
    for (var p = 0; p < 9; p++) {
      final active = points.contains(p);
      canvas.drawCircle(
        center(p),
        active ? 13 : 11,
        Paint()
          ..color = active ? accent : border
          ..style = active ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  bool shouldRepaint(_PatternPainter old) =>
      old.points.length != points.length || old.accent != accent;
}

/// إدخال نص/عبارة سرية مع إظهار اختياري.
class _TextCodeField extends StatefulWidget {
  const _TextCodeField({
    required this.hint,
    required this.confirmLabel,
    required this.onDone,
    this.enabled = true,
  });

  final String hint;
  final String confirmLabel;
  final ValueChanged<String> onDone;
  final bool enabled;

  @override
  State<_TextCodeField> createState() => _TextCodeFieldState();
}

class _TextCodeFieldState extends State<_TextCodeField> {
  final _controller = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _controller,
          obscureText: _obscure,
          autofocus: true,
          enabled: widget.enabled,
          textInputAction: TextInputAction.done,
          onSubmitted: (v) => widget.onDone(v.trim()),
          decoration: InputDecoration(
            hintText: widget.hint,
            prefixIcon: Icon(
              Icons.password_rounded,
              size: 19,
              color: ThalabPalette.accentIcon(context),
            ),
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
                color: ThalabPalette.accent(context),
                width: 1.6,
              ),
            ),
            suffixIcon: IconButton(
              tooltip: _obscure
                  ? AppLocalizations.of(context).commonShow
                  : AppLocalizations.of(context).commonHide,
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(
                _obscure
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_rounded,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: widget.enabled
                ? () => widget.onDone(_controller.text.trim())
                : null,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              textStyle: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            icon: const Icon(Icons.lock_open_rounded, size: 19),
            label: Text(widget.confirmLabel),
          ),
        ),
      ],
    );
  }
}
