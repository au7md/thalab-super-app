part of 'music_studio_screen.dart';

class _TrackTile extends StatelessWidget {
  final ThalabAudioTrack track;
  final String title;
  final bool isCurrent;
  final bool isPlaying;
  final bool isFav;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onFav;
  final VoidCallback onMenu;

  const _TrackTile({
    required this.track,
    required this.title,
    required this.isCurrent,
    required this.isPlaying,
    required this.isFav,
    required this.selected,
    required this.selectionMode,
    required this.onTap,
    required this.onLongPress,
    required this.onFav,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final border = dark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
    final colors = track.sourceType == 'recording'
        ? <Color>[ThalabTheme.foxOrange, ThalabTheme.foxOrangeLight]
        : audioCoverColors(track.title);
    final dur =
        track.durationSeconds > 0 ? fmtClockSeconds(track.durationSeconds) : '';
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
        decoration: BoxDecoration(
          color: selected
              ? ThalabTheme.foxOrange.withValues(alpha: 0.18)
              : isCurrent
                  ? ThalabTheme.foxOrange.withValues(alpha: 0.1)
                  : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: (selected || isCurrent) ? ThalabTheme.foxOrange : border),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    colors: colors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                      color: colors[0].withValues(alpha: 0.28),
                      blurRadius: 8,
                      offset: const Offset(0, 3))
                ],
              ),
              child: Center(
                child: (!selected && isCurrent && isPlaying)
                    ? const _EqualizerBars()
                    : Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : (track.sourceType == 'recording'
                                ? Icons.mic_rounded
                                : Icons.music_note_rounded),
                        color: Colors.white,
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: isCurrent ? ThalabTheme.foxOrange : null,
                      )),
                  const SizedBox(height: 2),
                  Text('${track.folder}${dur.isEmpty ? '' : ' • $dur'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontSize: 11, color: thalabMuted(context))),
                ],
              ),
            ),
            if (!selectionMode) ...[
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                    isFav
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 20,
                    color: isFav ? Colors.redAccent : thalabMuted(context)),
                onPressed: onFav,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.more_vert_rounded,
                    size: 20, color: thalabMuted(context)),
                onPressed: onMenu,
              ),
            ] else
              const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }
}

class _TopActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final String emoji;
  final VoidCallback onTap;

  const _TopActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.emoji,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return PressableScale(
      onTap: onTap,
      child: Container(
        height: 92,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              accent.withValues(alpha: isDark ? 0.24 : 0.14),
              theme.cardColor
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(22),
          border:
              Border.all(color: accent.withValues(alpha: isDark ? 0.34 : 0.28)),
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              start: -6,
              bottom: -12,
              child: Opacity(
                  opacity: 0.16,
                  child: Text(emoji, style: const TextStyle(fontSize: 58))),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.18),
                        shape: BoxShape.circle),
                    child: Icon(icon, color: accent, size: 18),
                  ),
                  const Spacer(),
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13.5)),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: thalabMuted(context), fontSize: 10.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _PillButton(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        Haptics.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: ThalabTheme.foxOrange.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border:
              Border.all(color: ThalabTheme.foxOrange.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: ThalabTheme.foxOrange),
            const SizedBox(width: 4),
            Text(label,
                style: TextStyle(
                    color: ThalabTheme.foxOrange,
                    fontWeight: FontWeight.w800,
                    fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _SmartCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final int count;
  final Color color;
  final VoidCallback onTap;
  const _SmartCard({
    required this.icon,
    required this.title,
    required this.count,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color, color.withValues(alpha: 0.7)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.white, size: 24),
            const SizedBox(height: 10),
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 13)),
            const SizedBox(height: 2),
            Text(tracksCountAr(count),
                style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

/// غلاف المجلد/القائمة: موزايك من أول 4 مقاطع
class _FolderMosaic extends StatelessWidget {
  final List<ThalabAudioTrack> tracks;
  final double size;
  const _FolderMosaic({required this.tracks, this.size = 46});

  @override
  Widget build(BuildContext context) {
    final picks = tracks.take(4).map((t) => audioCoverColors(t.title)).toList();
    Widget tile(List<Color> c) => Expanded(
          child: Container(
            margin: const EdgeInsets.all(1.5),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  colors: c,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        );
    List<Color> at(int i) => picks.length > i ? picks[i] : picks.first;
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(12)),
      child: picks.isEmpty
          ? Icon(Icons.folder_rounded, color: ThalabTheme.foxOrange, size: 22)
          : picks.length == 1
              ? Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: picks.first),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.music_note_rounded,
                      color: Colors.white, size: 20),
                )
              : Column(
                  children: [
                    Expanded(child: Row(children: [tile(at(0)), tile(at(1))])),
                    Expanded(child: Row(children: [tile(at(2)), tile(at(3))])),
                  ],
                ),
    );
  }
}

/// موجات صوت متحركة تظهر على المقطع الذي يعمل الآن.
class _EqualizerBars extends StatefulWidget {
  const _EqualizerBars();

  @override
  State<_EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<_EqualizerBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List<Widget>.generate(4, (i) {
            final h = 6 +
                16 *
                    (0.5 + 0.5 * math.sin(2 * math.pi * (_c.value + i * 0.23)));
            return Container(
              width: 4,
              height: h,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(2)),
            );
          }),
        );
      },
    );
  }
}
