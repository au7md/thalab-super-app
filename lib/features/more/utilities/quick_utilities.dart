import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import 'geo_math.dart';
import 'tool_kit.dart';

/// الأدوات السريعة: كل أداة تُفتح كـ Bottom Sheet فوق الشاشة.
class QuickUtilitiesSheet {
  static void showUnitConverter(BuildContext context) =>
      present(context, 'محول الوحدات والمساحة', const _UnitConverterBody());

  static void showCoordConverter(BuildContext context) => present(
    context,
    'محول الإحداثيات (DD ⇄ DMS)',
    const _CoordinateConverterBody(),
  );

  static void showAgeCalculator(BuildContext context) =>
      present(context, 'حاسبة العمر الدقيق', const _AgeCalculatorBody());

  static void showPasswordGenerator(BuildContext context) =>
      present(context, 'مولد كلمات المرور', const _PasswordGeneratorBody());

  static void showTextAnalyzer(BuildContext context) =>
      present(context, 'محلل النصوص الذكي', const _TextAnalyzerBody());

  static void showZakatCalculator(BuildContext context) =>
      present(context, 'حاسبة الزكاة', const _ZakatCalculatorBody());

  /// يعرض أي أداة داخل ورقة سفلية موحّدة (العنوان ثابت والمحتوى قابل للتمرير).
  static void present(BuildContext context, String title, Widget child) {
    Haptics.selectionClick();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(ctx).dividerColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            const Divider(height: 8),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------------
// 1. محول الوحدات (المساحات المصرية + الزوايا + الحجم)
// -------------------------------------------------------------------------
class _UnitConverterBody extends StatefulWidget {
  const _UnitConverterBody();

  @override
  State<_UnitConverterBody> createState() => _UnitConverterBodyState();
}

class _UnitConverterBodyState extends State<_UnitConverterBody> {
  final TextEditingController _inputCtrl = TextEditingController(text: '1');
  String _category = 'المساحة';
  String _fromUnit = 'فدان';
  String _toUnit = 'متر مربع';

  static final Map<String, Map<String, double>> _factors = {
    'المساحة': {
      'متر مربع': 1.0,
      'فدان': feddanM2,
      'قيراط': qiratM2,
      'سهم': sahmM2,
      'قصبة مربعة': 12.6025,
      'هكتار': 10000.0,
      'كيلومتر مربع': 1000000.0,
      'قدم مربع': 0.09290304,
      'ياردة مربعة': 0.83612736,
      'أكر (Acre)': 4046.8564224,
    },
    'الطول': {
      'متر': 1.0,
      'كيلومتر': 1000.0,
      'سنتيمتر': 0.01,
      'مليمتر': 0.001,
      'قصبة': 3.55,
      'ميل': 1609.344,
      'ميل بحري': 1852.0,
      'ياردة': 0.9144,
      'قدم': 0.3048,
      'بوصة': 0.0254,
    },
    'الوزن': {
      'كيلوجرام': 1.0,
      'جرام': 0.001,
      'طن': 1000.0,
      'رطل (باوند)': 0.45359237,
      'أوقية': 0.028349523125,
    },
    'الحجم': {
      'لتر': 1.0,
      'مليلتر': 0.001,
      'متر مكعب': 1000.0,
      'جالون (US)': 3.785411784,
    },
    'الزوايا': {
      'درجة': 1.0,
      'جراد (Gon)': 0.9,
      'راديان': 180.0 / math.pi,
      'دقيقة قوسية': 1 / 60,
      'ثانية قوسية': 1 / 3600,
    },
  };

  static const List<String> _categories = [
    'المساحة',
    'الطول',
    'الوزن',
    'الحجم',
    'الزوايا',
    'الحرارة',
  ];

  List<String> get _units => _category == 'الحرارة'
      ? const ['سيلزيوس', 'فهرنهايت', 'كلفن']
      : _factors[_category]!.keys.toList();

  double? get _value => parseNum(_inputCtrl.text);

  double? get _result {
    final v = _value;
    if (v == null) return null;
    if (_category == 'الحرارة') {
      var c = v;
      if (_fromUnit == 'فهرنهايت') c = (v - 32) * 5 / 9;
      if (_fromUnit == 'كلفن') c = v - 273.15;
      if (_toUnit == 'فهرنهايت') return c * 9 / 5 + 32;
      if (_toUnit == 'كلفن') return c + 273.15;
      return c;
    }
    final map = _factors[_category]!;
    return v * (map[_fromUnit] ?? 1.0) / (map[_toUnit] ?? 1.0);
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
    final units = _units;
    final res = _result;
    final formatted = res == null ? '—' : fmtNum(res, decimals: 6);

    String? sub;
    if (_category == 'المساحة' && _value != null) {
      final m2 = _value! * (_factors['المساحة']![_fromUnit] ?? 1.0);
      sub = 'بالنظام المصري: ${feddanBreakdown(m2)}';
    }

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _categories.map((cat) {
              final active = _category == cat;
              return Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(cat),
                  selected: active,
                  showCheckmark: false,
                  selectedColor: ThalabTheme.foxOrange,
                  labelStyle: TextStyle(
                    color: active
                        ? Colors.white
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
          decoration: toolInput(context, 'القيمة'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                value: units.contains(_fromUnit) ? _fromUnit : units.first,
                decoration: const InputDecoration(labelText: 'من'),
                items: units
                    .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _fromUnit = v);
                },
              ),
            ),
            IconButton(
              tooltip: 'تبديل',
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
                isExpanded: true,
                value: units.contains(_toUnit) ? _toUnit : units.last,
                decoration: const InputDecoration(labelText: 'إلى'),
                items: units
                    .map((u) => DropdownMenuItem(value: u, child: Text(u)))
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
          title: _toUnit,
          value: formatted,
          valueSize: 28,
          sub: sub,
          copyText: res == null ? null : '$formatted $_toUnit',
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
        _warning = 'خط العرض يجب أن يكون بين -90 و 90';
        return;
      }
      if (_kind == 2 && dd.abs() > 180) {
        _warning = 'خط الطول يجب أن يكون بين -180 و 180';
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
      final m = parseNum(_minCtrl.text) ?? 0.0;
      final s = parseNum(_secCtrl.text) ?? 0.0;
      if (d == null) return;
      if (m < 0 || m >= 60 || s < 0 || s >= 60) {
        _warning = 'الدقائق والثواني يجب أن تكون بين 0 و 60';
        return;
      }
      var dd = dmsToDd(d.abs(), m, s);
      final negative = rawDeg.startsWith('-') || rawDeg.startsWith('−');
      if (negative || _hemi == 2) dd = -dd;
      _output = '${dd.toStringAsFixed(6)}°';
      _extra = 'الصيغة المختصرة: ${fmtNum(dd, decimals: 8)}';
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
              'الدرجات العشرية (Decimal Degrees)',
              hint: '29.0661',
            ),
          ),
          const SizedBox(height: 10),
          ToolModeSwitch(
            labels: const ['عام', 'خط عرض (N/S)', 'خط طول (E/W)'],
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
                  decoration: toolInput(context, 'درجة °'),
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
                  decoration: toolInput(context, 'دقيقة ′'),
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
                  decoration: toolInput(context, 'ثانية ″'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ToolModeSwitch(
            labels: const ['بدون اتجاه', 'شمال / شرق', 'جنوب / غرب'],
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
            title: 'الإحداثي المحوّل',
            value: _output ?? '—',
            sub: _extra,
            copyText: _output,
          ),
        const ToolHint(
          'الجنوب والغرب سالبان في الصيغة العشرية. التقريب لأقرب 0.01 ثانية.',
        ),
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
  static const _weekdays = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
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
      firstDate: DateTime(1920),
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
      card = const ToolHint('اختر تاريخ ميلادك وسيُحفظ للمرات القادمة.');
    } else {
      var years = today.year - b.year;
      var months = today.month - b.month;
      var days = today.day - b.day;
      if (days < 0) {
        months--;
        days += DateTime(today.year, today.month, 0).day;
      }
      if (months < 0) {
        years--;
        months += 12;
      }
      final birthDay = DateTime(b.year, b.month, b.day);
      final totalDays = (today.difference(birthDay).inHours / 24).round();
      var next = DateTime(today.year, b.month, b.day);
      if (next.isBefore(today)) next = DateTime(today.year + 1, b.month, b.day);
      final left = (next.difference(today).inHours / 24).round();

      card = Column(
        children: [
          ToolGradientCard(
            title: 'عمرك الآن',
            value: '$years سنة  •  $months شهر  •  $days يوم',
            sub:
                'إجمالي الأيام: $totalDays  •  الأسابيع: ${totalDays ~/ 7}  •  الساعات: ${totalDays * 24}',
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _miniInfo(
                  context,
                  'عيد ميلادك القادم',
                  left == 0 ? 'اليوم' : 'بعد $left يوم',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _miniInfo(
                  context,
                  'وُلدت يوم',
                  _weekdays[birthDay.weekday - 1],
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
          title: const Text('تاريخ الميلاد', style: TextStyle(fontSize: 12)),
          subtitle: Text(
            b == null ? 'اضغط للاختيار' : '${b.year}/${b.month}/${b.day}',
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
    var upper = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    var lower = 'abcdefghijklmnopqrstuvwxyz';
    var digits = '0123456789';
    const symbols = '!@#\$%^&*()-_=+[]{}?';
    if (_noAmbiguous) {
      upper = upper.replaceAll(RegExp('[IO]'), '');
      lower = lower.replaceAll(RegExp('[lo]'), '');
      digits = digits.replaceAll(RegExp('[01]'), '');
    }
    final sets = <String>[
      if (_upper) upper,
      if (_lower) lower,
      if (_numbers) digits,
      if (_symbols) symbols,
    ];
    if (sets.isEmpty) sets.add(lower);
    final pool = sets.join();
    final rng = math.Random.secure();
    final len = _length.toInt();
    final chars = <String>[
      for (final s in sets)
        s[rng.nextInt(s.length)], // حرف واحد على الأقل من كل نوع
    ];
    while (chars.length < len) {
      chars.add(pool[rng.nextInt(pool.length)]);
    }
    chars.shuffle(rng);
    setState(() {
      _password = chars.take(len).join();
      _bits = len * (math.log(pool.length) / math.ln2);
    });
  }

  String get _strength {
    if (_bits < 40) return 'ضعيفة';
    if (_bits < 60) return 'متوسطة';
    if (_bits < 80) return 'قوية';
    return 'قوية جداً';
  }

  Color get _strengthColor {
    if (_bits < 40) return Colors.redAccent;
    if (_bits < 60) return Colors.orange;
    if (_bits < 80) return Colors.green;
    return const Color(0xFF059669);
  }

  Widget _switch(String title, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      activeColor: ThalabTheme.foxOrange,
      title: Text(title, style: const TextStyle(fontSize: 13.5)),
      value: value,
      onChanged: (v) {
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
          title: 'قوة كلمة المرور: $_strength  (${_bits.round()} بت)',
          value: _password,
          valueSize: 20,
          sub: null,
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: (_bits / 100).clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: Theme.of(context).dividerColor,
            valueColor: AlwaysStoppedAnimation<Color>(_strengthColor),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ThalabTheme.foxOrange,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => copyWithToast(context, _password),
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: const Text('نسخ'),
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
                label: const Text('توليد جديد'),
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
          label: '${_length.toInt()} حرف',
          onChanged: (v) {
            setState(() => _length = v);
            _generate();
          },
        ),
        Text(
          'الطول: ${_length.toInt()} حرف',
          style: TextStyle(color: thalabMuted(context), fontSize: 12),
        ),
        _switch('أحرف كبيرة (A-Z)', _upper, (v) => _upper = v),
        _switch('أحرف صغيرة (a-z)', _lower, (v) => _lower = v),
        _switch('أرقام (0-9)', _numbers, (v) => _numbers = v),
        _switch('رموز خاصة (!@#\$)', _symbols, (v) => _symbols = v),
        _switch(
          'استبعاد الأحرف المتشابهة (O 0 l 1 I)',
          _noAmbiguous,
          (v) => _noAmbiguous = v,
        ),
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
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String _fmtTime(int seconds) {
    if (seconds < 60) return '$seconds ث';
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return s == 0 ? '$m د' : '$m د $s ث';
  }

  @override
  Widget build(BuildContext context) {
    final raw = _ctrl.text;
    final text = raw.trim();
    final words = text.isEmpty ? 0 : text.split(RegExp(r'\s+')).length;
    final chars = raw.length;
    final charsNoSpace = raw.replaceAll(RegExp(r'\s'), '').length;
    final sentences = text.isEmpty
        ? 0
        : text
              .split(RegExp(r'[.!؟?!۔\n]+'))
              .where((s) => s.trim().isNotEmpty)
              .length;
    final paragraphs = text.isEmpty
        ? 0
        : text
              .split(RegExp(r'\n\s*\n|\n'))
              .where((s) => s.trim().isNotEmpty)
              .length;
    final readSec = (words / 180.0 * 60).ceil();
    final speakSec = (words / 130.0 * 60).ceil();

    return Column(
      children: [
        TextField(
          controller: _ctrl,
          maxLines: 5,
          onChanged: (_) => setState(() {}),
          decoration: toolInput(
            context,
            'النص',
            hint: 'اكتب أو الصق النص هنا...',
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  if (data?.text != null) {
                    _ctrl.text = data!.text!;
                    setState(() {});
                  }
                },
                icon: const Icon(Icons.paste_rounded, size: 16),
                label: const Text('لصق'),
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
                label: const Text('مسح'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _stat('الكلمات', '$words'),
            _stat('الأحرف', '$chars'),
            _stat('بدون مسافات', '$charsNoSpace'),
            _stat('الجمل', '$sentences'),
            _stat('الفقرات', '$paragraphs'),
            _stat('زمن القراءة', _fmtTime(readSec)),
            _stat('زمن الإلقاء', _fmtTime(speakSec)),
          ],
        ),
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
// 6. حاسبة الزكاة (نقد + ذهب + عروض تجارة - ديون) — سعر الذهب يُحفظ
// -------------------------------------------------------------------------
class _ZakatCalculatorBody extends StatefulWidget {
  const _ZakatCalculatorBody();

  @override
  State<_ZakatCalculatorBody> createState() => _ZakatCalculatorBodyState();
}

class _ZakatCalculatorBodyState extends State<_ZakatCalculatorBody> {
  final _cashCtrl = TextEditingController();
  final _goldGramsCtrl = TextEditingController();
  final _tradeCtrl = TextEditingController();
  final _debtCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  int _karat = 21;

  @override
  void initState() {
    super.initState();
    _loadPrice();
  }

  Future<void> _loadPrice() async {
    final prefs = await SharedPreferences.getInstance();
    final p = prefs.getString('zakat_gold_price_24');
    if (p != null && mounted) {
      _priceCtrl.text = p;
      setState(() {});
    }
  }

  Future<void> _savePrice() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('zakat_gold_price_24', _priceCtrl.text.trim());
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    _goldGramsCtrl.dispose();
    _tradeCtrl.dispose();
    _debtCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  Widget _field(TextEditingController c, String label, {String? suffix}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) {
          setState(() {});
          if (identical(c, _priceCtrl)) _savePrice();
        },
        decoration: toolInput(context, label, suffix: suffix),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final price = parseNum(_priceCtrl.text) ?? 0;
    final cash = parseNum(_cashCtrl.text) ?? 0;
    final grams = parseNum(_goldGramsCtrl.text) ?? 0;
    final trade = parseNum(_tradeCtrl.text) ?? 0;
    final debt = parseNum(_debtCtrl.text) ?? 0;

    final goldValue = grams * (_karat / 24.0) * price;
    final net = math.max(0.0, cash + goldValue + trade - debt);
    final nisab = price * 85.0;
    final hasPrice = price > 0;
    final due = hasPrice && net >= nisab;
    final zakat = due ? net * 0.025 : 0.0;

    String status;
    if (!hasPrice) {
      status = 'أدخل سعر جرام الذهب عيار 24 لتحديد النصاب';
    } else if (due) {
      status = 'بلغ المال النصاب: الزكاة واجبة إذا مرّ عليه عام هجري كامل';
    } else {
      status =
          'لم يبلغ المال النصاب (ينقصه ${fmtNum(nisab - net, decimals: 2)})';
    }

    return Column(
      children: [
        _field(_priceCtrl, 'سعر جرام الذهب عيار 24 اليوم', suffix: 'جنيه'),
        _field(_cashCtrl, 'المدخرات النقدية'),
        Row(
          children: [
            Expanded(child: _field(_goldGramsCtrl, 'ذهب بالجرام (مدّخر)')),
            const SizedBox(width: 8),
            SizedBox(
              width: 110,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DropdownButtonFormField<int>(
                  value: _karat,
                  decoration: const InputDecoration(labelText: 'العيار'),
                  items: const [24, 21, 18]
                      .map(
                        (k) =>
                            DropdownMenuItem(value: k, child: Text('عيار $k')),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _karat = v ?? 21),
                ),
              ),
            ),
          ],
        ),
        _field(_tradeCtrl, 'عروض التجارة (قيمتها الحالية)'),
        _field(_debtCtrl, 'ديون حالّة عليك (تُخصم)'),
        const SizedBox(height: 4),
        ToolGradientCard(
          title: 'الزكاة المستحقة (2.5%)',
          value: zakat.toStringAsFixed(2),
          sub: status,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _info(
                'النصاب (85 جم ذهب)',
                hasPrice ? fmtNum(nisab, decimals: 2) : '—',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: _info('صافي المال', fmtNum(net, decimals: 2))),
          ],
        ),
        const ToolHint(
          'حساب تقريبي للمساعدة؛ للمسائل التفصيلية اسأل أهل العلم الثقات.',
        ),
      ],
    );
  }

  Widget _info(String label, String value) {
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
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 10.5, color: thalabMuted(context)),
          ),
        ],
      ),
    );
  }
}
