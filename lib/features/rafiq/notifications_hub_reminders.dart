part of 'notifications_hub_screen.dart';

// جزء من نفس مكتبة notifications_hub_screen.dart، فالدوال دي أعضاء في
// _NotificationsHubScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تبويب الأذكار: بطاقة مستقلة لكل ذكر بنفس أسلوب الصلوات،
/// وحبة الوقت بجوار كل مفتاح. سطر التذكير نفسه يخدم أقسام
/// «المزيد» المجمّعة. المنطق والمفاتيح كما هي تمامًا.

extension _NotificationsHubReminders on _NotificationsHubScreenState {
  /// سطر تذكير هادئ: أيقونة، الاسم ووصفه بعرضهما الكامل،
  /// وحبة الوقت تحتهما والمفتاح في الطرف — تغيير الوقت من مكانه بلا دخول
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

    /// لون هادئ خاص بالذكر (فجر/صباح/مساء/نوم) بدل لون واحد
    /// لكل البطاقات؛ بلا قيمة يبقى لون التطبيق.
    Color? accentColor,
  }) {
    final accent = accentColor ?? ThalabPalette.accent(context);
    final readable = ThalabPalette.readable(context, accent);
    // حبة الوقت تحت الوصف داخل عمود النص، لا مزاحمةً للعنوان
    // والمفتاح في سطر واحد: كان العنوان والوصف ينضغطان في
    // عمود ضيق بجانب الحبة والمفتاح فيُقصّان أو يطولان بلا
    // نظام. الآن عمود نص كامل العرض المتاح، وحبة وقت هادئة
    // تحته، والمفتاح وحده في الطرف.
    final timePill = timeLabel == null
        ? null
        : Semantics(
            button: true,
            label: l10n.notifChangeTimeTooltip(title),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: onTimeTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: value ? 0.10 : 0.05),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: accent.withValues(alpha: value ? 0.22 : 0.10),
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
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        timeLabel,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          fontWeight: FontWeight.w900,
                          color: value ? readable : thalabMuted(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
    final row = Row(
      // محاذاة وسطية موحدة مع باقي صفوف المركز.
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Opacity(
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
              if (timePill != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: timePill,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 4),
        _labelledSwitch(
          label: reminderSemantics ? l10n.notifReminderSemantics(title) : title,
          value: value,
          onChanged: onChanged,
          notification: notificationSwitch,
        ),
      ],
    );
    if (standalone) {
      return _card(
        bottomMargin: 10,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: row,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: row,
    );
  }

  Widget _adhkarTab(AppLocalizations l10n) {
    // ترتيب اليوم نفسه بهدوء: استيقاظ، صباح، مساء، نوم، ثم
    // الذكر اليومي والورد. أذكار بعد الصلاة ليست هنا؛ مكانها
    // تخصيص كل صلاة بتفعيلها ودقائقها. لكل ذكر لونه الخفيف
    // ووصفه القصير من مركز الأذكار نفسه، والوقت في حبته فقط.
    Widget daily({
      required String title,
      required String subtitle,
      required IconData icon,
      required Color color,
      required bool value,
      required int hour,
      required int minute,
      required String enabledKey,
      required String hourKey,
      required String minuteKey,
      required ValueChanged<bool> applyEnabled,
      required void Function(int, int) applyTime,
    }) {
      return _reminderTile(
        l10n: l10n,
        standalone: true,
        title: title,
        subtitle: subtitle,
        icon: icon,
        accentColor: color,
        value: value,
        timeLabel: _timeLabel(l10n, hour, minute),
        onChanged: (v) {
          setState(() => applyEnabled(v));
          _save(enabledKey, v);
        },
        onTimeTap: () async {
          final picked = await _pickTime(hourKey, minuteKey, hour, minute, (
            h,
            m,
          ) {
            applyTime(h, m);
          });
          if (picked && await _gateAutoEnable(value)) {
            if (mounted) setState(() => applyEnabled(true));
            await _save(enabledKey, true);
          }
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(l10n.notifAdhkarSection, l10n.notifTapTimeChange),
        daily(
          title: l10n.adhkarCatIstiqazTitle,
          subtitle: l10n.adhkarCatIstiqazSubtitle,
          icon: Icons.wb_twilight_rounded,
          color: const Color(0xFF7A6AAE),
          value: _azkarWaking,
          hour: _wkH,
          minute: _wkM,
          enabledKey: 'notif_azkar_waking',
          hourKey: 'notif_waking_hour',
          minuteKey: 'notif_waking_min',
          applyEnabled: (v) => _azkarWaking = v,
          applyTime: (h, m) {
            _wkH = h;
            _wkM = m;
          },
        ),
        daily(
          title: l10n.notifMorning,
          subtitle: l10n.adhkarCatSabahSubtitle,
          icon: Icons.wb_sunny_outlined,
          color: const Color(0xFFC58A1B),
          value: _azkarMorning,
          hour: _mH,
          minute: _mM,
          enabledKey: 'notif_azkar_morning',
          hourKey: 'notif_morning_hour',
          minuteKey: 'notif_morning_min',
          applyEnabled: (v) => _azkarMorning = v,
          applyTime: (h, m) {
            _mH = h;
            _mM = m;
          },
        ),
        daily(
          title: l10n.notifEvening,
          subtitle: l10n.adhkarCatMasaaSubtitle,
          icon: Icons.nights_stay_outlined,
          color: const Color(0xFFB85C38),
          value: _azkarEvening,
          hour: _eH,
          minute: _eM,
          enabledKey: 'notif_azkar_evening',
          hourKey: 'notif_evening_hour',
          minuteKey: 'notif_evening_min',
          applyEnabled: (v) => _azkarEvening = v,
          applyTime: (h, m) {
            _eH = h;
            _eM = m;
          },
        ),
        daily(
          title: l10n.notifSleep,
          subtitle: l10n.adhkarCatNawmSubtitle,
          icon: Icons.dark_mode_outlined,
          color: const Color(0xFF5B6FA6),
          value: _azkarSleep,
          hour: _sH,
          minute: _sM,
          enabledKey: 'notif_azkar_sleep',
          hourKey: 'notif_sleep_hour',
          minuteKey: 'notif_sleep_min',
          applyEnabled: (v) => _azkarSleep = v,
          applyTime: (h, m) {
            _sH = h;
            _sM = m;
          },
        ),
        daily(
          title: l10n.notifDailyDhikr,
          subtitle: l10n.notifDailyDhikrSub,
          icon: Icons.favorite_rounded,
          color: const Color(0xFF9A5B7A),
          value: _dailyDhikr,
          hour: _dhikrH,
          minute: _dhikrM,
          enabledKey: 'notif_daily_dhikr',
          hourKey: 'notif_daily_dhikr_hour',
          minuteKey: 'notif_daily_dhikr_min',
          applyEnabled: (v) => _dailyDhikr = v,
          applyTime: (h, m) {
            _dhikrH = h;
            _dhikrM = m;
          },
        ),
        daily(
          title: l10n.notifWird,
          subtitle: '',
          icon: Icons.menu_book_rounded,
          color: const Color(0xFF4E7A5A),
          value: _wird,
          hour: _wH,
          minute: _wM,
          enabledKey: 'notif_quran_wird',
          hourKey: 'notif_wird_hour',
          minuteKey: 'notif_wird_min',
          applyEnabled: (v) => _wird = v,
          applyTime: (h, m) {
            _wH = h;
            _wM = m;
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
