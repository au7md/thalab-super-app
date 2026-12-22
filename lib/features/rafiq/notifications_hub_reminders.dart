part of 'notifications_hub_screen.dart';

// جزء من نفس مكتبة notifications_hub_screen.dart، فالدوال دي أعضاء في
// _NotificationsHubScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تبويب الأذكار والتذكيرات اليومية وسطورها.
/// اتقصّ من notifications_hub_screen.dart زي ما هو، بلا أي تغيير.

extension _NotificationsHubReminders on _NotificationsHubScreenState {
  /// سطر تذكير داخل بطاقة مجموعة: أيقونة هادئة، الاسم ووصفه،
  /// ثم حبة الوقت بجوار المفتاح مباشرة — بلا قلم بجانب الذكر
  /// وبلا بطاقة منفصلة لكل سطر. الوصف الفارغ لا يُرسم (الوقت
  /// في حبته وحدها، لا مكررًا في الوصف والحبة معًا).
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

    /// سطر إشعار فعلي (الافتراضي) تُبوَّب قيمته وتفعيله بإذن
    /// أندرويد؛ سطرا الهدوء/الصامت ليسا إشعارًا بذاتهما فبلا بوابة.
    bool notificationSwitch = true,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: ThalabPalette.accent(context).withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: ThalabPalette.readable(
                context,
                ThalabPalette.accent(context),
              ),
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    height: 1.35,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.5,
                      color: thalabMuted(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (timeLabel != null)
            Semantics(
              button: true,
              label: l10n.notifChangeTimeTooltip(title),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: onTimeTap,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ThalabPalette.accent(context)
                        .withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 15,
                        color: Color(0xFFB83A18),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        timeLabel,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFB83A18),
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
      ),
    );
  }

  Widget _adhkarTab(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(l10n.notifAdhkarSection, l10n.notifTapTimeChange),
        // أذكار اليوم في بطاقة واحدة؛ الوقت في حبته بجوار
        // المفتاح فقط، لا مكررًا في الوصف. تذكير رمضان ليس
        // هنا: مكانه تبويب «المزيد» ضمن «تنبيهات أخرى».
        _groupedCard([
          _reminderTile(
            l10n: l10n,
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
        ]),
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
