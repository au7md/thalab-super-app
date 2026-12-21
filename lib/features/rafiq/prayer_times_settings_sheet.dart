part of 'prayer_times_screen.dart';

// جزء من نفس مكتبة prayer_times_screen.dart، فالدوال دي أعضاء في
// _PrayerTimesScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// شيت إعدادات المواقيت (طريقة الحساب، الإشعارات، الأصوات، الهجري).
/// اتقصّ من prayer_times_screen.dart زي ما هو، بلا أي تغيير.

extension _PrayerTimesSettingsSheet on _PrayerTimesScreenState {
  /// إعدادات المواقيت منظمة في بطاقات مجمعة
  /// (طريقة الحساب/المذهب/التعديل اليدوي/رؤية الهلال) — بلا قسم
  /// موقع: تعيينه من الشريط الأبيض في الصفحة نفسها.
  /// وزر حفظ ثابت أسفلها بملخص الاختيار. تنظيم فقط: كل قيمة
  /// ومنطق حفظ ومزامنة كما كان تمامًا — كل تغيير يُحفظ ويُطبَّق
  /// فورًا كما قبل، والحفظ يغلق.
  Future<void> _openSettingsSheet(AppLocalizations l10n) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> refresh() async {
            _calculatePrayerTimes();
            // العرض يتحدّث فورًا؛ الجدولة في الخلفية مجمّعة.
            setSheet(() {});
            if (mounted) setState(() {});
            _syncNotificationsNow();
          }

          final summaryMethod = PrayerSettings.methodLabelFor(
            l10n,
            PrayerSettings.methodOverride.isEmpty
                ? activeMethodKey(_coords.latitude, _coords.longitude)
                : PrayerSettings.methodOverride,
          );
          final summaryMadhab = PrayerSettings.asrMadhab == 'hanafi'
              ? l10n.prayerMadhabHanafiShort
              : l10n.prayerMadhabMajorityShort;

