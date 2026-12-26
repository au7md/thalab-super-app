part of 'music_studio_screen.dart';

class _TrackTile extends StatelessWidget {
  final ThalabAudioTrack track;
  final String title;
  final bool isCurrent;
  final bool isPlaying;
  final bool isLoading;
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
    this.isLoading = false,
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
    final border = dark ? ThalabPalette.borderDark : ThalabPalette.borderLight;
    final colors = track.sourceType == 'recording'
        ? <Color>[
            ThalabPalette.accent(context),
            ThalabPalette.accentSecondary(context),
          ]
        : audioCoverColors(track.coverSeed);
    final dur = track.durationSeconds > 0
        ? fmtClockSeconds(track.durationSeconds)
        : '';
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
        decoration: BoxDecoration(
          color: selected
              ? ThalabPalette.accent(context).withValues(alpha: 0.18)
              : isCurrent
              ? ThalabPalette.accent(context).withValues(alpha: 0.1)
              : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: (selected || isCurrent)
                ? ThalabPalette.accent(context)
                : border,
          ),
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
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              // غلاف مولّد بصدق (لا صورة وسم متاحة): تدرّج ثابت للألبوم
              // وحرفه الأول؛ زخرفي لقارئ الشاشة لأن العنوان بجانبه.
              child: ExcludeSemantics(
                child: Center(
                  child: (!selected && isCurrent && isLoading)
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: ThalabPalette.ivory,
                          ),
                        )
                      : (!selected && isCurrent && isPlaying)
                      ? const _EqualizerBars()
                      : selected
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: ThalabPalette.ivory,
                        )
                      : track.sourceType == 'recording'
                      ? const Icon(
                          Icons.mic_rounded,
                          color: ThalabPalette.ivory,
                        )
                      : Text(
                          track.coverInitial,
                          style: const TextStyle(
                            color: ThalabPalette.ivory,
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: isCurrent
                          ? ThalabPalette.readable(
                              context,
                              ThalabPalette.accent(context),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${track.metadataLine}${dur.isEmpty ? '' : ' • $dur'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: ThalabType.captionLg,
                      color: ThalabPalette.muted(context),
                    ),
                  ),
                ],
              ),
            ),
            if (!selectionMode) ...[
              IconButton(
                tooltip: AppLocalizations.of(context).musicTabFavorites,
                constraints: const BoxConstraints(
                  minWidth: ThalabTouch.min,
                  minHeight: ThalabTouch.min,
                ),
                icon: Icon(
                  isFav
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 20,
                  color: isFav
                      ? ThalabPalette.readable(
                          context,
                          ThalabPalette.accentReadable(context),
                        )
                      : ThalabPalette.muted(context),
                ),
                onPressed: onFav,
              ),
              IconButton(
                tooltip: AppLocalizations.of(context).musicMoreOptions,
                constraints: const BoxConstraints(
                  minWidth: ThalabTouch.min,
                  minHeight: ThalabTouch.min,
                ),
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: ThalabPalette.muted(context),
                ),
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
  final VoidCallback onTap;

  const _TopActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return PressableScale(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 92),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              accent.withValues(alpha: isDark ? 0.24 : 0.14),
              theme.cardColor,
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: accent.withValues(alpha: isDark ? 0.34 : 0.28),
          ),
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              start: -6,
              bottom: -12,
              child: Opacity(
                opacity: 0.16,
                child: Icon(icon, size: 58, color: accent),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: accent, size: 18),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ThalabPalette.muted(context),
                      fontSize: ThalabType.captionLg,
                    ),
                  ),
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
  const _PillButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        Haptics.selectionClick();
        onTap();
      },
      child: Container(
        // أصغر قليلًا بطلب أحمد: 40 بدل 44، بأيقونة وخط متناسقين.
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: ThalabPalette.accent(context).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: ThalabPalette.accent(context).withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: ThalabPalette.readable(
                context,
                ThalabPalette.accent(context),
              ),
            ),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                color: ThalabPalette.readable(
                  context,
                  ThalabPalette.accent(context),
                ),
                fontWeight: FontWeight.w800,
                fontSize: ThalabType.bodySm,
              ),
            ),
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
            // سطح هادئ بلمسة لون خفيفة كبطاقات رفيق.
            colors: [
              Color.alphaBlend(
                color.withValues(
                  alpha: ThalabPalette.isDark(context) ? 0.18 : 0.12,
                ),
                ThalabPalette.card(context),
              ),
              ThalabPalette.card(context),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: ThalabPalette.text(context), size: 24),
            const SizedBox(height: 10),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: ThalabPalette.text(context),
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              tracksCountLocalized(AppLocalizations.of(context), count),
              style: TextStyle(
                color: ThalabPalette.text(context),
                fontSize: ThalabType.captionLg,
              ),
            ),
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
            end: Alignment.bottomRight,
          ),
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
        color: ThalabPalette.ivory.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
      ),
      child: picks.isEmpty
          ? Icon(
              Icons.folder_rounded,
              color: ThalabPalette.accentIcon(context),
              size: 22,
            )
          : picks.length == 1
          ? Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: picks.first),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.music_note_rounded,
                color: ThalabPalette.ivory,
                size: 20,
              ),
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
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // تقليل الحركة: أشرطة ثابتة لا رقص مستمر (مرحلة 5).
    if (ThalabMotion.reduced(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // تقليل الحركة: أعمدة ثابتة بدل موجة لا تهدأ.
    if (ThalabMotion.reduced(context)) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List<Widget>.generate(
          4,
          (i) => Container(
            width: 4,
            height: 8.0 + i * 3,
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            decoration: BoxDecoration(
              color: ThalabPalette.ivory,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List<Widget>.generate(4, (i) {
            final h =
                6 +
                16 *
                    (0.5 + 0.5 * math.sin(2 * math.pi * (_c.value + i * 0.23)));
            return Container(
              width: 4,
              height: h,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: ThalabPalette.ivory,
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        );
      },
    );
  }
}
