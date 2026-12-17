part of 'quick_utilities.dart';

/// أدوات النصوص: مولّد كلمات المرور ومحلّل النص — اتقصّت من quick_tool_bodies.dart زي ما هي.

class _PasswordGeneratorBody extends StatefulWidget {
  const _PasswordGeneratorBody();

  @override
  State<_PasswordGeneratorBody> createState() => _PasswordGeneratorBodyState();
}

class _PasswordGeneratorBodyState extends State<_PasswordGeneratorBody> {
  AppLocalizations get l10n => AppLocalizations.of(context);
  double _length = 16;
  bool _upper = true;
  bool _lower = true;
  bool _numbers = true;
  bool _symbols = true;
  bool _noAmbiguous = false;
  String _password = '';
  double _bits = 0;

  Timer? _clipboardClearTimer;

  @override
  void initState() {
    super.initState();
    _generate();
  }

  @override
  void dispose() {
    _clipboardClearTimer?.cancel();
    super.dispose();
  }

  /// نسخ مع مسح تلقائي من الحافظة بعد دقيقة إن بقيت كلمة
  /// المرور نفسها فيها (لا نمسح ما نسخه المستخدم بعدها).
  Future<void> _copyPassword() async {
    final copied = _password;
    await Clipboard.setData(ClipboardData(text: copied));
    Haptics.lightImpact();
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text("${l10n.commonCopied} — ${l10n.passwordClipboardClears}")),
        );
    }
    _clipboardClearTimer?.cancel();
    _clipboardClearTimer = Timer(const Duration(seconds: 60), () async {
      try {
        final current = await Clipboard.getData(Clipboard.kTextPlain);
        if (current?.text == copied) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      } catch (_) {
        // حافظة لا تُقرأ: لا نمسح أعمى ما قد يكون نسخًا أحدث.
      }
    });
  }

  void _generate() {
    final sets = passwordSets(
      upper: _upper,
      lower: _lower,
      numbers: _numbers,
      symbols: _symbols,
      noAmbiguous: _noAmbiguous,
    );
    // لا يمكن إطفاء كل المجموعات (انظر _switch) فالقائمة غير فارغة دائمًا،
    // والتوليد بـ Random.secure داخل generatePassword ولا يُحفظ في أي مكان.
    final len = _length.toInt();
    setState(() {
      _password = generatePassword(length: len, sets: sets);
      _bits = passwordEntropyBits(len, [for (final s in sets) s.length]);
    });
  }

  String get _strength {
    if (_bits < 40) return l10n.passwordStrengthWeak;
    if (_bits < 60) return l10n.passwordStrengthMedium;
    if (_bits < 80) return l10n.passwordStrengthStrong;
    return l10n.passwordStrengthVeryStrong;
  }

  Color get _strengthColor {
    if (_bits < 40) return MoreSunny.ember;
    if (_bits < 60) return MoreSunny.goldDeep;
    if (_bits < 80) return MoreSunny.sageDeep;
    return MoreSunny.sageDeep;
  }

  int get _activeSets =>
      [_upper, _lower, _numbers, _symbols].where((b) => b).length;

  Widget _switch(
    String title,
    bool value,
    ValueChanged<bool> onChanged, {
    bool isSetSwitch = false,
  }) {
    // آخر مجموعة مفعّلة لا تُطفأ، وإلا ادّعت الواجهة شيئًا وولّدت غيره.
    final locked = isSetSwitch && value && _activeSets == 1;
    return SwitchListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      activeThumbColor: ThalabTheme.foxOrange,
      title: Text(title, style: const TextStyle(fontSize: 13.5)),
      value: value,
      onChanged: locked
          ? null
          : (v) {
              onChanged(v);
              _generate();
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ToolResultCard(
          title: l10n.passwordStrengthTitle(_strength, _bits.round()),
          value: _password,
          valueSize: 20,
          sub: null,
        ),
        const SizedBox(height: 8),
        Semantics(
          label: l10n.passwordStrengthSemantics(_strength, _bits.round()),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: (_bits / 100).clamp(0.0, 1.0)),
              duration: ThalabMotion.effective(context, ThalabMotion.navItem),
              curve: ThalabMotion.enter,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                backgroundColor: Theme.of(context).dividerColor,
                valueColor: AlwaysStoppedAnimation<Color>(_strengthColor),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ThalabTheme.foxOrange,
                  foregroundColor: ThalabTheme.onAccent,
                ),
                onPressed: _copyPassword,
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: Text(l10n.commonCopy),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  Haptics.selectionClick();
                  _generate();
                },
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(l10n.passwordGenerateNew),
              ),
            ),
          ],
        ),
        Slider(
          value: _length,
          min: 8,
          max: 40,
          divisions: 32,
          activeColor: ThalabTheme.foxOrange,
          label: l10n.passwordLengthChars(_length.toInt()),
          semanticFormatterCallback: (v) =>
              l10n.passwordLengthSemantics(v.toInt()),
          onChanged: (v) {
            setState(() => _length = v);
            _generate();
          },
        ),
        Text(
          l10n.passwordLengthLabel(_length.toInt()),
          style: TextStyle(color: thalabMuted(context), fontSize: 12),
        ),
        _switch(l10n.passwordUpper, _upper, (v) => _upper = v,
            isSetSwitch: true),
        _switch(l10n.passwordLower, _lower, (v) => _lower = v,
            isSetSwitch: true),
        _switch(l10n.passwordNumbers, _numbers, (v) => _numbers = v,
            isSetSwitch: true),
        _switch(l10n.passwordSymbols, _symbols, (v) => _symbols = v,
            isSetSwitch: true),
        _switch(
          l10n.passwordExcludeAmbiguous,
          _noAmbiguous,
          (v) => _noAmbiguous = v,
        ),
        ToolHint(AppLocalizations.of(context).passwordNotStored),
      ],
    );
  }
}

