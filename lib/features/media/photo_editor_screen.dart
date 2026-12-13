import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image/image.dart' as imglib;
import 'package:photo_manager/photo_manager.dart';

import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import 'media_events.dart';
import 'photo_editor_logic.dart';

// ═════════════════════════════════════════════════════════════════════
// محرر الصور: قص حقيقي + تدوير + قلب + سطوع/تباين/تشبع/دفء + فلاتر
// + تراجع/إعادة لكل خطوة.
// كل شيء يُرسم من البكسلات الأصلية (نفس الدالة للمعاينة والحفظ) فالمعاينة = النتيجة.
// الحفظ دائمًا نسخة جديدة في ألبوم Thalab؛ الأصل لا يُمسّ، والنسخة بلا
// بيانات وصفية/موقع (إعادة الترميز تنزعها) — ويُقال ذلك للمستخدم صراحة.
// يرجّع AssetEntity للنسخة المحفوظة (أو null لو لم يُحفظ شيء).
// المنطق النقي (حالة/سجل/قص/خطة حفظ) في photo_editor_logic.dart ومختبَر.
// ═════════════════════════════════════════════════════════════════════

/// يرسم الصورة المعدّلة كاملة داخل إطار بحجم frameSize (بوحدات بكسل الصورة).
void _paintEdit(
  Canvas c,
  ui.Image img,
  PhotoEditState s,
  FilterQuality quality,
) {
  final imgSize = Size(img.width.toDouble(), img.height.toDouble());
  final f = s.frameSize(imgSize);
  final th = s.angleDeg * math.pi / 180.0;
  final ar = math.max(f.width / f.height, f.height / f.width);
  // أصغر تكبير يغطي الإطار بالكامل بعد التدوير الدقيق (بدون زوايا فارغة)
  final cover = math.cos(th.abs()) + math.sin(th.abs()) * ar;

  final paint = Paint()
    ..filterQuality = quality
    ..isAntiAlias = true
    ..colorFilter = ColorFilter.matrix(s.matrix);

  c.save();
  c.clipRect(Offset.zero & f);
  c.translate(f.width / 2, f.height / 2);
  c.rotate(th);
  c.scale(s.flip ? -cover : cover, cover);
  c.rotate(s.quarter * math.pi / 2);
  c.translate(-img.width / 2, -img.height / 2);
  c.drawImage(img, Offset.zero, paint);
  c.restore();
}

class _EditPainter extends CustomPainter {
  final ui.Image img;
  final PhotoEditState state;
  final bool showFull;
  _EditPainter(this.img, this.state, this.showFull);

  @override
  void paint(Canvas canvas, Size size) {
    final f = state.frameSize(
      Size(img.width.toDouble(), img.height.toDouble()),
    );
    final crop = showFull
        ? Offset.zero & f
        : Rect.fromLTRB(
            state.crop.left * f.width,
            state.crop.top * f.height,
            state.crop.right * f.width,
            state.crop.bottom * f.height,
          );
    final scale = size.width / crop.width;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    canvas.translate(-crop.left, -crop.top);
    _paintEdit(canvas, img, state, FilterQuality.medium);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EditPainter o) =>
      o.img != img || o.state != state || o.showFull != showFull;
}

class _FilterThumbPainter extends CustomPainter {
  final ui.Image img;
  final List<double> matrix;
  _FilterThumbPainter(this.img, this.matrix);

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(img.width, img.height).toDouble();
    final src = Rect.fromCenter(
      center: Offset(img.width / 2, img.height / 2),
      width: side,
      height: side,
    );
    canvas.drawImageRect(
      img,
      src,
      Offset.zero & size,
      Paint()
        ..filterQuality = FilterQuality.low
        ..colorFilter = ColorFilter.matrix(matrix),
    );
  }

  @override
  bool shouldRepaint(covariant _FilterThumbPainter o) =>
      o.img != img || !listEquals(o.matrix, matrix);
}

