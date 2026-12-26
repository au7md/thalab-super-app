part of 'music_studio_screen.dart';

/// المشغّل المصغّر — اتقصّت من music_studio_screen.dart زي ما هي.
extension _MusicStudioPlayer on _MusicStudioScreenState {
  Widget _buildMiniPlayer() {
    final t = c.current;
    if (t == null) return const SizedBox.shrink();
    final bottom = Navigator.canPop(context) ? 12.0 : 92.0;
    return GestureDetector(
      onTap: () => showFullPlayer(context),
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) < -200) showFullPlayer(context);
      },
      // زجاج الطبقة الوظيفية فقط: المشغّل المصغّر تحكّم عائم،
      // صبغة داكنة كثيفة بنص فاتح، والتباين العالي يجعله معتمًا.
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, 0, 14, bottom),
        child: ThalabGlassBar(
          dark: true,
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: c.playing,
                    builder: (context, p, _) => FoxMascot(
                      size: 40,
                      mood: p ? FoxMood.happy : FoxMood.listening,
                      showBadge: false,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.titleOf(t),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ThalabPalette.ivory,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        ValueListenableBuilder<Duration>(
                          valueListenable: c.position,
                          builder: (context, pos, _) =>
                              ValueListenableBuilder<Duration>(
                                valueListenable: c.duration,
                                builder: (context, dur, _) => Text(
                                  '\u200E${fmtDurationShort(pos)} / ${fmtDurationShort(dur)}',
                                  style: const TextStyle(
                                    color: ThalabPalette.ivory,
                                    fontSize: ThalabType.captionLg,
                                  ),
                                ),
                              ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.musicPreviousTrack,
                    constraints: const BoxConstraints(
                      minWidth: ThalabTouch.min,
                      minHeight: ThalabTouch.min,
                    ),
                    icon: const Icon(
                      Icons.skip_previous_rounded,
                      color: ThalabPalette.ivory,
                      size: 24,
                    ),
                    onPressed: c.previous,
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: c.loadingSource,
                    builder: (context, loading, _) =>
                        ValueListenableBuilder<bool>(
                          valueListenable: c.playing,
                          builder: (context, p, _) => IconButton(
                            tooltip: l10n.musicPlayPauseTooltip,
                            constraints: const BoxConstraints(
                              minWidth: ThalabTouch.min,
                              minHeight: ThalabTouch.min,
                            ),
                            // أثناء تحميل أول ضغطة: مؤشر بدل أيقونة صامتة
                            // توحي أن الضغطة لم تصل.
                            icon: loading
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.6,
                                      color: ThalabPalette.ivory,
                                    ),
                                  )
                                : Icon(
                                    p
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: ThalabPalette.ivory,
                                    size: 30,
                                  ),
                            onPressed: c.togglePlay,
                          ),
                        ),
                  ),
                  IconButton(
                    tooltip: l10n.musicNextTrack,
                    constraints: const BoxConstraints(
                      minWidth: ThalabTouch.min,
                      minHeight: ThalabTouch.min,
                    ),
                    icon: const Icon(
                      Icons.skip_next_rounded,
                      color: ThalabPalette.ivory,
                      size: 24,
                    ),
                    onPressed: () => c.next(),
                  ),
                  IconButton(
                    constraints: const BoxConstraints(
                      minWidth: ThalabTouch.min,
                      minHeight: ThalabTouch.min,
                    ),
                    tooltip: l10n.musicClosePlayer,
                    icon: const Icon(
                      Icons.close_rounded,
                      color: ThalabPalette.ivory,
                      size: 22,
                    ),
                    onPressed: c.stopAndClear,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: ValueListenableBuilder<Duration>(
                    valueListenable: c.position,
                    builder: (context, pos, _) =>
                        ValueListenableBuilder<Duration>(
                          valueListenable: c.duration,
                          builder: (context, dur, _) => LinearProgressIndicator(
                            value: dur.inMilliseconds == 0
                                ? 0.0
                                : (pos.inMilliseconds / dur.inMilliseconds)
                                      .clamp(0.0, 1.0)
                                      .toDouble(),
                            minHeight: 3,
                            backgroundColor: ThalabPalette.ivory.withValues(
                              alpha: 0.18,
                            ),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              ThalabPalette.accent(context),
                            ),
                          ),
                        ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
