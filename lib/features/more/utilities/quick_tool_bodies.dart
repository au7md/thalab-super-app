part of 'quick_utilities.dart';

/// تسمية فئة/وحدة محول الوحدات بلغة الواجهة (الرموز ثابتة في
/// quick_tools_math والعرض من ARB).
String _unitCategoryLabel(AppLocalizations l10n, String code) =>
    switch (code) {
      'area' => l10n.unitCategoryArea,
      'length' => l10n.unitCategoryLength,
      'weight' => l10n.unitCategoryWeight,
      'volume' => l10n.unitCategoryVolume,
      'speed' => l10n.unitCategorySpeed,
      'time' => l10n.unitCategoryTime,
      'data' => l10n.unitCategoryData,
      'angles' => l10n.unitCategoryAngles,
      _ => l10n.unitCategoryTemperature,
    };

String _unitNameLabel(AppLocalizations l10n, String code) => switch (code) {
      'sqm' => l10n.unitNameSqm,
      'feddan' => l10n.unitNameFeddan,
      'qirat' => l10n.unitNameQirat,
      'sahm' => l10n.unitNameSahm,
      'sqQasaba' => l10n.unitNameSqQasaba,
      'hectare' => l10n.unitNameHectare,
      'sqKm' => l10n.unitNameSqKm,
      'sqFt' => l10n.unitNameSqFt,
      'sqYd' => l10n.unitNameSqYd,
      'acre' => l10n.unitNameAcre,
      'meter' => l10n.unitNameMeter,
      'km' => l10n.unitNameKm,
      'cm' => l10n.unitNameCm,
      'mm' => l10n.unitNameMm,
      'qasaba' => l10n.unitNameQasaba,
      'mile' => l10n.unitNameMile,
      'nauticalMile' => l10n.unitNameNauticalMile,
      'yard' => l10n.unitNameYard,
      'foot' => l10n.unitNameFoot,
      'inch' => l10n.unitNameInch,
      'kg' => l10n.unitNameKg,
      'gram' => l10n.unitNameGram,
      'tonne' => l10n.unitNameTonne,
      'pound' => l10n.unitNamePound,
      'ounce' => l10n.unitNameOunce,
      'liter' => l10n.unitNameLiter,
      'ml' => l10n.unitNameMl,
      'cubicMeter' => l10n.unitNameCubicMeter,
      'gallonUs' => l10n.unitNameGallonUs,
      'degree' => l10n.unitNameDegree,
      'gon' => l10n.unitNameGon,
      'radian' => l10n.unitNameRadian,
      'arcMinute' => l10n.unitNameArcMinute,
      'arcSecond' => l10n.unitNameArcSecond,
      'kmh' => l10n.unitNameKmh,
      'ms' => l10n.unitNameMs,
      'mph' => l10n.unitNameMph,
      'knot' => l10n.unitNameKnot,
      'second' => l10n.unitNameSecond,
      'minute' => l10n.unitNameMinute,
      'hour' => l10n.unitNameHour,
      'day' => l10n.unitNameDay,
      'week' => l10n.unitNameWeek,
      'byte' => l10n.unitNameByte,
      'kb' => l10n.unitNameKb,
      'mb' => l10n.unitNameMb,
      'gb' => l10n.unitNameGb,
      'tb' => l10n.unitNameTb,
      'kib' => l10n.unitNameKib,
      'mib' => l10n.unitNameMib,
      'gib' => l10n.unitNameGib,
      'celsius' => l10n.unitNameCelsius,
      'fahrenheit' => l10n.unitNameFahrenheit,
      _ => l10n.unitNameKelvin,
    };

class _UnitConverterBody extends StatefulWidget {
  const _UnitConverterBody();

  @override
  State<_UnitConverterBody> createState() => _UnitConverterBodyState();
}

class _UnitConverterBodyState extends State<_UnitConverterBody> {
  final TextEditingController _inputCtrl = TextEditingController(text: '1');
  String _category = 'area';
  String _fromUnit = 'feddan';
  String _toUnit = 'sqm';

  List<String> get _units => _category == 'temperature'
      ? temperatureUnits
      : unitFactors[_category]!.keys.toList();

  double? get _value => parseNum(_inputCtrl.text);

  bool get _impossible =>
      _value != null && isImpossibleUnitValue(_category, _fromUnit, _value!);

