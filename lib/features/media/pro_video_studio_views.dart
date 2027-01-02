part of 'media_viewer_screen.dart';

// جزء من مكتبة media_viewer_screen.dart، فالدوال دي أعضاء في
// _ProVideoStudioScreenState وsetState داخلها نداء مشروع.
// ignore_for_file: invalid_use_of_protected_member

/// واجهة استوديو الفيديو: طبقة التصدير ومحرر القص والأدوات — نقل حرفي
/// من pro_video_studio.dart بلا أي تغيير سلوك.
extension _ProVideoStudioViews on _ProVideoStudioScreenState {
  Widget _exportOverlay() {
    final l10n = AppLocalizations.of(context);
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.78),
        alignment: Alignment.center,
        child: Container(
          width: 280,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: ThalabPalette.night,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: ThalabPalette.accent(context).withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FoxMascot(size: 64, mood: FoxMood.listening),
              const SizedBox(height: 14),
              Text(
                _exportLabel,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  semanticsLabel: l10n.videoStudioExportProgress,
                  semanticsValue: _progress > 0
                      ? '${(_progress * 100).round()}%'
                      : null,
                  value: _progress > 0 ? _progress : null,
                  minHeight: 8,
                  backgroundColor: Colors.white12,
                  color: ThalabPalette.accent(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _progress > 0
                    ? '\u200E${(_progress * 100).round()}%'
                    : l10n.videoStudioPreparing,
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: (_cancelRequested || _saving) ? null : _cancelExport,
                child: Text(
                  l10n.commonCancel,
                  style: TextStyle(
                    color: ThalabPalette.accentReadable(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditor() {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
            child: Center(
              child: AspectRatio(
                aspectRatio: _frameAspect,
                child: _studioTab == 1
                    ? _InteractiveCropFrame(
                        normalizedRect: _videoCropRect,
                        lockedAspectRatio: _normRatio,
                        onRectChanged: (r) =>
                            setState(() => _videoCropRect = r),
                        child: ClipRect(child: _videoContent()),
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRect(child: _videoContent()),
                          if (!_cropIsFull)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: LayoutBuilder(
                                  builder: (_, c) => CustomPaint(
                                    painter: _CropMaskPainter(
                                      cropRect: Rect.fromLTRB(
                                        _videoCropRect.left * c.maxWidth,
                                        _videoCropRect.top * c.maxHeight,
                                        _videoCropRect.right * c.maxWidth,
                                        _videoCropRect.bottom * c.maxHeight,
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
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          // الساعة وأيقونة التشغيل وحدهما يتبعان نبضة الموضع؛
          // عزلهما يمنع إعادة بناء الشاشة كل 100ms (GEN-18).
          child: ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: _controller,
            builder: (context, value, _) => Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '\u200E${_fmtSec((value.position.inMilliseconds / 1000.0).clamp(0.0, _totalSec))} \u200E/ \u200E${_fmtSec(_totalSec)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                IconButton(
                  tooltip: value.isPlaying
                      ? l10n.videoStudioPause
                      : l10n.videoStudioPlay,
                  icon: Icon(
                    value.isPlaying
                        ? Icons.pause_circle_filled_rounded
                        : Icons.play_circle_filled_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                  onPressed: () {
                    if (_controller.value.isPlaying) {
                      _userPaused = true;
                      _controller.pause();
                    } else {
                      _userPaused = false;
                      _lifecycleGate.onExplicitUserPlay();
                      _controller.play();
                    }
                  },
                ),
                IconButton(
                  tooltip: l10n.videoStudioRestartSelection,
                  icon: const Icon(
                    Icons.replay_rounded,
                    color: Colors.white70,
                    size: 22,
                  ),
                  onPressed: () {
                    _userPaused = false;
                    _lifecycleGate.onExplicitUserPlay();
                    _controller.seekTo(
                      Duration(milliseconds: (_startSec * 1000).toInt()),
                    );
                    _controller.play();
                  },
                ),
              ],
            ),
          ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(
            18,
            14,
            18,
            18 + MediaQuery.of(context).padding.bottom,
          ),
          decoration: const BoxDecoration(
            color: ThalabPalette.night,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_studioTab == 0) ..._trimTools() else ..._cropTools(),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _ToolTabBtn(
                    icon: Icons.content_cut_rounded,
                    label: l10n.videoStudioTrimTab,
                    selected: _studioTab == 0,
                    onTap: () => setState(() => _studioTab = 0),
                  ),
                  _ToolTabBtn(
                    icon: Icons.crop_rounded,
                    label: l10n.videoStudioCropTab,
                    selected: _studioTab == 1,
                    onTap: () => setState(() => _studioTab = 1),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _trimTools() {
    final l10n = AppLocalizations.of(context);
    return [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _TimeBadge(label: l10n.videoStudioStart, time: _fmtSec(_startSec)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: ThalabPalette.accent(context).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              l10n.videoStudioDuration(_fmtSec(_endSec - _startSec)),
              style: TextStyle(
                color: ThalabPalette.accent(context),
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
              ),
            ),
          ),
          _TimeBadge(label: l10n.videoStudioEnd, time: _fmtSec(_endSec)),
        ],
      ),
      const SizedBox(height: 12),
      // رأس التشغيل وحده يتبع نبضة الموضع؛ المقبضان من حالة
      // الشاشة ويصلان عبر إعادة بناء _trimTools عند السحب.
      ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: _controller,
        builder: (context, value, _) => _FilmstripTimelineTrimmer(
          startHandleLabel: l10n.videoStudioTrimStartHandle,
          endHandleLabel: l10n.videoStudioTrimEndHandle,
          totalSeconds: _totalSec,
          startSeconds: _startSec,
          endSeconds: _endSec,
          currentSeconds: (value.position.inMilliseconds / 1000.0).clamp(
            0.0,
            _totalSec,
          ),
          onChanged: (newStart, newEnd, {bool endHandle = false}) {
            setState(() {
              _startSec = newStart;
              _endSec = newEnd;
            });
            // مقبض النهاية يعاين إطار النهاية (مع إيقاف حتى لا يقفز
            // التكرار للبداية)، ومقبض البداية يعاين البداية. البحث
            // مخنوق 120ms مع بحث أخير مضمون عند توقف السحب.
            if (endHandle && _controller.value.isPlaying) {
              _userPaused = true;
              _controller.pause();
            }
            final target = endHandle
                ? (newEnd - 0.05).clamp(newStart, _totalSec)
                : newStart;
            void seek() {
              _lastTrimSeek = DateTime.now();
              if (mounted && _controllerCreated) {
                _controller.seekTo(
                  Duration(milliseconds: (target * 1000).round()),
                );
              }
            }

            _trimSeekTimer?.cancel();
            if (DateTime.now().difference(_lastTrimSeek) >=
                const Duration(milliseconds: 120)) {
              seek();
            } else {
              _trimSeekTimer = Timer(const Duration(milliseconds: 130), seek);
            }
          },
        ),
      ),
      const SizedBox(height: 14),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white24),
            minimumSize: const Size(0, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: _exporting ? null : _exportAudio,
          icon: Icon(
            Icons.audiotrack_rounded,
            color: ThalabPalette.accent(context),
            size: 19,
          ),
          label: Text(l10n.videoStudioExtractAudio),
        ),
      ),
    ];
  }

  List<Widget> _cropTools() {
    final l10n = AppLocalizations.of(context);
    final aspectLabels = [
      l10n.videoStudioAspectFree,
      l10n.videoStudioAspectOriginal,
      '1:1',
      '4:3',
      '3:4',
      '16:9',
      '9:16',
    ];
    return [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: l10n.videoStudioResetFrame,
            icon: const Icon(Icons.crop_free_rounded, color: Colors.white),
            onPressed: () => setState(() {
              _videoCropRect = const Rect.fromLTWH(0, 0, 1, 1);
              _quarter = 0;
              _flipVideoH = false;
              _aspectIdx = 0;
            }),
          ),
          IconButton(
            tooltip: l10n.videoStudioRotateLeft,
            icon: const Icon(Icons.rotate_left_rounded, color: Colors.white),
            onPressed: () => _rotate(-1),
          ),
          Semantics(
            toggled: _flipVideoH,
            child: IconButton(
              tooltip: l10n.videoStudioFlipHorizontal,
              icon: Icon(
                Icons.flip_rounded,
                color: _flipVideoH
                    ? ThalabPalette.accent(context)
                    : Colors.white,
              ),
              onPressed: _toggleFlip,
            ),
          ),
          IconButton(
            tooltip: l10n.videoStudioRotateRight,
            icon: const Icon(Icons.rotate_right_rounded, color: Colors.white),
            onPressed: () => _rotate(1),
          ),
        ],
      ),
      const SizedBox(height: 6),
      SizedBox(
        height: 38,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: aspectLabels.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, idx) {
            final active = _aspectIdx == idx;
            return ChoiceChip(
              label: Text(
                aspectLabels[idx],
                style: TextStyle(
                  color: active
                      ? ThalabPalette.onAccent(context)
                      : Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              selected: active,
              selectedColor: ThalabPalette.accent(context),
              backgroundColor: ThalabPalette.nightCard,
              showCheckmark: false,
              onSelected: (_) => _applyAspect(idx),
            );
          },
        ),
      ),
    ];
  }
}
