import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/haptics.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';

/// شريط الأدوات السريعة (تُفتح كـ Bottom Sheet فوري فوق الشاشة)
class QuickUtilitiesSheet {
  static void showUnitConverter(BuildContext context) {
    _presentSheet(context, 'محول الوحدات والمساحة', const _UnitConverterBody());
  }

  static void showCoordConverter(BuildContext context) {
    _presentSheet(context, 'محول الإحداثيات (GIS)', const _CoordinateConverterBody());
  }

  static void showAgeCalculator(BuildContext context) {
    _presentSheet(context, 'حاسبة العمر الدقيق', const _AgeCalculatorBody());
  }

  static void showPasswordGenerator(BuildContext context) {
    _presentSheet(context, 'مولد كلمات المرور', const _PasswordGeneratorBody());
  }

  static void showTextAnalyzer(BuildContext context) {
    _presentSheet(context, 'محلل النصوص الذكي', const _TextAnalyzerBody());
  }

  static void showZakatCalculator(BuildContext context) {
    _presentSheet(context, 'حاسبة الزكاة الشرعية', const _ZakatCalculatorBody());
  }

  static void _presentSheet(BuildContext context, String title, Widget child) {
    Haptics.selectionClick();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 16),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------------
// 1. محول الوحدات الشامل (بما فيها المساحات الأرضية المصرية والدولية)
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
  double _result = 4200.83;

  static const Map<String, Map<String, double>> _factors = {
    'المساحة': {
      'متر مربع': 1.0,
      'فدان': 4200.8333,
      'قيراط': 175.0347,
      'سهم': 7.2931,
      'هكتار': 10000.0,
      'كيلومتر مربع': 1000000.0,
    },
    'الطول': {
      'متر': 1.0,
      'كيلومتر': 1000.0,
      'سنتيمتر': 0.01,
      'ميل': 1609.344,
      'قدم': 0.3048,
      'ياردة': 0.9144,
    },
    'الوزن': {
      'كيلوجرام': 1.0,
      'جرام': 0.001,
      'طن': 1000.0,
      'باوند (رطل)': 0.453592,
    },
  };

  void _convert() {
    final val = double.tryParse(_inputCtrl.text.trim()) ?? 0.0;
    if (_category == 'الحرارة') {
      double c = val;
      if (_fromUnit == 'فهرنهايت') c = (val - 32) * 5 / 9;
      if (_fromUnit == 'كلفن') c = val - 273.15;

      double out = c;
      if (_toUnit == 'فهرنهايت') out = (c * 9 / 5) + 32;
      if (_toUnit == 'كلفن') out = c + 273.15;
      setState(() => _result = out);
      return;
    }
    final map = _factors[_category]!;
    final base = val * (map[_fromUnit] ?? 1.0);
    setState(() => _result = base / (map[_toUnit] ?? 1.0));
  }

