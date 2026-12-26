part of 'music_sheets.dart';

/// المشغّل الكامل وشارة الثعلب.
/// اتقصّ من music_sheets.dart زي ما هو، بلا أي تغيير.

class _FullPlayer extends StatefulWidget {
  const _FullPlayer();

  @override
  State<_FullPlayer> createState() => _FullPlayerState();
}

class _FullPlayerState extends State<_FullPlayer>
    with SingleTickerProviderStateMixin {
  AppLocalizations get l10n => AppLocalizations.of(context);
  final MusicController c = MusicController.instance;
  late final AnimationController _disc;
  double? _dragMs;
  bool _reducedMotion = false;

  @override
  void initState() {
    super.initState();
    _disc = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    );
    c.playing.addListener(_syncDisc);
    _syncDisc();
  }

  void _syncDisc() {
    if (!mounted) return;
    // تقليل الحركة: القرص لا يدور (مرحلة 5).
    if (c.playing.value && !_reducedMotion) {
      _disc.repeat();
    } else {
      _disc.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = ThalabMotion.reduced(context);
    _syncDisc();
  }

  @override
  void dispose() {
    c.playing.removeListener(_syncDisc);
    _disc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: ThalabPalette.background(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: AnimatedBuilder(
        animation: c,
        builder: (context, _) {
          final t = c.current;
          if (t == null) {
            return SizedBox(
              height: 200,
              child: Center(child: Text(l10n.musicNothingPlaying)),
            );
          }
          final isFav = c.favorites.contains(t.id);
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 24),
            child: Column(
              children: [
                _handle(context),
                Row(
                  children: [
                    IconButton(
                      tooltip: l10n.commonClose,
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 32,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            l10n.musicNowPlaying,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            t.folder,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ThalabPalette.accent(context),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.trimmerTitle,
                      icon: Icon(
                        Icons.content_cut_rounded,
                        color: ThalabPalette.accent(context),
                      ),
                      onPressed: () {
                        final nav = Navigator.of(context);
                        nav.pop();
                        openTrimmerFor(nav.context, t);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildDisc(dark, t),
                const SizedBox(height: 22),
                Text(
                  c.titleOf(t),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  t.metadataLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: ThalabPalette.muted(context),
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: l10n.musicTabFavorites,
                      icon: Icon(
                        isFav
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: isFav
                            ? ThalabPalette.readable(
                                context,
                                ThalabPalette.accentReadable(context),
                              )
                            : ThalabPalette.muted(context),
                      ),
                      onPressed: () => c.toggleFavorite(t.id),
                    ),
                    IconButton(
                      tooltip: l10n.musicAddToPlaylist,
                      icon: Icon(
                        Icons.playlist_add_rounded,
                        color: ThalabPalette.accent(context),
                      ),
                      onPressed: () => showAddToPlaylistSheet(
                        context,
                        <ThalabAudioTrack>[t],
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.commonShare,
                      icon: Icon(
                        Icons.share_rounded,
                        color: ThalabPalette.muted(context),
                      ),
                      onPressed: () => Share.shareXFiles([XFile(t.path)]),
                    ),
                    IconButton(
                      tooltip: l10n.musicTrackInfoTooltip,
                      icon: Icon(
                        Icons.info_outline_rounded,
                        color: ThalabPalette.muted(context),
                      ),
                      onPressed: () => showTrackInfo(context, t),
                    ),
                    IconButton(
                      tooltip: AppLocalizations.of(context).musicLyrics,
                      icon: Icon(
                        c.hasLyrics(t.id)
                            ? Icons.lyrics_rounded
                            : Icons.lyrics_outlined,
                        color: c.hasLyrics(t.id)
                            ? ThalabPalette.accent(context)
                            : ThalabPalette.muted(context),
                      ),
                      onPressed: () => showLyricsSheet(context, t),
                    ),
                  ],
                ),
                _buildSeek(),
                const SizedBox(height: 6),
                _buildSleepChip(),
                const SizedBox(height: 8),
                _buildMainTransport(),
                const SizedBox(height: 14),
                _buildSecondaryRow(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDisc(bool dark, ThalabAudioTrack t) {
    // قرص المشغّل يأخذ ألوان غلاف الألبوم المولّد نفسه، وشارة الثعلب ثابتة.
    final colors = audioCoverColors(t.coverSeed);
    return Container(
      width: 220,
      height: 220,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ThalabPalette.accent(context).withValues(alpha: 0.12),
        border: Border.all(
          color: ThalabPalette.accent(context).withValues(alpha: 0.35),
          width: 2,
        ),
      ),
      child: RotationTransition(
        turns: _disc,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Center(
            child: Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                color: ThalabPalette.background(context),
                shape: BoxShape.circle,
              ),
              child: AnimatedBuilder(
                animation: _disc,
                builder: (_, child) => Transform.rotate(
                  angle: -_disc.value * 2 * math.pi,
                  child: child,
                ),
                child: const _FoxBadge(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSeek() {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[c.position, c.duration]),
        builder: (context, _) {
          final total = c.duration.value.inMilliseconds.toDouble();
          final maxMs = total < 1 ? 1.0 : total;
          final cur = (_dragMs ?? c.position.value.inMilliseconds.toDouble())
              .clamp(0.0, maxMs)
              .toDouble();
          return Column(
            children: [
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 7,
                  ),
                ),
                child: Slider(
                  value: cur,
                  min: 0,
                  max: maxMs,
                  activeColor: ThalabPalette.accent(context),
                  inactiveColor: ThalabPalette.accent(context)
                      .withValues(alpha: 0.18),
                  onChanged: (v) => setState(() => _dragMs = v),
                  onChangeEnd: (v) {
                    c.seek(Duration(milliseconds: v.round()));
                    setState(() => _dragMs = null);
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      fmtClockSeconds((cur / 1000).floor()),
                      style: TextStyle(
                        fontSize: 12,
                        color: ThalabPalette.muted(context),
                      ),
                    ),
                    Text(
                      fmtClockSeconds((maxMs / 1000).floor()),
                      style: TextStyle(
                        fontSize: 12,
                        color: ThalabPalette.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSleepChip() {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[c.sleepLeft, c.sleepLabel]),
      builder: (context, _) {
        if (!c.sleepActive) return const SizedBox.shrink();
        final txt = c.sleepAtTrackEnd
            ? l10n.musicSleepAtTrackEnd
            : '${c.sleepLabel.value} • ${fmtClockSeconds(c.sleepLeft.value)}';
        return PressableScale(
          semanticLabel: txt,
          onTap: () => showSleepSheet(context),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: ThalabPalette.accent(context).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.bedtime_rounded,
                  size: 18,
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accent(context),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  txt,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    color: ThalabPalette.readable(
                      context,
                      ThalabPalette.accent(context),
                    ),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMainTransport() {
    final repeatIcon = c.repeat == RepeatMode.one
        ? Icons.repeat_one_rounded
        : Icons.repeat_rounded;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: l10n.musicShuffleTooltip,
          icon: Icon(
            Icons.shuffle_rounded,
            color: c.shuffle
                ? ThalabPalette.accent(context)
                : ThalabPalette.muted(context),
          ),
          onPressed: c.toggleShuffle,
        ),
        IconButton(
          tooltip: l10n.musicPreviousTrack,
          iconSize: 38,
          icon: const Icon(Icons.skip_previous_rounded),
          onPressed: c.previous,
        ),
        PressableScale(
          semanticLabel: l10n.musicPlayPauseTooltip,
          onTap: () {
            Haptics.selectionClick();
            c.togglePlay();
          },
          child: Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              // النشط الفعلي: بني دافئ هادئ ليلًا بظل أسود،
              // وخام فاتحًا كما كان.
              color: ThalabTheme.foxOrange,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.black.withValues(alpha: 0.36)
                      : Colors.black.withValues(alpha: 0.10),
                  blurRadius: 18,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: ValueListenableBuilder<bool>(
              valueListenable: c.loadingSource,
              builder: (context, loading, _) => loading
                  ? SizedBox(
                      width: 34,
                      height: 34,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: ThalabTheme.onAccent,
                      ),
                    )
                  : ValueListenableBuilder<bool>(
                      valueListenable: c.playing,
                      builder: (context, p, _) => Icon(
                        p ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: ThalabTheme.onAccent,
                        size: 42,
                      ),
                    ),
            ),
          ),
        ),
        IconButton(
          tooltip: l10n.musicNextTrack,
          iconSize: 38,
          icon: const Icon(Icons.skip_next_rounded),
          onPressed: () => c.next(),
        ),
        IconButton(
          tooltip: l10n.musicRepeatTooltip,
          icon: Icon(
            repeatIcon,
            color: c.repeat != RepeatMode.off
                ? ThalabPalette.accent(context)
                : ThalabPalette.muted(context),
          ),
          onPressed: c.cycleRepeat,
        ),
      ],
    );
  }

  Widget _buildSecondaryRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: l10n.musicBack10,
          iconSize: 28,
          icon: const Icon(Icons.replay_10_rounded),
          onPressed: () => c.seekRelative(-10),
        ),
        PopupMenuButton<double>(
          tooltip: l10n.musicSpeedTooltip,
          onSelected: c.setSpeed,
          itemBuilder: (_) => <double>[0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
              .map(
                (s) => PopupMenuItem<double>(
                  value: s,
                  child: Text('${s}x', textDirection: TextDirection.ltr),
                ),
              )
              .toList(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: c.speed == 1.0
                    ? ThalabPalette.borderLight
                    : ThalabPalette.accent(context),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.speed_rounded,
                  size: 18,
                  color: c.speed == 1.0 ? null : ThalabPalette.accent(context),
                ),
                const SizedBox(width: 4),
                Text(
                  '${c.speed}x',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: c.speed == 1.0
                        ? null
                        : ThalabPalette.accent(context),
                  ),
                ),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: l10n.musicSleepTimer,
          icon: Icon(
            Icons.bedtime_rounded,
            color: c.sleepActive
                ? ThalabPalette.accent(context)
                : ThalabPalette.muted(context),
          ),
          onPressed: () => showSleepSheet(context),
        ),
        IconButton(
          tooltip: AppLocalizations.of(context).musicEq,
          icon: Icon(
            Icons.equalizer_rounded,
            color: c.eqSettings.enabled
                ? ThalabPalette.accent(context)
                : ThalabPalette.muted(context),
          ),
          onPressed: () => showEqualizerSheet(context),
        ),
        IconButton(
          tooltip: l10n.musicQueueTooltip,
          icon: Icon(
            Icons.queue_music_rounded,
            color: ThalabPalette.accent(context),
          ),
          onPressed: () => showQueueSheet(context),
        ),
        IconButton(
          tooltip: l10n.musicForward10,
          iconSize: 28,
          icon: const Icon(Icons.forward_10_rounded),
          onPressed: () => c.seekRelative(10),
        ),
      ],
    );
  }
}

class _FoxBadge extends StatelessWidget {
  const _FoxBadge();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: FoxMascot(size: 56, mood: FoxMood.happy, showBadge: false),
    );
  }
}
