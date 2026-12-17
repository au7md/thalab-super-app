import 'dart:math' as math;

/// منطق الأدوات الصغيرة الخمس النقي (بدون Flutter) حتى يُختبر
/// مباشرة: عمر، كلمات مرور، محلل نصوص، نسبة مئوية، فرق تواريخ.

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

/// توليد كلمة مرور بـ [math.Random.secure] افتراضيًا، موزعة
/// بالتساوي على كل الكلمات الصالحة (حرف من كل مجموعة على الأقل)
/// بأخذ عينات مرفوضة: نولّد من المجموع الكلي ونرفض ما نقصته
/// مجموعة. بهذا تكون الإنتروبيا المعلنة (لوغاريتم عدد الكلمات
/// الصالحة) صادقة حرفيًا — البناء القديم (حرف مضمون + ملء +
/// خلط) لم يكن منتظمًا فكانت إنتروبياه الفعلية أقل من المعلنة.
/// لا تُحفظ ولا تُسجَّل في أي مكان.
String generatePassword({
  required int length,
  required List<String> sets,
  math.Random? rng,
}) {
  assert(sets.isNotEmpty && length >= sets.length);
  final random = rng ?? math.Random.secure();
  final pool = sets.join();
  while (true) {
    final chars = [
      for (var i = 0; i < length; i++) pool[random.nextInt(pool.length)],
    ];
    final candidate = chars.join();
    if (sets.every((set) => candidate.split('').any(set.contains))) {
      return candidate;
    }
  }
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

// ------------------------------------------------------------ نسبة مئوية
/// كم تساوي [percent]% من [value].
double percentOf(double percent, double value) => value * percent / 100.0;

/// [part] تمثل كم بالمئة من [whole]؟ null عند القسمة على صفر.
double? percentRatio(double part, double whole) =>
    whole == 0 ? null : part / whole * 100.0;

/// نسبة التغيّر من [from] إلى [to]. null إذا كانت البداية صفرًا.
double? percentChange(double from, double to) =>
    from == 0 ? null : (to - from) / from.abs() * 100.0;

/// تحليل رقم من إدخال المستخدم: أرقام عربية/إنجليزية، فاصلة
/// عشرية عربية/إنجليزية، وفاصل آلاف لا يُقرأ فاصلة عشرية.
double? parseNum(String raw) {
  var t = raw.trim().replaceAll(' ', '').replaceAll('٬', ',');
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(arabic[i], '$i');
  }
  t = t.replaceAll('٫', '.');
  if (t.isEmpty) return null;
  if (t.contains(',')) {
    final parts = t.split(',');
    final thousands = parts.length > 1 &&
        parts.skip(1).every((p) => p.split('.').first.length == 3);
    t = thousands ? t.replaceAll(',', '') : t.replaceAll(',', '.');
  }
  final v = double.tryParse(t);
  return (v == null || !v.isFinite) ? null : v;
}

/// تنسيق رقم بلا أصفار زائدة.
String fmtNum(double v, {int decimals = 2}) {
  if (!v.isFinite) return '—';
  var s = v.toStringAsFixed(decimals);
  if (s.contains('.')) {
    s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return s.isEmpty || s == '-0' ? '0' : s;
}
