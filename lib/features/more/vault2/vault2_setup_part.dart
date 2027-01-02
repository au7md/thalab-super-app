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
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _vaultHero(
              context,
              title: l10n.vaultChooseMethodTitle,
              subtitle: l10n.vaultSetupHeroSub,
            ),
            const SizedBox(height: 12),
            Container(
              decoration: _vaultCardDecoration(context),
              child: Column(
                children: [
                  for (var i = 0; i < options.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        indent: 64,
                        color: ThalabPalette.border(context),
                      ),
                    _methodOption(context, options[i]),
                  ],
                ],
              ),
            ),
            if (!_changing) ...[
              const SizedBox(height: 12),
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
                          alpha: ThalabPalette.isDark(context) ? 0.18 : 0.12,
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
                    LabelledSwitch(
                      label: l10n.vaultUnlockBiometric,
                      value: _bioWanted,
                      onChanged: (v) => _setState(() => _bioWanted = v),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              l10n.vaultForgotFinalWarn,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.65,
                color: ThalabPalette.muted(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _methodOption(
    BuildContext context,
    (Vault2CredentialMethod, String, String, String, int, bool) o,
  ) {
    final l10n = AppLocalizations.of(context);
    final accent = moreCornerReadable(context, MoreCornerColors.vault);
    final selected = _chosenMethod == o.$1;
    final icon = switch (o.$1) {
      Vault2CredentialMethod.pattern => Icons.gesture_rounded,
      Vault2CredentialMethod.text => Icons.text_fields_rounded,
      _ => Icons.pin_rounded,
    };
    return Material(
      color: selected
          ? MoreCornerColors.vault.withValues(
              alpha: ThalabPalette.isDark(context) ? 0.22 : 0.10,
            )
          : Colors.transparent,
      child: InkWell(
        onTap: () => _setState(() => _chosenMethod = o.$1),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: MoreCornerColors.vault.withValues(
                    alpha: ThalabPalette.isDark(context) ? 0.24 : 0.12,
                  ),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, size: 20, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      o.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: ThalabPalette.text(context),
                      ),
                    ),
                    Text(
                      o.$3,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: ThalabPalette.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              if (o.$6) ...[
                _vaultPill(context, label: l10n.vaultRecommended),
                const SizedBox(width: 8),
              ],
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.chevron_right_rounded,
                size: 20,
                color: selected ? accent : ThalabPalette.muted(context),
              ),
            ],
          ),
        ),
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
                    ExcludeSemantics(
                      child: MoreCalmFloat(
                        pulse: true,
                        child: Image.asset(
                          'assets/images/onboarding/fox_key.webp',
                          width: 84,
                          height: 84,
                          fit: BoxFit.contain,
                          cacheWidth:
                              (84 * MediaQuery.devicePixelRatioOf(context))
                                  .ceil()
                                  .clamp(1, 320),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: ThalabPalette.text(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      settingUp
                          ? _methodName(l10n, method)
                          : l10n.vaultEnterPinToOpen,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: ThalabPalette.muted(context),
                      ),
                    ),
                    if (method.isPin) ...[
                      const SizedBox(height: 2),
                      Text(
                        l10n.vaultPinRuleHint,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: ThalabPalette.muted(context),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          // نقاط الرقم السري لقارئ الشاشة: منطقة حية تعلن
          // العدد المُدخل فقط، لا الأرقام نفسها أبدًا.
          child: Semantics(
            liveRegion: true,
            label: l10n.vaultPinEnteredCount(_entered.length, method.pinLength),
            child: ExcludeSemantics(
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
                    width: 82,
                    height: 58,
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

  /// بديل قارئ الشاشة: نقر متسلسل على نقاط مسماة بدل
  /// التمرير. النقطة المختارة تُعلَّم selected، والتأكيد/
  /// المسح فعلان دلاليان مخصصان على اللوحة، وعدد النقاط
  /// يُعلن حيًا بلا كشف النمط نفسه.
  void _tapPoint(int point) {
    if (_points.contains(point)) return;
    Haptics.selectionClick();
    setState(() => _points.add(point));
  }

  void _confirmPattern() {
    if (_points.length < Vault2Credential.patternMinPoints) return;
    widget.onDone(_points.join());
    setState(_points.clear);
  }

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
    final l10n = AppLocalizations.of(context);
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
              child: Semantics(
                customSemanticsActions: {
                  CustomSemanticsAction(label: l10n.vaultPatternConfirm):
                      _confirmPattern,
                  CustomSemanticsAction(label: l10n.vaultPatternClear): () =>
                      setState(_points.clear),
                },
                child: Stack(
                  children: [
                    GestureDetector(
                      onPanStart: (d) {
                        _points.clear();
                        _hit(d.localPosition, size);
                      },
                      onPanUpdate: (d) => _hit(d.localPosition, size),
                      onPanEnd: (_) {
                        if (_points.length >=
                            Vault2Credential.patternMinPoints) {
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
                    // نقاط مسماة لقارئ الشاشة فوق الرسم: دلالات
                    // فقط بلا مستقبِل لمس، فتمرير الإصبع كما هو.
                    Positioned.fill(
                      child: Column(
                        children: [
                          for (var row = 0; row < 3; row++)
                            Expanded(
                              child: Row(
                                children: [
                                  for (var col = 0; col < 3; col++)
                                    Expanded(
                                      child: Semantics(
                                        container: true,
                                        button: true,
                                        selected: _points.contains(
                                          row * 3 + col,
                                        ),
                                        label: l10n.vaultPatternPoint(
                                          row + 1,
                                          col + 1,
                                        ),
                                        onTap: () => _tapPoint(row * 3 + col),
                                        child: const SizedBox.expand(),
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
            );
          },
        ),
        const SizedBox(height: 14),
        Semantics(
          liveRegion: true,
          label: _points.isEmpty
              ? widget.hint
              : l10n.vaultPatternCount(_points.length),
          child: ExcludeSemantics(
            child: Text(
              widget.hint,
              style: TextStyle(
                fontSize: 12.5,
                color: ThalabPalette.muted(context),
              ),
            ),
          ),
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
