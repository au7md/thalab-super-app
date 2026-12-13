import 'dart:math' as math;

/// منطق الأدوات السريعة النقي (بدون Flutter) حتى يُختبر مباشرة:
/// تحويل وحدات، عمر، كلمات مرور، نص، زكاة، نسبة مئوية، وتواريخ.

// ------------------------------------------------------------ محول الوحدات
/// مفاتيح الفئات والوحدات رموز ثابتة (area/feddan/…) والعرض من ARB
/// (unitCategory*/unitName*) حتى لا تتغير البيانات بتغير اللغة.
/// مفاتيح الفئات والوحدات رموز ثابتة (area/feddan/…) والعرض من ARB
/// (unitCategory*/unitName*) حتى لا تتغير البيانات بتغير اللغة.
/// عوامل التحويل لوحدة الأساس في كل فئة (الحرارة تُعالج منفصلة لأنها إزاحة
/// لا عامل ضرب). الفئات الجديدة: السرعة والوقت وحجم البيانات.
const Map<String, Map<String, double>> unitFactors = {
  'area': {
    'sqm': 1.0,
    'feddan': 4200.8333,
    'qirat': 4200.8333 / 24,
    'sahm': 4200.8333 / 24 / 24,
    'sqQasaba': 12.6025,
    'hectare': 10000.0,
    'sqKm': 1000000.0,
    'sqFt': 0.09290304,
    'sqYd': 0.83612736,
    'acre': 4046.8564224,
  },
  'length': {
    'meter': 1.0,
    'km': 1000.0,
    'cm': 0.01,
    'mm': 0.001,
    'qasaba': 3.55,
    'mile': 1609.344,
    'nauticalMile': 1852.0,
    'yard': 0.9144,
    'foot': 0.3048,
    'inch': 0.0254,
  },
  'weight': {
    'kg': 1.0,
    'gram': 0.001,
    'tonne': 1000.0,
    'pound': 0.45359237,
    'ounce': 0.028349523125,
  },
  'volume': {
    'liter': 1.0,
    'ml': 0.001,
    'cubicMeter': 1000.0,
    'gallonUs': 3.785411784,
  },
  'angles': {
    'degree': 1.0,
    'gon': 0.9,
    'radian': 180.0 / math.pi,
    'arcMinute': 1 / 60,
    'arcSecond': 1 / 3600,
  },
  'speed': {
    'kmh': 1.0,
    'ms': 3.6,
    'mph': 1.609344,
    'knot': 1.852,
  },
  'time': {
    'second': 1.0,
    'minute': 60.0,
    'hour': 3600.0,
    'day': 86400.0,
    'week': 604800.0,
  },
  'data': {
    'byte': 1.0,
    'kb': 1000.0,
    'mb': 1000000.0,
    'gb': 1000000000.0,
    'tb': 1000000000000.0,
    'kib': 1024.0,
    'mib': 1048576.0,
    'gib': 1073741824.0,
  },
};

const List<String> unitCategories = [
  'area',
  'length',
  'weight',
  'volume',
  'speed',
  'time',
  'data',
  'angles',
  'temperature',
];

const List<String> temperatureUnits = ['celsius', 'fahrenheit', 'kelvin'];

double toCelsius(double v, String from) => switch (from) {
      'fahrenheit' => (v - 32) * 5 / 9,
      'kelvin' => v - 273.15,
      _ => v,
    };

double fromCelsius(double c, String to) => switch (to) {
      'fahrenheit' => c * 9 / 5 + 32,
      'kelvin' => c + 273.15,
      _ => c,
    };

/// هل القيمة مستحيلة فيزيائيًا في فئتها؟ (سالب لكمية لا تكون سالبة،
/// أو حرارة تحت الصفر المطلق). الزوايا تقبل السالب.
bool isImpossibleUnitValue(String category, String fromUnit, double v) {
  if (category == 'temperature') return toCelsius(v, fromUnit) < -273.15 - 1e-9;
  if (category == 'angles') return false;
  return v < 0;
}

double? convertUnit(String category, String from, String to, double v) {
  if (!v.isFinite || isImpossibleUnitValue(category, from, v)) return null;
  if (category == 'temperature') {
    return fromCelsius(toCelsius(v, from), to);
  }
  final map = unitFactors[category];
  if (map == null || !map.containsKey(from) || !map.containsKey(to)) {
    return null;
  }
  return v * map[from]! / map[to]!;
}

