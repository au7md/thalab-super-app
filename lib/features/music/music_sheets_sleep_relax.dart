part of 'music_sheets.dart';

/// شيت النوم وشيت الاسترخاء.
/// اتقصّ من music_sheets.dart زي ما هو، بلا أي تغيير.

Future<void> showSleepSheet(BuildContext context) {
  final c = MusicController.instance;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Theme.of(context).cardColor,
    shape: _sheetShape(),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _handle(ctx),
            Text(
              AppLocalizations.of(ctx).musicSleepTimer,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              AppLocalizations.of(ctx).musicSleepTimerNote,
              style: TextStyle(color: ThalabPalette.muted(ctx), fontSize: 12.5),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                for (final m in <int>[10, 15, 30, 45, 60, 90])
                  ActionChip(
                    label: Text(
                      AppLocalizations.of(ctx).musicMinutesCount(m),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    onPressed: () {
                      c.startSleep(m, AppLocalizations.of(ctx).musicSleepTimer);
                      Navigator.pop(ctx);
                    },
                  ),
                ActionChip(
                  avatar: const Icon(Icons.stop_circle_outlined, size: 18),
                  label: Text(
                    AppLocalizations.of(ctx).musicUntilTrackEnd,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  onPressed: () {
                    c.startSleepAtTrackEnd();
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
            AnimatedBuilder(
              animation: Listenable.merge(<Listenable>[
                c.sleepLeft,
                c.sleepLabel,
              ]),
              builder: (context, _) {
                if (!c.sleepActive) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: TextButton.icon(
                    onPressed: () {
                      c.cancelSleep();
                      Navigator.pop(ctx);
                    },
                    icon: Icon(
                      Icons.timer_off_rounded,
                      color: ThalabPalette.readable(
                        context,
                        ThalabPalette.accentReadable(context),
                      ),
                    ),
                    label: Text(
                      AppLocalizations.of(ctx).musicStopSleepTimer,
                      style: TextStyle(
                        color: ThalabPalette.readable(
                          context,
                          ThalabPalette.accentReadable(context),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

// =====================================================================
// وضع الاسترخاء (نوم/قراءة/خلط — بلا وضع تركيز)
// =====================================================================
Future<void> showRelaxSheet(BuildContext context) {
  final c = MusicController.instance;
  Widget preset(
    BuildContext ctx,
    String title,
    IconData icon,
    VoidCallback onTap,
  ) {
    return PressableScale(
      onTap: () {
        onTap();
        Navigator.pop(ctx);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: ThalabPalette.accent(context).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: ThalabPalette.accent(context).withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: ThalabPalette.accentIcon(context), size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                ),
                maxLines: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Theme.of(context).cardColor,
    shape: _sheetShape(),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _handle(ctx),
            Row(
              children: [
                Icon(
                  Icons.spa_rounded,
                  color: ThalabPalette.accentIcon(context),
                ),
                SizedBox(width: 8),
                Text(
                  AppLocalizations.of(ctx).musicRelaxTitle,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              AppLocalizations.of(ctx).musicRelaxNote,
              style: TextStyle(color: ThalabPalette.muted(ctx), fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 64,
                    child: preset(
                      ctx,
                      AppLocalizations.of(ctx).musicPresetSleepLabel,
                      Icons.nights_stay_rounded,
                      () => c.startSleep(
                        30,
                        AppLocalizations.of(ctx).musicPresetSleep,
                        autoPlay: true,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 64,
                    child: preset(
                      ctx,
                      AppLocalizations.of(ctx).musicPresetReadingLabel,
                      Icons.menu_book_rounded,
                      () => c.startSleep(
                        45,
                        AppLocalizations.of(ctx).musicPresetReading,
                        autoPlay: true,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 64,
              child: preset(
                ctx,
                AppLocalizations.of(ctx).musicShuffleContinuous,
                Icons.shuffle_rounded,
                () {
                  c.cancelSleep(silent: true);
                  c.repeat = RepeatMode.all;
                  c.playShuffled(c.tracks);
                },
              ),
            ),
            const SizedBox(height: 6),
            AnimatedBuilder(
              animation: Listenable.merge(<Listenable>[
                c.sleepLeft,
                c.sleepLabel,
              ]),
              builder: (context, _) {
                if (!c.sleepActive) return const SizedBox.shrink();
                return TextButton.icon(
                  onPressed: () {
                    c.cancelSleep();
                    Navigator.pop(ctx);
                  },
                  icon: Icon(
                    Icons.timer_off_rounded,
                    color: ThalabPalette.readable(
                      context,
                      ThalabPalette.accentReadable(context),
                    ),
                  ),
                  label: Text(
                    AppLocalizations.of(ctx).musicStopSleepTimer,
                    style: TextStyle(
                      color: ThalabPalette.readable(
                        context,
                        ThalabPalette.accentReadable(context),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

// =====================================================================
// الطابور
// =====================================================================
