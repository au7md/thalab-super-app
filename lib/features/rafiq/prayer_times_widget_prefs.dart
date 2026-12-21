part of 'prayer_times_screen.dart';

// جزء من نفس مكتبة prayer_times_screen.dart، فالدوال دي أعضاء في
// _PrayerTimesScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تفضيلات الودجت: الاختصارات والتبديلات ومسمياتها وأيقوناتها.
/// اتقصّت من prayer_times_screen.dart زي ما هي، بلا أي تغيير.

extension _PrayerTimesWidgetPrefs on _PrayerTimesScreenState {
  Future<void> _saveWidgetShortcuts() async {
    final normalized = normalizePrayerWidgetShortcuts(
      _widgetShortcut1,
      _widgetShortcut2,
    );
    _widgetShortcut1 = normalized.$1;
    _widgetShortcut2 = normalized.$2;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prayerWidgetShortcut1Key, _widgetShortcut1);
    await prefs.setString(prayerWidgetShortcut2Key, _widgetShortcut2);
  }

  /// حفظ نمط الويدجت وإظهار أقسامه؛ يقرأها Kotlin من نفس
  /// التفضيلات عند رسمه التالي (نبضة الدقيقة أو لمس الثعلب).
  Future<void> _saveWidgetPrefs() async {
    _widgetStyle = normalizePrayerWidgetStyle(_widgetStyle);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prayerWidgetStyleKey, _widgetStyle);
    await prefs.setBool(prayerWidgetShowShortcutsKey, _widgetShowShortcuts);
    await prefs.setBool(prayerWidgetShowDatesKey, _widgetShowDates);
    await prefs.setBool(prayerWidgetShowAdhkarKey, _widgetShowAdhkar);
  }

  String _widgetStyleLabel(AppLocalizations l10n, String style) =>
      switch (style) {
        'hero' => l10n.prayerWidgetStyleHero,
        'times' => l10n.prayerWidgetStyleTimes,
        _ => l10n.prayerWidgetStyleBalanced,
      };

  Widget _widgetShowToggle({
    required Key key,
    required String title,
    required bool value,
    required Future<void> Function(bool) onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: _textColor,
            ),
          ),
        ),
        Switch(
          key: key,
          value: value,
          onChanged: (next) async => onChanged(next),
        ),
      ],
    );
  }

  String _widgetShortcutLabel(AppLocalizations l10n, String key) =>
      switch (key) {
        'tasbih' => l10n.prayerWidgetShortcutTasbih,
        'qibla' => l10n.prayerWidgetShortcutQibla,
        'adhkar' => l10n.prayerWidgetShortcutAdhkar,
        'qr' => l10n.prayerWidgetShortcutQr,
        'calendar' => l10n.prayerWidgetShortcutCalendar,
        _ => l10n.prayerWidgetShortcutMushaf,
      };

  IconData _widgetShortcutIcon(String key) => switch (key) {
    'tasbih' => Icons.circle_outlined,
    'qibla' => Icons.explore_rounded,
    'adhkar' => Icons.nightlight_round,
    'qr' => Icons.qr_code_2_rounded,
    'calendar' => Icons.calendar_month_rounded,
    _ => Icons.menu_book_rounded,
  };

  /// منتقي اختصار واحد: ستة خيارات، والمختار مميّز، واختيار
  /// الآخر معطّل حتى لا تتكرر البلاطتان في الويدجت.
  Widget _widgetShortcutPicker(
    AppLocalizations l10n, {
    required String title,
    required String selected,
    required String other,
    required Future<void> Function(String) onPick,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w900,
            color: _textColor,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final option in prayerWidgetShortcutOptions)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: option == selected,
                  enabled: option != other,
                  label: _widgetShortcutLabel(l10n, option),
                  child: InkWell(
                    key: ValueKey('prayer-widget-$title-$option'),
                    customBorder: const CircleBorder(),
                    onTap: option == other ? null : () async => onPick(option),
                    child: Opacity(
                      opacity: option == other ? 0.35 : 1,
                      child: Column(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: option == selected
                                  ? ThalabPalette.readable(
                                      context,
                                      ThalabPalette.accent(context),
                                    ).withValues(alpha: 0.14)
                                  : _innerBg,
                              border: Border.all(
                                color: option == selected
                                    ? ThalabPalette.readable(
                                        context,
                                        ThalabPalette.accent(context),
                                      )
                                    : _borderColor,
                                width: option == selected ? 1.8 : 1,
                              ),
                            ),
                            child: Icon(
                              _widgetShortcutIcon(option),
                              size: 22,
                              color: ThalabPalette.readable(
                                context,
                                ThalabPalette.accent(context),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _widgetShortcutLabel(l10n, option),
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: option == selected
                                    ? FontWeight.w900
                                    : FontWeight.w700,
                                color: _textColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// بطاقة مجموعة إعدادات: عنوان بأيقونة ومحتوى مجمع، بلا
  /// أي منطق — التنظيم وحده.
  Widget _settingsGroup({
    required Key key,
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: ThalabPalette.accent(context).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accent(context),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  /// زوايا الطريقة كما تحسبها مكتبة adhan فعلًا (فجر/عشاء)،
  /// أو الطريقة الحالية الفعلية لخيار «تلقائي حسب الموقع».
  String _methodAnglesLabel(AppLocalizations l10n, String method) {
    if (method.isEmpty) {
      return l10n.prayerMethodAutoCurrent(
        PrayerSettings.methodLabelFor(
          l10n,
          activeMethodKey(_coords.latitude, _coords.longitude),
        ),
      );
    }
    final calculationMethod = CalculationMethod.values.firstWhere(
      (m) => m.name.toLowerCase().replaceAll('_', '') == method,
      orElse: () => CalculationMethod.egyptian,
    );
    final params = calculationMethod.getParameters();
    String angle(double value) =>
        value == value.roundToDouble() ? '${value.round()}' : '$value';
    final isha = params.ishaInterval > 0
        ? '${l10n.prayerMaghrib} +${params.ishaInterval}'
        : '${angle(params.ishaAngle ?? 0)}°';
    return '${l10n.prayerFajr} ${angle(params.fajrAngle)}° • '
        '${l10n.prayerIsha} $isha';
  }
}