  double? get _result {
    final v = _value;
    if (v == null) return null;
    return convertUnit(_category, _fromUnit, _toUnit, v);
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  void _pickCategory(String cat) {
    setState(() {
      _category = cat;
      final u = _units;
      _fromUnit = u.first;
      _toUnit = u.length > 1 ? u[1] : u.first;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final units = _units;
    final res = _result;
    final formatted = res == null ? '—' : fmtNum(res, decimals: 6);

    String? sub;
    if (_impossible) {
      sub = _category == 'temperature'
          ? l10n.unitBelowAbsoluteZero
          : l10n.unitNegativeImpossible;
    } else if (_category == 'area' && _value != null) {
      final m2 = _value! * (unitFactors['area']![_fromUnit] ?? 1.0);
      sub = l10n.unitEgyptianSystem(feddanBreakdown(m2).format(l10n));
    }

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: unitCategories.map((cat) {
              final active = _category == cat;
              return Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(_unitCategoryLabel(l10n, cat)),
                  selected: active,
                  showCheckmark: false,
                  selectedColor: ThalabTheme.foxOrange,
                  labelStyle: TextStyle(
                    color: active
                        ? ThalabTheme.onAccent
                        : Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.bold,
                  ),
                  onSelected: (_) => _pickCategory(cat),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _inputCtrl,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          onChanged: (_) => setState(() {}),
          decoration: toolInput(context, l10n.unitValueLabel),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                // المفتاح يجبر إعادة البناء عند التبديل/تغيير الفئة؛
                // initialValue وحده لا يحدّث العرض بعد أول بناء.
                key: ValueKey('from-$_category-$_fromUnit'),
                isExpanded: true,
                initialValue:
                    units.contains(_fromUnit) ? _fromUnit : units.first,
                decoration: InputDecoration(labelText: l10n.unitFromLabel),
                items: units
                    .map((u) => DropdownMenuItem(value: u, child: Text(_unitNameLabel(l10n, u))))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _fromUnit = v);
                },
              ),
            ),
            IconButton(
              tooltip: l10n.unitSwapTooltip,
              icon: Icon(
                Icons.swap_horiz_rounded,
                color: ThalabTheme.foxOrange,
              ),
              onPressed: () {
                Haptics.selectionClick();
                setState(() {
                  final tmp = _fromUnit;
                  _fromUnit = _toUnit;
                  _toUnit = tmp;
                });
              },
            ),
            Expanded(
              child: DropdownButtonFormField<String>(
                key: ValueKey('to-$_category-$_toUnit'),
                isExpanded: true,
                initialValue: units.contains(_toUnit) ? _toUnit : units.last,
                decoration: InputDecoration(labelText: l10n.unitToLabel),
                items: units
                    .map((u) => DropdownMenuItem(value: u, child: Text(_unitNameLabel(l10n, u))))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _toUnit = v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ToolResultCard(
          title: _unitNameLabel(l10n, _toUnit),
          value: formatted,
          valueSize: 28,
          sub: sub,
          copyText: res == null ? null : '$formatted ${_unitNameLabel(l10n, _toUnit)}',
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------------
// 2. محول الإحداثيات DD ⇄ DMS
// -------------------------------------------------------------------------
class _CoordinateConverterBody extends StatefulWidget {
  const _CoordinateConverterBody();

  @override
  State<_CoordinateConverterBody> createState() =>
      _CoordinateConverterBodyState();
}

class _CoordinateConverterBodyState extends State<_CoordinateConverterBody> {
  AppLocalizations get l10n => AppLocalizations.of(context);
  int _mode = 0; // 0: DD→DMS ، 1: DMS→DD
  int _kind = 0; // 0: عام ، 1: خط عرض ، 2: خط طول
  int _hemi = 0; // في DMS→DD: 0 بدون ، 1 N/E ، 2 S/W
  final _ddCtrl = TextEditingController();
  final _degCtrl = TextEditingController();
  final _minCtrl = TextEditingController();
  final _secCtrl = TextEditingController();

  @override
  void dispose() {
    _ddCtrl.dispose();
    _degCtrl.dispose();
    _minCtrl.dispose();
    _secCtrl.dispose();
    super.dispose();
  }

  String? _warning;
  String? _output;
  String? _extra;

  void _compute() {
    _warning = null;
    _output = null;
    _extra = null;
    if (_mode == 0) {
      final dd = parseNum(_ddCtrl.text);
      if (dd == null) return;
      if (_kind == 1 && dd.abs() > 90) {
        _warning = l10n.coordLatRange;
        return;
      }
      if (_kind == 2 && dd.abs() > 180) {
        _warning = l10n.coordLonRange;
        return;
      }
      _output = _kind == 1
          ? formatLatDms(dd)
          : _kind == 2
              ? formatLonDms(dd)
              : formatDms(dd);
    } else {
      final rawDeg = _degCtrl.text.trim();
      final d = parseNum(rawDeg);
      // نص غير رقمي في الدقائق/الثواني خطأ يُعلن، لا صفر صامت.
      final mText = _minCtrl.text.trim();
      final sText = _secCtrl.text.trim();
      final m = mText.isEmpty ? 0.0 : parseNum(mText);
      final sec = sText.isEmpty ? 0.0 : parseNum(sText);
      if (d == null) return;
      if (m == null || sec == null) {
        _warning = l10n.coordMinSecNumeric;
        return;
      }
      if (m < 0 || m >= 60 || sec < 0 || sec >= 60) {
        _warning = l10n.coordMinSecRange;
        return;
      }
      if (d.abs() > 180) {
        _warning = l10n.coordDegreeRange;
        return;
      }
      if (d != d.truncateToDouble() && (m != 0 || sec != 0)) {
        _warning = l10n.coordFractionalDegree;
        return;
      }
      final negative = rawDeg.startsWith('-') || rawDeg.startsWith('−');
      if (negative && _hemi == 1) {
        _warning = l10n.coordSignConflict;
        return;
      }
      var dd = dmsToDd(d.abs(), m, sec);
      if (negative || _hemi == 2) dd = -dd;
      _output = '${dd.toStringAsFixed(6)}°';
      _extra = l10n.coordHigherPrecision(fmtNum(dd, decimals: 8));
    }
  }

  @override
  Widget build(BuildContext context) {
    _compute();
    return Column(
      children: [
        ToolModeSwitch(
          labels: const ['DD → DMS', 'DMS → DD'],
          selected: _mode,
          onChanged: (i) => setState(() => _mode = i),
        ),
        const SizedBox(height: 14),
        if (_mode == 0) ...[
          TextField(
            controller: _ddCtrl,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            onChanged: (_) => setState(() {}),
            decoration: toolInput(
              context,
              l10n.coordDecimalDegrees,
              hint: '29.0661',
            ),
          ),
          const SizedBox(height: 10),
          ToolModeSwitch(
            labels: [l10n.coordKindGeneral, l10n.coordKindLat, l10n.coordKindLon],
            selected: _kind,
            onChanged: (i) => setState(() => _kind = i),
          ),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _degCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: toolInput(context, l10n.coordDegreeField),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _minCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: toolInput(context, l10n.coordMinuteField),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _secCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: toolInput(context, l10n.coordSecondField),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ToolModeSwitch(
            labels: [l10n.coordNoDirection, l10n.coordNorthEast, l10n.coordSouthWest],
            selected: _hemi,
            onChanged: (i) => setState(() => _hemi = i),
          ),
        ],
        const SizedBox(height: 16),
        if (_warning != null)
          Text(
            _warning!,
            style: const TextStyle(
              color: Colors.redAccent,
              fontWeight: FontWeight.bold,
            ),
          )
        else
          ToolResultCard(
            title: l10n.coordConvertedTitle,
            value: _output ?? '—',
            sub: _extra,
            copyText: _output,
          ),
        ToolHint(l10n.coordHint),
      ],
    );
  }
}

// -------------------------------------------------------------------------
// 3. حاسبة العمر الدقيق (يحفظ تاريخ الميلاد)
// -------------------------------------------------------------------------
class _AgeCalculatorBody extends StatefulWidget {
  const _AgeCalculatorBody();

  @override
  State<_AgeCalculatorBody> createState() => _AgeCalculatorBodyState();
}

class _AgeCalculatorBodyState extends State<_AgeCalculatorBody> {
  AppLocalizations get l10n => AppLocalizations.of(context);
  DateTime? _birth;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt('age_birth_date_ms');
    if (ms != null && mounted) {
      setState(() => _birth = DateTime.fromMillisecondsSinceEpoch(ms));
    }
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birth ?? DateTime(now.year - 20, 1, 1),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('age_birth_date_ms', picked.millisecondsSinceEpoch);
    if (mounted) setState(() => _birth = picked);
  }

  @override
  Widget build(BuildContext context) {
    final b = _birth;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    Widget card;
    if (b == null) {
      card = ToolHint(l10n.agePickHint);
    } else {
      final age = ageParts(b, today);
      final birthDay = DateTime(b.year, b.month, b.day);
      final totalDays = calendarDaysBetween(birthDay, today);
      final left = calendarDaysBetween(today, nextBirthday(b, today));
      final summary = l10n.ageSummary(
          age.years, age.months, age.days, totalDays);

      card = Column(
        children: [
          ToolGradientCard(
            title: l10n.ageNowTitle,
            value: l10n.ageValue(age.years, age.months, age.days),
            sub: l10n.ageSub(totalDays, totalDays ~/ 7, totalDays * 24),
            copyText: summary,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _miniInfo(
                  context,
                  l10n.ageNextBirthday,
                  left == 0 ? l10n.ageBirthdayToday : l10n.ageBirthdayInDays(left),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _miniInfo(
                  context,
                  l10n.ageBornOn,
                  LocaleFormat.weekdayName(l10n, birthDay.weekday),
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Column(
      children: [
        ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: ThalabTheme.foxOrange),
          ),
          title: Text(l10n.ageBirthDate, style: const TextStyle(fontSize: 12)),
          subtitle: Text(
            b == null ? l10n.ageTapToPick : '${b.year}/${b.month}/${b.day}',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          trailing: Icon(
            Icons.calendar_month_rounded,
            color: ThalabTheme.foxOrange,
          ),
          onTap: _pick,
        ),
        const SizedBox(height: 14),
        card,
      ],
    );
  }

  Widget _miniInfo(BuildContext context, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 14,
              color: ThalabTheme.foxOrange,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: thalabMuted(context)),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------------
// 4. مولد كلمات المرور
// -------------------------------------------------------------------------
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

  @override
  void initState() {
    super.initState();
    _generate();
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
    if (_bits < 40) return Colors.redAccent;
    if (_bits < 60) return Colors.orange;
    if (_bits < 80) return Colors.green;
    return const Color(0xFF059669);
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
                onPressed: () => copyWithToast(context, _password),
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
          semanticFormatterCallback: (v) => l10n.passwordLengthSemantics(v.toInt()),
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

// -------------------------------------------------------------------------
// 5. محلل النصوص
// -------------------------------------------------------------------------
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
    return s == 0 ? l10n.textMinutesShort(m) : l10n.textMinutesSecondsShort(m, s);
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

// -------------------------------------------------------------------------
// 6. حاسبة الزكاة (نقد + ذهب + فضة + عروض تجارة + أموال أخرى، وديون
//    اختيارية الخصم) — الأسعار تُحفظ، والسجل محلي لا يدخل النسخة
//    الاحتياطية. المنطق والمصادر في zakat_math.dart؛ المسائل المختلف
//    فيها (الحلي/الرواتب/الأسهم/الديون/أساس النصاب) لا تُحسم هنا:
//    خيارات موسومة بيد المستخدم + تنبيه «ليست فتوى».
// -------------------------------------------------------------------------
class _ZakatCalculatorBody extends StatefulWidget {
  /// رصيد مقترح من «مصروفاتي» بتأكيد صريح؛ قابل للتعديل كأي إدخال.
  final String? initialCashText;
  const _ZakatCalculatorBody({this.initialCashText});

  @override
  State<_ZakatCalculatorBody> createState() => _ZakatCalculatorBodyState();
}

class _ZakatCalculatorBodyState extends State<_ZakatCalculatorBody> {
  final _cashCtrl = TextEditingController();
  final _goldGramsCtrl = TextEditingController();
  final _silverGramsCtrl = TextEditingController();
  final _tradeCtrl = TextEditingController();
  final _otherCtrl = TextEditingController();
  final _debtCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _silverPriceCtrl = TextEditingController();
  int _karat = 21;
  bool _deductDebts = true; // كما كان قبل إضافة الخيار.
  NisabBasis _basis = NisabBasis.gold; // كما كان قبل إضافة الخيار.
  List<ZakatHistoryEntry> _history = const [];

  @override
  void initState() {
    super.initState();
    if (widget.initialCashText != null) {
      _cashCtrl.text = widget.initialCashText!;
    }
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _priceCtrl.text = prefs.getString('zakat_gold_price_24') ?? '';
      _silverPriceCtrl.text = prefs.getString('zakat_silver_price') ?? '';
      _history = decodeZakatHistory(prefs.getString(ZakatMath.historyKey));
    });
  }

  Future<void> _savePrice(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value.trim());
  }

  Future<void> _saveToHistory(ZakatResult result) async {
    final nisab = result.nisab;
    final zakat = result.zakat;
    if (nisab == null || zakat == null) return;
    final entry = ZakatHistoryEntry(
      atMs: DateTime.now().millisecondsSinceEpoch,
      net: result.net,
      nisab: nisab,
      zakat: zakat,
      basis: _basis,
      deductDebts: _deductDebts,
    );
    final next = prependZakatHistory(_history, entry);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(ZakatMath.historyKey, encodeZakatHistory(next));
    if (!mounted) return;
    setState(() => _history = next);
    Haptics.lightImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).zakatSaved),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(ZakatMath.historyKey);
    if (!mounted) return;
    setState(() => _history = const []);
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    _goldGramsCtrl.dispose();
    _silverGramsCtrl.dispose();
    _tradeCtrl.dispose();
    _otherCtrl.dispose();
    _debtCtrl.dispose();
    _priceCtrl.dispose();
    _silverPriceCtrl.dispose();
    super.dispose();
  }

  Widget _field(
    TextEditingController c,
    String label, {
    String? suffix,
    String? saveKey,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) {
          setState(() {});
          if (saveKey != null) _savePrice(saveKey, c.text);
        },
        decoration: toolInput(context, label, suffix: suffix),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    double v(TextEditingController c) => parseNum(c.text) ?? 0;
    final cash = v(_cashCtrl);
    final trade = v(_tradeCtrl);
    final other = v(_otherCtrl);
    final result = computeZakat(
      ZakatInputs(
        cash: cash,
        goldGrams: v(_goldGramsCtrl),
        goldKarat: _karat,
        goldPricePerGram24: v(_priceCtrl),
        silverGrams: v(_silverGramsCtrl),
        silverPricePerGram: v(_silverPriceCtrl),
        tradeGoods: trade,
        otherAssets: other,
        debts: v(_debtCtrl),
        deductDebts: _deductDebts,
        basis: _basis,
      ),
    );
    final zakat = result.zakat;
    final String status;
    if (zakat == null) {
      status = _basis == NisabBasis.gold
          ? l10n.zakatNeedGoldPrice
          : l10n.zakatNeedSilverPrice;
    } else if (result.reachesNisab!) {
      status = l10n.zakatReached;
    } else {
      status = l10n.zakatBelow(fmtNum(result.shortfall!, decimals: 2));
    }
    final zakatText = zakat == null ? '—' : fmtNum(zakat, decimals: 2);

    String money(double x) => fmtNum(x, decimals: 2);
    final breakdown = <(String, double)>[
      (l10n.zakatRowCash, cash),
      (l10n.zakatRowGold, result.goldValue),
      (l10n.zakatRowSilver, result.silverValue),
      (l10n.zakatRowTrade, trade),
      (l10n.zakatRowOther, other),
      (l10n.zakatRowGross, result.gross),
      if (result.debtDeducted > 0) (l10n.zakatRowDebt, -result.debtDeducted),
      (l10n.zakatRowNet, result.net),
      if (result.nisab != null) (l10n.zakatRowNisab, result.nisab!),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field(
          _priceCtrl,
          l10n.zakatGoldPrice,
          suffix: l10n.zakatCurrency,
          saveKey: 'zakat_gold_price_24',
        ),
        _field(
          _silverPriceCtrl,
          l10n.zakatSilverPrice,
          suffix: l10n.zakatCurrency,
          saveKey: 'zakat_silver_price',
        ),
        _field(_cashCtrl, l10n.zakatCash),
        Row(
          children: [
            Expanded(child: _field(_goldGramsCtrl, l10n.zakatGoldGrams)),
            const SizedBox(width: 8),
            SizedBox(
              width: 130,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: _karat,
                  decoration: InputDecoration(labelText: l10n.zakatKarat),
                  items: const [24, 21, 18]
                      .map(
                        (k) => DropdownMenuItem(
                          value: k,
                          child: Text(l10n.zakatKaratValue('$k')),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _karat = value ?? 21),
                ),
              ),
            ),
          ],
        ),
        _field(_silverGramsCtrl, l10n.zakatSilverGrams),
        _field(_tradeCtrl, l10n.zakatTradeGoods),
        _field(_otherCtrl, l10n.zakatOtherAssets),
        _field(_debtCtrl, l10n.zakatDebts),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.zakatDeductDebts),
          subtitle: Text(l10n.zakatDeductDebtsSub),
          value: _deductDebts,
          onChanged: (value) => setState(() => _deductDebts = value),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.zakatNisabBasis,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
        const SizedBox(height: 6),
        ToolModeSwitch(
          labels: [l10n.zakatBasisGold, l10n.zakatBasisSilver],
          selected: _basis == NisabBasis.gold ? 0 : 1,
          onChanged: (i) => setState(
            () => _basis = i == 0 ? NisabBasis.gold : NisabBasis.silver,
          ),
        ),
        ToolHint(l10n.zakatBasisNote),
        const SizedBox(height: 10),
        // النتيجة تُعلن لقارئ الشاشة عند تغيّرها، وحركتها تحترم
        // تقليل الحركة عبر ThalabMotion.
        Semantics(
          liveRegion: true,
          label: '${l10n.zakatDueTitle}: $zakatText. $status',
          child: AnimatedSwitcher(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            child: ToolGradientCard(
              key: ValueKey(zakatText),
              title: l10n.zakatDueTitle,
              value: zakatText,
              sub: status,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.zakatBreakdown,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
        const SizedBox(height: 4),
        for (final (label, amount) in breakdown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text(label)),
                Text(
                  money(amount),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: zakat == null ? null : () => _saveToHistory(result),
                icon: const Icon(Icons.bookmark_add_rounded, size: 18),
                label: Text(l10n.zakatSaveHistory),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: zakat == null
                    ? null
                    : () => copyWithToast(
                          context,
                          '${l10n.zakatDueTitle}: $zakatText\n'
                          '${l10n.zakatRowNet}: ${money(result.net)}\n'
                          '${l10n.zakatRowNisab}: ${money(result.nisab!)}',
                          message: l10n.zakatCopied,
                        ),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: Text(l10n.zakatCopyResult),
              ),
            ),
          ],
        ),
        ToolHint(l10n.zakatHawlNote),
        ToolHint(l10n.zakatSources),
        ToolHint(l10n.zakatDisclaimer),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.zakatHistory,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    l10n.zakatHistoryNote,
                    style: TextStyle(
                      fontSize: 11,
                      color: thalabMuted(context),
                    ),
                  ),
                ],
              ),
            ),
            if (_history.isNotEmpty)
              IconButton(
                tooltip: l10n.zakatClearHistory,
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: _clearHistory,
              ),
          ],
        ),
        if (_history.isEmpty)
          ToolHint(l10n.zakatHistoryEmpty)
        else
          for (final entry in _history)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: Text(_historyDate(entry.atMs))),
                  Expanded(
                    child: Text(
                      '${l10n.zakatRowNet}: ${money(entry.net)}',
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: thalabMuted(context)),
                    ),
                  ),
                  Text(
                    money(entry.zakat),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  String _historyDate(int atMs) {
    final d = DateTime.fromMillisecondsSinceEpoch(atMs);
    String two(int x) => x.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }
}

