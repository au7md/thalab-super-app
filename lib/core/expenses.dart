import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'arabic_text.dart';

/// «مصروفاتي» (Mo1): مصروفات ودخل بفئات، ميزانية شهرية، وملخص
/// شهري بسيط — كلها بيد المستخدم على جهازه.
///
/// صدق صريح: لا ربط بنكي ولا أسعار صرف شبكية ولا تحويل عملات.
/// عملة واحدة يختارها المستخدم (رمز حر قصير) وتسري على كل
/// القيود؛ تغيير الرمز لا يحوّل المبالغ ولا يعيد تقييمها،
/// والتحويل اليدوي إن لزم يكون بقيد يكتبه المستخدم بنفسه.
///
/// المبالغ تُحفظ بأصغر وحدة (قرش/سنت) عددًا صحيحًا فلا تنحرف
/// الجمعات بكسور الفاصلة العائمة.
///
/// قرار النسخة الاحتياطية (حساسة): مستبعد افتراضيًا قطعًا من
/// النسخة العادية. لا يدخل إلا بشرطين معًا: موافقة صريحة بمفتاح
/// في الشاشة ([ExpensesStore.backupOptInKey]) ونسخة مشفّرة بكلمة
/// مرور — التنفيذ في backup_prefs (حمولة حساسة اختيارية)
/// ومختبَر. مفتاحا الموافقة وتذكير نهاية الشهر قرارا جهاز لا
/// يسافران في النسخة.
///
/// ربط الزكاة اختياري وصريح كل مرة: الشاشة تقترح صافي الرصيد
/// المسجّل ويؤكّده المستخدم قبل فتح الحاسبة، ولا سحب صامت أبدًا.
enum ExpenseKind { expense, income }

/// فئات برموز ثابتة لا تتغير بتغيّر لغة الواجهة؛ التسمية من ARB.
enum ExpenseCategory {
  food('food'),
  transport('transport'),
  home('home'),
  bills('bills'),
  health('health'),
  education('education'),
  family('family'),
  charity('charity'),
  shopping('shopping'),
  salary('salary'),
  business('business'),
  gift('gift'),
  other('other');

  final String code;
  const ExpenseCategory(this.code);

  static ExpenseCategory fromCode(Object? raw) => values.firstWhere(
    (c) => c.code == raw,
    orElse: () => ExpenseCategory.other,
  );

  static const List<ExpenseCategory> forExpense = [
    food,
    transport,
    home,
    bills,
    health,
    education,
    family,
    charity,
    shopping,
    other,
  ];

  static const List<ExpenseCategory> forIncome = [
    salary,
    business,
    gift,
    other,
  ];

  static List<ExpenseCategory> forKind(ExpenseKind kind) =>
      kind == ExpenseKind.income ? forIncome : forExpense;
}

class ExpenseEntry {
  final String id;
  final ExpenseKind kind;

  /// المبلغ بأصغر وحدة عملة، موجب دائمًا؛ الاتجاه من [kind].
  final int amountMinor;
  final ExpenseCategory category;

  /// ملاحظة حرة قصيرة يكتبها المستخدم (قد تكون فارغة).
  final String note;

  /// يوم القيد (منتصف الليل المحلي لذلك اليوم).
  final int dateMs;

  const ExpenseEntry({
    required this.id,
    required this.kind,
    required this.amountMinor,
    required this.category,
    this.note = '',
    required this.dateMs,
  });

  static const int maxNoteLength = 120;

  /// سقف مبلغ واحد: مليار وحدة عملة — فوقه خطأ إدخال لا قيد حقيقي.
  static const int maxAmountMinor = 100000000000;

  ExpenseEntry copyWith({
    ExpenseKind? kind,
    int? amountMinor,
    ExpenseCategory? category,
    String? note,
    int? dateMs,
  }) => ExpenseEntry(
    id: id,
    kind: kind ?? this.kind,
    amountMinor: amountMinor ?? this.amountMinor,
    category: category ?? this.category,
    note: note ?? this.note,
    dateMs: dateMs ?? this.dateMs,
  );

  Map<String, dynamic> toJson() => {
    'i': id,
    'k': kind == ExpenseKind.income ? 'in' : 'out',
    'a': amountMinor,
    'c': category.code,
    if (note.isNotEmpty) 'n': note,
    'd': dateMs,
  };