// ------------------------------------------------------------------- العمر
class AgeParts {
  final int years;
  final int months;
  final int days;
  const AgeParts(this.years, this.months, this.days);
}

int _daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// يضيف [months] شهرًا لتاريخ مع قصّ اليوم لآخر الشهر عند الحاجة
/// (31 يناير + شهر = 28/29 فبراير)، حتى لا ينزلق الحساب لشهر تالٍ.
DateTime addMonthsClamped(DateTime d, int months) {
  final total = (d.year * 12 + (d.month - 1)) + months;
  final y = total ~/ 12;
  final m = total % 12 + 1;
  final day = math.min(d.day, _daysInMonth(y, m));
  return DateTime(y, m, day);
}

/// العمر بالسنوات والشهور والأيام بلا أيام سالبة أبدًا:
/// نأخذ أكبر عدد شهور كاملة منذ الميلاد، والباقي أيام.
/// (الحساب القديم بالطرح المباشر كان يعطي أيامًا سالبة، مثل
/// مولود 31 يناير في 1 مارس.)
AgeParts ageParts(DateTime birth, DateTime today) {
  final b = DateTime(birth.year, birth.month, birth.day);
  final t = DateTime(today.year, today.month, today.day);
  // ذكرى الميلاد في سنة ما؛ 29 فبراير يتدحرج لـ1 مارس في غير الكبيسة،
  // وهو نفس اصطلاح nextBirthday حتى يتسق العمر مع «عيد ميلادك اليوم».
  DateTime anniversary(int year) => DateTime(year, b.month, b.day);
  var years = t.year - b.year;
  if (anniversary(t.year).isAfter(t)) years--;
  if (years < 0) years = 0;
  final anchor = anniversary(b.year + years);
  var months = 0;
  while (months < 11 && !addMonthsClamped(anchor, months + 1).isAfter(t)) {
    months++;
  }
  final days = calendarDaysBetween(addMonthsClamped(anchor, months), t);
  return AgeParts(years, months, days);
}

/// فرق أيام تقويمية (UTC داخليًا حتى لا يعبث التوقيت الصيفي بالعدّ).
int calendarDaysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

/// عيد الميلاد القادم (اليوم نفسه إن كان اليوم). 29 فبراير يُحتفل به
/// 1 مارس في السنوات غير الكبيسة، وهو ما يفعله DateTime تلقائيًا.
DateTime nextBirthday(DateTime birth, DateTime today) {
  final t = DateTime(today.year, today.month, today.day);
  var next = DateTime(t.year, birth.month, birth.day);
  if (next.isBefore(t)) next = DateTime(t.year + 1, birth.month, birth.day);
  return next;
}

/// إضافة أيام تقويمية لتاريخ (تعبر الشهور والسنوات الكبيسة صح).
DateTime addCalendarDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

// ---------------------------------------------------------- كلمات المرور
/// مجموعات الأحرف المتاحة. استبعاد المتشابهة يزيل O/0 وl/1/I فعلًا.
List<String> passwordSets({
  required bool upper,
  required bool lower,
  required bool numbers,
  required bool symbols,
  required bool noAmbiguous,
}) {
  var u = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  var l = 'abcdefghijklmnopqrstuvwxyz';
  var d = '0123456789';
  const s = '!@#\$%^&*()-_=+[]{}?';
  if (noAmbiguous) {
    u = u.replaceAll(RegExp('[IO]'), '');
    l = l.replaceAll(RegExp('[lo]'), '');
    d = d.replaceAll(RegExp('[01]'), '');
  }
  return [
    if (upper) u,
    if (lower) l,
    if (numbers) d,
    if (symbols) s,
  ];
}

/// توليد كلمة مرور بـ [math.Random.secure] افتراضيًا، مع حرف واحد على
/// الأقل من كل مجموعة مختارة ثم خلط آمن. لا تُحفظ ولا تُسجَّل في أي مكان.
String generatePassword({
  required int length,
  required List<String> sets,
  math.Random? rng,
}) {
  assert(sets.isNotEmpty && length >= sets.length);
  final random = rng ?? math.Random.secure();
  final pool = sets.join();
  final chars = <String>[
    for (final s in sets) s[random.nextInt(s.length)],
  ];
  while (chars.length < length) {
    chars.add(pool[random.nextInt(pool.length)]);
  }
  chars.shuffle(random);
  return chars.join();
}