// ───────────── إطار القص (نسبة الأبعاد بالبكسل الحقيقي) ─────────────
class _CropOverlay extends StatelessWidget {
  final Size size;
  final Rect norm;
  final double? ratio;
  final ValueChanged<Rect> onChanged;
  final VoidCallback onChangeEnd;

  const _CropOverlay({
    required this.size,
    required this.norm,
    required this.ratio,
    required this.onChanged,
    required this.onChangeEnd,
  });

  Rect get _px => Rect.fromLTRB(
        norm.left * size.width,
        norm.top * size.height,
        norm.right * size.width,
        norm.bottom * size.height,
      );

  Rect _toNorm(Rect r) => Rect.fromLTRB(
        r.left / size.width,
        r.top / size.height,
        r.right / size.width,
        r.bottom / size.height,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rect = _px;
    Widget handle(int hx, int hy) {
      final x = hx == -1 ? rect.left : (hx == 1 ? rect.right : rect.center.dx);
      final y = hy == -1 ? rect.top : (hy == 1 ? rect.bottom : rect.center.dy);
      return Positioned(
        left: x - 22,
        top: y - 22,
        width: 44,
        height: 44,
        child: Semantics(
          label: l10n.editorCropHandle,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanUpdate: (d) => onChanged(
              _toNorm(resizeCropRect(rect, hx, hy, d.delta, size, ratio)),
            ),
            onPanEnd: (_) => onChangeEnd(),
            onPanCancel: onChangeEnd,
            child: Center(
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: ThalabTheme.foxOrange, width: 2.5),
                  boxShadow: const [
                    BoxShadow(color: Colors.black54, blurRadius: 4),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IgnorePointer(
          child: CustomPaint(size: size, painter: _CropMaskPainter(rect)),
        ),
        Positioned.fromRect(
          rect: rect,
          child: Semantics(
            label: l10n.editorCropMove,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) =>
                  onChanged(_toNorm(moveCropRect(rect, d.delta, size))),
              onPanEnd: (_) => onChangeEnd(),
              onPanCancel: onChangeEnd,
              child: const SizedBox.expand(),
            ),
          ),
        ),
        handle(-1, -1),
        handle(1, -1),
        handle(-1, 1),
        handle(1, 1),
        handle(0, -1),
        handle(0, 1),
        handle(-1, 0),
        handle(1, 0),
      ],
    );
  }
}

class _CropMaskPainter extends CustomPainter {
  final Rect crop;
  _CropMaskPainter(this.crop);

  @override
  void paint(Canvas canvas, Size size) {
    final mask = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()..addRect(crop),
    );
    canvas.drawPath(
      mask,
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );
    canvas.drawRect(
      crop,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    final grid = Paint()
      ..color = Colors.white38
      ..strokeWidth = 0.8;
    for (var i = 1; i <= 2; i++) {
      final x = crop.left + crop.width / 3 * i;
      final y = crop.top + crop.height / 3 * i;
      canvas.drawLine(Offset(x, crop.top), Offset(x, crop.bottom), grid);
      canvas.drawLine(Offset(crop.left, y), Offset(crop.right, y), grid);
    }
  }

  @override
  bool shouldRepaint(covariant _CropMaskPainter o) => o.crop != crop;
}

Uint8List _encodeJpgIsolate(Map<String, dynamic> a) {
  final bytes = a['bytes'] as Uint8List;
  final image = imglib.Image.fromBytes(
    width: a['w'] as int,
    height: a['h'] as int,
    bytes: bytes.buffer,
    numChannels: 4,
    order: imglib.ChannelOrder.rgba,
  );
  return Uint8List.fromList(imglib.encodeJpg(image, quality: 92));
}

// ═════════════════════════ الشاشة ═════════════════════════
class ProPhotoEditorScreen extends StatefulWidget {
  final File imageFile;
  const ProPhotoEditorScreen({super.key, required this.imageFile});

  @override
  State<ProPhotoEditorScreen> createState() => _ProPhotoEditorScreenState();
}

class _ProPhotoEditorScreenState extends State<ProPhotoEditorScreen> {
  static const int _maxSide = 4096;