// -------------------------------------------------------------------------
// 7. حاسبة النسبة المئوية (جديدة): ٪ من قيمة / جزء من كل / نسبة تغيّر
// -------------------------------------------------------------------------
class _PercentCalculatorBody extends StatefulWidget {
  const _PercentCalculatorBody();

  @override
  State<_PercentCalculatorBody> createState() => _PercentCalculatorBodyState();
}

class _PercentCalculatorBodyState extends State<_PercentCalculatorBody> {
  int _mode = 0;
  final _aCtrl = TextEditingController();
  final _bCtrl = TextEditingController();

  @override
  void dispose() {
    _aCtrl.dispose();
    _bCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final a = parseNum(_aCtrl.text);
    final b = parseNum(_bCtrl.text);
    double? result;
    var divZero = false;
    if (a != null && b != null) {
      result = switch (_mode) {
        0 => percentOf(a, b),
        1 => percentRatio(a, b),
        _ => percentChange(a, b),
      };
      divZero = result == null;
    }
    final formatted = result == null
        ? '—'
        : _mode == 0
            ? fmtNum(result, decimals: 4)
            : l10n.percentValue(fmtNum(result, decimals: 4));
    final labels = switch (_mode) {
      0 => (l10n.percentLabel, l10n.percentValueLabel),
      1 => (l10n.percentPartLabel, l10n.percentWholeLabel),
      _ => (l10n.percentFromLabel, l10n.percentToLabel),
    };

    Widget field(TextEditingController c, String label) => TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          onChanged: (_) => setState(() {}),
          decoration: toolInput(context, label),
        );