  /// قيد مشوّه يُرفض وحده ولا يُسقط باقي القيود.
  static ExpenseEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['i'];
    final amount = raw['a'];
    final date = raw['d'];
    if (id is! String || id.isEmpty) return null;
    if (amount is! int || amount <= 0 || amount > maxAmountMinor) {
      return null;
    }
    if (date is! int || date <= 0) return null;
    final noteRaw = raw['n'];
    var note = noteRaw is String ? noteRaw.trim() : '';
    if (note.length > maxNoteLength) {
      note = note.substring(0, maxNoteLength);
    }
    return ExpenseEntry(
      id: id,
      kind: raw['k'] == 'in' ? ExpenseKind.income : ExpenseKind.expense,
      amountMinor: amount,
      category: ExpenseCategory.fromCode(raw['c']),
      note: note,
      dateMs: date,
    );
  }
}

/// حمولة «مصروفاتي» كاملة في مفتاح واحد: القيود والعملة والميزانية
/// الشهرية، حتى تسري عليها موافقة النسخة الحساسة وحدةً واحدة.
class ExpensesData {
  final List<ExpenseEntry> entries;

  /// رمز العملة كما اختاره المستخدم (حر قصير، بلا تحويل).
  final String currency;

  /// الميزانية الشهرية بأصغر وحدة، أو null بلا ميزانية.
  final int? monthlyBudgetMinor;

  const ExpensesData({
    this.entries = const [],
    this.currency = '',
    this.monthlyBudgetMinor,
  });

  static const ExpensesData empty = ExpensesData();

  ExpensesData copyWith({
    List<ExpenseEntry>? entries,
    String? currency,
    int? monthlyBudgetMinor,
    bool clearBudget = false,
  }) => ExpensesData(
    entries: entries ?? this.entries,
    currency: currency ?? this.currency,
    monthlyBudgetMinor: clearBudget
        ? null
        : (monthlyBudgetMinor ?? this.monthlyBudgetMinor),
  );
}

class ExpensesStore {
  ExpensesStore._();

  static const String prefsKey = 'expenses_v1';
  static const String backupOptInKey = 'expenses_backup_optin';

  /// تذكير نهاية الشهر الاختياري (قرار جهاز لا يسافر في النسخة).
  static const String remindMonthEndKey = 'expenses_remind_month_end';

  static ExpensesData decode(String? raw) {
    if (raw == null || raw.isEmpty) return ExpensesData.empty;
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return ExpensesData.empty;
    }
    if (decoded is! Map) return ExpensesData.empty;
    final list = decoded['e'];
    final entries = <ExpenseEntry>[
      if (list is List)
        for (final item in list)
          if (ExpenseEntry.fromJson(item) case final entry?) entry,
    ]..sort((a, b) => b.dateMs.compareTo(a.dateMs));
    final currencyRaw = decoded['cur'];
    var currency = currencyRaw is String ? currencyRaw.trim() : '';
    if (currency.length > 8) currency = currency.substring(0, 8);
    final budget = decoded['b'];
    return ExpensesData(
      entries: entries,
      currency: currency,
      monthlyBudgetMinor:
          budget is int && budget > 0 && budget <= ExpenseEntry.maxAmountMinor
          ? budget
          : null,
    );
  }

  static String encode(ExpensesData data) => jsonEncode({
    'e': [for (final e in data.entries) e.toJson()],
    if (data.currency.isNotEmpty) 'cur': data.currency,
    if (data.monthlyBudgetMinor != null) 'b': data.monthlyBudgetMinor,
  });

  static Future<ExpensesData> load() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(prefsKey));
  }

  static Future<void> save(ExpensesData data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefsKey, encode(data));
  }
}

/// تحويل مبلغ مكتوب لأصغر وحدة: يفهم الأرقام العربية المشرقية
/// (٠-٩) والفارسية (۰-۹)، وفاصلة عشرية نقطة أو فاصلة، وفواصل
/// آلاف (، أو مسافة أو فاصلة بثلاث خانات بعدها). يرفض الصفر
/// والسالب والنص والكسور بأكثر من خانتين وفوق السقف.
int? parseAmountMinor(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return null;
  final buf = StringBuffer();
  for (final rune in s.runes) {
    if (rune >= 0x660 && rune <= 0x669) {
      buf.writeCharCode(0x30 + rune - 0x660);
    } else if (rune >= 0x6F0 && rune <= 0x6F9) {
      buf.writeCharCode(0x30 + rune - 0x6F0);
    } else {
      buf.writeCharCode(rune);
    }
  }
  s = buf.toString().replaceAll('٬', ',').replaceAll('٫', '.');
  s = s.replaceAll(RegExp(r'\s'), '');
  if (s.startsWith('+')) s = s.substring(1);
  if (s.isEmpty || s.startsWith('-')) return null;
  // فواصل آلاف: فاصلة تليها ثلاث خانات بالضبط ثم فاصلة/نقطة/نهاية.
  if (RegExp(r'^\d{1,3}(,\d{3})+(\.\d{1,2})?$').hasMatch(s)) {
    s = s.replaceAll(',', '');
  } else if (RegExp(r'^\d+,\d{1,2}$').hasMatch(s)) {
    s = s.replaceAll(',', '.');
  }
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(s)) return null;
  final parts = s.split('.');
  final whole = int.tryParse(parts[0]);
  if (whole == null) return null;
  final frac = parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0;
  final minor = whole * 100 + frac;
  if (minor <= 0 || minor > ExpenseEntry.maxAmountMinor) return null;
  return minor;
}

