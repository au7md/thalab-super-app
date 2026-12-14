import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/expenses.dart';
import 'package:thalab_app/features/more/expenses_screen.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

ExpenseEntry entry({
  String id = 'e1',
  ExpenseKind kind = ExpenseKind.expense,
  int amountMinor = 15050,
  ExpenseCategory category = ExpenseCategory.food,
  String note = 'سوبر ماركت',
  DateTime? date,
}) =>
    ExpenseEntry(
      id: id,
      kind: kind,
      amountMinor: amountMinor,
      category: category,
      note: note,
      dateMs: (date ?? DateTime(2026, 12, 10)).millisecondsSinceEpoch,
    );

void main() {
  group('تحليل المبلغ وعرضه', () {
    test('عربي مشرقي وفواصل آلاف وفاصلة عشرية', () {
      expect(parseAmountMinor('150.50'), 15050);
      expect(parseAmountMinor('١٥٠٫٥٠'), 15050);
      expect(parseAmountMinor('1,500.25'), 150025);
      expect(parseAmountMinor('150,5'), 15050);
      expect(parseAmountMinor(' 200 '), 20000);
    });

    test('يرفض الصفر والسالب والنص وثلاث خانات عشرية وفوق السقف', () {
      expect(parseAmountMinor('0'), isNull);
      expect(parseAmountMinor('-5'), isNull);
      expect(parseAmountMinor('abc'), isNull);
      expect(parseAmountMinor('1.234'), isNull);
      expect(parseAmountMinor(''), isNull);
      expect(parseAmountMinor('99999999999'), isNull);
    });

    test('العرض بفواصل آلاف وكسور عند وجودها فقط', () {
      expect(formatAmountMinor(150050), '1,500.50');
      expect(formatAmountMinor(150000), '1,500');
      expect(formatAmountMinor(-505), '-5.05');
      expect(formatAmountMinor(5), '0.05');
    });
  });

  group('ترميز وفك متسامح', () {
    test('حمولة كاملة: قيود وعملة وميزانية', () {
      final data = ExpensesData(
        entries: [entry()],
        currency: 'ج.م',
        monthlyBudgetMinor: 500000,
      );
      final decoded = ExpensesStore.decode(ExpensesStore.encode(data));
      expect(decoded.entries.single.amountMinor, 15050);
      expect(decoded.entries.single.category, ExpenseCategory.food);
      expect(decoded.currency, 'ج.م');
      expect(decoded.monthlyBudgetMinor, 500000);
    });

    test('قيد مشوّه يُتخطى وحده وفئة مجهولة تصير أخرى', () {
      final decoded = ExpensesStore.decode(
        '{"e":[{"i":"x","a":-1,"d":5},'
        '{"i":"y","k":"in","a":100,"c":"nope","d":1767225600000}],'
        '"b":-3}',
      );
      expect(decoded.entries.single.id, 'y');
      expect(decoded.entries.single.kind, ExpenseKind.income);
      expect(decoded.entries.single.category, ExpenseCategory.other);
      expect(decoded.monthlyBudgetMinor, isNull);
      expect(ExpensesStore.decode('ليس json').entries, isEmpty);
      expect(ExpensesStore.decode(null).entries, isEmpty);
    });
  });

  group('ملخص الشهر والبحث والرصيد', () {
    final entries = [
      entry(id: 'a', amountMinor: 10000),
      entry(
        id: 'b',
        amountMinor: 5000,
        category: ExpenseCategory.transport,
        note: 'مترو',
      ),
      entry(
        id: 'c',
        kind: ExpenseKind.income,
        amountMinor: 300000,
        category: ExpenseCategory.salary,
        note: 'راتب',
      ),
      entry(id: 'd', amountMinor: 99900, date: DateTime(2026, 11, 30)),
    ];

    test('دخل ومصروف وصافٍ وتوزيع فئات تنازلي', () {
      final s = summarizeMonth(entries, year: 2026, month: 12);
      expect(s.incomeMinor, 300000);
      expect(s.expenseMinor, 15000);
      expect(s.netMinor, 285000);
      expect(s.expenseByCategory.first, (ExpenseCategory.food, 10000));
      expect(s.expenseByCategory.last, (ExpenseCategory.transport, 5000));
    });

    test('صافي كل القيود مقترح رصيد الزكاة', () {
      expect(expensesNetBalanceMinor(entries), 285000 - 99900);
      expect(expensesNetBalanceMinor(const []), 0);
    });

    test('بحث بالملاحظة بلا تشكيل وباسم الفئة', () {
      String label(ExpenseCategory c) =>
          c == ExpenseCategory.food ? 'طعام وشراب' : 'أخرى';
      expect(
        searchExpenses(entries, 'مترو', categoryLabel: label).single.id,
        'b',
      );
      expect(
        searchExpenses(entries, 'طعام', categoryLabel: label).length,
        2,
      );
      expect(searchExpenses(entries, '  ', categoryLabel: label).length, 4);
    });
  });

  group('تذكير نهاية الشهر', () {
    test('آخر يوم ٢٠:٠٠ لأقرب شهرين، وبعد موعده ينتقل للتالي', () {
      final plan = expensesMonthEndReminderPlan(
        enabled: true,
        now: DateTime(2026, 12, 14, 10),
      );
      expect(plan, [DateTime(2026, 12, 31, 20), DateTime(2027, 1, 31, 20)]);
      final after = expensesMonthEndReminderPlan(
        enabled: true,
        now: DateTime(2026, 12, 31, 21),
      );
      expect(after.first, DateTime(2027, 1, 31, 20));
      // فبراير سنة كبيسة وغير كبيسة.
      expect(
        expensesMonthEndReminderPlan(
          enabled: true,
          now: DateTime(2028, 2, 1),
        ).first,
        DateTime(2028, 2, 29, 20),
      );
      expect(
        expensesMonthEndReminderPlan(enabled: false, now: DateTime(2026)),
        isEmpty,
      );
    });
  });

  group('قرار النسخة: مالية حساسة مشفّرة فقط بموافقة صريحة', () {
    test('مستبعدة افتراضيًا ومن العادية، وتدخل المشفّرة بموافقة', () async {
      expect(isBackupSecretKey(ExpensesStore.prefsKey), isTrue);
      expect(isBackupSecretKey(ExpensesStore.backupOptInKey), isTrue);
      expect(isBackupSecretKey(ExpensesStore.remindMonthEndKey), isTrue);

      SharedPreferences.setMockInitialValues({
        ExpensesStore.prefsKey: '{"e":[],"cur":"EGP"}',
        ExpensesStore.backupOptInKey: true,
        ExpensesStore.remindMonthEndKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final plain = backupSnapshotPrefs(prefs);
      expect(plain, isNot(contains(ExpensesStore.prefsKey)));
      final encrypted =
          backupSnapshotPrefs(prefs, includeSensitiveOptIn: true);
      expect(encrypted, contains(ExpensesStore.prefsKey));
      expect(encrypted, isNot(contains(ExpensesStore.backupOptInKey)));
      expect(encrypted, isNot(contains(ExpensesStore.remindMonthEndKey)));
    });

    test('بلا موافقة لا تدخل حتى المشفّرة، والعادية لا تزرعها', () async {
      SharedPreferences.setMockInitialValues({
        ExpensesStore.prefsKey: '{"e":[]}',
      });
      var prefs = await SharedPreferences.getInstance();
      expect(
        backupSnapshotPrefs(prefs, includeSensitiveOptIn: true),
        isNot(contains(ExpensesStore.prefsKey)),
      );

      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      await restoreBackupPrefs(prefs, {
        ExpensesStore.prefsKey: '{"e":[],"cur":"مزروع"}',
        ExpensesStore.backupOptInKey: true,
      });
      expect(prefs.getString(ExpensesStore.prefsKey), isNull);
      expect(prefs.getBool(ExpensesStore.backupOptInKey), isNull);
      await restoreBackupPrefs(
        prefs,
        {ExpensesStore.prefsKey: '{"e":[],"cur":"EGP"}'},
        allowSensitive: true,
      );
      expect(prefs.getString(ExpensesStore.prefsKey), contains('EGP'));
      expect(prefs.getBool(ExpensesStore.backupOptInKey), isNull);
    });
  });

  group('اكتشاف وبحث', () {
    test('في السجل ويُبحث بالعربية والإنجليزية', () {
      final tool = MoreRegistry.byId('expenses');
      expect(tool, isNotNull);
      expect(tool!.matches('مصروفاتي'), isTrue);
      expect(tool.matches('ميزانية'), isTrue);
      expect(tool.matches('budget'), isTrue);
      expect(tool.matches('expense tracker'), isTrue);
    });
  });

  group('شاشة بلغتين', () {
    Future<void> pump(WidgetTester tester, Locale locale) async {
      final now = DateTime.now();
      SharedPreferences.setMockInitialValues({
        ExpensesStore.prefsKey: ExpensesStore.encode(
          ExpensesData(
            entries: [
              entry(date: DateTime(now.year, now.month, 2)),
              entry(
                id: 'salary',
                kind: ExpenseKind.income,
                amountMinor: 300000,
                category: ExpenseCategory.salary,
                note: 'راتب الشهر',
                date: DateTime(now.year, now.month, 1),
              ),
            ],
            currency: 'EGP',
            monthlyBudgetMinor: 100000,
          ),
        ),
      });
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const ExpensesScreen(),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('عربي: ملخص وقيود وصدق لا ربط بنكي', (tester) async {
      await pump(tester, const Locale('ar'));
      expect(find.text('مصروفاتي'), findsWidgets);
      expect(find.textContaining('لا ربط بنكي'), findsOneWidget);
      expect(find.text('سوبر ماركت'), findsOneWidget);
      expect(find.textContaining('3,000 EGP'), findsWidgets);
    });

    testWidgets('إنجليزي: عناوين موطّنة', (tester) async {
      await pump(tester, const Locale('en'));
      expect(find.text('My Expenses'), findsWidgets);
      expect(find.text('Month income'), findsOneWidget);
      expect(find.text('New entry'), findsWidgets);
    });

    testWidgets('إضافة قيد من الورقة تُحفظ وتظهر', (tester) async {
      await pump(tester, const Locale('ar'));
      await tester.tap(find.text('قيد جديد').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'المبلغ (EGP)'),
        '٢٥٫٥٠',
      );
      await tester.ensureVisible(find.text('حفظ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      // مؤقّت التخلص من متحكمات الورقة بعد حركة إغلاقها.
      await tester.pump(const Duration(milliseconds: 500));
      final data = await ExpensesStore.load();
      expect(
        data.entries.any((e) => e.amountMinor == 2550),
        isTrue,
      );
    });
  });
}