  List<String> get _units => _category == 'الحرارة'
      ? ['سيلزيوس', 'فهرنهايت', 'كلفن']
      : _factors[_category]!.keys.toList();

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final units = _units;
    final formatted = _result.toStringAsFixed(4).replaceAll(RegExp(r'\.?0+$'), '');
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['المساحة', 'الطول', 'الوزن', 'الحرارة'].map((cat) {
              final active = _category == cat;
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChoiceChip(
                  label: Text(cat),
                  selected: active,
                  selectedColor: ThalabTheme.foxOrange,
                  labelStyle: TextStyle(
                    color: active ? Colors.white : Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.bold,
                  ),
                  onSelected: (_) {
                    setState(() {
                      _category = cat;
                      final u = _units;
                      _fromUnit = u.first;
                      _toUnit = u.length > 1 ? u[1] : u.first;
                    });
                    _convert();
                  },
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _inputCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => _convert(),
          decoration: InputDecoration(
            labelText: 'القيمة',
            filled: true,
            fillColor: Theme.of(context).cardColor,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: units.contains(_fromUnit) ? _fromUnit : units.first,
                decoration: const InputDecoration(labelText: 'من'),
                items: units.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _fromUnit = v);
                    _convert();
                  }
                },
              ),
            ),
            IconButton(
              icon: const Icon(Icons.swap_horiz_rounded, color: ThalabTheme.foxOrange),
              onPressed: () {
                setState(() {
                  final tmp = _fromUnit;
                  _fromUnit = _toUnit;
                  _toUnit = tmp;
                });
                _convert();
              },
            ),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: units.contains(_toUnit) ? _toUnit : units.last,
                decoration: const InputDecoration(labelText: 'إلى'),
                items: units.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _toUnit = v);
                    _convert();
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF22252A),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              Text(
                formatted,
                style: const TextStyle(
                  color: ThalabTheme.foxOrange,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(_toUnit, style: const TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: '$formatted $_toUnit'));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم نسخ النتيجة ✓')),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 16, color: Colors.white),
                label: const Text('نسخ النتيجة', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------------
// 2. محول الإحداثيات الجغرافية (DD <-> DMS) لطلاب المساحة و GIS
// -------------------------------------------------------------------------
class _CoordinateConverterBody extends StatefulWidget {
  const _CoordinateConverterBody();

  @override
  State<_CoordinateConverterBody> createState() => _CoordinateConverterBodyState();
}

class _CoordinateConverterBodyState extends State<_CoordinateConverterBody> {
  bool _ddToDms = true;
  final _ddCtrl = TextEditingController(text: '29.0661');
  final _degCtrl = TextEditingController(text: '29');
  final _minCtrl = TextEditingController(text: '3');
  final _secCtrl = TextEditingController(text: '57.96');

  String _output = '29° 3\' 57.96"';

  void _compute() {
    if (_ddToDms) {
      final dd = double.tryParse(_ddCtrl.text.trim()) ?? 0.0;
      final sign = dd < 0 ? '-' : '';
      final absVal = dd.abs();
      final d = absVal.floor();
      final minFloat = (absVal - d) * 60.0;
      final m = minFloat.floor();
      final s = ((minFloat - m) * 60.0).toStringAsFixed(2);
      setState(() => _output = '$sign$d° $m\' $s"');
    } else {
      final d = double.tryParse(_degCtrl.text.trim()) ?? 0.0;
      final m = double.tryParse(_minCtrl.text.trim()) ?? 0.0;
      final s = double.tryParse(_secCtrl.text.trim()) ?? 0.0;
      final sign = d < 0 ? -1.0 : 1.0;
      final dd = sign * (d.abs() + (m / 60.0) + (s / 3600.0));
      setState(() => _output = '${dd.toStringAsFixed(6)}°');
    }
  }

  @override
  void dispose() {
    _ddCtrl.dispose();
    _degCtrl.dispose();
    _minCtrl.dispose();
    _secCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: ChoiceChip(
                label: const Center(child: Text('DD → DMS')),
                selected: _ddToDms,
                selectedColor: ThalabTheme.foxOrange,
                labelStyle: TextStyle(
                  color: _ddToDms ? Colors.white : Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.bold,
                ),
                onSelected: (_) {
                  setState(() => _ddToDms = true);
                  _compute();
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ChoiceChip(
                label: const Center(child: Text('DMS → DD')),
                selected: !_ddToDms,
                selectedColor: ThalabTheme.foxOrange,
                labelStyle: TextStyle(
                  color: !_ddToDms ? Colors.white : Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.bold,
                ),
                onSelected: (_) {
                  setState(() => _ddToDms = false);
                  _compute();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_ddToDms)
          TextField(
            controller: _ddCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
            onChanged: (_) => _compute(),
            decoration: InputDecoration(
              labelText: 'الدرجات العشرية (Decimal Degrees)',
              filled: true,
              fillColor: Theme.of(context).cardColor,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          )
        else
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _degCtrl,
                  keyboardType: const TextInputType.numberWithOptions(signed: true),
                  onChanged: (_) => _compute(),
                  decoration: const InputDecoration(labelText: 'درجة (°)'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _minCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => _compute(),
                  decoration: const InputDecoration(labelText: 'دقيقة (\')'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _secCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => _compute(),
                  decoration: const InputDecoration(labelText: 'ثانية (")'),
                ),
              ),
            ],
          ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF22252A),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              const Text('الإحداثي المحوّل', style: TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 6),
              SelectableText(
                _output,
                style: const TextStyle(
                  color: ThalabTheme.foxOrange,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------------
// 3. حاسبة العمر الدقيق
// -------------------------------------------------------------------------
class _AgeCalculatorBody extends StatefulWidget {
  const _AgeCalculatorBody();

  @override
  State<_AgeCalculatorBody> createState() => _AgeCalculatorBodyState();
}

class _AgeCalculatorBodyState extends State<_AgeCalculatorBody> {
  DateTime _birthDate = DateTime(2005, 1, 2);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    int years = now.year - _birthDate.year;
    int months = now.month - _birthDate.month;
    int days = now.day - _birthDate.day;
    if (days < 0) {
      months--;
      days += DateTime(now.year, now.month, 0).day;
    }
    if (months < 0) {
      years--;
      months += 12;
    }
    final totalDays = now.difference(_birthDate).inDays;

    return Column(
      children: [
        ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: ThalabTheme.foxOrange),
          ),
          title: const Text('تاريخ الميلاد', style: TextStyle(fontSize: 12)),
          subtitle: Text(
            '${_birthDate.year}/${_birthDate.month}/${_birthDate.day}',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          trailing: const Icon(Icons.calendar_month_rounded, color: ThalabTheme.foxOrange),
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _birthDate,
              firstDate: DateTime(1920),
              lastDate: DateTime.now(),
            );
            if (picked != null) setState(() => _birthDate = picked);
          },
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [ThalabTheme.foxOrange, ThalabTheme.foxOrangeLight],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              Text(
                '$years سنة  •  $months شهر  •  $days يوم',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'إجمالي الأيام: $totalDays يوم',
                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------------
// 4. مولد كلمات المرور القوية
// -------------------------------------------------------------------------
class _PasswordGeneratorBody extends StatefulWidget {
  const _PasswordGeneratorBody();

  @override
  State<_PasswordGeneratorBody> createState() => _PasswordGeneratorBodyState();
}

class _PasswordGeneratorBodyState extends State<_PasswordGeneratorBody> {
  double _length = 14;
  bool _symbols = true;
  bool _numbers = true;
  String _password = '';

  @override
  void initState() {
    super.initState();
    _generate();
  }

  void _generate() {
    var pool = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';
    if (_numbers) pool += '0123456789';
    if (_symbols) pool += '!@#\$%^&*()-_=+[]{}';
    final rng = math.Random.secure();
    setState(() {
      _password = List.generate(_length.toInt(), (_) => pool[rng.nextInt(pool.length)]).join();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF22252A),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              SelectableText(
                _password,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ThalabTheme.foxOrange,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _password));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم النسخ ✓')),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('نسخ'),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                    onPressed: _generate,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('توليد'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Slider(
          value: _length,
          min: 8,
          max: 32,
          divisions: 24,
          activeColor: ThalabTheme.foxOrange,
          label: '${_length.toInt()} حرف',
          onChanged: (v) {
            setState(() => _length = v);
            _generate();
          },
        ),
        SwitchListTile(
          activeColor: ThalabTheme.foxOrange,
          title: const Text('تضمين أرقام (0-9)'),
          value: _numbers,
          onChanged: (v) {
            setState(() => _numbers = v);
            _generate();
          },
        ),
        SwitchListTile(
          activeColor: ThalabTheme.foxOrange,
          title: const Text('تضمين رموز خاصة (!@#\$)'),
          value: _symbols,
          onChanged: (v) {
            setState(() => _symbols = v);
            _generate();
          },
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------------
// 5. محلل النصوص الذكي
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

  @override
  Widget build(BuildContext context) {
    final text = _ctrl.text.trim();
    final words = text.isEmpty ? 0 : text.split(RegExp(r'\s+')).length;
    final chars = _ctrl.text.length;
    final readSec = (words / 3.0).ceil();

    return Column(
      children: [
        TextField(
          controller: _ctrl,
          maxLines: 4,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'اكتب أو الصق النص هنا...',
            filled: true,
            fillColor: Theme.of(context).cardColor,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _miniStat('الكلمات', '$words'),
            const SizedBox(width: 8),
            _miniStat('الأحرف', '$chars'),
            const SizedBox(width: 8),
            _miniStat('القراءة', '$readSec ث'),
          ],
        ),
      ],
    );
  }

  Widget _miniStat(String label, String val) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(
          children: [
            Text(val,
                style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    color: ThalabTheme.foxOrange)),
            Text(label, style: TextStyle(fontSize: 11, color: thalabMuted(context))),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------------
// 6. حاسبة الزكاة الشرعية
// -------------------------------------------------------------------------
class _ZakatCalculatorBody extends StatefulWidget {
  const _ZakatCalculatorBody();

  @override
  State<_ZakatCalculatorBody> createState() => _ZakatCalculatorBodyState();
}

class _ZakatCalculatorBodyState extends State<_ZakatCalculatorBody> {
  final _cashCtrl = TextEditingController();
  final _goldCtrl = TextEditingController(text: '3800');
  double _zakat = 0;

  void _calc() {
    final cash = double.tryParse(_cashCtrl.text.trim()) ?? 0;
    final gold = double.tryParse(_goldCtrl.text.trim()) ?? 0;
    final nisab = gold * 85;
    setState(() => _zakat = (cash >= nisab && nisab > 0) ? cash * 0.025 : 0);
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    _goldCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: _cashCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => _calc(),
          decoration: InputDecoration(
            labelText: 'إجمالي المدخرات النقدية',
            filled: true,
            fillColor: Theme.of(context).cardColor,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _goldCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => _calc(),
          decoration: InputDecoration(
            labelText: 'سعر جرام الذهب عيار 24',
            filled: true,
            fillColor: Theme.of(context).cardColor,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [ThalabTheme.foxOrange, ThalabTheme.foxOrangeLight],
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              const Text('الزكاة المستحقة (2.5%)', style: TextStyle(color: Colors.white70)),
              Text(
                _zakat.toStringAsFixed(2),
                style: const TextStyle(
                    color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