class _TextAnalyzerBody extends StatefulWidget {
  const _TextAnalyzerBody();

  @override
  State<_TextAnalyzerBody> createState() => _TextAnalyzerBodyState();
}

class _TextAnalyzerBodyState extends State<_TextAnalyzerBody> {
  AppLocalizations get l10n => AppLocalizations.of(context);
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String _fmtTime(int seconds) {
    if (seconds < 60) return l10n.textSecondsShort(seconds);
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return s == 0
        ? l10n.textMinutesShort(m)
        : l10n.textMinutesSecondsShort(m, s);
  }

  @override
  Widget build(BuildContext context) {
    final raw = _ctrl.text;
    final st = analyzeText(raw);
    final words = st.words;
    final readSec = (words / 180.0 * 60).ceil();
    final speakSec = (words / 130.0 * 60).ceil();
    final summary = words == 0
        ? null
        : l10n.textSummary(words, st.chars, st.charsNoSpace, st.sentences,
            st.paragraphs, _fmtTime(readSec));

    return Column(
      children: [
        TextField(
          controller: _ctrl,
          maxLines: 5,
          onChanged: (_) => setState(() {}),
          decoration: toolInput(
            context,
            l10n.textInputLabel,
            hint: l10n.textInputHint,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  if (!mounted) return;
                  if (data?.text != null) {
                    _ctrl.text = data!.text!;
                    setState(() {});
                  }
                },
                icon: const Icon(Icons.paste_rounded, size: 16),
                label: Text(l10n.textPaste),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: raw.isEmpty
                    ? null
                    : () {
                        _ctrl.clear();
                        setState(() {});
                      },
                icon: const Icon(Icons.delete_outline_rounded, size: 16),
                label: Text(l10n.textClear),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _stat(l10n.textStatWords, '$words'),
            _stat(l10n.textStatChars, '${st.chars}'),
            _stat(l10n.textStatNoSpaces, '${st.charsNoSpace}'),
            _stat(l10n.textStatSentences, '${st.sentences}'),
            _stat(l10n.textStatParagraphs, '${st.paragraphs}'),
            _stat(l10n.textStatLines, '${st.lines}'),
            _stat(l10n.textStatReadingTime, _fmtTime(readSec)),
            _stat(l10n.textStatSpeakingTime, _fmtTime(speakSec)),
          ],
        ),
        if (summary != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => copyWithToast(context, summary),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: Text(AppLocalizations.of(context).commonCopy),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => shareToolText(summary),
                  icon: const Icon(Icons.share_rounded, size: 16),
                  label: Text(AppLocalizations.of(context).commonShare),
                ),
              ),
            ],
          ),
        ],
        ToolHint(l10n.textTimesHint),
      ],
    );
  }

  Widget _stat(String label, String val) {
    final w = (MediaQuery.of(context).size.width - 40 - 16) / 3;
    return SizedBox(
      width: w,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(
          children: [
            Text(
              val,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 16,
                color: ThalabTheme.foxOrange,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, color: thalabMuted(context)),
            ),
          ],
        ),
      ),
    );
  }
}
