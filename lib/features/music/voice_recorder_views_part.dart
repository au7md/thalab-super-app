part of 'voice_recorder_screen.dart';

// جزء من مكتبة voice_recorder_screen.dart، فالدوال دي أعضاء في _VoiceRecorderScreenState
// وsetState داخلها نداء مشروع.
// ignore_for_file: invalid_use_of_protected_member

/// واجهة استوديو التسجيل: بطاقة التسجيل الحية وبطاقة كل مقطع —
/// نقل حرفي من voice_recorder_screen.dart بلا أي تغيير سلوك.
extension _VoiceRecorderViewsPart on _VoiceRecorderScreenState {
  Widget _buildRecorderCard() {
    final accent = _isRecording
        ? ThalabPalette.accentReadable(context)
        : ThalabPalette.accent(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _border, width: 1.5),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              _isRecording
                  ? (_isPaused
                        ? l10n.recorderPausedBadge
                        : l10n.recorderRecordingBadge)
                  : l10n.recorderReadyBadge,
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
          ),
          const SizedBox(height: 12),
          // العدّاد والموجة يُبنيان وحدهما من مُبلِّغيهما: لا إعادة
          // بناء للشاشة كل نبضة، ولا تجميد خلف رد قناة النظام.
          ValueListenableBuilder<Duration>(
            valueListenable: _elapsed,
            builder: (context, elapsed, _) => Text(
              formatRecordingElapsed(elapsed),
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                fontSize: 46,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.4,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 56,
            width: double.infinity,
            child: ValueListenableBuilder<int>(
              valueListenable: _waveTick,
              builder: (context, _, _) => CustomPaint(
                painter: _LiveWavePainter(
                  bars: List<double>.from(_waveBars),
                  active: _isRecording && !_isPaused,
                  color: accent,
                  idleColor: _border,
                ),
              ),
            ),
          ),
          if (!_isRecording) ...[
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: List<Widget>.generate(
                _VoiceRecorderScreenState._qualities.length,
                (i) {
                  final sel = i == _qualityIdx;
                  final preset = ThemeController.instance.accent.value;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(
                        '${_VoiceRecorderScreenState._qualities[i].labelFor(AppLocalizations.of(context))} • ${_VoiceRecorderScreenState._qualities[i].bitrate ~/ 1000}k • ${(_VoiceRecorderScreenState._qualities[i].bitrate * 60 / 8 / 1000000).toStringAsFixed(2)} MB/min',
                        style: TextStyle(
                          fontSize: ThalabType.captionLg,
                          fontWeight: FontWeight.w800,
                          color: sel ? preset.onAccent : null,
                        ),
                      ),
                      selected: sel,
                      selectedColor: preset.primary,
                      showCheckmark: false,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: (_) async {
                        setState(() => _qualityIdx = i);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setInt('rec_quality_idx', i);
                      },
                    ),
                  );
                },
              ),
            ),
          ],
          if (_bookmarksSec.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: _bookmarksSec
                  .map(
                    (s) => Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(
                        Icons.flag_rounded,
                        size: 14,
                        color: ThalabPalette.accent(context),
                      ),
                      label: Text(
                        AudioStudioUtils.clock(s.toDouble(), hundredths: false),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              if (_isRecording)
                IconButton(
                  tooltip: l10n.recorderCancelDeleteTooltip,
                  iconSize: 28,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: ThalabPalette.readable(
                      context,
                      ThalabPalette.accentReadable(context),
                    ),
                  ),
                  onPressed: _discard,
                ),
              if (_isRecording)
                IconButton(
                  tooltip: _isPaused
                      ? l10n.recorderResumeTooltip
                      : l10n.recorderPauseTooltip,
                  iconSize: 40,
                  icon: Icon(
                    _isPaused
                        ? Icons.play_circle_filled_rounded
                        : Icons.pause_circle_filled_rounded,
                  ),
                  onPressed: _togglePause,
                ),
              PressableScale(
                semanticLabel: _isRecording
                    ? l10n.recorderStopAndSave
                    : l10n.recorderStartRecording,
                onTap: _isRecording ? _stopAndSave : _startRecording,
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.35),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(
                    _isRecording ? Icons.check_rounded : Icons.mic_rounded,
                    color: ThemeController.instance.accent.value.onAccent,
                    size: 38,
                  ),
                ),
              ),
              if (_isRecording)
                IconButton(
                  tooltip: l10n.recorderBookmarkTooltip,
                  iconSize: 28,
                  icon: Icon(
                    Icons.flag_rounded,
                    color: ThalabPalette.accent(context),
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    final sec = _stopwatch.elapsed.inSeconds;
                    if (_bookmarksSec.length >= 200 ||
                        _bookmarksSec.contains(sec)) {
                      _toast(
                        AppLocalizations.of(context).recorderChapterExists,
                      );
                      return;
                    }
                    setState(() {
                      _bookmarksSec
                        ..add(sec)
                        ..sort();
                    });
                  },
                ),
            ],
          ),
          if (_isRecording)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                l10n.recorderBackgroundNote,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ThalabPalette.muted(context),
                  fontSize: 11.5,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRecTile(_Rec r) {
    final isThis = _playingId == r.id;
    final playing = isThis && _previewPlaying;
    final d = DateTime.fromMillisecondsSinceEpoch(r.dateMs);
    String two(int v) => v.toString().padLeft(2, '0');
    final meta =
        '${d.year}/${two(d.month)}/${two(d.day)} • ${two(d.hour)}:${two(d.minute)}'
        '${r.durationSec > 0 ? ' • ${AudioStudioUtils.clock(r.durationSec.toDouble(), hundredths: false)}' : ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
      decoration: BoxDecoration(
        color: isThis
            ? ThalabPalette.accent(context).withValues(alpha: 0.08)
            : _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isThis ? ThalabPalette.accent(context) : _border,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l10n.recorderPreviewPlayPause,
                iconSize: 38,
                icon: Icon(
                  playing
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_filled_rounded,
                  color: ThalabPalette.accent(context),
                ),
                onPressed: () => _togglePreview(r),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _titleOf(r),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      style: TextStyle(
                        color: ThalabPalette.muted(context),
                        fontSize: ThalabType.captionLg,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.trimmerTitle,
                icon: Icon(
                  Icons.content_cut_rounded,
                  color: ThalabPalette.accentIcon(context),
                  size: 21,
                ),
                onPressed: () => _openTrimmer(r),
              ),
              PopupMenuButton<String>(
                tooltip: l10n.musicMoreOptions,
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: ThalabPalette.muted(context),
                ),
                onSelected: (v) {
                  if (v == 'share') _share(r);
                  if (v == 'rename') _rename(r);
                  if (v == 'info') _showInfo(r);
                  if (v == 'delete') _delete(r);
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'share', child: Text(l10n.commonShare)),
                  PopupMenuItem(
                    value: 'rename',
                    child: Text(l10n.musicTrackRename),
                  ),
                  PopupMenuItem(
                    value: 'info',
                    child: Text(l10n.recorderDetailsAction),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      l10n.commonDelete,
                      style: TextStyle(
                        color: ThalabPalette.readable(
                          context,
                          ThalabPalette.accentReadable(context),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (isThis)
            ValueListenableBuilder<Duration>(
              valueListenable: _prevPos,
              builder: (context, pos, _) {
                final total = _preview.duration ?? Duration.zero;
                final maxMs = total.inMilliseconds <= 0
                    ? 1.0
                    : total.inMilliseconds.toDouble();
                final cur = pos.inMilliseconds
                    .toDouble()
                    .clamp(0.0, maxMs)
                    .toDouble();
                return Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    children: [
                      const SizedBox(width: 8),
                      Text(
                        AudioStudioUtils.clock(cur / 1000, hundredths: false),
                        style: const TextStyle(fontSize: 11),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 6,
                            ),
                          ),
                          child: Slider(
                            value: cur,
                            min: 0,
                            max: maxMs,
                            activeColor: ThalabPalette.accent(context),
                            onChanged: (v) => _preview.seek(
                              Duration(milliseconds: v.round()),
                            ),
                          ),
                        ),
                      ),
                      Text(
                        AudioStudioUtils.clock(maxMs / 1000, hundredths: false),
                        style: const TextStyle(fontSize: 11),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                );
              },
            ),
          if (_chaptersOf(r).isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 4),
              child: ValueListenableBuilder<Duration>(
                valueListenable: _prevPos,
                builder: (context, pos, _) {
                  final chapters = _chaptersOf(r);
                  final activeIdx = isThis
                      ? chapterIndexAt(chapters, pos.inSeconds)
                      : -1;
                  final l10n = AppLocalizations.of(context);
                  return Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: <Widget>[
                      for (var i = 0; i < chapters.length; i++)
                        Semantics(
                          button: true,
                          label: l10n.recorderChapterAt(
                            _chapterTime(chapters[i]),
                          ),
                          hint: l10n.recorderChapterDeleteHint,
                          onTap: () => _seekToChapter(r, chapters[i]),
                          onLongPress: () =>
                              _confirmDeleteChapter(r, chapters[i]),
                          child: ExcludeSemantics(
                            child: GestureDetector(
                              onTap: () => _seekToChapter(r, chapters[i]),
                              onLongPress: () =>
                                  _confirmDeleteChapter(r, chapters[i]),
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: ThalabTouch.min,
                                  minWidth: ThalabTouch.min,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: i == activeIdx
                                      ? ThemeController
                                            .instance
                                            .accent
                                            .value
                                            .primary
                                      : _cardBg,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: _border),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.flag_rounded,
                                      size: 16,
                                      color: i == activeIdx
                                          ? ThemeController
                                                .instance
                                                .accent
                                                .value
                                                .onAccent
                                          : ThalabPalette.readable(
                                              context,
                                              ThalabPalette.accent(context),
                                            ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _chapterTime(chapters[i]),
                                      textDirection: TextDirection.ltr,
                                      style: TextStyle(
                                        fontSize: ThalabType.captionLg,
                                        fontWeight: FontWeight.w800,
                                        color: i == activeIdx
                                            ? ThemeController
                                                  .instance
                                                  .accent
                                                  .value
                                                  .onAccent
                                            : null,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          if (isThis)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
              child: Row(
                children: [
                  IconButton(
                    tooltip: l10n.recorderChapterAt(''),
                    onPressed: _chaptersOf(r).isEmpty
                        ? null
                        : () {
                            final t = previousChapterSec(
                              _chaptersOf(r),
                              _prevPos.value.inSeconds,
                            );
                            if (t != null) _seekToChapter(r, t);
                          },
                    icon: const Icon(Icons.skip_previous_rounded),
                  ),
                  IconButton(
                    tooltip: l10n.recorderChapterAt(''),
                    onPressed: _chaptersOf(r).isEmpty
                        ? null
                        : () {
                            final t = nextChapterSec(
                              _chaptersOf(r),
                              _prevPos.value.inSeconds,
                            );
                            if (t != null) _seekToChapter(r, t);
                          },
                    icon: const Icon(Icons.skip_next_rounded),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, ThalabTouch.min),
                    ),
                    onPressed: () => _addChapterHere(r),
                    icon: Icon(
                      Icons.flag_rounded,
                      size: 18,
                      color: ThalabPalette.readable(
                        context,
                        ThalabPalette.accent(context),
                      ),
                    ),
                    label: Text(
                      AppLocalizations.of(context).recorderAddChapterHere,
                      style: TextStyle(
                        fontSize: ThalabType.body,
                        fontWeight: FontWeight.w800,
                        color: ThalabPalette.readable(
                          context,
                          ThalabPalette.accent(context),
                        ),
                      ),
                    ),
                  ),
                  if (_chaptersOf(r).isNotEmpty)
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context).recorderChaptersHint,
                        style: TextStyle(
                          color: ThalabPalette.muted(context),
                          fontSize: ThalabType.captionLg,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