/// عرض مبلغ بأصغر وحدة: فواصل آلاف، وكسور فقط إن وُجدت.
/// الأرقام غربية في اللغتين كسائر شاشات التطبيق.
String formatAmountMinor(int minor) {
  final sign = minor < 0 ? '-' : '';
  final abs = minor.abs();
  final whole = (abs ~/ 100).toString();
  final grouped = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write(',');
    grouped.write(whole[i]);
  }
  final frac = abs % 100;
  if (frac == 0) return '$sign$grouped';
  return '$sign$grouped.${frac.toString().padLeft(2, '0')}';
}

/// ملخص شهر واحد: دخل ومصروف وصافٍ وتوزيع المصروف على الفئات.
class ExpensesMonthSummary {
  final int incomeMinor;
  final int expenseMinor;

  /// مصروف كل فئة في الشهر، تنازليًا بالمبلغ.
  final List<(ExpenseCategory, int)> expenseByCategory;

  const ExpensesMonthSummary({
    required this.incomeMinor,
    required this.expenseMinor,
    required this.expenseByCategory,
  });

  int get netMinor => incomeMinor - expenseMinor;
}

bool _inMonth(int dateMs, int year, int month) {
  final d = DateTime.fromMillisecondsSinceEpoch(dateMs);
  return d.year == year && d.month == month;
}

ExpensesMonthSummary summarizeMonth(
  List<ExpenseEntry> entries, {
  required int year,
  required int month,
}) {
  var income = 0;
  var expense = 0;
  final byCategory = <ExpenseCategory, int>{};
  for (final e in entries) {
    if (!_inMonth(e.dateMs, year, month)) continue;
    if (e.kind == ExpenseKind.income) {
      income += e.amountMinor;
    } else {
      expense += e.amountMinor;
      byCategory[e.category] = (byCategory[e.category] ?? 0) + e.amountMinor;
    }
  }
  final sorted = byCategory.entries.map((e) => (e.key, e.value)).toList()
    ..sort((a, b) => b.$2.compareTo(a.$2));
  return ExpensesMonthSummary(
    incomeMinor: income,
    expenseMinor: expense,
    expenseByCategory: sorted,
  );
}

/// صافي كل القيود المسجّلة (دخل ناقص مصروف) — مقترح الرصيد
/// النقدي لحاسبة الزكاة، يُعرض على المستخدم ليؤكّده أو يعدّله.
int expensesNetBalanceMinor(List<ExpenseEntry> entries) {
  var net = 0;
  for (final e in entries) {
    net += e.kind == ExpenseKind.income ? e.amountMinor : -e.amountMinor;
  }
  return net;
}

/// بحث القيود بالملاحظة (تطبيع عربي متسامح) أو اسم فئة يُمرَّر
/// من الشاشة بلغة الواجهة عبر [categoryLabel].
List<ExpenseEntry> searchExpenses(
  List<ExpenseEntry> entries,
  String query, {
  required String Function(ExpenseCategory) categoryLabel,
}) {
  if (query.trim().isEmpty) return entries;
  return entries
      .where(
        (e) =>
            arabicContains(e.note, query) ||
            arabicContains(categoryLabel(e.category), query),
      )
      .toList();
}

/// خطة تذكير نهاية الشهر: آخر يوم من الشهر الساعة ٢٠:٠٠ محليًا،
/// لأقرب شهرين قادمين (تُعاد جدولتها مع كل مزامنة إشعارات).
/// النص عام لا يحمل أي مبلغ أو قيد.
List<DateTime> expensesMonthEndReminderPlan({
  required bool enabled,
  required DateTime now,
}) {
  if (!enabled) return const [];
  final out = <DateTime>[];
  var year = now.year;
  var month = now.month;
  while (out.length < 2) {
    final lastDay = DateTime(year, month + 1, 0);
    final at = DateTime(year, month, lastDay.day, 20);
    if (at.isAfter(now)) out.add(at);
    month++;
    if (month > 12) {
      month = 1;
      year++;
    }
  }
  return out;
}
