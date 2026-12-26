part of 'media_viewer_screen.dart';

/// أدوات استوديو الفيديو: شريط القص الزمني وشارات الوقت وأزرار التبويب
/// وسطر المعلومات — نقل حرفي من pro_video_studio.dart بلا أي تغيير سلوك.

class _FilmstripTimelineTrimmer extends StatelessWidget {
  final String startHandleLabel;
  final String endHandleLabel;
  final double totalSeconds;
  final double startSeconds;
  final double endSeconds;
  final double currentSeconds;
  final void Function(double start, double end, {bool endHandle}) onChanged;

  const _FilmstripTimelineTrimmer({
    required this.startHandleLabel,
    required this.endHandleLabel,
    required this.totalSeconds,
    required this.startSeconds,
    required this.endSeconds,
    required this.currentSeconds,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        const handleW = 18.0;
        final usableW = (w - handleW * 2).clamp(1.0, double.infinity);

        final startX = (startSeconds / totalSeconds) * usableW;
        final endX = (endSeconds / totalSeconds) * usableW;
        final playheadX = handleW + (currentSeconds / totalSeconds) * usableW;

        return SizedBox(
          height: 54,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                margin: const EdgeInsets.symmetric(horizontal: handleW),
                height: 46,
                decoration: BoxDecoration(
                  color: ThalabPalette.nightCard,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(
                    18,
                    (_) => Container(
                      width: 1.5,
                      height: 22,
                      color: Colors.white12,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: startX,
                width: (endX - startX + handleW * 2).clamp(handleW * 2, w),
                height: 50,
                child: Container(
                  decoration: BoxDecoration(
                    color: ThalabPalette.accent(context)
                        .withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: ThalabPalette.accent(context),
                      width: 2.5,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: playheadX.clamp(handleW, w - handleW),
                child: Container(
                  width: 2.5,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: const [
                      BoxShadow(color: Colors.black54, blurRadius: 3),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: startX,
                width: handleW + 8,
                height: 50,
                child: Semantics(
                  slider: true,
                  label: startHandleLabel,
                  value: VideoStudioLogic.formatClock(startSeconds),
                  increasedValue: VideoStudioLogic.formatClock(
                    startSeconds + 1,
                  ),
                  decreasedValue: VideoStudioLogic.formatClock(
                    startSeconds - 1,
                  ),
                  onIncrease: () {
                    final r = VideoStudioLogic.dragTrimStart(
                      start: startSeconds,
                      end: endSeconds,
                      total: totalSeconds,
                      deltaSeconds: 1,
                    );
                    onChanged(r.start, r.end);
                  },
                  onDecrease: () {
                    final r = VideoStudioLogic.dragTrimStart(
                      start: startSeconds,
                      end: endSeconds,
                      total: totalSeconds,
                      deltaSeconds: -1,
                    );
                    onChanged(r.start, r.end, endHandle: true);
                  },
                  child: GestureDetector(
                    onHorizontalDragUpdate: (d) {
                      final deltaSec = (d.delta.dx / usableW) * totalSeconds;
                      final r = VideoStudioLogic.dragTrimStart(
                        start: startSeconds,
                        end: endSeconds,
                        total: totalSeconds,
                        deltaSeconds: deltaSec,
                      );
                      onChanged(r.start, r.end);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: ThalabPalette.accent(context),
                        borderRadius: BorderRadius.horizontal(
                          left: Radius.circular(10),
                        ),
                      ),
                      child: const Icon(
                        Icons.drag_indicator_rounded,
                        color: Colors.white,
                        size: 15,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: endX + handleW - 8,
                width: handleW + 8,
                height: 50,
                child: Semantics(
                  slider: true,
                  label: endHandleLabel,
                  value: VideoStudioLogic.formatClock(endSeconds),
                  increasedValue: VideoStudioLogic.formatClock(endSeconds + 1),
                  decreasedValue: VideoStudioLogic.formatClock(endSeconds - 1),
                  onIncrease: () {
                    final r = VideoStudioLogic.dragTrimEnd(
                      start: startSeconds,
                      end: endSeconds,
                      total: totalSeconds,
                      deltaSeconds: 1,
                    );
                    onChanged(r.start, r.end, endHandle: true);
                  },
                  onDecrease: () {
                    final r = VideoStudioLogic.dragTrimEnd(
                      start: startSeconds,
                      end: endSeconds,
                      total: totalSeconds,
                      deltaSeconds: -1,
                    );
                    onChanged(r.start, r.end, endHandle: true);
                  },
                  child: GestureDetector(
                    onHorizontalDragUpdate: (d) {
                      final deltaSec = (d.delta.dx / usableW) * totalSeconds;
                      final r = VideoStudioLogic.dragTrimEnd(
                        start: startSeconds,
                        end: endSeconds,
                        total: totalSeconds,
                        deltaSeconds: deltaSec,
                      );
                      onChanged(r.start, r.end, endHandle: true);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: ThalabPalette.accent(context),
                        borderRadius: BorderRadius.horizontal(
                          right: Radius.circular(10),
                        ),
                      ),
                      child: const Icon(
                        Icons.drag_indicator_rounded,
                        color: Colors.white,
                        size: 15,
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
  }
}

class _TimeBadge extends StatelessWidget {
  final String label;
  final String time;
  const _TimeBadge({required this.label, required this.time});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          '$label: ',
          style: const TextStyle(color: Colors.white60, fontSize: 12),
        ),
        Text(
          time,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

class _ToolTabBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ToolTabBtn({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = selected ? ThalabPalette.ink : Colors.white70;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: () {
          Haptics.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: ThalabMotion.effective(context, ThalabMotion.navItem),
          curve: ThalabMotion.micro,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            gradient: selected
                ? LinearGradient(
                    colors: [
                      ThalabPalette.accent(context),
                      ThalabPalette.accentSecondary(context),
                    ],
                  )
                : null,
            borderRadius: BorderRadius.circular(18),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: ThalabPalette.accent(context)
                          .withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: c, size: 22),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: c,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  final String label;
  final String value;

  /// زر نسخ اختياري (لالاسم والمسار) بتسمية موطّنة من المستدعي.
  final String? copyLabel;
  final VoidCallback? onCopy;
  const _InfoLine({
    required this.label,
    required this.value,
    this.copyLabel,
    this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              '$label:',
              style: const TextStyle(
                color: ThalabPalette.mutedDark,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          if (onCopy != null)
            IconButton(
              tooltip: copyLabel,
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: onCopy,
            ),
        ],
      ),
    );
  }
}
