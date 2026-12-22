part of 'notifications_hub_screen.dart';

// جزء من نفس مكتبة notifications_hub_screen.dart، فالدوال دي أعضاء في
// _NotificationsHubScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تبويب الأذكار: بطاقة مستقلة لكل ذكر بنفس أسلوب الصلوات،
/// وحبة الوقت بجوار كل مفتاح. سطر التذكير نفسه يخدم أقسام
/// «المزيد» المجمّعة. المنطق والمفاتيح كما هي تمامًا.

extension _NotificationsHubReminders on _NotificationsHubScreenState {
  /// سطر تذكير هادئ: أيقونة، الاسم ووصفه، ثم حبة الوقت
  /// بجوار المفتاح مباشرة — تغيير الوقت من مكانه بلا دخول
  /// لشاشة ثانية. [standalone] يجعله بطاقة مستقلة كاملة
  /// (أذكار اليوم، بنفس أسلوب بطاقات الصلوات)، وبدونه يبقى
  /// سطرًا داخل بطاقة مجموعة (أقسام تبويب «المزيد»). الوصف
  /// الفارغ لا يُرسم؛ الوقت في حبته وحدها لا مكررًا.
  /// الموقوف يخفت بصريًا لكن حبة وقته تبقى قابلة للضغط
  /// فيفعّله اختيار وقت جديد كما كان.
  Widget _reminderTile({
    required AppLocalizations l10n,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
    String? timeLabel,
    VoidCallback? onTimeTap,
    bool reminderSemantics = true,
    bool standalone = false,

    /// سطر إشعار فعلي (الافتراضي) تُبوَّب قيمته وتفعيله بإذن
    /// أندرويد؛ سطرا الهدوء/الصامت ليسا إشعارًا بذاتهما فبلا بوابة.
    bool notificationSwitch = true,
  }) {
    final accent = ThalabPalette.accent(context);
    final readable = ThalabPalette.readable(context, accent);
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Opacity(
          opacity: value ? 1 : 0.55,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: value ? 0.12 : 0.06),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: readable, size: 19),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Opacity(
            opacity: value ? 1 : 0.6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    height: 1.35,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.5,
                      color: thalabMuted(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        if (timeLabel != null)
          Semantics(
            button: true,
            label: l10n.notifChangeTimeTooltip(title),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: onTimeTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent.withValues(
                    alpha: value ? 0.10 : 0.05,
                  ),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: accent.withValues(
                      alpha: value ? 0.22 : 0.10,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 15,
                      color: value ? readable : thalabMuted(context),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      timeLabel,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        fontWeight: FontWeight.w900,
                        color:
                            value ? readable : thalabMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        _labelledSwitch(
          label: reminderSemantics
              ? l10n.notifReminderSemantics(title)
              : title,
          value: value,
          onChanged: onChanged,
          notification: notificationSwitch,
        ),
      ],
    );
    if (standalone) {
      return _card(
        bottomMargin: 10,
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 8,
        ),
        child: row,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: row,
    );
  }

  Widget _adhkarTab(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(l10n.notifAdhkarSection, l10n.notifTapTimeChange),
        // كل ذكر بطاقته المستقلة بنفس أسلوب بطاقات الصلوات؛
        // الوقت في حبته بجوار المفتاح فقط، لا مكررًا في
        // الوصف. تذكير رمضان ليس هنا: مكانه تبويب «المزيد»
        // ضمن «تنبيهات أخرى».
        _reminderTile(
          l10n: l10n,
          standalone: true,
          title: l10n.notifMorning,
          subtitle: '',
          icon: Icons.wb_sunny_outlined,
          value: _azkarMorning,
          timeLabel: _timeLabel(l10n, _mH, _mM),
          onChanged: (v) {
            setState(() => _azkarMorning = v);
            _save('notif_azkar_morning', v);
          },
          onTimeTap: () async {
            final picked = await _pickTime(
              'notif_morning_hour',
              'notif_morning_min',
              _mH,
              _mM,
              (h, m) {
                _mH = h;
                _mM = m;
              },
            );
            if (picked && await _gateAutoEnable(_azkarMorning)) {
              setState(() => _azkarMorning = true);
              await _save('notif_azkar_morning', true);
            }
          },
        ),
        _reminderTile(
          l10n: l10n,
          standalone: true,
          title: l10n.notifEvening,
          subtitle: '',
          icon: Icons.nights_stay_outlined,
          value: _azkarEvening,
          timeLabel: _timeLabel(l10n, _eH, _eM),
          onChanged: (v) {
            setState(() => _azkarEvening = v);
            _save('notif_azkar_evening', v);
          },
          onTimeTap: () async {
            final picked = await _pickTime(
              'notif_evening_hour',
              'notif_evening_min',
              _eH,
              _eM,
              (h, m) {
                _eH = h;
                _eM = m;
              },
            );
            if (picked && await _gateAutoEnable(_azkarEvening)) {
              setState(() => _azkarEvening = true);
              await _save('notif_azkar_evening', true);
            }
          },
        ),
        _reminderTile(
          l10n: l10n,
          standalone: true,
          title: l10n.notifAfterPrayer,
          subtitle: l10n.notifAfterPrayerSub('$_afterPrayerMins'),
          icon: Icons.self_improvement_rounded,
          value: _afterPrayer,
          timeLabel: l10n.notifChipAfter('$_afterPrayerMins'),
          onChanged: (v) {
            setState(() => _afterPrayer = v);
            _save('notif_after_prayer', v);
          },
          onTimeTap: () async {
            final chosen = await _popupChoice<int>(
              title: l10n.notifAfterPrayerMinsTitle,
              subtitle: l10n.notifAfterPrayer,
              options: [
                for (final v in _afterPrayerOptions)
                  (v, l10n.notifChipAfter('$v'), ''),
              ],
              selected: _afterPrayerMins,
            );
            if (chosen != null) {
              // الدقائق تُحفظ دائمًا؛ التفعيل وحده ببوابة الإذن.
              final enable = await _gateAutoEnable(_afterPrayer);
              if (!mounted) return;
              setState(() {
                _afterPrayerMins = chosen;
                if (enable) _afterPrayer = true;
              });
              await _save('notif_after_prayer_mins', chosen, resync: false);
              if (enable) await _save('notif_after_prayer', true);
            }
          },
        ),
        _reminderTile(
          l10n: l10n,
          standalone: true,
          title: l10n.notifSleep,
          subtitle: '',
          icon: Icons.dark_mode_outlined,
          value: _azkarSleep,
          timeLabel: _timeLabel(l10n, _sH, _sM),
          onChanged: (v) {
            setState(() => _azkarSleep = v);
            _save('notif_azkar_sleep', v);
          },
          onTimeTap: () async {
            final picked = await _pickTime(
              'notif_sleep_hour',
              'notif_sleep_min',
              _sH,
              _sM,
              (h, m) {
                _sH = h;
                _sM = m;
              },
            );
            if (picked && await _gateAutoEnable(_azkarSleep)) {
              setState(() => _azkarSleep = true);
              await _save('notif_azkar_sleep', true);
            }
          },
        ),
        _reminderTile(
          l10n: l10n,
          standalone: true,
          title: l10n.notifDailyDhikr,
          subtitle: l10n.notifDailyDhikrSub,
          icon: Icons.favorite_rounded,
          value: _dailyDhikr,
          timeLabel: _timeLabel(l10n, _dhikrH, _dhikrM),
          onChanged: (v) {
            setState(() => _dailyDhikr = v);
            _save('notif_daily_dhikr', v);
          },
          onTimeTap: () async {
            final picked = await _pickTime(
              'notif_daily_dhikr_hour',
              'notif_daily_dhikr_min',
              _dhikrH,
              _dhikrM,
              (h, m) {
                _dhikrH = h;
                _dhikrM = m;
              },
            );
            if (picked && await _gateAutoEnable(_dailyDhikr)) {
              setState(() => _dailyDhikr = true);
              await _save('notif_daily_dhikr', true);
            }
          },
        ),
        _reminderTile(
          l10n: l10n,
          standalone: true,
          title: l10n.notifWird,
          subtitle: '',
          icon: Icons.menu_book_rounded,
          value: _wird,
          timeLabel: _timeLabel(l10n, _wH, _wM),
          onChanged: (v) {
            setState(() => _wird = v);
            _save('notif_quran_wird', v);
          },
          onTimeTap: () async {
            final picked = await _pickTime(
              'notif_wird_hour',
              'notif_wird_min',
              _wH,
              _wM,
              (h, m) {
                _wH = h;
                _wM = m;
              },
            );
            if (picked && await _gateAutoEnable(_wird)) {
              setState(() => _wird = true);
              await _save('notif_quran_wird', true);
            }
          },
        ),
        const SizedBox(height: 4),
        Text(
          l10n.notifAdhkarHint,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            height: 1.6,
            color: thalabMuted(context),
          ),
        ),
      ],
    );
  }
}
