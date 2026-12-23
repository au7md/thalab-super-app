import 'dart:math' as math;

/// منطق الأدوات الصغيرة الثلاث النقي (بدون Flutter) حتى يُختبر
/// مباشرة: عمر وكلمات مرور فقط؛ محلل النصوص حُذف نهائيًا.
/// (النسبة المئوية وفرق التواريخ محذوفتان نهائيًا بدوالهما.)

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
  // ميلاد في المستقبل (ساعة جهاز تغيّرت/بيانات مستعادة): عمر
  // صفري، لا أيام سالبة تتسرب للعرض.
  if (b.isAfter(t)) return const AgeParts(0, 0, 0);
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
  return [if (upper) u, if (lower) l, if (numbers) d, if (symbols) s];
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
  if (sets.isEmpty || length < sets.length) {
    throw ArgumentError('password length must cover every character set');
  }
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
