part of 'rafiq_tab.dart';

/// شبكة أبواب الرئيسية (البنتو والأبواب الستة).
/// اتقصّت من rafiq_tab.dart زي ما هي، بلا أي تغيير.

extension _RafiqTabDoors on _RafiqTabState {
  /// رئيسية v15 كما اعتُمدت من المحاكي بالظبط: بنتو كبير متوازن
  /// قابل للتمرير، المصحف بلاطة طويلة وجنبه الأذكار والسبحة،
  /// ثم القبلة والتقويم، فرمضان، فإذاعة القرآن وصدقة جارية جنب بعض.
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
      Key? key,
      VoidCallback? onTap,
      double? height,
    }) {
      final body = Container(
        key: key,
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

    Text title(String text, {double size = 20, int maxLines = 1}) => Text(
      text,
      maxLines: maxLines,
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
    final khatmaPercent = (_khatmaPagesRead * 100 / 604).round().clamp(0, 100);
    final ramadan = card(
      key: const ValueKey('rafiq-ramadan-card'),
      index: 5,
      height: 150,
      colors: const [Color(0xFFFFF0CF), Color(0xFFFFFDF8)],
      label:
          '${l10n.moreToolRamadanTitle}${l10n.commonSemanticSeparator}$ramadanText'
          '${l10n.commonSemanticSeparator}'
          '${l10n.rafiqHomeRamadanKhatmaProgress(khatmaPercent)}',
      onTap: () => _open(const RamadanModeScreen()),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // مشهد رمضاني هادئ يملأ البطاقة: هلال ونجوم وفانوس
          // بألوان البطاقة نفسها، بلا تكبير فارغ.
          PositionedDirectional(
            end: -26,
            top: -34,
            child: Container(
              width: 128,
              height: 128,
              decoration: BoxDecoration(
                color: const Color(0xFFF2C14E).withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
            ),
          ),
          PositionedDirectional(
            end: 58,
            top: 2,
            child: Icon(
              Icons.star_rounded,
              size: 13,
              color: const Color(0xFFB9821E).withValues(alpha: 0.55),
            ),
          ),
          PositionedDirectional(
            end: 16,
            bottom: 6,
            child: Icon(
              Icons.star_rounded,
              size: 10,
              color: const Color(0xFFB9821E).withValues(alpha: 0.4),
            ),
          ),
          Row(
            children: [
              scene(
                _AlivePulse(
                  phase: 0.15,
                  float: 2,
                  child: Icon(
                    Icons.nightlight_round,
                    size: 38,
                    color: ThalabPalette.readable(
                      context,
                      const Color(0xFFB9821E),
                    ),
                  ),
                ),
                const Color(0xFFFFE3A3),
                size: 66,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title(l10n.moreToolRamadanTitle),
                    const SizedBox(height: 3),
                    sub(ramadanText),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.menu_book_rounded,
                          size: 15,
                          color: ThalabPalette.readable(
                            context,
                            const Color(0xFFB9821E),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            l10n.rafiqHomeRamadanKhatmaProgress(khatmaPercent),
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
                    const SizedBox(height: 6),
                    Container(
                      height: 7,
                      decoration: BoxDecoration(
                        color: ThalabPalette.border(context),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FractionallySizedBox(
                          widthFactor: (_khatmaPagesRead / 604).clamp(
                            0.02,
                            1.0,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFF2C14E), Color(0xFFB9821E)],
                              ),
                              borderRadius: BorderRadius.circular(99),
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

    final quranRadio = card(
      key: const ValueKey('rafiq-quran-radio'),
      index: 7,
      height: 146,
      colors: const [Color(0xFFFFE8D6), Color(0xFFFFF8EE)],
      label:
          '${l10n.rafiqHomeQuranRadioTitle}${l10n.commonSemanticSeparator}'
          '${l10n.rafiqHomeRadioLive}${l10n.commonSemanticSeparator}'
          '${religiousRadioHomeSubtitle(context)}',
      onTap: () => _open(const ReligiousRadioScreen()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              scene(
                Icon(
                  Icons.radio_rounded,
                  size: 30,
                  color: ThalabPalette.accentReadable(context),
                ),
                ThalabPalette.cream,
                size: 54,
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFD64545).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFFD64545),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      l10n.rafiqHomeRadioLive,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                        color: ThalabPalette.readable(
                          context,
                          const Color(0xFFB33737),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          // العنوان كاملًا بلا قص: سطران عند الحاجة وبأكبر خط.
          title(l10n.rafiqHomeQuranRadioTitle, size: 17, maxLines: 2),
          const SizedBox(height: 3),
          Expanded(child: sub(religiousRadioHomeSubtitle(context), size: 12.5)),
        ],
      ),
    );

    // صدقة جارية جنب إذاعة القرآن بنفس ارتفاع البطاقة.
    final sadaqahIdea = sadaqahIdeaOfDay(l10n, DateTime.now());
    final sadaqah = card(
      key: const ValueKey('rafiq-sadaqah-card'),
      index: 8,
      height: 146,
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
        Row(
          children: [
            Expanded(child: quranRadio),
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
