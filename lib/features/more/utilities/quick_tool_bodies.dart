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
  bool _reminder = false;
  TimeOfDay _reminderTime = const TimeOfDay(
    hour: BirthdayReminder.defaultHour,
    minute: 0,
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt('age_birth_date_ms');
    if (ms == null) return;
    final birth = DateTime.fromMillisecondsSinceEpoch(ms);
    // قيمة تالفة/مستقبلية (ساعة تغيّرت أو نسخة معدّلة): لا تُعرض
    // ولا تبقى محفوظة لتعيد إنتاج عمر سالب كل مرة.
    if (birth.isAfter(DateTime.now()) || birth.year < 1900) {
      await prefs.remove('age_birth_date_ms');
      return;
    }
    if (mounted) {
      setState(() {
        _birth = birth;
        _reminder = BirthdayReminder.enabled(prefs);
        _reminderTime = TimeOfDay(
          hour: BirthdayReminder.hour(prefs),
          minute: BirthdayReminder.minute(prefs),
        );
      });
    }
  }

  /// حذف تاريخ الميلاد المحفوظ نهائيًا من الجهاز.
  Future<void> _deleteBirth() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('age_birth_date_ms');
    await RafiqNotificationsService.instance.syncBirthdayReminder();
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
    await RafiqNotificationsService.instance.syncBirthdayReminder();
    if (mounted) setState(() => _birth = picked);
  }

  Future<void> _toggleReminder(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(BirthdayReminder.enabledKey, value);
    if (mounted) setState(() => _reminder = value);
    if (value) {
      // إذن الإشعارات عند التفعيل فقط، لا عند فتح الشاشة.
      await RafiqNotificationsService.instance.requestPermissionsFromUi();
    }
    await RafiqNotificationsService.instance.syncBirthdayReminder();
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (picked == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(BirthdayReminder.hourKey, picked.hour);
    await prefs.setInt(BirthdayReminder.minuteKey, picked.minute);
    if (mounted) setState(() => _reminderTime = picked);
    await RafiqNotificationsService.instance.syncBirthdayReminder();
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
      final totalDays = math.max(0, calendarDaysBetween(birthDay, today));
      final left = calendarDaysBetween(today, nextBirthday(b, today));
      final summary = l10n.ageSummary(
        age.years,
        age.months,
        age.days,
        totalDays,
      );

      card = Column(
        children: [
          ToolGradientCard(
            title: l10n.ageNowTitle,
            value: l10n.ageValue(age.years, age.months, age.days),
            sub: l10n.ageSub(totalDays, totalDays ~/ 7, totalDays * 24),
            copyText: summary,
            accent: MoreCornerColors.age,
          ),
          moreCornerGap,
          Row(
            children: [
              Expanded(
                child: _miniInfo(
                  context,
                  Icons.celebration_rounded,
                  l10n.ageNextBirthday,
                  left == 0
                      ? l10n.ageBirthdayToday
                      : l10n.ageBirthdayInDays(left),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _miniInfo(
                  context,
                  Icons.calendar_month_rounded,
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
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoreCornerCard(
          icon: QuickUtilitiesSheet.ageIcon,
          accent: MoreCornerColors.age,
          title: l10n.ageBirthDate,
          subtitle: b == null
              ? l10n.ageTapToPick
              : '${b.year}/${b.month.toString().padLeft(2, '0')}/${b.day.toString().padLeft(2, '0')}',
          onTap: _pick,
        ),
        if (b != null) ...[
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _deleteBirth,
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text(l10n.ageDeleteBirthDate),
            ),
          ),
        ],
        if (b != null) ...[
          moreCornerGap,
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 14),
            decoration: moreCornerCardDecoration(
              context,
              accent: MoreCornerColors.age,
            ),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.cake_rounded),
                  title: Text(l10n.ageBirthdayReminder),
                  subtitle: Text(l10n.ageBirthdayReminderSub),
                  value: _reminder,
                  onChanged: _toggleReminder,
                ),
                if (_reminder)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.schedule_rounded),
                    title: Text(l10n.ageBirthdayReminderTime),
                    trailing: Text(_reminderTime.format(context)),
                    onTap: _pickReminderTime,
                  ),
              ],
            ),
          ),
        ],
        moreCornerGap,
        card,
      ],
    );
  }

  Widget _miniInfo(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: moreCornerCardDecoration(
        context,
        accent: MoreCornerColors.age,
      ),
      child: Column(
        children: [
          MoreCornerIcon(icon: icon, accent: MoreCornerColors.age, size: 38),
          const SizedBox(height: 8),
          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: ThalabType.heavy,
              fontSize: ThalabType.bodyLg,
              color: ThalabPalette.readable(context, MoreCornerColors.age),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: ThalabType.captionLg,
              color: ThalabPalette.muted(context),
            ),
          ),
        ],
      ),
    );
  }
}
