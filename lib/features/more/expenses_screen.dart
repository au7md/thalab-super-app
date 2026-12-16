// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/expenses.dart';
import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/locale_format.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'utilities/quick_utilities.dart';
import '../../core/design/thalab_design.dart';

/// شاشة «مصروفاتي» (Mo1): قيود مصروف/دخل بفئات برموز ثابتة،
/// ملخص شهري وميزانية، بحث بالملاحظة والفئة، عملة واحدة يختارها
/// المستخدم بلا تحويل، تذكير نهاية شهر اختياري بنص عام، موافقة
/// صريحة على دخول النسخة المشفّرة فقط، واقتراح صريح كل مرة
/// لصافي الرصيد في حاسبة الزكاة. لا ربط بنكي ولا أسعار صرف.
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  ExpensesData _data = ExpensesData.empty;
  bool _loading = true;
  bool _backupOptIn = false;
  bool _remindMonthEnd = false;
  late int _year;
  late int _month;
  String _query = '';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final data = await ExpensesStore.load();
    if (!mounted) return;
    setState(() {
      _data = data;
      _backupOptIn = prefs.getBool(ExpensesStore.backupOptInKey) ?? false;
      _remindMonthEnd = prefs.getBool(ExpensesStore.remindMonthEndKey) ?? false;
      _loading = false;
    });
  }

  Future<void> _save(ExpensesData data) async {
    await ExpensesStore.save(data);
    if (mounted) setState(() => _data = data);
  }

  String _money(int minor) {
    final amount = formatAmountMinor(minor);
    return _data.currency.isEmpty ? amount : '$amount ${_data.currency}';
  }

  String _categoryLabel(AppLocalizations l10n, ExpenseCategory c) =>
      switch (c) {
        ExpenseCategory.food => l10n.expensesCatFood,
        ExpenseCategory.transport => l10n.expensesCatTransport,
        ExpenseCategory.home => l10n.expensesCatHome,
        ExpenseCategory.bills => l10n.expensesCatBills,
        ExpenseCategory.health => l10n.expensesCatHealth,
        ExpenseCategory.education => l10n.expensesCatEducation,
        ExpenseCategory.family => l10n.expensesCatFamily,
        ExpenseCategory.charity => l10n.expensesCatCharity,
        ExpenseCategory.shopping => l10n.expensesCatShopping,
        ExpenseCategory.salary => l10n.expensesCatSalary,
        ExpenseCategory.business => l10n.expensesCatBusiness,
        ExpenseCategory.gift => l10n.expensesCatGift,
        ExpenseCategory.other => l10n.expensesCatOther,
      };

  IconData _categoryIcon(ExpenseCategory c) => switch (c) {
        ExpenseCategory.food => Icons.restaurant_rounded,
        ExpenseCategory.transport => Icons.directions_car_rounded,
        ExpenseCategory.home => Icons.home_rounded,
        ExpenseCategory.bills => Icons.receipt_long_rounded,
        ExpenseCategory.health => Icons.health_and_safety_rounded,
        ExpenseCategory.education => Icons.school_rounded,
        ExpenseCategory.family => Icons.family_restroom_rounded,
        ExpenseCategory.charity => Icons.volunteer_activism_rounded,
        ExpenseCategory.shopping => Icons.shopping_bag_rounded,
        ExpenseCategory.salary => Icons.payments_rounded,
        ExpenseCategory.business => Icons.work_rounded,
        ExpenseCategory.gift => Icons.card_giftcard_rounded,
        ExpenseCategory.other => Icons.category_rounded,
      };

  void _shiftMonth(int delta) {
    final d = DateTime(_year, _month + delta);
    setState(() {
      _year = d.year;
      _month = d.month;
    });
    Haptics.selectionClick();
  }

  Future<void> _editSheet({ExpenseEntry? existing}) async {
    final l10n = AppLocalizations.of(context);
    final amountCtl = TextEditingController(
      text: existing == null
          ? ''
          : formatAmountMinor(existing.amountMinor).replaceAll(',', ''),
    );
    final noteCtl = TextEditingController(text: existing?.note ?? '');
    var kind = existing?.kind ?? ExpenseKind.expense;
    var category = existing?.category ?? ExpenseCategory.food;
    var date = existing == null
        ? DateTime.now()
        : DateTime.fromMillisecondsSinceEpoch(existing.dateMs);
    String? error;
    DateTime? savedDate;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            20,
            22,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null ? l10n.expensesAdd : l10n.expensesEdit,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 14),
                SegmentedButton<ExpenseKind>(
                  segments: [
                    ButtonSegment(
                      value: ExpenseKind.expense,
                      icon: const Icon(Icons.arrow_upward_rounded),
                      label: Text(l10n.expensesKindExpense),
                    ),
                    ButtonSegment(
                      value: ExpenseKind.income,
                      icon: const Icon(Icons.arrow_downward_rounded),
                      label: Text(l10n.expensesKindIncome),
                    ),
                  ],
                  selected: {kind},
                  onSelectionChanged: (s) => setSheet(() {
                    kind = s.first;
                    if (!ExpenseCategory.forKind(kind).contains(category)) {
                      category = ExpenseCategory.forKind(kind).first;
                    }
                  }),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: amountCtl,
                  autofocus: existing == null,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'[0-9٠-٩۰-۹.,٫٬\s]'),
                    ),
                  ],
                  decoration: InputDecoration(
                    labelText: _data.currency.isEmpty
                        ? l10n.expensesAmountLabel
                        : '${l10n.expensesAmountLabel} (${_data.currency})',
                    hintText: l10n.expensesAmountHint,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.expensesCategoryLabel,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in ExpenseCategory.forKind(kind))
                      ChoiceChip(
                        avatar: Icon(_categoryIcon(c), size: 18),
                        label: Text(_categoryLabel(l10n, c)),
                        selected: category == c,
                        onSelected: (_) => setSheet(() => category = c),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: noteCtl,
                  maxLength: ExpenseEntry.maxNoteLength,
                  decoration: InputDecoration(
                    labelText: l10n.expensesNoteLabel,
                    hintText: l10n.expensesNoteHint,
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_month_rounded),
                  title: Text(l10n.expensesDateLabel),
                  subtitle: Text(
                    '${date.day} ${LocaleFormat.monthName(l10n, date.month)} ${date.year}',
                  ),
                  trailing: const Icon(Icons.edit_calendar_rounded),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setSheet(() => date = picked);
                  },
                ),
                if (error != null) ...[
                  const SizedBox(height: 6),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ThalabTheme.foxOrange,
                      foregroundColor: ThalabTheme.onAccent,
                      minimumSize: const Size(0, 50),
                    ),
                    onPressed: () async {
                      final minor = parseAmountMinor(amountCtl.text);
                      if (minor == null) {
                        setSheet(() => error = l10n.expensesAmountInvalid);
                        return;
                      }
                      final entry = ExpenseEntry(
                        id: existing?.id ??
                            'exp_${DateTime.now().microsecondsSinceEpoch}',
                        kind: kind,
                        amountMinor: minor,
                        category: category,
                        note: noteCtl.text.trim(),
                        dateMs: DateTime(
                          date.year,
                          date.month,
                          date.day,
                        ).millisecondsSinceEpoch,
                      );
                      final entries = [
                        for (final e in _data.entries)
                          if (e.id != entry.id) e,
                        entry,
                      ]..sort((a, b) => b.dateMs.compareTo(a.dateMs));
                      savedDate = date;
                      await _save(_data.copyWith(entries: entries));
                      if (sheetContext.mounted) {
                        Navigator.pop(sheetContext, true);
                      }
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: Text(l10n.commonSave),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // التخلص بعد حركة إغلاق الورقة: فورًا كان يرمي
    // «controller used after disposed» أثناء الخروج.
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      amountCtl.dispose();
      noteCtl.dispose();
    });
    if (saved == true && mounted) {
      Haptics.selectionClick();
      // القيد قد يكون في شهر آخر اختاره المستخدم: انتقل لشهره حتى يراه.
      final d = savedDate;
      if (d != null && (d.year != _year || d.month != _month)) {
        setState(() {
          _year = d.year;
          _month = d.month;
        });
      }
    }
  }

  Future<void> _deleteEntry(ExpenseEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.expensesDeleteConfirmTitle),
        content: Text(l10n.expensesDeleteConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _save(
      _data.copyWith(
        entries: _data.entries.where((e) => e.id != entry.id).toList(),
      ),
    );
  }

  Future<void> _budgetSheet() async {
    final l10n = AppLocalizations.of(context);
    final ctl = TextEditingController(
      text: _data.monthlyBudgetMinor == null
          ? ''
          : formatAmountMinor(_data.monthlyBudgetMinor!).replaceAll(',', ''),
    );
    String? error;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            20,
            22,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.expensesBudgetLabel,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: ctl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: _data.currency.isEmpty
                      ? l10n.expensesAmountLabel
                      : '${l10n.expensesAmountLabel} (${_data.currency})',
                  hintText: l10n.expensesAmountHint,
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 6),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ThalabTheme.foxOrange,
                        foregroundColor: ThalabTheme.onAccent,
                        minimumSize: const Size(0, 50),
                      ),
                      onPressed: () async {
                        if (ctl.text.trim().isEmpty) {
                          await _save(_data.copyWith(clearBudget: true));
                        } else {
                          final minor = parseAmountMinor(ctl.text);
                          if (minor == null) {
                            setSheet(() => error = l10n.expensesAmountInvalid);
                            return;
                          }
                          await _save(
                            _data.copyWith(monthlyBudgetMinor: minor),
                          );
                        }
                        if (sheetContext.mounted) {
                          Navigator.pop(sheetContext);
                        }
                      },
                      child: Text(l10n.commonSave),
                    ),
                  ),
                  if (_data.monthlyBudgetMinor != null) ...[
                    const SizedBox(width: 10),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                      ),
                      onPressed: () async {
                        await _save(_data.copyWith(clearBudget: true));
                        if (sheetContext.mounted) {
                          Navigator.pop(sheetContext);
                        }
                      },
                      child: Text(l10n.commonDelete),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
    Future<void>.delayed(
      const Duration(milliseconds: 400),
      ctl.dispose,
    );
  }

  Future<void> _currencySheet() async {
    final l10n = AppLocalizations.of(context);
    final ctl = TextEditingController(text: _data.currency);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
          22,
          20,
          22,
          24 + MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.expensesCurrencyLabel,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.expensesCurrencyNote,
              style: TextStyle(color: thalabMuted(context)),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: ctl,
              autofocus: true,
              maxLength: 8,
              decoration: InputDecoration(
                labelText: l10n.expensesCurrencyLabel,
                hintText: l10n.expensesCurrencyHint,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ThalabTheme.foxOrange,
                  foregroundColor: ThalabTheme.onAccent,
                  minimumSize: const Size(0, 50),
                ),
                onPressed: () async {
                  await _save(_data.copyWith(currency: ctl.text.trim()));
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                },
                child: Text(l10n.commonSave),
              ),
            ),
          ],
        ),
      ),
    );
    Future<void>.delayed(
      const Duration(milliseconds: 400),
      ctl.dispose,
    );
  }

  Future<void> _suggestZakatBalance() async {
    final l10n = AppLocalizations.of(context);
    final net = expensesNetBalanceMinor(_data.entries);
    if (net <= 0) {
      thalabToast(context, l10n.expensesZakatNoBalance);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.expensesZakatConfirmTitle),
        content: Text(l10n.expensesZakatConfirmBody(_money(net))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.expensesZakatConfirmAction),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    QuickUtilitiesSheet.showZakatCalculator(
      context,
      initialCashText: formatAmountMinor(net).replaceAll(',', ''),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final summary = summarizeMonth(_data.entries, year: _year, month: _month);
    final monthEntries = _data.entries.where((e) {
      final d = DateTime.fromMillisecondsSinceEpoch(e.dateMs);
      return d.year == _year && d.month == _month;
    }).toList();
    final visible = searchExpenses(
      monthEntries,
      _query,
      categoryLabel: (c) => _categoryLabel(l10n, c),
    );
    final budget = _data.monthlyBudgetMinor;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.expensesTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editSheet(),
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.expensesAdd),
      ),
      body: _loading
          ? const ThalabLoading()
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
              children: [
                Text(
                  l10n.expensesHonestNote,
                  style: TextStyle(color: thalabMuted(context)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    IconButton(
                      tooltip: l10n.expensesPrevMonth,
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: () => _shiftMonth(-1),
                    ),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          '${LocaleFormat.monthName(l10n, _month)} $_year',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.expensesNextMonth,
                      icon: const Icon(Icons.arrow_forward_rounded),
                      onPressed: () => _shiftMonth(1),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            _totalCell(
                              l10n.expensesIncomeTotal,
                              _money(summary.incomeMinor),
                              Icons.arrow_downward_rounded,
                            ),
                            _totalCell(
                              l10n.expensesExpenseTotal,
                              _money(summary.expenseMinor),
                              Icons.arrow_upward_rounded,
                            ),
                            _totalCell(
                              l10n.expensesNetTotal,
                              _money(summary.netMinor),
                              Icons.balance_rounded,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (budget == null)
                          Row(
                            children: [
                              Expanded(child: Text(l10n.expensesBudgetNone)),
                              TextButton(
                                onPressed: _budgetSheet,
                                child: Text(l10n.expensesBudgetSet),
                              ),
                            ],
                          )
                        else ...[
                          Semantics(
                            label: l10n.expensesBudgetSemantic(
                              _money(summary.expenseMinor),
                              _money(budget),
                            ),
                            child: LinearProgressIndicator(
                              value: budget == 0
                                  ? 0
                                  : (summary.expenseMinor / budget).clamp(
                                      0.0,
                                      1.0,
                                    ),
                              minHeight: 10,
                              borderRadius: BorderRadius.circular(6),
                              color: summary.expenseMinor > budget
                                  ? Theme.of(context).colorScheme.error
                                  : ThalabTheme.foxOrange,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  summary.expenseMinor > budget
                                      ? l10n.expensesBudgetOver(
                                          _money(summary.expenseMinor - budget),
                                        )
                                      : l10n.expensesBudgetRemaining(
                                          _money(budget - summary.expenseMinor),
                                        ),
                                ),
                              ),
                              TextButton(
                                onPressed: _budgetSheet,
                                child: Text(l10n.expensesBudgetLabel),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (summary.expenseByCategory.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    l10n.expensesByCategoryTitle,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final (category, amount) in summary.expenseByCategory)
                    _categoryBar(l10n, category, amount, summary.expenseMinor),
                ],
                const SizedBox(height: 18),
                TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: l10n.expensesSearchHint,
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: l10n.gallerySearchClear,
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => setState(() {
                              _query = '';
                              _searchCtrl.clear();
                            }),
                          ),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 14),
                if (monthEntries.isEmpty)
                  FoxEmptyState(
                    mood: FoxMood.happy,
                    title: l10n.expensesEmptyTitle,
                    subtitle: l10n.expensesEmptyBody,
                    action: ElevatedButton.icon(
                      onPressed: () => _editSheet(),
                      icon: const Icon(Icons.add_rounded),
                      label: Text(l10n.expensesAdd),
                    ),
                  )
                else if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      l10n.expensesSearchEmpty,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: thalabMuted(context)),
                    ),
                  )
                else
                  for (final entry in visible) _entryTile(l10n, entry),
                const SizedBox(height: 18),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.currency_exchange_rounded),
                  title: Text(l10n.expensesCurrencyLabel),
                  subtitle: Text(
                    _data.currency.isEmpty
                        ? l10n.expensesCurrencyHint
                        : _data.currency,
                  ),
                  trailing: const Icon(Icons.edit_rounded),
                  onTap: _currencySheet,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.volunteer_activism_rounded),
                  title: Text(l10n.expensesZakatButton),
                  trailing: const Icon(Icons.arrow_forward_rounded),
                  onTap: _suggestZakatBalance,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.expensesRemindTitle),
                  subtitle: Text(l10n.expensesRemindSubtitle),
                  value: _remindMonthEnd,
                  onChanged: (v) async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool(ExpensesStore.remindMonthEndKey, v);
                    if (!mounted) return;
                    setState(() => _remindMonthEnd = v);
                    RafiqNotificationsService.instance
                        .requestResyncFromSavedLocation();
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.expensesBackupTitle),
                  subtitle: Text(l10n.expensesBackupSubtitle),
                  value: _backupOptIn,
                  onChanged: (v) async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool(ExpensesStore.backupOptInKey, v);
                    if (mounted) setState(() => _backupOptIn = v);
                  },
                ),
              ],
            ),
    );
  }

  Widget _totalCell(String label, String value, IconData icon) => Expanded(
        child: Semantics(
          label: '$label: $value',
          child: ExcludeSemantics(
            child: Column(
              children: [
                Icon(icon, size: 20, color: ThalabTheme.foxOrange),
                const SizedBox(height: 6),
                Text(
                  value,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: thalabMuted(context)),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _categoryBar(
    AppLocalizations l10n,
    ExpenseCategory category,
    int amount,
    int totalExpense,
  ) {
    final label = _categoryLabel(l10n, category);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        label: '$label: ${_money(amount)}',
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    _categoryIcon(category),
                    size: 18,
                    color: ThalabTheme.foxOrange,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(label)),
                  Text(
                    _money(amount),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: totalExpense == 0
                    ? 0
                    : (amount / totalExpense).clamp(0.0, 1.0),
                minHeight: 8,
                borderRadius: BorderRadius.circular(5),
                color: ThalabTheme.foxOrange,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _entryTile(AppLocalizations l10n, ExpenseEntry entry) {
    final d = DateTime.fromMillisecondsSinceEpoch(entry.dateMs);
    final income = entry.kind == ExpenseKind.income;
    final title = entry.note.isNotEmpty
        ? entry.note
        : _categoryLabel(l10n, entry.category);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: ThalabTheme.foxOrange.withValues(alpha: 0.14),
          child: Icon(
            _categoryIcon(entry.category),
            color: ThalabTheme.foxOrange,
          ),
        ),
        title: Text(title),
        subtitle: Text(
          '${_categoryLabel(l10n, entry.category)} • '
          '${d.day} ${LocaleFormat.monthName(l10n, d.month)} ${d.year}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${income ? '+' : '-'}${_money(entry.amountMinor)}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: income
                    ? MoreSunny.sageDeep
                    : Theme.of(context).colorScheme.error,
              ),
            ),
            IconButton(
              tooltip: l10n.commonDelete,
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => _deleteEntry(entry),
            ),
          ],
        ),
        onTap: () => _editSheet(existing: entry),
      ),
    );
  }
}
