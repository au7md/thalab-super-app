part of 'quick_utilities.dart';

/// جسد حاسبة العمر — الأداة الوحيدة الباقية في هذا الملف بعد
/// حذف أجساد محول الوحدات والإحداثيات (GIS) نهائيًا.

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

  /// حذف تاريخ الميلاد المحفوظ نهائيًا من الجهاز.
  Future<void> _deleteBirth() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('age_birth_date_ms');
    if (mounted) setState(() => _birth = null);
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
        if (b != null) ...[
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _deleteBirth,
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text(l10n.ageDeleteBirthDate),
            ),
          ),
        ],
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