    return Column(
      children: [
        ToolModeSwitch(
          labels: [
            l10n.percentModeOf,
            l10n.percentModeRatio,
            l10n.percentModeChange,
          ],
          selected: _mode,
          onChanged: (i) => setState(() => _mode = i),
        ),
        const SizedBox(height: 14),
        field(_aCtrl, labels.$1),
        const SizedBox(height: 10),
        field(_bCtrl, labels.$2),
        const SizedBox(height: 16),
        ToolResultCard(
          title: l10n.percentResult,
          value: formatted,
          valueSize: 28,
          sub: divZero ? l10n.percentDivZero : null,
          copyText: result == null ? null : formatted,
        ),
        ToolHint(l10n.percentHint),
      ],
    );
  }
}

// -------------------------------------------------------------------------
// 8. فرق التواريخ وإضافة أيام (جديدة)
// -------------------------------------------------------------------------
class _DateDiffBody extends StatefulWidget {
  const _DateDiffBody();

  @override
  State<_DateDiffBody> createState() => _DateDiffBodyState();
}

class _DateDiffBodyState extends State<_DateDiffBody> {
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now();
  final _addCtrl = TextEditingController();

  @override
  void dispose() {
    _addCtrl.dispose();
    super.dispose();
  }

  String _fmt(DateTime d) => '${d.year}/${d.month}/${d.day}';