/// إنتروبيا صادقة: لوغاريتم عدد الكلمات الممكنة فعلًا مع قيد
/// «حرف من كل مجموعة» (شمول-استبعاد)، لا الطول × لوغاريتم المجموع
/// الذي يبالغ قليلًا لأنه يتجاهل القيد.
double passwordEntropyBits(int length, List<int> setSizes) {
  final pool = setSizes.fold<int>(0, (a, b) => a + b);
  var count = 0.0;
  final n = setSizes.length;
  for (var mask = 0; mask < (1 << n); mask++) {
    var excluded = 0;
    var bits = 0;
    for (var i = 0; i < n; i++) {
      if (mask & (1 << i) != 0) {
        excluded += setSizes[i];
        bits++;
      }
    }
    // toDouble أولًا: pow الصحيح يفيض 64 بت ويلتفّ لسالب.
    final term = math.pow((pool - excluded).toDouble(), length);
    count += bits.isEven ? term : -term;
  }
  if (count <= 0) return 0;
  return math.log(count) / math.ln2;
}

// ------------------------------------------------------------------- النص
class TextStats {
  final int words;
  final int chars; // نقاط يونيكود لا وحدات UTF-16
  final int charsNoSpace;
  final int sentences;
  final int paragraphs; // مفصولة بسطر فارغ
  final int lines;
  const TextStats({
    required this.words,
    required this.chars,
    required this.charsNoSpace,
    required this.sentences,
    required this.paragraphs,
    required this.lines,
  });
}

TextStats analyzeText(String raw) {
  final text = raw.trim();
  if (text.isEmpty) {
    return const TextStats(
      words: 0,
      chars: 0,
      charsNoSpace: 0,
      sentences: 0,
      paragraphs: 0,
      lines: 0,
    );
  }
  // كلمة = مقطع فيه حرف أو رقم؛ علامة ترقيم وحدها ليست كلمة.
  final wordRe = RegExp(r'[\p{L}\p{N}]', unicode: true);
  final words =
      text.split(RegExp(r'\s+')).where((t) => wordRe.hasMatch(t)).length;
  final sentences = text
      .split(RegExp(r'[.!؟?!۔\n]+'))
      .where((s) => s.trim().isNotEmpty)
      .length;
  final paragraphs =
      text.split(RegExp(r'\n\s*\n')).where((s) => s.trim().isNotEmpty).length;
  final lines = text.split('\n').where((s) => s.trim().isNotEmpty).length;
  return TextStats(
    words: words,
    chars: raw.runes.length,
    charsNoSpace: raw.replaceAll(RegExp(r'\s'), '').runes.length,
    sentences: sentences,
    paragraphs: paragraphs,
    lines: lines,
  );
}

// ------------------------------------------------------------------ الزكاة
class ZakatResult {
  final double goldValue;
  final double net;
  final double nisab;
  final bool due;
  final double zakat;
  const ZakatResult({
    required this.goldValue,
    required this.net,
    required this.nisab,
    required this.due,
    required this.zakat,
  });
}

/// زكاة المال: نصاب 85 جرام ذهب خالص، والمستحق 2.5% من الصافي بعد
/// خصم الديون الحالّة، ولا زكاة قبل بلوغ النصاب.
ZakatResult computeZakat({
  required double goldPrice24,
  required double cash,
  required double goldGrams,
  required int karat,
  required double trade,
  required double debt,
}) {
  final goldValue = goldGrams * (karat / 24.0) * goldPrice24;
  final net = math.max(0.0, cash + goldValue + trade - debt);
  final nisab = goldPrice24 * 85.0;
  final due = goldPrice24 > 0 && net >= nisab;
  return ZakatResult(
    goldValue: goldValue,
    net: net,
    nisab: nisab,
    due: due,
    zakat: due ? net * 0.025 : 0.0,
  );
}

// ------------------------------------------------------------ نسبة مئوية
/// كم تساوي [percent]% من [value].
double percentOf(double percent, double value) => value * percent / 100.0;

/// [part] تمثل كم بالمئة من [whole]؟ null عند القسمة على صفر.
double? percentRatio(double part, double whole) =>
    whole == 0 ? null : part / whole * 100.0;

/// نسبة التغيّر من [from] إلى [to]. null إذا كانت البداية صفرًا.
double? percentChange(double from, double to) =>
    from == 0 ? null : (to - from) / from.abs() * 100.0;
