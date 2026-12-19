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

  Widget _vaultTopBar(
    BuildContext context, {
    required String subtitle,
    required int step,
  }) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        const FoxMascot(size: 42, showBadge: false),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.vaultTitle,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: ThalabPalette.text(context),
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11.5,
                  color: ThalabPalette.muted(context),
                ),
              ),
            ],
          ),
        ),
        Row(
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
        ),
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
    return Scaffold(
      backgroundColor: ThalabPalette.background(context),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                  child: Column(
                    children: [
                      _vaultTopBar(
                        context,
                        subtitle: l10n.vaultSetupSubtitle,
                        step: 0,
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: ThalabPalette.border(context),
                          ),
                        ),
                        child: Icon(
                          Icons.shield_outlined,
                          size: 25,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        l10n.vaultChooseMethodTitle,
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
                          decoration: BoxDecoration(
                            color: ThalabPalette.card(context),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: ThalabPalette.border(context),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  Icons.fingerprint,
                                  size: 21,
                                  color: accent,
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
                                onChanged: (v) =>
                                    _setState(() => _bioWanted = v),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF7EAD0).withValues(
                            alpha:
                                Theme.of(context).brightness == Brightness.dark
                                ? 0.14
                                : 0.65,
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFFE8C491)
                                .withValues(alpha: 0.7),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 19,
                              color: Color(0xFF9A6A1C),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                l10n.vaultForgotFinalWarn,
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.65,
                                  fontWeight: FontWeight.w600,
                                  color: ThalabPalette.text(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 11),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () => _setState(() {
                            _choosingMethod = false;
                            _first = null;
                            _entered = '';
                          }),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          child: Text(
                            l10n.vaultContinueWith(
                              _methodName(l10n, _chosenMethod),
                            ),
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        l10n.vaultNextEnterConfirm,
                        style: TextStyle(
                          fontSize: 11,
                          color: ThalabPalette.muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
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
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: () => _setState(() => _chosenMethod = o.$1),
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(19),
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
    return Scaffold(
      backgroundColor: ThalabPalette.background(context),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            children: [
              _vaultTopBar(
                context,
                subtitle: settingUp
                    ? l10n.vaultSetupSubtitle
                    : _methodName(l10n, method),
                step: 1,
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: ThalabPalette.text(context),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _methodName(l10n, method),
                style: TextStyle(
                  fontSize: 12.5,
                  color: ThalabPalette.muted(context),
                ),
              ),
              Expanded(
                child: Center(
                  child: _busy
                      ? const CircularProgressIndicator()
                      : switch (method) {
                          Vault2CredentialMethod.pattern => _PatternPad(
                            hint: l10n.vaultDrawPatternHint,
                            onDone: _submitCredential,
                          ),
                          Vault2CredentialMethod.text => _TextCodeField(
                            hint: l10n.vaultTextCodeHint,
                            confirmLabel: l10n.vaultConfirm,
                            onDone: _submitCredential,
                          ),
                          _ => _pinPad(context, method),
                        },
                ),
              ),
              if (settingUp && _first == null)
                TextButton(
                  onPressed: () => _setState(() {
                    _choosingMethod = true;
                    _entered = '';
                  }),
                  child: Text(l10n.vaultChooseMethodTitle),
                ),
              if (!settingUp && !_verifyingCurrent) ...[
                if (_bioEnabled)
                  TextButton.icon(
                    onPressed: _biometric,
                    icon: const Icon(Icons.fingerprint),
                    label: Text(l10n.vaultUnlockBiometric),
                  ),
                TextButton(
                  onPressed: _forgotPinFlow,
                  child: Text(l10n.vaultForgotPin),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _pinPad(BuildContext context, Vault2CredentialMethod method) {
    final accent = ThalabPalette.accent(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < method.pinLength; i++) ...[
              Container(
                width: 14,
                height: 14,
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
        const SizedBox(height: 28),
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
                  padding: const EdgeInsets.all(6),
                  child: SizedBox(
                    width: 72,
                    height: 56,
                    child: d.isEmpty
                        ? null
                        : OutlinedButton(
                            onPressed: d == '⌫'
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
                            style: OutlinedButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            child: Text(
                              d,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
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
            final size = constraints.maxWidth.clamp(0.0, 300.0);
            return GestureDetector(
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
  });

  final String hint;
  final String confirmLabel;
  final ValueChanged<String> onDone;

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
          textInputAction: TextInputAction.done,
          onSubmitted: (v) => widget.onDone(v.trim()),
          decoration: InputDecoration(
            hintText: widget.hint,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
            suffixIcon: IconButton(
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => widget.onDone(_controller.text.trim()),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            child: Text(widget.confirmLabel),
          ),
        ),
      ],
    );
  }
}
