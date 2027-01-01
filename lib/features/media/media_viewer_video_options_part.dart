part of 'media_viewer_screen.dart';

// جزء من مكتبة media_viewer_screen.dart، فالدوال دي أعضاء في
// _CinematicVideoPageState وsetState داخلها نداء مشروع.
// ignore_for_file: invalid_use_of_protected_member

/// ورقة خيارات مشغّل الفيديو — نقل حرفي من media_viewer_video_page.dart
/// بلا أي تغيير سلوك.
extension _CinematicVideoOptions on _CinematicVideoPageState {
  Future<void> _showPlayerOptions() async {
    final l10n = AppLocalizations.of(context);
    // قد تكون القائمة علّقت التشغيل قبل طلب الخيارات؛ النية ما زالت
    // تشغيلًا ما لم يوقف المستخدم صراحة أو اكتمل الفيديو.
    final wasPlaying =
        (_controller?.value.isPlaying ?? false) ||
        (widget.suspended && !_userPaused && !_completed);
    await _ensureDeviceVolume();
    await _controller?.pause();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: ThalabPalette.night,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          // بالارتفاع الكامل المقيّد + تمرير: كل الخيارات تفضل متاحة في الوضع الأفقي
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.82,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.galleryViewerPlaybackOptions,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_deviceVolume != null) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.galleryViewerDeviceVolume,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                _deviceVolume!.isMuted
                                    ? l10n.galleryViewerMuted
                                    : '${_deviceVolume!.index}/${_deviceVolume!.maxIndex} — ${l10n.galleryViewerDeviceVolumeSub}',
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          _deviceVolume!.isMuted
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded,
                          color: ThalabPalette.accent(context),
                        ),
                      ],
                    ),
                    Slider(
                      value: _deviceVolume!.index.toDouble(),
                      min: 0,
                      max: _deviceVolume!.maxIndex.toDouble(),
                      divisions: _deviceVolume!.maxIndex,
                      activeColor: ThalabPalette.accent(context),
                      inactiveColor: Colors.white24,
                      semanticFormatterCallback: (v) =>
                          '${l10n.galleryViewerDeviceVolume} ${v.round()}/${_deviceVolume!.maxIndex}',
                      onChanged: (v) async {
                        await _setDeviceVolumeIndex(v.round());
                        setSheet(() {});
                      },
                    ),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    l10n.galleryViewerPlaybackSpeed,
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final sp in const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0])
                        ChoiceChip(
                          label: Text(
                            '${sp}x',
                            style: TextStyle(
                              color: _playbackSpeed == sp
                                  ? ThalabPalette.ink
                                  : Colors.white70,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          selected: _playbackSpeed == sp,
                          selectedColor: ThalabPalette.accent(context),
                          backgroundColor: ThalabPalette.nightCard,
                          showCheckmark: false,
                          onSelected: (_) {
                            setState(() => _playbackSpeed = sp);
                            _controller?.setPlaybackSpeed(sp);
                            _persistSettings();
                            setSheet(() {});
                          },
                        ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: ThalabPalette.accent(context),
                    title: Text(
                      l10n.galleryViewerLoopVideo,
                      style: const TextStyle(color: Colors.white),
                    ),
                    value: _isLooping,
                    onChanged: (v) {
                      setState(() => _isLooping = v);
                      if (v) _completed = false;
                      _controller?.setLooping(v);
                      _persistSettings();
                      setSheet(() {});
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: ThalabPalette.accent(context),
                    title: Text(
                      l10n.galleryViewerFillScreen,
                      style: const TextStyle(color: Colors.white),
                    ),
                    value: _isZoomFill,
                    onChanged: (v) {
                      setState(() => _isZoomFill = v);
                      _persistSettings();
                      setSheet(() {});
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.lock_outline_rounded,
                      color: Colors.white70,
                    ),
                    title: Text(
                      l10n.galleryViewerTouchLock,
                      style: const TextStyle(color: Colors.white),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      widget.onToggleLock();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    // إغلاق الورقة لا يستأنف ما أوقفته مغادرة التطبيق: البوابة
    // تبقى مغلقة حتى ضغطة تشغيل صريحة.
    if (mounted &&
        wasPlaying &&
        !_userPaused &&
        !_completed &&
        widget.isActivePage &&
        !widget.suspended &&
        _lifecycleGate.allowsAutoPlay) {
      await _controller?.play();
    }
  }
}
