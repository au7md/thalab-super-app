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
                                ? ThalabPalette.onAccent(ctx)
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
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          // بطاقة هادئة واحدة لكل مجموعة: أيقونة في دائرة ناعمة،
          // عنوان ووصف قصير، وعنصر التحكم — بلا ازدحام ولا قص.
          Widget card({required List<Widget> children}) => Container(
            decoration: BoxDecoration(
              color: ThalabPalette.card(ctx),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: ThalabPalette.border(ctx)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          );
          Widget iconBadge(IconData icon) => Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: ThalabPalette.accent(ctx).withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 21, color: ThalabPalette.accent(ctx)),
          );
          Widget optionRow({
            required IconData icon,
            required String title,
            required String subtitle,
            required Widget trailing,
            VoidCallback? onTap,
          }) => InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    iconBadge(icon),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              color: ThalabPalette.text(ctx),
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: TextStyle(
                              color: ThalabPalette.muted(ctx),
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    trailing,
                  ],
                ),
              ),
            ),
          );
          Widget divider() =>
              Divider(height: 1, indent: 54, color: ThalabPalette.border(ctx));
          return SafeArea(
            // ارتفاع مقيّد + تمرير: كل الخيارات ظاهرة كاملة أو
            // قابلة للتمرير على الشاشات الصغيرة والخط الكبير.
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.86,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 2, 18, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        iconBadge(Icons.tune_rounded),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.galleryViewerPlaybackOptions,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ThalabPalette.text(ctx),
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (_deviceVolume != null) ...[
                      card(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(
                              children: [
                                iconBadge(
                                  _deviceVolume!.isMuted
                                      ? Icons.volume_off_rounded
                                      : Icons.volume_up_rounded,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        l10n.galleryViewerDeviceVolume,
                                        style: TextStyle(
                                          color: ThalabPalette.text(ctx),
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _deviceVolume!.isMuted
                                            ? l10n.galleryViewerMuted
                                            : '${_deviceVolume!.index}/${_deviceVolume!.maxIndex} — ${l10n.galleryViewerDeviceVolumeSub}',
                                        style: TextStyle(
                                          color: ThalabPalette.muted(ctx),
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Slider(
                            value: _deviceVolume!.index.toDouble(),
                            min: 0,
                            max: _deviceVolume!.maxIndex.toDouble(),
                            divisions: _deviceVolume!.maxIndex,
                            activeColor: ThalabPalette.accent(ctx),
                            inactiveColor: ThalabPalette.border(ctx),
                            semanticFormatterCallback: (v) =>
                                '${l10n.galleryViewerDeviceVolume} ${v.round()}/${_deviceVolume!.maxIndex}',
                            onChanged: (v) async {
                              await _setDeviceVolumeIndex(v.round());
                              // الورقة قد أُغلقت أثناء الانتظار:
                              // setSheet بعدها يرمي على عنصر ميت.
                              if (ctx.mounted) setSheet(() {});
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    card(
                      children: [
                        optionRow(
                          icon: Icons.repeat_rounded,
                          title: l10n.galleryViewerLoopVideo,
                          subtitle: l10n.galleryViewerLoopVideoSub,
                          // الصف كله هدف لمس يبدّل كالمفتاح نفسه.
                          onTap: () {
                            final v = !_isLooping;
                            setState(() => _isLooping = v);
                            if (v) _completed = false;
                            _controller?.setLooping(v);
                            _persistSettings();
                            setSheet(() {});
                          },
                          trailing: LabelledSwitch(
                            label: l10n.galleryViewerLoopVideo,
                            value: _isLooping,
                            activeThumbColor: ThalabPalette.accent(ctx),
                            onChanged: (v) {
                              setState(() => _isLooping = v);
                              if (v) _completed = false;
                              _controller?.setLooping(v);
                              _persistSettings();
                              setSheet(() {});
                            },
                          ),
                        ),
                        divider(),
                        optionRow(
                          icon: Icons.fullscreen_rounded,
                          title: l10n.galleryViewerFillScreen,
                          subtitle: l10n.galleryViewerFillScreenSub,
                          onTap: () {
                            final v = !_isZoomFill;
                            setState(() => _isZoomFill = v);
                            if (_videoZoomed) _resetZoom();
                            _persistSettings();
                            setSheet(() {});
                          },
                          trailing: LabelledSwitch(
                            label: l10n.galleryViewerFillScreen,
                            value: _isZoomFill,
                            activeThumbColor: ThalabPalette.accent(ctx),
                            onChanged: (v) {
                              setState(() => _isZoomFill = v);
                              // أساس الملء تغيّر تحت التكبير: رجوع
                              // للحجم الطبيعي حتى لا يقفز الجزء المكبّر.
                              if (_videoZoomed) _resetZoom();
                              _persistSettings();
                              setSheet(() {});
                            },
                          ),
                        ),
                        if (_videoZoomed) ...[
                          divider(),
                          optionRow(
                            icon: Icons.zoom_out_map_rounded,
                            title: l10n.galleryViewerResetZoom,
                            subtitle: l10n.galleryViewerResetZoomSub,
                            trailing: Icon(
                              Icons.chevron_right_rounded,
                              color: ThalabPalette.muted(ctx),
                            ),
                            onTap: () {
                              Navigator.pop(ctx);
                              _resetZoom();
                            },
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    card(
                      children: [
                        optionRow(
                          icon: Icons.lock_outline_rounded,
                          title: l10n.galleryViewerTouchLock,
                          subtitle: l10n.galleryViewerTouchLockSub,
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: ThalabPalette.muted(ctx),
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            widget.onToggleLock();
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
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
