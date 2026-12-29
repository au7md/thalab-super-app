part of 'prayer_times_screen.dart';

// جزء من نفس مكتبة prayer_times_screen.dart، فالدوال دي أعضاء في
// _PrayerTimesScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// كارت الصلاة وفتح تفاصيل الصلاة ونوافذ الأذكار والسنن.
/// اتقصّ من prayer_times_screen.dart زي ما هو، بلا أي تغيير.

extension _PrayerTimesPrayerCard on _PrayerTimesScreenState {
  /// إفصاح صادق: مصدر الموقع الفعلي + طريقة الحساب الفعلية + مذهب العصر،
  /// حتى لا يظن المستخدم أن مواقيت القاهرة الافتراضية هي مواقيت مدينته.
  Widget _calcDisclosure() {
    final l10n = AppLocalizations.of(context);
    final method = switch (activeMethodKey(
      _coords.latitude,
      _coords.longitude,
    )) {
      'egyptian' => l10n.methodEgyptian,
      'ummalqura' => l10n.methodUmmAlQura,
      'muslimworldleague' => l10n.methodMuslimWorldLeague,
      'karachi' => l10n.methodKarachi,
      'dubai' => l10n.methodDubai,
      'kuwait' => l10n.methodKuwait,
      'qatar' => l10n.methodQatar,
      'turkey' => l10n.methodTurkey,
      'northamerica' => l10n.methodNorthAmerica,
      _ => activeMethodLabel(l10n, _coords.latitude, _coords.longitude),
    };
    final madhab = PrayerSettings.asrMadhab == 'hanafi'
        ? l10n.asrMadhabHanafi
        : l10n.asrMadhabShafi;
    final isFallback = _locationSource == LocationSource.fallback;
    final source = switch (_locationSource) {
      LocationSource.gps => l10n.prayerLocationSourceGps,
      LocationSource.manual => l10n.prayerLocationSourceManual,
      LocationSource.fallback => l10n.prayerLocationFallback,
    };
    final color = isFallback ? const Color(0xFFD59A2A) : thalabMuted(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          isFallback ? Icons.info_outline_rounded : Icons.calculate_outlined,
          size: 14,
          color: color,
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            '$source\n${l10n.prayerCalcDisclosure(method, madhab)}',
            style: TextStyle(
              fontSize: 11,
              height: 1.5,
              fontWeight: isFallback ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  /// مشهد سماء لكل صلاة (فكرة ٢ المعتمدة): فجر بنفسجي، شروق ذهبي،
  /// ظهر سماوي، عصر كهرماني، مغرب غروب، عشاء ليلي كحلي.
  ({List<Color> bg, Color accent, bool dark}) _prayerPalette(String key) {
    switch (key) {
      case 'fajr':
        // استثناء الفجر: فجرٌ بثلاث درجات (ليل بنفسجي عميق →
        // بنفسج → توهّج أفق كهرماني) لا درجتين كباقي الصلوات.
        return (
          bg: const [Color(0xFF1E1B3D), Color(0xFF4A2E5C), Color(0xFF9A5638)],
          accent: const Color(0xFFE8CF8F),
          dark: true,
        );
      case 'sunrise':
        return (
          bg: const [Color(0xFFFFE3B3), Color(0xFFFFF3D6)],
          accent: const Color(0xFFB7791F),
          dark: false,
        );
      case 'dhuhr':
        return (
          bg: const [Color(0xFFD6ECFA), Color(0xFFEFF8FF)],
          accent: const Color(0xFF1D6FA5),
          dark: false,
        );
      case 'asr':
        return (
          bg: const [Color(0xFFFBD9A8), Color(0xFFFFEED3)],
          accent: const Color(0xFFB45F06),
          dark: false,
        );
      case 'maghrib':
        return (
          bg: const [Color(0xFF7A2E3F), Color(0xFFC65B3C), Color(0xFFF18A3C)],
          accent: const Color(0xFFFFE3C2),
          dark: true,
        );
      default:
        return (
          bg: const [Color(0xFF101A33), Color(0xFF1E2A4A)],
          accent: const Color(0xFFBFD3FF),
          dark: true,
        );
    }
  }

  /// خلفية ديناميكية متناسقة لكل صلاة: لونها الأساسي نفسه
  /// دائمًا، لكن درجته تتحرك مع حالتها — القادمة/الحالية
  /// أزهى بتوهّج لونها، والمنتهية تهدأ نحو الرمادي، وفي
  /// الوضع الليلي تُعمَّق الخلفيات الفاتحة (شروق/ظهر/عصر)
  /// بدل أن تبقى بقعًا مضيئة وسط شاشة ليلية. حجم الكارت لا
  /// يتغير بالحالة؛ الفجر وحده أكبر دائمًا (انظر _buildPrayerCard).
  ({List<Color> bg, Color accent, bool dark}) _dynamicPrayerPalette(
    String key, {
    required bool isNext,
    required bool current,
    required bool ended,
  }) {
    final base = _prayerPalette(key);
    var bg = base.bg;
    var dark = base.dark;
    if (_isDark && !dark) {
      bg = [for (final c in bg) Color.lerp(c, const Color(0xFF171310), 0.72)!];
      dark = true;
    }
    if (ended) {
      bg = [for (final c in bg) Color.lerp(c, const Color(0xFF8A8178), 0.38)!];
    } else if (isNext || current) {
      bg = [
        for (var i = 0; i < bg.length; i++)
          Color.lerp(bg[i], base.accent, i == bg.length - 1 ? 0.22 : 0.10)!,
      ];
    }
    return (bg: bg, accent: base.accent, dark: dark);
  }

  String _windowEndLabel(AppLocalizations l10n, String key) => switch (key) {
    'fajr' => l10n.prayerWindowUntilSunrise,
    'sunrise' => l10n.prayerWindowUntil(l10n.prayerDhuhr),
    'dhuhr' => l10n.prayerWindowUntil(l10n.prayerAsr),
    'asr' => l10n.prayerWindowUntil(l10n.prayerMaghrib),
    'maghrib' => l10n.prayerWindowUntil(l10n.prayerIsha),
    _ => l10n.prayerWindowUntil(l10n.prayerFajr),
  };

  DateTime? _windowEnd(String key, PrayerTimes? pt) {
    if (pt == null) return null;
    switch (key) {
      case 'fajr':
        return pt.sunrise;
      case 'sunrise':
        return pt.dhuhr;
      case 'dhuhr':
        return pt.asr;
      case 'asr':
        return pt.maghrib;
      case 'maghrib':
        return pt.isha;
      default:
        return tomorrowFajr(pt, DateTime.now());
    }
  }

  List<String> _sunnahChips(AppLocalizations l10n, String key) => switch (key) {
    'fajr' => [l10n.prayerSunnahBefore2],
    'dhuhr' => [l10n.prayerSunnahBefore4, l10n.prayerSunnahAfter2],
    'asr' => [l10n.prayerSunnahDetailAsr],
    'sunrise' => [l10n.prayerSunriseSub],
    'maghrib' => [l10n.prayerSunnahAfter2],
    _ => [l10n.prayerSunnahAfter2],
  };

  String _prayerDescription(AppLocalizations l10n, String key) => switch (key) {
    'fajr' => l10n.prayerDescFajr,
    'sunrise' => l10n.prayerSunriseSub,
    'dhuhr' => l10n.prayerDescDhuhr,
    'asr' => l10n.prayerDescAsr,
    'maghrib' => l10n.prayerDescMaghrib,
    _ => l10n.prayerDescIsha,
  };

  Widget _pill(String text, Color accent, bool onDark, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: onDark
            ? Colors.white.withValues(alpha: 0.2)
            : (_isDark
                  ? Colors.white.withValues(alpha: 0.10)
                  : Colors.white.withValues(alpha: 0.7)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: accent),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: onDark ? Colors.white : _textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _notifSummary(AppLocalizations l10n, String key) {
    if (key == 'sunrise') return l10n.prayerSunriseSub;
    if (_notifOn[key] != true) return l10n.notifAdhanOff;
    final before = _notifBefore[key] ?? 0;
    final after = _notifAfter[key] ?? 0;
    // ملخص v3: المؤذن • تنبيه قبل • تنبيه بعد (لا قوة تنبيه)،
    // والفجر بلا مقطع قبل أصلًا.
    return '${AdhanSounds.nameOf(_notifMuezzin[key] ?? AdhanSounds.defaultId, l10n)} • '
        '${key == 'fajr' ? '' : '${before > 0 ? l10n.notifChipBefore('$before') : l10n.notifChipBeforeOff} • '}'
        '${after > 0 ? l10n.notifChipAfter('$after') : l10n.notifChipAfterOff}';
  }

  Widget _buildPrayerCard(
    PrayerRowData d,
    int index,
    Prayer nextPrayer,
    PrayerTimes? pt,
    Duration remaining,
  ) {
    final l10n = AppLocalizations.of(context);
    final isNext = d.prayer == nextPrayer;
    // الفجر استثناء فوق الشروق: كارت أكبر وأميز دائمًا، وباقي
    // الصلوات بنفس حجم كروتها الحالي تمامًا.
    final isFajr = d.key == 'fajr';
    final end = _windowEnd(d.key, pt);
    final now = DateTime.now();
    final ended = end != null && !end.isAfter(now) && !isNext;
    final current =
        d.time != null &&
        !d.time!.isAfter(now) &&
        end != null &&
        end.isAfter(now);
    final pal = _dynamicPrayerPalette(
      d.key,
      isNext: isNext,
      current: current,
      ended: ended,
    );
    final fg = pal.dark ? Colors.white : const Color(0xFF241A12);
    final muted = pal.dark
        ? Colors.white.withValues(alpha: 0.82)
        : const Color(0xFF6B5540);
    final status = isNext
        ? l10n.prayerNextIn(formatCountdown(remaining))
        : current
        ? l10n.prayerCurrentWindow
        : ended
        ? l10n.prayerEndedWindow
        : '';

    return FadeSlideIn(
      delay: Duration(milliseconds: 60 + index * 60),
      child: Container(
        margin: EdgeInsets.only(bottom: isFajr ? 14 : 12),
        clipBehavior: Clip.antiAlias,
        padding: EdgeInsets.all(isFajr ? 20 : 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: pal.bg,
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
          ),
          borderRadius: BorderRadius.circular(isFajr ? 28 : 24),
          border: Border.all(
            color: isNext
                ? ThalabPalette.readable(context, ThalabPalette.accent(context))
                : isFajr
                ? pal.accent.withValues(alpha: 0.75)
                : _borderColor,
            width: isNext ? 2 : (isFajr ? 1.6 : 1),
          ),
          boxShadow: [
            if (isFajr || isNext)
              BoxShadow(
                color: pal.accent.withValues(alpha: isFajr ? 0.32 : 0.22),
                blurRadius: isFajr ? 20 : 14,
                offset: const Offset(0, 6),
              ),
          ],
        ),
        child: Stack(
          children: [
            // توهّج سماء ناعم بلون الصلاة نفسها؛ للفجر نجوم
            // صغيرة فوق الأفق زيادة على التوهّج.
            PositionedDirectional(
              top: -46,
              end: -30,
              child: Container(
                width: isFajr ? 150 : 110,
                height: isFajr ? 150 : 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: pal.accent.withValues(alpha: ended ? 0.06 : 0.14),
                ),
              ),
            ),
            if (isFajr)
              PositionedDirectional(
                top: 2,
                start: 64,
                child: Row(
                  children: [
                    for (final size in const [3.0, 2.0, 2.6, 1.8])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: Container(
                          width: size,
                          height: size,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // شمس/قمر صغير بعيد عن منطقة الوقت ولا يغطيه (تحديث معتمد).
                    Container(
                      width: isFajr ? 46 : 38,
                      height: isFajr ? 46 : 38,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(
                          alpha: pal.dark ? 0.16 : 0.55,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        d.icon,
                        color: pal.accent,
                        size: isFajr ? 23 : 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.name,
                            style: TextStyle(
                              fontSize: isFajr ? 22 : 19,
                              fontWeight: FontWeight.w900,
                              color: fg,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            status.isEmpty ? d.fard : '${d.fard} • $status',
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // الوقت فوق كل شيء دائمًا، في منطقته الخاصة.
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerEnd,
                        child: Text(
                          formatPrayerTime(l10n, d.time),
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: isFajr ? 30 : 24,
                            fontWeight: FontWeight.w900,
                            color: fg,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: isFajr ? 12 : 10),
                Text(
                  _prayerDescription(l10n, d.key),
                  style: TextStyle(
                    fontSize: isFajr ? 13 : 12.5,
                    height: 1.6,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _pill(
                      l10n.prayerWindowPill(
                        formatPrayerTime(l10n, d.time),
                        _windowEndLabel(l10n, d.key),
                        end == null ? '' : ' ${formatPrayerTime(l10n, end)}',
                      ),
                      pal.accent,
                      pal.dark,
                    ),
                    for (final c in _sunnahChips(l10n, d.key))
                      _pill(
                        c,
                        pal.accent,
                        pal.dark,
                        icon: Icons.add_circle_outline_rounded,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      size: 15,
                      color: pal.accent,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        _notifSummary(l10n, d.key),
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size(0, 48),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => _openPrayerDetail(l10n, d, pt),
                      child: Text(
                        '${l10n.prayerDetails} ›',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: pal.dark ? Colors.white : pal.accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// تفاصيل صلاة: بطاقة سماء كبيرة، سنتها، تنبيهها، القبلة، وباقي اليوم.
  /// بلا زر «صليتها» وبلا سجل صلاة (تحديث 2026-12-16).
  Future<void> _openPrayerDetail(
    AppLocalizations l10n,
    PrayerRowData d,
    PrayerTimes? pt,
  ) async {
    final pal = _prayerPalette(d.key);
    final bearing = Qibla(_coords).direction;
    final rows = _prayerRows(l10n, pt);
    final idx = rows.indexWhere((r) => r.key == d.key);
    final rest = idx < 0
        ? const <PrayerRowData>[]
        : rows.skip(idx + 1).toList();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: pal.bg),
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(d.icon, color: pal.accent, size: 22),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${d.name} — ${d.fard}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: pal.dark
                                  ? Colors.white
                                  : const Color(0xFF241A12),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      formatPrayerTime(l10n, d.time),
                      style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w900,
                        color: pal.dark
                            ? Colors.white
                            : const Color(0xFF241A12),
                      ),
                    ),
                    Text(
                      '${_windowEndLabel(l10n, d.key)} '
                      '${formatPrayerTime(l10n, _windowEnd(d.key, pt))}',
                      style: TextStyle(
                        color: pal.dark
                            ? Colors.white70
                            : const Color(0xFF6B5540),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(Icons.mosque_rounded),
                title: Text(d.sunnahDetail),
              ),
              ListTile(
                leading: const Icon(Icons.auto_awesome_rounded),
                title: Text(l10n.notifAdhkarSection),
                trailing: Icon(thalabForwardChevron(context)),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    ThalabPageRoute<void>(
                      builder: (_) => AdhkarHubScreen(
                        initialCategoryKey: d.key == 'maghrib'
                            ? 'masaa'
                            : 'salah',
                        // فرض البطاقة نفسه سياق عدد بعد الصلاة
                        // (المعوذات ثلاثًا بعد الفجر).
                        prayerKey: d.key,
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.notifications_none_rounded),
                title: Text(l10n.prayerNotifSummary),
                subtitle: Text(_notifSummary(l10n, d.key)),
                trailing: Text(l10n.notifEdit),
                onTap: () {
                  Navigator.pop(ctx);
                  _openNotificationsHub();
                },
              ),
              ListTile(
                leading: const Icon(Icons.explore_rounded),
                title: Text(l10n.prayerQiblaFromHere),
                subtitle: Text('${bearing.round()}°'),
                trailing: Icon(thalabForwardChevron(context)),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    ThalabPageRoute<void>(builder: (_) => const QiblaScreen()),
                  );
                },
              ),
              if (rest.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.prayerRestOfDay(d.name),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                for (final r in rest)
                  ListTile(
                    leading: Icon(r.icon),
                    title: Text(r.name),
                    subtitle: Text(r.fard),
                    trailing: Text(formatPrayerTime(l10n, r.time)),
                  ),
              ],
              const SizedBox(height: 8),
              Text(
                l10n.prayerSourcesNote,
                style: TextStyle(fontSize: 11, color: thalabMuted(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