  Future<void> _pick(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _start = picked;
      } else {
        _end = picked;
      }
    });
  }

  Widget _dateTile(String label, DateTime value, bool isStart) {
    return ListTile(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: ThalabTheme.foxOrange),
      ),
      title: Text(label, style: const TextStyle(fontSize: 12)),
      subtitle: Text(
        _fmt(value),
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
      ),
      trailing: Icon(
        Icons.calendar_month_rounded,
        color: ThalabTheme.foxOrange,
      ),
      onTap: () => _pick(isStart),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final diff = calendarDaysBetween(_start, _end);
    final weeks = diff.abs() ~/ 7;
    final restDays = diff.abs() % 7;
    final add = parseNum(_addCtrl.text);
    final added = (add == null || add != add.truncateToDouble())
        ? null
        : addCalendarDays(_start, add.toInt());

    return Column(
      children: [
        _dateTile(l10n.dateStartLabel, _start, true),
        const SizedBox(height: 10),
        _dateTile(l10n.dateEndLabel, _end, false),
        const SizedBox(height: 16),
        ToolResultCard(
          title: l10n.dateDiffResult,
          value: '$diff ${l10n.dateDays}',
          valueSize: 28,
          sub: '$weeks ${l10n.dateWeeks} + $restDays ${l10n.dateDays}',
          copyText: '${_fmt(_start)} ← ${_fmt(_end)}: $diff ${l10n.dateDays}',
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _addCtrl,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          onChanged: (_) => setState(() {}),
          decoration: toolInput(context, l10n.dateAddLabel),
        ),
        if (added != null) ...[
          const SizedBox(height: 12),
          ToolGradientCard(
            title: l10n.dateAddResult,
            value: _fmt(added),
            copyText: _fmt(added),
          ),
        ],
        ToolHint(l10n.dateDiffHint),
      ],
    );
  }
}
