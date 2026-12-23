part of 'media_viewer_screen.dart';

/// صفحة التكبير/السحب للصور — اتقصّت من media_viewer_screen.dart زي ما هي.
class _ZoomablePhotoPage extends StatefulWidget {
  final AssetEntity asset;
  final VoidCallback onToggleChrome;
  final ValueChanged<bool> onZoomChanged;

  const _ZoomablePhotoPage({
    super.key, // <--- تم إضافة هذا السطر هنا
    required this.asset,
    required this.onToggleChrome,
    required this.onZoomChanged,
  });

  @override
  State<_ZoomablePhotoPage> createState() => _ZoomablePhotoPageState();
}

class _ZoomablePhotoPageState extends State<_ZoomablePhotoPage>
    with SingleTickerProviderStateMixin {
  final TransformationController _tc = TransformationController();
  late final AnimationController _anim;
  Animation<Matrix4>? _tween;
  Offset _doubleTapPos = Offset.zero;
  bool _zoomed = false;
  File? _file;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _anim =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 260),
        )..addListener(() {
          if (_tween != null) _tc.value = _tween!.value;
        });
    _load();
  }

  Future<void> _load() async {
    File? f;
    try {
      f = await widget.asset.originFile ?? await widget.asset.file;
    } catch (e) {
      debugPrint('viewer photo load: $e');
    }
    if (!mounted) return;
    // ملف غائب حالة فشل مع إعادة محاولة، لا دوّار للأبد.
    setState(() {
      _file = f;
      _failed = f == null;
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    _tc.dispose();
    super.dispose();
  }

  void _animateTo(Matrix4 target) {
    // تقليل الحركة: قفزة فورية للهدف بلا انزلاق تكبير.
    if (ThalabMotion.reduced(context)) {
      _anim.stop();
      _tc.value = target;
      return;
    }
    _tween = Matrix4Tween(
      begin: _tc.value,
      end: target,
    ).chain(CurveTween(curve: ThalabMotion.enter)).animate(_anim);
    _anim
      ..reset()
      ..forward();
  }

  void _setZoomed(bool z) {
    if (_zoomed == z) return;
    _zoomed = z;
    widget.onZoomChanged(z);
  }

  void _onDoubleTap() {
    if (_zoomed) {
      _animateTo(Matrix4.identity());
      _setZoomed(false);
    } else {
      final p = _doubleTapPos;
      const scale = 2.6;
      final m = Matrix4.identity()
        ..translateByDouble(-p.dx * (scale - 1), -p.dy * (scale - 1), 0, 1)
        ..scaleByDouble(scale, scale, 1, 1);
      _animateTo(m);
      _setZoomed(true);
    }
    Haptics.lightImpact();
  }

  void _onInteractionEnd() {
    final scale = _tc.value.getMaxScaleOnAxis();
    if (scale <= 1.02) {
      _animateTo(Matrix4.identity());
      _setZoomed(false);
    } else {
      _setZoomed(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      final l10n = AppLocalizations.of(context);
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.broken_image_outlined,
              color: Colors.white38,
              size: 52,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.galleryViewerPdfReadFailed,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                setState(() => _failed = false);
                _load();
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(l10n.commonRetry),
              style: OutlinedButton.styleFrom(
                foregroundColor: ThalabPalette.accent(context),
                side: BorderSide(
                  color: ThalabPalette.accent(context).withValues(alpha: 0.6),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (_file == null) {
      return Center(
        child: CircularProgressIndicator(color: ThalabPalette.accent(context)),
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onToggleChrome,
      onDoubleTapDown: (d) => _doubleTapPos = d.localPosition,
      onDoubleTap: _onDoubleTap,
      child: InteractiveViewer(
        transformationController: _tc,
        minScale: 1.0,
        maxScale: 6.0,
        clipBehavior: Clip.none,
        panEnabled: _zoomed,
        // تفعيل التحريك أثناء القرص نفسه لا بعد انتهائه فقط: كان
        // المستخدم يقرص للتكبير ثم لا يستطيع الإزاحة إلا بإصبع ثانٍ.
        onInteractionUpdate: (_) {
          if (_tc.value.getMaxScaleOnAxis() > 1.02 && !_zoomed) {
            setState(() => _setZoomed(true));
          }
        },
        onInteractionEnd: (_) => _onInteractionEnd(),
        child: Center(
          child: Semantics(
            image: true,
            label:
                widget.asset.title ??
                AppLocalizations.of(context).galleryViewerPhoto,
            child: Image.file(
              _file!,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white38,
                    size: 64,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() => _file = null);
                      _load();
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(AppLocalizations.of(context).commonRetry),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ThalabPalette.accent(context),
                      side: BorderSide(
                        color: ThalabPalette.accent(context)
                            .withValues(alpha: 0.6),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
