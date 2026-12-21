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
    // مؤقّت مسح الحافظة لا يُلغى هنا قصدًا (كنمط النسخ
    // الاحتياطي): كلمة المرور المنسوخة لازم تتمسح بعد دقيقة
    // حتى لو المستخدم ساب الشاشة قبلها.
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
          SnackBar(
            content: Text(
              "${l10n.commonCopied} — ${l10n.passwordClipboardClears}",
            ),
          ),
        );
    }
    _clipboardClearTimer?.cancel();
    _clipboardClearTimer = Timer(const Duration(seconds: 60), () async {
      try {
        final current = await Clipboard.getData(Clipboard.kTextPlain);
        if (current?.text == copied) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      } catch (e) {
        ErrorLog.instance.record(
          'tools: clipboard read failed',
          StackTrace.current,
          kind: 'tools',
          where: 'tools:clipboard-read',
          errorType: '${e.runtimeType}',
        );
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
    if (_bits < 40) return ThalabPalette.ember;
    if (_bits < 60) return ThalabPalette.goldDeep;
    return ThalabPalette.sageDeep;
  }

  int get _activeSets =>
      [_upper, _lower, _numbers, _symbols].where((b) => b).length;

  /// كل خيار في كارت ركن مستقل بأيقونته ومفتاحه، بلا التصاق.
  Widget _switch(
    IconData icon,
    String title,
    bool value,
    ValueChanged<bool> onChanged, {
    bool isSetSwitch = false,
  }) {
    // آخر مجموعة مفعّلة لا تُطفأ، وإلا ادّعت الواجهة شيئًا وولّدت غيره.
    final locked = isSetSwitch && value && _activeSets == 1;
    return MoreCornerSettingRow(
      icon: icon,
      accent: MoreCornerColors.password,
      title: title,
      trailing: Switch(
        value: value,
        onChanged: locked
            ? null
            : (v) {
                onChanged(v);
                _generate();
              },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ToolResultCard(
          title: l10n.passwordStrengthTitle(_strength, _bits.round()),
          value: _password,
          valueSize: 20,
          sub: null,
          accent: MoreCornerColors.password,
        ),
        const SizedBox(height: 10),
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
                backgroundColor: ThalabPalette.border(context),
                valueColor: AlwaysStoppedAnimation<Color>(
                  ThalabPalette.readable(context, _strengthColor),
                ),
              ),
            ),
          ),
        ),
        moreCornerGap,
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: MoreCornerColors.password,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ThalabRadius.lg),
                  ),
                ),
                onPressed: _copyPassword,
                icon: const Icon(Icons.copy_rounded, size: 17),
                label: Text(l10n.commonCopy),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ThalabPalette.readable(
                    context,
                    MoreCornerColors.password,
                  ),
                  side: BorderSide(color: ThalabPalette.border(context)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ThalabRadius.lg),
                  ),
                ),
                onPressed: () {
                  Haptics.selectionClick();
                  _generate();
                },
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: Text(l10n.passwordGenerateNew),
              ),
            ),
          ],
        ),
        moreCornerGap,
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          decoration: moreCornerCardDecoration(
            context,
            accent: MoreCornerColors.password,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const MoreCornerIcon(
                    icon: Icons.straighten_rounded,
                    accent: MoreCornerColors.password,
                    size: 38,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    l10n.passwordLengthLabel(_length.toInt()),
                    style: TextStyle(
                      fontSize: ThalabType.bodyLg,
                      fontWeight: ThalabType.heavy,
                      color: ThalabPalette.text(context),
                    ),
                  ),
                ],
              ),
              Slider(
                value: _length,
                min: 8,
                max: 40,
                divisions: 32,
                activeColor: MoreCornerColors.password,
                label: l10n.passwordLengthChars(_length.toInt()),
                semanticFormatterCallback: (v) =>
                    l10n.passwordLengthSemantics(v.toInt()),
                onChanged: (v) {
                  setState(() => _length = v);
                  _generate();
                },
              ),
            ],
          ),
        ),
        moreCornerGap,
        _switch(
          Icons.format_size_rounded,
          l10n.passwordUpper,
          _upper,
          (v) => _upper = v,
          isSetSwitch: true,
        ),
        moreCornerGap,
        _switch(
          Icons.text_fields_rounded,
          l10n.passwordLower,
          _lower,
          (v) => _lower = v,
          isSetSwitch: true,
        ),
        moreCornerGap,
        _switch(
          Icons.pin_rounded,
          l10n.passwordNumbers,
          _numbers,
          (v) => _numbers = v,
          isSetSwitch: true,
        ),
        moreCornerGap,
        _switch(
          Icons.tag_rounded,
          l10n.passwordSymbols,
          _symbols,
          (v) => _symbols = v,
          isSetSwitch: true,
        ),
        moreCornerGap,
        _switch(
          Icons.visibility_off_rounded,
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
        : l10n.textSummary(
            words,
            st.chars,
            st.charsNoSpace,
            st.sentences,
            st.paragraphs,
            _fmtTime(readSec),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: moreCornerCardDecoration(
            context,
            accent: MoreCornerColors.text,
          ),
          child: TextField(
            controller: _ctrl,
            maxLines: 5,
            onChanged: (_) => setState(() {}),
            decoration: toolInput(
              context,
              l10n.textInputLabel,
              hint: l10n.textInputHint,
              accent: MoreCornerColors.text,
            ),
          ),
        ),
        moreCornerGap,
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: _outlineStyle(context),
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  if (!mounted) return;
                  if (data?.text != null) {
                    _ctrl.text = data!.text!;
                    setState(() {});
                  }
                },
                icon: const Icon(Icons.paste_rounded, size: 17),
                label: Text(l10n.textPaste),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                style: _outlineStyle(context),
                onPressed: raw.isEmpty
                    ? null
                    : () {
                        _ctrl.clear();
                        setState(() {});
                      },
                icon: const Icon(Icons.delete_outline_rounded, size: 17),
                label: Text(l10n.textClear),
              ),
            ),
          ],
        ),
        moreCornerGap,
        // عرض البطاقة من عرض المحتوى الفعلي لا من الشاشة، حتى
        // لا تفيض على مقاس ضيق أو تتسع بلا داعٍ على واسع.
        LayoutBuilder(
          builder: (context, constraints) {
            final w = (constraints.maxWidth - 24) / 3;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _stat(
                  w,
                  Icons.text_fields_rounded,
                  l10n.textStatWords,
                  '$words',
                ),
                _stat(w, Icons.abc_rounded, l10n.textStatChars, '${st.chars}'),
                _stat(
                  w,
                  Icons.space_bar_rounded,
                  l10n.textStatNoSpaces,
                  '${st.charsNoSpace}',
                ),
                _stat(
                  w,
                  Icons.short_text_rounded,
                  l10n.textStatSentences,
                  '${st.sentences}',
                ),
                _stat(
                  w,
                  Icons.view_agenda_rounded,
                  l10n.textStatParagraphs,
                  '${st.paragraphs}',
                ),
                _stat(
                  w,
                  Icons.format_list_bulleted_rounded,
                  l10n.textStatLines,
                  '${st.lines}',
                ),
                _stat(
                  w,
                  Icons.menu_book_rounded,
                  l10n.textStatReadingTime,
                  _fmtTime(readSec),
                ),
                _stat(
                  w,
                  Icons.record_voice_over_rounded,
                  l10n.textStatSpeakingTime,
                  _fmtTime(speakSec),
                ),
              ],
            );
          },
        ),
        if (summary != null) ...[
          moreCornerGap,
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: _outlineStyle(context),
                  onPressed: () => copyWithToast(context, summary),
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: Text(AppLocalizations.of(context).commonCopy),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  style: _outlineStyle(context),
                  onPressed: () => shareToolText(summary),
                  icon: const Icon(Icons.share_rounded, size: 17),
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

  ButtonStyle _outlineStyle(BuildContext context) {
    return OutlinedButton.styleFrom(
      foregroundColor: ThalabPalette.readable(context, MoreCornerColors.text),
      side: BorderSide(color: ThalabPalette.border(context)),
      padding: const EdgeInsets.symmetric(vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ThalabRadius.lg),
      ),
    );
  }

  Widget _stat(double width, IconData icon, String label, String val) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        decoration: moreCornerCardDecoration(
          context,
          accent: MoreCornerColors.text,
        ),
        child: Column(
          children: [
            MoreCornerIcon(icon: icon, accent: MoreCornerColors.text, size: 36),
            const SizedBox(height: 8),
            Text(
              val,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: ThalabType.heavy,
                fontSize: 16,
                color: ThalabPalette.readable(context, MoreCornerColors.text),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: ThalabType.captionLg,
                color: ThalabPalette.muted(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