  ui.Image? _img;
  Size _originalSize = Size.zero;
  bool _loadFailed = false;
  bool _saving = false;
  bool _compare = false;
  int _tab = 0;

  final PhotoEditHistory _history = PhotoEditHistory();
  PhotoEditState _state = PhotoEditState.initial;

  bool get _dirty => _state.isDirty;
  Size get _imgSize => _img == null
      ? Size.zero
      : Size(_img!.width.toDouble(), _img!.height.toDouble());

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _img?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loadFailed && mounted) setState(() => _loadFailed = false);
    try {
      final bytes = await widget.imageFile.readAsBytes();
      final buf = await ui.ImmutableBuffer.fromUint8List(bytes);
      final desc = await ui.ImageDescriptor.encoded(buf);
      final original = Size(desc.width.toDouble(), desc.height.toDouble());
      final big = math.max(desc.width, desc.height) > _maxSide;
      final landscape = desc.width >= desc.height;
      desc.dispose();
      buf.dispose();
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: big && landscape ? _maxSide : null,
        targetHeight: big && !landscape ? _maxSide : null,
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _img = frame.image;
        _originalSize = original;
      });
    } catch (e) {
      debugPrint('photo editor load: $e');
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  // ───── حالة وسجل ─────
  /// تعديل حي أثناء السحب: يظهر فورًا ولا يدخل السجل إلا عند النهاية،
  /// حتى يكون التراجع خطوة واحدة لكل سحبة لا لكل بكسل.
  void _live(PhotoEditState next) => setState(() => _state = next);

  void _commit([PhotoEditState? next]) {
    final target = next ?? _state;
    _history.commit(target);
    setState(() => _state = _history.current);
  }

  void _undo() {
    final s = _history.undo();
    if (s != null) {
      Haptics.selectionClick();
      setState(() => _state = s);
    }
  }

  void _redo() {
    final s = _history.redo();
    if (s != null) {
      Haptics.selectionClick();
      setState(() => _state = s);
    }
  }

  // ───── الحفظ ─────
  Future<void> _save() async {
    final img = _img;
    if (img == null || _saving) return;
    final l10n = AppLocalizations.of(context);
    final plan = PhotoSavePlan.forSave(
      sourcePath: widget.imageFile.path,
      dirty: _dirty,
      originalSize: _originalSize,
      maxSide: _maxSide,
    );
    // بلا تعديلات الحفظ إعادة ترميز صامتة تنزع البيانات وتقلّل الجودة:
    // لا تحدث إلا بموافقة صريحة بعد شرحها.
    if (plan.needsNoChangeConfirm) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text(
            l10n.editorNoChangeTitle,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: Text(
            [
              l10n.editorNoChangeBody,
              if (plan.downscaled) l10n.editorNoChangeDownscaled,
            ].join('\n\n'),
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                l10n.editorSaveCopyAnyway,
                style: TextStyle(
                  color: ThalabTheme.foxOrange,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _saving = true);
    try {
      final (:cropPx, :width, :height) = cropPixels(_state, _imgSize);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      );
      // JPEG بلا شفافية: التسطيح على أبيض معلن، لا أسود صامت.
      if (plan.flattenOnWhite) {
        canvas.drawRect(
          Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
          Paint()..color = Colors.white,
        );
      }
      canvas.translate(-cropPx.left, -cropPx.top);
      _paintEdit(canvas, img, _state, FilterQuality.high);
      final pic = recorder.endRecording();
      final out = await pic.toImage(width, height);
      pic.dispose();

      Uint8List encoded;
      try {
        if (plan.extension == 'png') {
          final bd = await out.toByteData(format: ui.ImageByteFormat.png);
          if (bd == null) throw StateError('png encode returned null');
          encoded = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
        } else {
          final bd = await out.toByteData(
            format: ui.ImageByteFormat.rawStraightRgba,
          );
          if (bd == null) throw StateError('raw encode returned null');
          final raw = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
          encoded = await compute(_encodeJpgIsolate, {
            'bytes': raw,
            'w': width,
            'h': height,
          });
        }
      } finally {
        out.dispose();
      }

      final stamp = DateTime.now().millisecondsSinceEpoch;
      final saved = await PhotoManager.editor.saveImage(
        encoded,
        filename: 'Thalab_Edit_$stamp.${plan.extension}',
        title: 'Thalab_Edit_$stamp.${plan.extension}',
        relativePath: 'Pictures/Thalab',
      );
      MediaEvents.savedAsset(saved);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            [
              l10n.editorSavedNewCopy,
              if (plan.downscaled) l10n.editorSavedDownscaled,
              if (plan.formatChanged) l10n.editorSavedFormatChanged,
            ].join(' '),
          ),
        ),
      );
      Navigator.pop<AssetEntity?>(context, saved);
    } catch (e) {
      debugPrint('photo editor save: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.editorSaveFailed)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _confirmDiscard() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          l10n.editorDiscardTitle,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
          ),
        ),
        content: Text(
          l10n.editorDiscardBody,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.editorKeepEditing),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              l10n.editorDiscard,
              style: const TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    return ok == true;
  }

  // ───── الواجهة ─────
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      // أثناء الحفظ لا خروج: إما تكتمل النسخة أو تفشل برسالة، لا نصف حالة.
      canPop: !_dirty && !_saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_saving) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l10n.editorSavingWait)));
          return;
        }
        if (await _confirmDiscard() && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF101010),
        appBar: AppBar(
          backgroundColor: const Color(0xFF101010),
          iconTheme: const IconThemeData(color: Colors.white),
          title: Text(
            l10n.editorTitle,
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          actions: [
            IconButton(
              tooltip: l10n.editorUndo,
              icon: const Icon(Icons.undo_rounded),
              color: Colors.white70,
              disabledColor: Colors.white24,
              onPressed: _history.canUndo && !_saving ? _undo : null,
            ),
            IconButton(
              tooltip: l10n.editorRedo,
              icon: const Icon(Icons.redo_rounded),
              color: Colors.white70,
              disabledColor: Colors.white24,
              onPressed: _history.canRedo && !_saving ? _redo : null,
            ),
            Semantics(
              button: true,
              toggled: _compare,
              label: l10n.editorCompare,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Haptics.selectionClick();
                  setState(() => _compare = !_compare);
                },
                onLongPressStart: (_) {
                  Haptics.selectionClick();
                  setState(() => _compare = true);
                },
                onLongPressEnd: (_) => setState(() => _compare = false),
                onLongPressCancel: () => setState(() => _compare = false),
                child: Tooltip(
                  message: l10n.editorCompare,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Icon(
                      _compare
                          ? Icons.visibility_rounded
                          : Icons.visibility_outlined,
                      color: _compare ? ThalabTheme.foxOrange : Colors.white70,
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: l10n.editorReset,
              icon: const Icon(Icons.restore_rounded, color: Colors.white70),
              // إعادة الضبط خطوة في السجل: التراجع يسترجع ما قبلها.
              onPressed: _dirty && !_saving
                  ? () => _commit(PhotoEditState.initial)
                  : null,
            ),
            TextButton.icon(
              onPressed: (_img == null || _saving) ? null : _save,
              icon: _saving
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: ThalabTheme.foxOrange,
                      ),
                    )
                  : Icon(Icons.check_rounded, color: ThalabTheme.foxOrange),
              label: Text(
                _saving ? l10n.editorSaving : l10n.editorSave,
                style: TextStyle(
                  color: ThalabTheme.foxOrange,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
        body: _loadFailed
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.editorLoadFailed,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(l10n.editorRetry),
                    ),
                  ],
                ),
              )
            : _img == null
                ? Center(
                    child:
                        CircularProgressIndicator(color: ThalabTheme.foxOrange),
                  )
                : Column(
                    children: [
                      Expanded(child: _buildPreview(_img!)),
                      _buildPanel(_img!),
                    ],
                  ),
      ),
    );
  }

  Widget _buildPreview(ui.Image img) {
    return LayoutBuilder(
      builder: (context, c) {
        const pad = 22.0;
        final aw = math.max(40.0, c.maxWidth - pad * 2);
        final ah = math.max(40.0, c.maxHeight - pad * 2);
        final showCropUi = _tab == 0 && !_compare;
        final state = _compare ? PhotoEditState.initial : _state;
        final f = state.frameSize(_imgSize);

        // في تبويب القص نعرض الإطار كاملًا؛ في غيره نعرض النتيجة المقصوصة
        final showFull = showCropUi || _compare;
        final cropSize = showFull
            ? f
            : Size(_state.crop.width * f.width, _state.crop.height * f.height);
        final aspect = cropSize.width / cropSize.height;
        final w = math.min(aw, ah * aspect);
        final h = w / aspect;
        final disp = Size(w, h);

        return Center(
          child: SizedBox(
            width: disp.width,
            height: disp.height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _EditPainter(img, state, showFull),
                    ),
                  ),
                ),
                if (showCropUi)
                  Positioned.fill(
                    child: _CropOverlay(
                      size: disp,
                      norm: _state.crop,
                      ratio: _state.cropRatio(_imgSize),
                      onChanged: (r) => _live(_state.copyWith(crop: r)),
                      onChangeEnd: () => _commit(),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPanel(ui.Image img) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        14 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF1A1A1A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_tab == 0)
            _cropTools()
          else if (_tab == 1)
            _adjustTools()
          else
            _filterTools(img),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                  child: _tabBtn(
                      0, Icons.crop_rotate_rounded, l10n.editorTabCrop)),
              Expanded(
                  child: _tabBtn(1, Icons.tune_rounded, l10n.editorTabAdjust)),
              Expanded(
                  child: _tabBtn(
                      2, Icons.filter_vintage_rounded, l10n.editorTabFilters)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 14,
                color: Colors.white38,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.editorSaveNote,
                  style: const TextStyle(color: Colors.white38, fontSize: 10.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tabBtn(int i, IconData icon, String label) {
    final sel = _tab == i;
    final c = sel ? Colors.white : Colors.white60;
    return Semantics(
      button: true,
      selected: sel,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Haptics.selectionClick();
          setState(() => _tab = i);
        },
        child: AnimatedContainer(
          duration: ThalabMotion.effective(context, ThalabMotion.navItem),
          curve: ThalabMotion.micro,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            gradient: sel
                ? LinearGradient(
                    colors: [ThalabTheme.foxOrange, ThalabTheme.foxOrangeLight],
                  )
                : null,
            borderRadius: BorderRadius.circular(18),
          ),
          child: ExcludeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: c, size: 22),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: c,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cropTools() {
    final l10n = AppLocalizations.of(context);
    final aspectLabels = [
      l10n.editorAspectFree,
      l10n.editorAspectOriginal,
      '1:1',
      '4:3',
      '3:4',
      '16:9',
      '9:16',
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: l10n.editorRotateLeft,
              icon: const Icon(Icons.rotate_left_rounded, color: Colors.white),
              onPressed: () {
                Haptics.selectionClick();
                _commit(_state.rotated(-1, _imgSize));
              },
            ),
            IconButton(
              tooltip: l10n.editorFlip,
              icon: Icon(
                Icons.flip_rounded,
                color: _state.flip ? ThalabTheme.foxOrange : Colors.white,
              ),
              onPressed: () => _commit(_state.copyWith(flip: !_state.flip)),
            ),
            Semantics(
              button: true,
              label: l10n.editorAngleReset,
              child: GestureDetector(
                onTap: () => _commit(_state.copyWith(angleDeg: 0)),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '\u200E${_state.angleDeg.round()}°',
                    style: TextStyle(
                      color: ThalabTheme.foxOrange,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: l10n.editorRotateRight,
              icon: const Icon(Icons.rotate_right_rounded, color: Colors.white),
              onPressed: () {
                Haptics.selectionClick();
                _commit(_state.rotated(1, _imgSize));
              },
            ),
          ],
        ),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Semantics(
            label: l10n.editorAngleLabel,
            child: Slider(
              value: _state.angleDeg,
              min: -45,
              max: 45,
              activeColor: ThalabTheme.foxOrange,
              inactiveColor: Colors.white24,
              semanticFormatterCallback: (v) => '${v.round()}°',
              onChanged: (v) =>
                  _live(_state.copyWith(angleDeg: v.abs() < 1.0 ? 0 : v)),
              onChangeEnd: (_) => _commit(),
            ),
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: aspectLabels.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final active = _state.aspectIdx == i;
              return ChoiceChip(
                label: Text(
                  aspectLabels[i],
                  style: TextStyle(
                    color: active ? Colors.white : Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                selected: active,
                selectedColor: ThalabTheme.foxOrange,
                backgroundColor: const Color(0xFF282828),
                showCheckmark: false,
                onSelected: (_) => _commit(_state.withAspect(i, _imgSize)),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _adjustTools() {
    final l10n = AppLocalizations.of(context);
    Widget row(
      String label,
      double v,
      double min,
      double max,
      double neutral,
      double snapEps,
      ValueChanged<double> onLive,
    ) {
      final pct = (((v - neutral) / (max - min)) * 200).round();
      return Row(
        children: [
          SizedBox(
            width: 62,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          Expanded(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Semantics(
                label: label,
                child: Slider(
                  value: v,
                  min: min,
                  max: max,
                  activeColor: ThalabTheme.foxOrange,
                  inactiveColor: Colors.white24,
                  semanticFormatterCallback: (_) => '${pct > 0 ? '+' : ''}$pct',
                  onChanged: (nv) => onLive(snapNeutral(nv, neutral, snapEps)),
                  onChangeEnd: (_) => _commit(),
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: l10n.editorResetValue(label),
            child: GestureDetector(
              onTap: () {
                onLive(neutral);
                _commit();
              },
              child: SizedBox(
                width: 38,
                child: Text(
                  '\u200E${pct > 0 ? '+' : ''}$pct',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: pct == 0 ? Colors.white38 : ThalabTheme.foxOrange,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row(
          l10n.editorBrightness,
          _state.brightness,
          -0.4,
          0.4,
          0,
          0.02,
          (v) => _live(_state.copyWith(brightness: v)),
        ),
        row(
          l10n.editorContrast,
          _state.contrast,
          0.6,
          1.5,
          1,
          0.02,
          (v) => _live(_state.copyWith(contrast: v)),
        ),
        row(
          l10n.editorSaturation,
          _state.saturation,
          0,
          1.8,
          1,
          0.04,
          (v) => _live(_state.copyWith(saturation: v)),
        ),
        row(
          l10n.editorWarmth,
          _state.warmth,
          -1,
          1,
          0,
          0.05,
          (v) => _live(_state.copyWith(warmth: v)),
        ),
      ],
    );
  }

  Widget _filterTools(ui.Image img) {
    final l10n = AppLocalizations.of(context);
    final names = [
      l10n.editorFilterOriginal,
      l10n.editorFilterWarm,
      l10n.editorFilterCool,
      l10n.editorFilterCinematic,
      l10n.editorFilterMono,
      l10n.editorFilterVivid,
      l10n.editorFilterVintage,
      l10n.editorFilterFaded,
    ];
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: names.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final active = _state.filterIdx == i;
          return Semantics(
            button: true,
            selected: active,
            label: l10n.editorFilterLabel(names[i]),
            child: GestureDetector(
              onTap: () {
                Haptics.selectionClick();
                _commit(_state.copyWith(filterIdx: i));
              },
              child: ExcludeSemantics(
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: ThalabMotion.effective(
                        context,
                        ThalabMotion.press,
                      ),
                      curve: ThalabMotion.micro,
                      width: 66,
                      height: 66,
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: active
                              ? ThalabTheme.foxOrange
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        // المصغّرة تعرض الفلتر فوق بقية التعديلات الحالية:
                        // ما تراه هو ما ستحصل عليه.
                        child: CustomPaint(
                          painter: _FilterThumbPainter(
                            img,
                            _state.matrixWithFilter(i),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      names[i],
                      style: TextStyle(
                        color: active ? ThalabTheme.foxOrange : Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
