part of 'quick_utilities.dart';

/// تسمية فئة/وحدة محول الوحدات بلغة الواجهة (الرموز ثابتة في
/// quick_tools_math والعرض من ARB).
String _unitCategoryLabel(AppLocalizations l10n, String code) => switch (code) {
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
                    .map((u) => DropdownMenuItem(
                        value: u, child: Text(_unitNameLabel(l10n, u))))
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
                    .map((u) => DropdownMenuItem(
                        value: u, child: Text(_unitNameLabel(l10n, u))))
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
          copyText: res == null
              ? null
              : '$formatted ${_unitNameLabel(l10n, _toUnit)}',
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
            labels: [
              l10n.coordKindGeneral,
              l10n.coordKindLat,
              l10n.coordKindLon
            ],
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
            labels: [
              l10n.coordNoDirection,
              l10n.coordNorthEast,
              l10n.coordSouthWest
            ],
            selected: _hemi,
            onChanged: (i) => setState(() => _hemi = i),
          ),
        ],
        const SizedBox(height: 16),
        if (_warning != null)
          Text(
            _warning!,
            style: const TextStyle(
              color: MoreSunny.ember,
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
      final summary =
          l10n.ageSummary(age.years, age.months, age.days, totalDays);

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
                  left == 0
                      ? l10n.ageBirthdayToday
                      : l10n.ageBirthdayInDays(left),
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

// -------------------------------------------------------------------------
// 5. محلل النصوص
// -------------------------------------------------------------------------

// -------------------------------------------------------------------------
// 6. حاسبة الزكاة (نقد + ذهب + فضة + عروض تجارة + أموال أخرى، وديون
//    اختيارية الخصم) — الأسعار تُحفظ، والسجل محلي لا يدخل النسخة
//    الاحتياطية. المنطق والمصادر في zakat_math.dart؛ المسائل المختلف
//    فيها (الحلي/الرواتب/الأسهم/الديون/أساس النصاب) لا تُحسم هنا:
//    خيارات موسومة بيد المستخدم + تنبيه «ليست فتوى».
// -------------------------------------------------------------------------

// -------------------------------------------------------------------------
// 7. حاسبة النسبة المئوية (جديدة): ٪ من قيمة / جزء من كل / نسبة تغيّر
// -------------------------------------------------------------------------

// -------------------------------------------------------------------------
// 8. فرق التواريخ وإضافة أيام (جديدة)
// -------------------------------------------------------------------------
