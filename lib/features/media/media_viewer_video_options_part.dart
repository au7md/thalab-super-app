part of 'media_viewer_screen.dart';

// جزء من مكتبة media_viewer_screen.dart، فالدوال دي أعضاء في
// _CinematicVideoPageState وsetState داخلها نداء مشروع.
// ignore_for_file: invalid_use_of_protected_member

/// ورقة خيارات مشغّل الفيديو — نقل حرفي من media_viewer_video_page.dart
/// بلا أي تغيير سلوك.
extension _CinematicVideoOptions on _CinematicVideoPageState {
  /// ورقة سرعة سريعة من زر السرعة: الفيديو يكمل أثناء الاختيار
  /// فيسمع المستخدم أثر السرعة فورًا، وتُحفظ كإعداد المشغل.
  Future<void> _showSpeedSheet() async {
    final l10n = AppLocalizations.of(context);
    widget.onShowChrome();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: ThalabPalette.background(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.galleryViewerPlaybackSpeed,
                  style: TextStyle(
                    color: ThalabPalette.text(ctx),
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final sp in kVideoPlaybackSpeeds)
                      ChoiceChip(
                        label: Text(
                          formatPlaybackSpeed(sp),
                          style: TextStyle(
                            color: _playbackSpeed == sp
                                ? ThalabPalette.ink
                                : ThalabPalette.text(ctx),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        selected: _playbackSpeed == sp,
                        selectedColor: ThalabPalette.accent(ctx),
                        backgroundColor: ThalabPalette.card(ctx),
                        side: BorderSide(color: ThalabPalette.border(ctx)),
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
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted) widget.onShowChrome();
  }

  Future<void> _showPlayerOptions() async {
    final l10n = AppLocalizations.of(context);
    widget.onShowChrome();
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
      backgroundColor: ThalabPalette.background(context),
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
                    style: TextStyle(
                      color: ThalabPalette.text(ctx),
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
                                style: TextStyle(
                                  color: ThalabPalette.text(ctx),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                _deviceVolume!.isMuted
                                    ? l10n.galleryViewerMuted
                                    : '${_deviceVolume!.index}/${_deviceVolume!.maxIndex} — ${l10n.galleryViewerDeviceVolumeSub}',
                                style: TextStyle(
                                  color: ThalabPalette.muted(ctx),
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
                      inactiveColor: ThalabPalette.border(ctx),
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
                    style: TextStyle(
                      color: ThalabPalette.muted(ctx),
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final sp in kVideoPlaybackSpeeds)
                        ChoiceChip(
                          label: Text(
                            formatPlaybackSpeed(sp),
                            style: TextStyle(
                              color: _playbackSpeed == sp
                                  ? ThalabPalette.ink
                                  : ThalabPalette.text(ctx),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          selected: _playbackSpeed == sp,
                          selectedColor: ThalabPalette.accent(context),
                          backgroundColor: ThalabPalette.card(ctx),
                          side: BorderSide(color: ThalabPalette.border(ctx)),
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
                      style: TextStyle(color: ThalabPalette.text(ctx)),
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
                      style: TextStyle(color: ThalabPalette.text(ctx)),
                    ),
                    value: _isZoomFill,
                    onChanged: (v) {
                      setState(() => _isZoomFill = v);
                      // أساس الملء تغيّر تحت التكبير: رجوع للحجم
                      // الطبيعي حتى لا يقفز الجزء المكبّر.
                      if (_videoZoomed) _resetZoom();
                      _persistSettings();
                      setSheet(() {});
                    },
                  ),
                  if (_videoZoomed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.zoom_out_map_rounded,
                        color: ThalabPalette.muted(ctx),
                      ),
                      title: Text(
                        l10n.galleryViewerResetZoom,
                        style: TextStyle(color: ThalabPalette.text(ctx)),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _resetZoom();
                      },
                    ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.lock_outline_rounded,
                      color: ThalabPalette.muted(ctx),
                    ),
                    title: Text(
                      l10n.galleryViewerTouchLock,
                      style: TextStyle(color: ThalabPalette.text(ctx)),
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
    if (mounted) widget.onShowChrome();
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