          return SafeArea(
            child: FractionallySizedBox(
              heightFactor: 0.94,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 8, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.prayerSettingsTitle,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.commonClose,
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      // خمس بطاقات فقط داخل عمود واحد: تبقى كلها
                      // مبنية دائمًا ولا تختفي بطاقة عند التمرير.
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _settingsGroup(
                              key: const ValueKey('prayer-settings-method'),
                              icon: Icons.calculate_rounded,
                              title: l10n.prayerSettingsMethod,
                              children: [
                                // شبكة ثابتة عمودين بخانات متساوية الحجم
                                // والارتفاع — لا التفاف عشوائي.
                                GridView.builder(
                                  key: const ValueKey('prayer-method-grid'),
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 2,
                                        crossAxisSpacing: 8,
                                        mainAxisSpacing: 8,
                                        mainAxisExtent: 84,
                                      ),
                                  itemCount: PrayerSettings.methods.length,
                                  itemBuilder: (context, index) {
                                    final method =
                                        PrayerSettings.methods[index];
                                    final selected =
                                        PrayerSettings.methodOverride == method;
                                    return Semantics(
                                      button: true,
                                      selected: selected,
                                      label: PrayerSettings.methodLabelFor(
                                        l10n,
                                        method,
                                      ),
                                      child: Material(
                                        color: selected
                                            ? ThalabPalette.readable(
                                                context,
                                                ThalabPalette.accent(context),
                                              ).withValues(alpha: 0.12)
                                            : _innerBg,
                                        borderRadius: BorderRadius.circular(16),
                                        child: InkWell(
                                          key: ValueKey(
                                            'prayer-method-$method',
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          onTap: () async {
                                            await PrayerSettings.setMethod(
                                              method,
                                            );
                                            await refresh();
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              border: Border.all(
                                                color: selected
                                                    ? ThalabPalette.readable(
                                                        context,
                                                        ThalabPalette.accent(
                                                          context,
                                                        ),
                                                      )
                                                    : _borderColor,
                                                width: selected ? 1.6 : 1,
                                              ),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        PrayerSettings.methodLabelFor(
                                                          l10n,
                                                          method,
                                                        ),
                                                        maxLines: 2,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 13,
                                                          height: 1.25,
                                                          fontWeight:
                                                              FontWeight.w900,
                                                          color: _textColor,
                                                        ),
                                                      ),
                                                    ),
                                                    if (selected)
                                                      const Icon(
                                                        Icons
                                                            .check_circle_rounded,
                                                        size: 17,
                                                        color: Color(
                                                          0xFFB83A18,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  _methodAnglesLabel(
                                                    l10n,
                                                    method,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: thalabMuted(context),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                            _settingsGroup(
                              key: const ValueKey('prayer-settings-madhab'),
                              icon: Icons.nightlight_round,
                              title: l10n.prayerSettingsMadhab,
                              children: [
                                SegmentedButton<String>(
                                  key: const ValueKey('prayer-madhab-toggle'),
                                  showSelectedIcon: false,
                                  style: SegmentedButton.styleFrom(
                                    selectedBackgroundColor:
                                        ThalabPalette.accent(context),
                                    selectedForegroundColor:
                                        ThalabPalette.onAccent(context),
                                  ),
                                  segments: [
                                    ButtonSegment(
                                      value: 'shafi',
                                      label: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          l10n.prayerMadhabMajorityShort,
                                        ),
                                      ),
                                    ),
                                    ButtonSegment(
                                      value: 'hanafi',
                                      label: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          l10n.prayerMadhabHanafiShort,
                                        ),
                                      ),
                                    ),
                                  ],
                                  selected: {PrayerSettings.asrMadhab},
                                  onSelectionChanged: (selection) async {
                                    await PrayerSettings.setAsrMadhab(
                                      selection.first,
                                    );
                                    await refresh();
                                  },
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  l10n.prayerMadhabEffect,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.55,
                                    color: thalabMuted(context),
                                  ),
                                ),
                              ],
                            ),
                            _settingsGroup(
                              key: const ValueKey('prayer-settings-adjust'),
                              icon: Icons.tune_rounded,
                              title: l10n.prayerManualAdjust,
                              children: [
                                for (final key in PrayerSettings.offsetKeys)
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          PrayerSettings.labelFor(l10n, key),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: l10n.prayerOffsetDecrease(
                                          PrayerSettings.labelFor(l10n, key),
                                        ),
                                        icon: const Icon(Icons.remove_rounded),
                                        onPressed: () async {
                                          await PrayerSettings.setOffset(
                                            key,
                                            PrayerSettings.offsetFor(key) - 1,
                                          );
                                          await refresh();
                                        },
                                      ),
                                      SizedBox(
                                        width: 64,
                                        child: Text(
                                          l10n.prayerOffsetMinutes(
                                            '${PrayerSettings.offsetFor(key)}',
                                          ),
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: l10n.prayerOffsetIncrease(
                                          PrayerSettings.labelFor(l10n, key),
                                        ),
                                        icon: const Icon(Icons.add_rounded),
                                        onPressed: () async {
                                          await PrayerSettings.setOffset(
                                            key,
                                            PrayerSettings.offsetFor(key) + 1,
                                          );
                                          await refresh();
                                        },
                                      ),
                                    ],
                                  ),
                                const SizedBox(height: 6),
                                Text(
                                  l10n.prayerManualAdjustHint,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.55,
                                    color: thalabMuted(context),
                                  ),
                                ),
                              ],
                            ),
                            _settingsGroup(
                              key: const ValueKey('prayer-settings-crescent'),
                              icon: Icons.dark_mode_rounded,
                              title: l10n.prayerSettingsCrescent,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(l10n.prayerHijriAdjust),
                                    ),
                                    IconButton(
                                      tooltip: l10n.hijriOffsetDecrease,
                                      icon: const Icon(Icons.remove_rounded),
                                      onPressed: () async {
                                        final prefs =
                                            await SharedPreferences.getInstance();
                                        _hijriOffset = (_hijriOffset - 1).clamp(
                                          -2,
                                          2,
                                        );
                                        await prefs.setInt(
                                          'hijri_day_offset',
                                          _hijriOffset,
                                        );
                                        setSheet(() {});
                                        if (mounted) setState(() {});
                                        RafiqNotificationsService.instance
                                            .requestResyncFromSavedLocation();
                                      },
                                    ),
                                    SizedBox(
                                      width: 52,
                                      child: Text(
                                        '$_hijriOffset',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: l10n.hijriOffsetIncrease,
                                      icon: const Icon(Icons.add_rounded),
                                      onPressed: () async {
                                        final prefs =
                                            await SharedPreferences.getInstance();
                                        _hijriOffset = (_hijriOffset + 1).clamp(
                                          -2,
                                          2,
                                        );
                                        await prefs.setInt(
                                          'hijri_day_offset',
                                          _hijriOffset,
                                        );
                                        setSheet(() {});
                                        if (mounted) setState(() {});
                                        RafiqNotificationsService.instance
                                            .requestResyncFromSavedLocation();
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  l10n.prayerCrescentHint,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.55,
                                    color: thalabMuted(context),
                                  ),
                                ),
                              ],
                            ),
                            _settingsGroup(
                              key: const ValueKey('prayer-settings-widget'),
                              icon: Icons.widgets_rounded,
                              title: l10n.prayerWidgetShortcuts,
                              children: [
                                Text(
                                  l10n.prayerWidgetShortcutsHint,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.55,
                                    color: thalabMuted(context),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  l10n.prayerWidgetStyle,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                    color: _textColor,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SegmentedButton<String>(
                                  key: const ValueKey('prayer-widget-style'),
                                  showSelectedIcon: false,
                                  style: SegmentedButton.styleFrom(
                                    selectedBackgroundColor:
                                        ThalabPalette.accent(context),
                                    selectedForegroundColor:
                                        ThalabPalette.onAccent(context),
                                  ),
                                  segments: [
                                    for (final style
                                        in prayerWidgetStyleOptions)
                                      ButtonSegment(
                                        value: style,
                                        label: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            _widgetStyleLabel(l10n, style),
                                          ),
                                        ),
                                      ),
                                  ],
                                  selected: {_widgetStyle},
                                  onSelectionChanged: (selection) async {
                                    _widgetStyle = normalizePrayerWidgetStyle(
                                      selection.first,
                                    );
                                    await _saveWidgetPrefs();
                                    setSheet(() {});
                                  },
                                ),
                                const SizedBox(height: 6),
                                _widgetShowToggle(
                                  key: const ValueKey(
                                    'prayer-widget-show-shortcuts',
                                  ),
                                  title: l10n.prayerWidgetShowShortcuts,
                                  value: _widgetShowShortcuts,
                                  onChanged: (value) async {
                                    _widgetShowShortcuts = value;
                                    await _saveWidgetPrefs();
                                    setSheet(() {});
                                  },
                                ),
                                _widgetShowToggle(
                                  key: const ValueKey(
                                    'prayer-widget-show-dates',
                                  ),
                                  title: l10n.prayerWidgetShowDates,
                                  value: _widgetShowDates,
                                  onChanged: (value) async {
                                    _widgetShowDates = value;
                                    await _saveWidgetPrefs();
                                    setSheet(() {});
                                  },
                                ),
                                _widgetShowToggle(
                                  key: const ValueKey(
                                    'prayer-widget-show-adhkar',
                                  ),
                                  title: l10n.prayerWidgetShowAdhkar,
                                  value: _widgetShowAdhkar,
                                  onChanged: (value) async {
                                    _widgetShowAdhkar = value;
                                    await _saveWidgetPrefs();
                                    setSheet(() {});
                                  },
                                ),
                                const SizedBox(height: 8),
                                _widgetShortcutPicker(
                                  l10n,
                                  title: l10n.prayerWidgetShortcutFirst,
                                  selected: _widgetShortcut1,
                                  other: _widgetShortcut2,
                                  onPick: (value) async {
                                    _widgetShortcut1 = value;
                                    await _saveWidgetShortcuts();
                                    setSheet(() {});
                                  },
                                ),
                                const SizedBox(height: 14),
                                _widgetShortcutPicker(
                                  l10n,
                                  title: l10n.prayerWidgetShortcutSecond,
                                  selected: _widgetShortcut2,
                                  other: _widgetShortcut1,
                                  onPick: (value) async {
                                    _widgetShortcut2 = value;
                                    await _saveWidgetShortcuts();
                                    setSheet(() {});
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // زر حفظ ثابت أسفل الشاشة مع ملخص الاختيار الحالي.
                  Container(
                    key: const ValueKey('prayer-settings-save-bar'),
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      border: Border(top: BorderSide(color: _borderColor)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.prayerSettingsSummary(
                            resolveLocationLabel(l10n, _locationLabel),
                            summaryMethod,
                            summaryMadhab,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: thalabMuted(context),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: ThalabPalette.accent(
                                    context,
                                  ),
                                  minimumSize: const Size(0, 50),
                                ),
                                onPressed: () => Navigator.pop(ctx),
                                child: Text(
                                  l10n.prayerSaveApply,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: Text(l10n.commonCancel),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (mounted) setState(() {});
  }
}
