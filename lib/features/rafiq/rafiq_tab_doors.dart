part of 'rafiq_tab.dart';

/// شبكة أبواب الرئيسية (البنتو والأبواب الستة).
/// اتقصّت من rafiq_tab.dart زي ما هي، بلا أي تغيير.

extension _RafiqTabDoors on _RafiqTabState {
  /// رئيسية v15 كما اعتُمدت من المحاكي بالظبط: بنتو كبير متوازن
  /// قابل للتمرير، المصحف بلاطة طويلة وجنبه الأذكار والسبحة،
  /// ثم القبلة والتقويم، فرمضان، فرفيقي وصدقة جارية جنب بعض.
  Widget _doorsGrid() {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final todayH = HijriCalendar.fromDate(
      DateTime.now().add(Duration(days: _hijriOffset)),
    );
    final monthName = LocaleFormat.hijriMonthName(
      l10n,
      todayH.hMonth.clamp(1, 12),
    );
    final coords = _prayerTimes?.coordinates;
    final bearing = coords == null ? 0.0 : Qibla(coords).direction;
    final ramadanDays = ramadanDaysUntil(todayH, _hijriOffset);
    final mushafProgress = (_lastMushafPage / 604).clamp(0.0, 1.0);
    final adhkarProgress = _adhkarTotal == 0
        ? 0.0
        : (_adhkarDoneCount / _adhkarTotal).clamp(0.0, 1.0);
    final surahNum =
        quran.getPageData(_lastMushafPage.clamp(1, 604)).first['surah'] as int;
    final surahName = Localizations.localeOf(context).languageCode == 'ar'
        ? quran.getSurahNameArabic(surahNum)
        : quran.getSurahName(surahNum);
    final timely = _getTimelyDhikrVisual();
    final ink = isDark ? FoxBrand.nightInk : const Color(0xFF241D16);
    final muted = isDark ? Colors.white60 : const Color(0xFF665741);

    Widget card({
      required int index,
      required List<Color> colors,
      required Widget child,
      required String label,
      VoidCallback? onTap,
      double? height,
    }) {
      final body = Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: isDark
                ? [
                    ThalabPalette.card(context),
                    ThalabPalette.accent(context).withValues(alpha: 0.10),
                  ]
                : colors,
          ),
          borderRadius: BorderRadius.circular(25),
          boxShadow: isDark
              ? const []
              : [
                  BoxShadow(
                    color: const Color(0xFF50320A).withValues(alpha: 0.10),
                    blurRadius: 25,
                    offset: const Offset(0, 11),
                  ),
                ],
        ),
        child: child,
      );
      return FadeSlideIn(
        delay: Duration(milliseconds: 80 + index * 45),
        child: onTap == null
            ? Semantics(label: label, child: body)
            : PressableScale(semanticLabel: label, onTap: onTap, child: body),
      );
    }

    Text title(String text, {double size = 20}) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: size,
        height: 1.3,
        fontWeight: FontWeight.w900,
        color: ink,
      ),
    );
    Text sub(String text, {double size = 13.5}) => Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: size, height: 1.55, color: muted),
    );
    Widget scene(Widget child, Color bg, {double size = 68}) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDark
            ? ThalabPalette.accent(context).withValues(alpha: 0.14)
            : bg,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      alignment: Alignment.center,
      child: child,
    );

    final mushaf = card(
      index: 0,
      height: 246,
      colors: const [Color(0xFFE5F0D2), Color(0xFFFFFDF6)],
      label:
          '${l10n.rafiqHomeTileMushaf}${l10n.commonSemanticSeparator}${l10n.rafiqHomeMushafSurahSub(surahName)}',
      onTap: () => _open(const QuranScreen()),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 4,
            top: -14,
            child: _AlivePulse(
              phase: 0.3,
              float: 1.2,
              child: ClipPath(
                clipper: _RibbonClipper(),
                child: Container(
                  width: 20,
                  height: 60,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFD9B45C), Color(0xFFB98A2E)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          PositionedDirectional(
            end: -58,
            bottom: -76,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                color: const Color(0xFF7A9952).withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              scene(
                Icon(
                  Icons.menu_book_rounded,
                  size: 36,
                  color: ThalabPalette.readable(
                    context,
                    const Color(0xFF41652F),
                  ),
                ),
                const Color(0xFFDCEBC9),
              ),
              const SizedBox(height: 6),
              title(l10n.rafiqHomeTileMushaf, size: 25),
              const SizedBox(height: 4),
              sub(
                '${l10n.rafiqHomeMushafSurahSub(surahName)}\n${l10n.rafiqHomeFromPage('$_lastMushafPage')}',
                size: 14.5,
              ),
              const SizedBox(height: 10),
              Container(
                height: 8,
                decoration: BoxDecoration(
                  color: ThalabPalette.border(context),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: mushafProgress.clamp(0.02, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFF7A9952),
                            Color(0xFFC9A24B),
                            ThalabPalette.accent(context),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: ThalabPalette.readable(
                    context,
                    const Color(0xFF41652F),
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  l10n.rafiqHomeContinueReading,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final adhkar = card(
      index: 1,
      height: 118,
      colors: const [Color(0xFFFFE7D6), Color(0xFFFFFDF8)],
      label:
          '${l10n.rafiqHomeTileAdhkar}${l10n.commonSemanticSeparator}${timely.title}',
      onTap: () => _open(AdhkarHubScreen(prayerKey: timely.prayerKey)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: title(l10n.rafiqHomeTileAdhkar, size: 18)),
              SizedBox(
                width: 42,
                height: 42,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 42,
                      height: 42,
                      child: CircularProgressIndicator(
                        value: adhkarProgress,
                        strokeWidth: 5,
                        backgroundColor: ThalabPalette.border(context),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          ThalabPalette.accent(context),
                        ),
                      ),
                    ),
                    Container(
                      width: 31,
                      height: 31,
                      decoration: BoxDecoration(
                        color: isDark
                            ? ThalabPalette.card(context)
                            : Colors.white,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$_adhkarDoneCount/$_adhkarTotal',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: ThalabPalette.readable(
                              context,
                              ThalabPalette.accentReadable(context),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          sub('${timely.title}\n${l10n.rafiqHomeNowTime}', size: 12.5),
        ],
      ),
    );

    final tasbih = card(
      index: 2,
      height: 118,
      colors: const [Color(0xFFE7E1FF), Color(0xFFFFFDF8)],
      label:
          '${l10n.rafiqHomeTileTasbeeh}${l10n.commonSemanticSeparator}${l10n.rafiqHomeQuickTasbih}',
      onTap: () => _open(const TasbihScreen()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: title(l10n.rafiqHomeTileTasbeeh, size: 18)),
              _AlivePulse(
                phase: 0.55,
                float: 1,
                child: SizedBox(
                  width: 42,
                  height: 42,
                  child: CustomPaint(
                    painter: _BeadsPainter(isDark),
                    child: Center(
                      child: Text(
                        '$_tasbihCurrent',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: ThalabPalette.readable(
                            context,
                            const Color(0xFF5B43B8),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          sub(
            '${l10n.rafiqHomeQuickTasbih}\n${l10n.rafiqHomeRoundOf(_tasbihOpenTarget ? '∞' : '$_tasbihTarget')}',
            size: 12.5,
          ),
        ],
      ),
    );

    final qibla = card(
      index: 3,
      height: 158,
      colors: const [Color(0xFFFFFFFF), Color(0xFFDCEFE9)],
      label:
          '${l10n.rafiqHomeTileQibla}${l10n.commonSemanticSeparator}${bearing.round()}° ${_cardinalArabic(bearing)}',
      onTap: () => _open(const QiblaScreen()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          scene(
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: ThalabPalette.readable(
                    context,
                    const Color(0xFF2E7D6B),
                  ),
                  width: 2,
                ),
              ),
              child: CustomPaint(
                painter: _QiblaCompassPainter(
                  bearing,
                  needleColor: ThalabPalette.accent(context),
                ),
              ),
            ),
            const Color(0xFFC9E6DC),
            size: 56,
          ),
          const SizedBox(height: 3),
          title(l10n.rafiqHomeTileQibla, size: 19),
          const SizedBox(height: 4),
          sub('${bearing.round()}°\n${_cardinalArabic(bearing)}'),
        ],
      ),
    );

    final calendar = card(
      index: 4,
      height: 158,
      colors: const [Color(0xFFFFFFFF), Color(0xFFE2E8F7)],
      label:
          '${l10n.rafiqHomeTileCalendar}${l10n.commonSemanticSeparator}${l10n.rafiqHomeHijriDate(todayH.hDay, monthName, todayH.hYear)}',
      onTap: () => _open(const HijriEventsScreen()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          scene(
            Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  size: 32,
                  color: ThalabPalette.readable(
                    context,
                    const Color(0xFF4A63A8),
                  ),
                ),
                Positioned(
                  bottom: 4,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: ThalabPalette.accent(context),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
            const Color(0xFFCFDBF5),
            size: 56,
          ),
          const SizedBox(height: 3),
          title(l10n.rafiqHomeTileCalendar, size: 19),
          const SizedBox(height: 4),
          sub(
            '${todayH.hDay} $monthName\n${todayH.hYear} ${l10n.rafiqHomeHijriShort}',
          ),
        ],
      ),
    );

    final ramadanText = todayH.hMonth == ramadanMonth
        ? l10n.ramadanCardValueDay(todayH.hDay)
        : (ramadanDays == 0
              ? l10n.ramadanToday
              : l10n.rafiqHomeRamadanRemainingLong(ramadanDays));
    final ramadan = card(
      index: 5,
      height: 122,
      colors: const [Color(0xFFFFF3D6), Color(0xFFFFFDF8)],
      label:
          '${l10n.moreToolRamadanTitle}${l10n.commonSemanticSeparator}$ramadanText',
      onTap: () => _open(const RamadanModeScreen()),
      child: Row(
        children: [
          scene(
            _AlivePulse(
              phase: 0.15,
              float: 2,
              child: Icon(
                Icons.nightlight_round,
                size: 36,
                color: ThalabPalette.readable(context, const Color(0xFFB9821E)),
              ),
            ),
            const Color(0xFFFFE3A3),
            size: 62,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title(l10n.moreToolRamadanTitle),
                const SizedBox(height: 4),
                sub(ramadanText),
              ],
            ),
          ),
        ],
      ),
    );

    // التلاوات تحت رمضان مباشرة وبنفس حجم بطاقتها (122):
    // سماعات خضراء وعنوان واستكمال آخر تلاوة وزر تشغيل.
    final recitations = AnimatedBuilder(
      animation: RecitationsController.instance,
      builder: (context, _) {
        final resume = RecitationsController.instance.resume;
        final subtitle = resume == null
            ? l10n.recitationsCardSubEmpty
            : l10n.recitationsCardSub(
                Localizations.localeOf(context).languageCode == 'ar'
                    ? quran.getSurahNameArabic(resume.item.surah)
                    : quran.getSurahName(resume.item.surah),
                Localizations.localeOf(context).languageCode == 'ar'
                    ? resume.item.reciter.nameAr
                    : resume.item.reciter.nameEn,
              );
        return card(
          index: 6,
          height: 122,
          colors: const [Color(0xFFE2F0E4), Color(0xFFFFF3E2)],
          label:
              '${l10n.recitationsTitle}${l10n.commonSemanticSeparator}$subtitle',
          onTap: () => _open(const RecitationsScreen()),
          child: Row(
            children: [
              scene(
                Icon(
                  Icons.headphones_rounded,
                  size: 36,
                  color: ThalabPalette.readable(
                    context,
                    const Color(0xFF14532D),
                  ),
                ),
                const Color(0xFFCDE8D4),
                size: 62,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title(l10n.recitationsTitle),
                    const SizedBox(height: 4),
                    sub(subtitle),
                  ],
                ),
              ),
              Semantics(
                button: true,
                label: l10n.commonPlay,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: resume == null
                      ? () => _open(const RecitationsScreen())
                      : () => RecitationsController.instance.playResume(),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: isDark
                          ? ThalabPalette.card(context)
                          : Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: ThalabPalette.readable(
                        context,
                        const Color(0xFF14532D),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    final religiousRadio = card(
      index: 7,
      height: 100,
      colors: const [Color(0xFFFFE8D6), Color(0xFFFFF8EE)],
      label:
          '${religiousRadioHomeTitle(context)}${l10n.commonSemanticSeparator}${religiousRadioHomeSubtitle(context)}',
      onTap: () => _open(const ReligiousRadioScreen()),
      child: Row(
        children: [
          scene(
            Icon(
              Icons.radio_rounded,
              size: 34,
              color: ThalabPalette.accentReadable(context),
            ),
            ThalabPalette.cream,
            size: 62,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title(religiousRadioHomeTitle(context), size: 18),
                const SizedBox(height: 4),
                sub(religiousRadioHomeSubtitle(context), size: 12.5),
              ],
            ),
          ),
          Icon(
            Icons.arrow_forward_ios_rounded,
            size: 16,
            color: ThalabPalette.muted(context),
          ),
        ],
      ),
    );

    final rafiqi = card(
      index: 8,
      height: 122,
      colors: const [Color(0xFFEEF3E2), Color(0xFFFFFDF8)],
      label:
          '${l10n.rafiqHomeTileRafiqi}${l10n.commonSemanticSeparator}${l10n.rafiqHomeRafiqiValue}',
      onTap: () => _open(const RafiqiScreen()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title(l10n.rafiqHomeTileRafiqi),
          const SizedBox(height: 4),
          sub(l10n.rafiqHomeRafiqiValue, size: 12.5),
          const SizedBox(height: 13),
          Row(
            children: [
              for (var i = 0; i < 5; i++) ...[
                if (i > 0)
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) => Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          for (var d = 0; d < (c.maxWidth / 10).floor(); d++)
                            Container(
                              width: 5,
                              height: 3,
                              color: ThalabPalette.readable(
                                context,
                                const Color(0xFFB7A888),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                Container(
                  width: i == 2 ? 21 : 15,
                  height: i == 2 ? 21 : 15,
                  decoration: BoxDecoration(
                    color: i == 2
                        ? ThalabPalette.accent(context).withValues(alpha: 0.25)
                        : (isDark ? ThalabPalette.card(context) : Colors.white),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: i == 2
                          ? ThalabPalette.accent(context)
                          : const Color(0xFF9DB38A),
                      width: 4,
                    ),
                    boxShadow: i == 2
                        ? [
                            BoxShadow(
                              color: ThalabPalette.accent(context)
                                  .withValues(alpha: 0.14),
                              blurRadius: 0,
                              spreadRadius: 7,
                            ),
                          ]
                        : const [],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    // صدقة جارية جنب رفيقي بنفس أسلوب البطاقات: بذرة اليوم
    // وسلسلة الأيام، والضغط يفتح الركن في رفيق.
    final sadaqahIdea = sadaqahIdeaOfDay(l10n, DateTime.now());
    final sadaqah = card(
      index: 9,
      height: 122,
      colors: const [Color(0xFFE3EFD8), Color(0xFFFFFDF8)],
      label:
          '${l10n.moreSadaqahTitle}${l10n.commonSemanticSeparator}$sadaqahIdea',
      onTap: () => _open(const SadaqahScreen()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: title(l10n.moreSadaqahTitle, size: 18)),
              Icon(
                _sadaqahDoneToday
                    ? Icons.check_circle_rounded
                    : Icons.eco_rounded,
                size: 21,
                color: ThalabPalette.readable(context, const Color(0xFF41652F)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          sub(sadaqahIdea, size: 12.5),
          const Spacer(),
          Row(
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                size: 16,
                color: ThalabPalette.readable(
                  context,
                  ThalabPalette.accentReadable(context),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  l10n.moreSadaqahStreakDays(_sadaqahStreak),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: muted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 112, child: mushaf),
            const SizedBox(width: 10),
            Expanded(
              flex: 88,
              child: Column(
                children: [adhkar, const SizedBox(height: 10), tasbih],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: qibla),
            const SizedBox(width: 10),
            Expanded(child: calendar),
          ],
        ),
        const SizedBox(height: 10),
        ramadan,
        const SizedBox(height: 10),
        recitations,
        const SizedBox(height: 10),
        religiousRadio,
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: rafiqi),
            const SizedBox(width: 10),
            Expanded(child: sadaqah),
          ],
        ),
        const SizedBox(height: 18),
        // نهاية نظيفة: الرسالة وحدها، بلا سطر شرح تحتها.
        FadeSlideIn(
          delay: const Duration(milliseconds: 440),
          child: Text(
            l10n.rafiqHomeEndTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.5,
              fontWeight: FontWeight.w900,
              color: ThalabPalette.readable(context, const Color(0xFF41652F)),
            ),
          ),
        ),
      ],
    );
  }
}
