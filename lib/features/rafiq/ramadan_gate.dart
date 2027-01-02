part of 'ramadan_mode_screen.dart';

// جزء من نفس مكتبة ramadan_mode_screen.dart، فالدوال دي أعضاء في
// _RamadanModeScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// بوابة الانتظار قبل رمضان: العد التنازلي والقوس وتنبيهات البداية.
/// اتقصّت من ramadan_mode_screen.dart زي ما هي، بلا أي تغيير.

extension _RamadanGate on _RamadanModeScreenState {
  Widget _waitingGate(AppLocalizations l10n, HijriCalendar h) {
    final target = ramadanGateTarget(h, _hijriOffset);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.68),
            radius: 1.25,
            colors: [
              Color(0xFF5A3468),
              Color(0xFF2B2450),
              Color(0xFF141A33),
              Color(0xFF0D1226),
            ],
            stops: [0, 0.38, 0.72, 1],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              for (final (top, start) in const [
                (86.0, 44.0),
                (138.0, 52.0),
                (228.0, 28.0),
                (268.0, 34.0),
                (60.0, 110.0),
                (320.0, 60.0),
              ])
                PositionedDirectional(
                  top: top,
                  start: start,
                  child: Container(
                    width: 3,
                    height: 3,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE9B8).withValues(alpha: 0.75),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 2),
                    child: Row(
                      children: [
                        _gateBackButton(),
                        Expanded(
                          child: Text(
                            l10n.ramadanGateTitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFFDF3DF),
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 40),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 26),
                      children: [
                        const SizedBox(height: 14),
                        Center(child: _arch(l10n, reduceMotion)),
                        const SizedBox(height: 22),
                        Text(
                          l10n.ramadanWaitingTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFFDF3DF),
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.ramadanWaitingDua,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFE8D9BD),
                            fontSize: 13.5,
                            height: 1.8,
                          ),
                        ),
                        const SizedBox(height: 20),
                        ValueListenableBuilder<DateTime>(
                          valueListenable: _tick,
                          builder: (context, tickNow, _) {
                            final parts = ramadanCountdownParts(
                              target.difference(tickNow),
                            );
                            return Directionality(
                              textDirection: TextDirection.ltr,
                              // ٤ خلايا ثابتة (296px) تفيض بشاشة 320 مع الحشوة.
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _countCell(
                                      parts.days,
                                      l10n.ramadanCountDay,
                                    ),
                                    const SizedBox(width: 8),
                                    _countCell(
                                      parts.hours,
                                      l10n.ramadanCountHour,
                                      pad: true,
                                    ),
                                    const SizedBox(width: 8),
                                    _countCell(
                                      parts.minutes,
                                      l10n.ramadanCountMinute,
                                      pad: true,
                                    ),
                                    const SizedBox(width: 8),
                                    _countCell(
                                      parts.seconds,
                                      l10n.ramadanCountSecond,
                                      pad: true,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.07),
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                            ),
                            child: Text(
                              l10n.ramadanStartDate(
                                ramadanTargetYear(h),
                                _fmtFullDate(target),
                              ),
                              style: const TextStyle(
                                color: Color(0xFFFFE9B8),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.11),
                            ),
                          ),
                          child: Column(
                            children: [
                              _gateAlertRow(
                                l10n.ramadanAlertWeek,
                                l10n.ramadanAlertWeekSub,
                                _alertWeek,
                                (v) => _saveAlert(
                                  'ramadan_alert_week',
                                  v,
                                  (x) => _alertWeek = x,
                                ),
                                divider: true,
                              ),
                              _gateAlertRow(
                                l10n.ramadanAlertSighting,
                                l10n.ramadanAlertSightingSub,
                                _alertSighting,
                                (v) => _saveAlert(
                                  'ramadan_alert_sighting',
                                  v,
                                  (x) => _alertSighting = x,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.ramadanGateNote,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFB9A888),
                            fontSize: 11.5,
                            height: 1.7,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _gateBackButton() {
    return Semantics(
      button: true,
      label: MaterialLocalizations.of(context).backButtonTooltip,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.maybePop(context),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.06),
            border: Border.all(color: Colors.white.withValues(alpha: 0.17)),
          ),
          child: Icon(
            thalabBackChevron(context),
            color: Color(0xFFFFE9B8),
            size: 22,
          ),
        ),
      ),
    );
  }

  /// قوس المحراب الليلي بالهلال الذهبي (238×272 في المحاكاة).
  Widget _arch(AppLocalizations l10n, bool reduceMotion) {
    final moon = Icon(
      Icons.nightlight_round,
      size: 92,
      color: const Color(0xFFF5C86B),
      shadows: [
        Shadow(
          color: const Color(0xFFF5C86B).withValues(alpha: 0.6),
          blurRadius: 34,
        ),
      ],
    );
    return Container(
      width: 238,
      height: 272,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.06),
            Colors.white.withValues(alpha: 0.02),
          ],
        ),
        border: Border.all(
          color: const Color(0xFFC9A24B).withValues(alpha: 0.53),
          width: 1.5,
        ),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(130),
          topRight: Radius.circular(130),
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 50,
            offset: const Offset(0, 24),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (reduceMotion)
            moon
          else
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(seconds: 5),
              curve: Curves.easeInOut,
              builder: (_, t, child) => Transform.translate(
                offset: Offset(0, -6 * (t < 0.5 ? t * 2 : (1 - t) * 2)),
                child: child,
              ),
              child: moon,
            ),
          const SizedBox(height: 12),
          Text(
            l10n.ramadanWelcome,
            style: const TextStyle(
              color: Color(0xFFFFE9B8),
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _countCell(int value, String label, {bool pad = false}) {
    return Container(
      width: 68,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.19)),
      ),
      child: Column(
        children: [
          Text(
            pad ? value.toString().padLeft(2, '0') : '$value',
            style: const TextStyle(
              color: Color(0xFFFDF3DF),
              fontSize: 25,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFFE8D9BD), fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _gateAlertRow(
    String title,
    String sub,
    bool value,
    ValueChanged<bool> onChanged, {
    bool divider = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: divider
          ? BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Colors.white.withValues(alpha: 0.11)),
              ),
            )
          : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFFFDF3DF),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: const TextStyle(
                    color: Color(0xFFCDBD9D),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          LabelledSwitch(
            label: title,
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: const Color(0xFF2E9E62),
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFF4A4266),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------
  // الوضع الكامل (من أول يوم رمضان) — أربعة تبويبات كبسولة
  // ---------------------------------------------------------------------
}
