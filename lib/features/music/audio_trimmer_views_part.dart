part of 'audio_trimmer_screen.dart';

// جزء من مكتبة audio_trimmer_screen.dart، فالدوال دي أعضاء في _AudioTrimmerStudioScreenState
// وsetState داخلها نداء مشروع.
// ignore_for_file: invalid_use_of_protected_member

/// واجهة استوديو قص الصوت: حالة التحميل والفشل، الشريط، الموجة،
/// النقل، الضبط الدقيق، العلامات — نقل حرفي من audio_trimmer_screen.dart
/// بلا أي تغيير سلوك.
extension _AudioTrimmerViewsPart on _AudioTrimmerStudioScreenState {
  Widget _buildLoadError(AppLocalizations l10n) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: FadeSlideIn(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.audio_file_rounded,
                size: 44,
                color: ThalabPalette.muted(context),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.trimmerLoadError,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ThalabPalette.muted(context),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  setState(() => _loadError = null);
                  // قبل أول تحميل ناجح _total ما زالت القيمة
                  // الافتراضية: تحديد كامل لا 0..1 ثانية ملتصقة.
                  if (_total > 1) {
                    _loadWorking(_working, start: _start, end: _end);
                  } else {
                    _loadWorking(_working);
                  }
                },
                icon: const Icon(Icons.refresh_rounded),
                label: Text(l10n.trimmerRetry),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBusyOverlay() {
    return Positioned.fill(
      child: Container(
        color: ThalabPalette.ink.withValues(alpha: 0.35),
        alignment: Alignment.center,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 22),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Semantics(
            liveRegion: true,
            label: _busyLabel,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: ThalabPalette.accent(context)),
                const SizedBox(height: 14),
                ExcludeSemantics(
                  child: Text(
                    _busyLabel,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selLen = _end - _start;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
      children: [
        Row(
          children: [
            Icon(
              Icons.graphic_eq_rounded,
              color: ThalabPalette.accentIcon(context),
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.initialTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
            ),
            if (_hasEdits)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: ThalabPalette.accent(context).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  l10n.trimmerEditsCount('${_undo.length}'),
                  style: TextStyle(
                    color: ThalabPalette.accent(context),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _TimeBox(
                label: l10n.trimmerStart,
                time: AudioStudioUtils.clock(_start),
                cardBg: _cardBg,
                borderColor: _border,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _TimeBox(
                label: l10n.trimmerSelected,
                time: AudioStudioUtils.clock(selLen),
                cardBg: ThalabPalette.accent(context).withValues(alpha: 0.12),
                borderColor: ThalabPalette.accent(context),
                highlight: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _TimeBox(
                label: l10n.trimmerEnd,
                time: AudioStudioUtils.clock(_end),
                cardBg: _cardBg,
                borderColor: _border,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        FadeSlideIn(child: _buildWaveform(l10n)),
        const SizedBox(height: 16),
        Center(
          child: ValueListenableBuilder<double>(
            valueListenable: _pos,
            builder: (context, v, _) => Text(
              AudioStudioUtils.clock(v),
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                fontSize: 38,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ),
        Center(
          child: Text(
            l10n.trimmerTotalDuration(AudioStudioUtils.clock(_total)),
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontSize: 12.5,
            ),
          ),
        ),
        const SizedBox(height: 14),
        FadeSlideIn(delay: ThalabMotion.stagger, child: _buildTransport(l10n)),
        const SizedBox(height: 12),
        // كارتا التحرير فوق «ضبط دقيق» بطلب أحمد: الفعل الرئيسي
        // قبل الضبط التفصيلي، وبقياس أصغر قليلًا.
        FadeSlideIn(
          delay: ThalabMotion.stagger * 2,
          child: Row(
            children: [
              Expanded(
                child: _ActionButton(
                  icon: Icons.content_cut_rounded,
                  label: l10n.trimmerKeep,
                  hint: l10n.trimmerKeepHint,
                  color: ThalabPalette.accent(context),
                  onTap: () => _apply('keep'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  icon: Icons.delete_sweep_rounded,
                  label: l10n.trimmerCut,
                  hint: l10n.trimmerCutHint,
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accentReadable(context),
                  ),
                  onTap: () => _apply('cut'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FadeSlideIn(
          delay: ThalabMotion.stagger * 3,
          child: _buildFineTune(l10n),
        ),
        if (_bookmarks.isNotEmpty && !_hasEdits) ...[
          const SizedBox(height: 14),
          _buildBookmarks(l10n),
        ],
      ],
    );
  }

  Widget _buildWaveform(AppLocalizations l10n) {
    return Semantics(
      container: true,
      label: l10n.trimmerWaveformLabel(
        AudioStudioUtils.clock(_start),
        AudioStudioUtils.clock(_end),
        AudioStudioUtils.clock(_end - _start),
      ),
      hint: l10n.trimmerWaveformHint,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                if (w > 0) {
                  _seekTo(
                    trimWaveSeconds(
                      d.localPosition.dx,
                      total: _total,
                      width: w,
                    ),
                  );
                }
              },
              onPanStart: (d) => _onPanStart(d, w),
              onPanUpdate: (d) => _onPanUpdate(d, w),
              onPanEnd: (_) => _onPanEnd(),
              onPanCancel: _onPanEnd,
              child: Container(
                height: 200,
                decoration: BoxDecoration(
                  color: _isDark ? ThalabPalette.night : ThalabPalette.ink,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: _border, width: 1.5),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(25),
                  // نبضات المؤشر تعيد رسم الموجة فقط لا الشاشة كلها.
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: Size(w, 200),
                      painter: _WavePainter(
                        wave: _wave,
                        total: _total,
                        start: _start,
                        end: _end,
                        bookmarks: _bookmarks,
                        playhead: _pos,
                        accentColor: ThalabPalette.accent(context),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTransport(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            tooltip: _loop ? l10n.trimmerLoopOn : l10n.trimmerLoopOff,
            icon: Icon(
              Icons.repeat_rounded,
              color: _loop
                  ? ThalabPalette.accent(context)
                  : ThalabPalette.muted(context),
            ),
            onPressed: () => setState(() => _loop = !_loop),
          ),
          IconButton(
            tooltip: l10n.trimmerBack3,
            icon: const Icon(Icons.rotate_left_rounded, size: 28),
            onPressed: () => _seekTo(_pos.value - 3),
          ),
          PressableScale(
            semanticLabel: _playing ? l10n.trimmerPause : l10n.trimmerPlay,
            onTap: _togglePlay,
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: ThalabPalette.readable(
                  context,
                  ThalabPalette.accentReadable(context),
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: ThalabPalette.accentReadable(context)
                        .withValues(alpha: 0.3),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Icon(
                _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: ThalabPalette.ivory,
                size: 36,
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.trimmerForward3,
            icon: const Icon(Icons.rotate_right_rounded, size: 28),
            onPressed: () => _seekTo(_pos.value + 3),
          ),
          Semantics(
            button: true,
            label: l10n.trimmerSpeed('${_speed}x'),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _cycleSpeed,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _speed == 1.0
                        ? _border
                        : ThalabPalette.accent(context),
                  ),
                ),
                child: Text(
                  '${_speed}x',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: _speed == 1.0 ? null : ThalabPalette.accent(context),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFineTune(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                Icons.tune_rounded,
                size: 18,
                color: ThalabPalette.accent(context),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.trimmerFineTune,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _resetSelection,
                icon: const Icon(Icons.restore_rounded, size: 18),
                label: Text(l10n.trimmerSelectAll),
              ),
            ],
          ),
          // منزلقات حقيقية: قارئ الشاشة يضبطها كعنصر قابل للتعديل
          // ويعلن الوقت، بدل مقابض سحب لا يراها.
          _trimSlider(
            label: l10n.trimmerStartSlider,
            value: _start,
            min: 0,
            max: (_end - trimMinSelectionSec).clamp(0.0, _total).toDouble(),
            onChanged: (v) => _setStart(v, seek: false),
            onChangeEnd: (_) => _seekTo(_start),
          ),
          _nudgeRow(
            l10n.trimmerStart,
            l10n: l10n,
            onMinus: () => _setStart(_start - 0.1),
            onPlus: () => _setStart(_start + 0.1),
            onHere: () => _setStart(_pos.value),
          ),
          const SizedBox(height: 8),
          _trimSlider(
            label: l10n.trimmerEndSlider,
            value: _end,
            min: (_start + trimMinSelectionSec).clamp(0.0, _total).toDouble(),
            max: _total,
            onChanged: (v) => _setEnd(v, seek: false),
            onChangeEnd: (_) => _seekTo(math.max(_start, _end - 1.2)),
          ),
          _nudgeRow(
            l10n.trimmerEnd,
            l10n: l10n,
            onMinus: () => _setEnd(_end - 0.1),
            onPlus: () => _setEnd(_end + 0.1),
            onHere: () => _setEnd(_pos.value),
          ),
        ],
      ),
    );
  }

  Widget _trimSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
    required ValueChanged<double> onChangeEnd,
  }) {
    final safeMax = max > min ? max : min + trimMinSelectionSec;
    return Slider(
      value: value.clamp(min, safeMax).toDouble(),
      min: min,
      max: safeMax,
      // خطوات 0.1 ثانية للملفات القصيرة؛ الطويلة انزلاق حر حتى لا
      // تصبح كل خطوة دلالية قفزة ضخمة أو عدد الخطوات عبثيًا.
      divisions: _total <= 600 ? ((_total * 10).round()).clamp(1, 6000) : null,
      label: AudioStudioUtils.clock(value),
      semanticFormatterCallback: (v) => '$label ${AudioStudioUtils.clock(v)}',
      activeColor: ThalabPalette.accent(context),
      onChanged: onChanged,
      onChangeEnd: onChangeEnd,
    );
  }

  Widget _nudgeRow(
    String label, {
    required AppLocalizations l10n,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
    required VoidCallback onHere,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 58,
          child: Text(
            label,
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontSize: 12.5,
            ),
          ),
        ),
        _miniButton('−0.1', onMinus),
        const SizedBox(width: 6),
        _miniButton('+0.1', onPlus),
        const Spacer(),
        _miniButton(l10n.trimmerAtPlayhead, onHere, accent: true),
      ],
    );
  }

  Widget _miniButton(String text, VoidCallback onTap, {bool accent = false}) {
    return Semantics(
      button: true,
      label: text,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Haptics.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: accent
                ? ThalabPalette.accent(context).withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: accent ? ThalabPalette.accent(context) : _border,
            ),
          ),
          child: ExcludeSemantics(
            child: Text(
              text,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: accent ? ThalabPalette.accent(context) : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBookmarks(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.flag_rounded,
                size: 18,
                color: ThalabPalette.accent(context),
              ),
              const SizedBox(width: 6),
              Text(
                l10n.trimmerBookmarks,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n.trimmerBookmarksHint,
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _bookmarks.map((s) {
              return Semantics(
                button: true,
                label: l10n.trimmerBookmarkLabel(
                  AudioStudioUtils.clock(s.toDouble(), hundredths: false),
                ),
                hint: l10n.trimmerBookmarksHint,
                onTap: () {
                  Haptics.selectionClick();
                  _seekTo(s.toDouble());
                },
                onLongPress: () {
                  Haptics.mediumImpact();
                  _setStart(s.toDouble());
                  _seekTo(s.toDouble());
                },
                child: GestureDetector(
                  excludeFromSemantics: true,
                  onTap: () {
                    Haptics.selectionClick();
                    _seekTo(s.toDouble());
                  },
                  onLongPress: () {
                    Haptics.mediumImpact();
                    _setStart(s.toDouble());
                    _seekTo(s.toDouble());
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: ThalabPalette.accent(context)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: ThalabPalette.accent(context)
                            .withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.flag_rounded,
                          size: 14,
                          color: ThalabPalette.accent(context),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          AudioStudioUtils.clock(
                            s.toDouble(),
                            hundredths: false,
                          ),
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
