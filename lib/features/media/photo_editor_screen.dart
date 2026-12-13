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
// + رسم وإخفاء ونص وتمويه يُدمج عند الحفظ + تراجع/إعادة لكل خطوة.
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

/// يرسم التعليقات في فضاء الإطار (نفس فضاء _paintEdit)، فتُقصّ مع
/// القص وتُدمج في الحفظ كما تظهر في المعاينة حرفيًا. ألوانها لا تمر
/// بمصفوفة الفلاتر: ما اختاره المستخدم هو ما يُحفظ.
void _paintAnnotations(
  Canvas c,
  ui.Image img,
  PhotoEditState s,
  List<PhotoAnnotation> annotations,
  FilterQuality quality, {
  String? fontFamily,
  int? selectedIndex,
}) {
  if (annotations.isEmpty) return;
  final f = s.frameSize(Size(img.width.toDouble(), img.height.toDouble()));
  Offset px(Offset n) => Offset(n.dx * f.width, n.dy * f.height);
  for (var i = 0; i < annotations.length; i++) {
    final a = annotations[i];
    switch (a.kind) {
      case PhotoAnnotationKind.stroke:
      case PhotoAnnotationKind.cover:
        final paint = Paint()
          ..color = Color(a.colorValue)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, a.width * f.width)
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true;
        if (a.points.length == 1) {
          c.drawCircle(
            px(a.points.first),
            paint.strokeWidth / 2,
            Paint()..color = Color(a.colorValue),
          );
        } else {
          final path = Path()
            ..moveTo(px(a.points.first).dx, px(a.points.first).dy);
          for (final pt in a.points.skip(1)) {
            path.lineTo(px(pt).dx, px(pt).dy);
          }
          c.drawPath(path, paint);
        }
      case PhotoAnnotationKind.blur:
        final rect = Rect.fromLTRB(
          a.rect.left * f.width,
          a.rect.top * f.height,
          a.rect.right * f.width,
          a.rect.bottom * f.height,
        );
        if (rect.width <= 0 || rect.height <= 0) break;
        // التمويه من بكسلات الصورة المعدّلة نفسها: نقصّ المستطيل ونعيد
        // رسم التعديل داخله مموَّهًا. طبقة أوسع من المستطيل حتى لا
        // تظهر حواف شفافة من خارج منطقة التمويه.
        final sigma = math.max(6.0, f.width * 0.018);
        c.save();
        c.clipRect(rect);
        c.saveLayer(
          rect.inflate(sigma * 3),
          Paint()
            ..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        );
        _paintEdit(c, img, s, quality);
        c.restore();
        c.restore();
      case PhotoAnnotationKind.text:
        final fontPx = math.max(8.0, a.fontSize * f.width);
        final tp = TextPainter(
          text: TextSpan(
            text: a.text,
            style: TextStyle(
              color: Color(a.colorValue),
              fontSize: fontPx,
              fontWeight: FontWeight.w800,
              fontFamily: fontFamily,
              height: 1.25,
              shadows: const [
                Shadow(
                    color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
              ],
            ),
          ),
          textDirection: annotationTextIsRtl(a.text)
              ? TextDirection.rtl
              : TextDirection.ltr,
          textAlign: TextAlign.center,
        )..layout(maxWidth: f.width * 0.92);
        final origin = px(a.center) - Offset(tp.width / 2, tp.height / 2);
        tp.paint(c, origin);
        if (i == selectedIndex) {
          final box = (origin & tp.size).inflate(fontPx * 0.18);
          c.drawRRect(
            RRect.fromRectAndRadius(box, Radius.circular(fontPx * 0.2)),
            Paint()
              ..color = ThalabTheme.foxOrange
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(1.5, f.width * 0.003),
          );
        }
        tp.dispose();
    }
  }
}

enum _DrawTool { brush, cover, text, blur }

class _EditPainter extends CustomPainter {
  final ui.Image img;
  final PhotoEditState state;
  final bool showFull;
  final PhotoAnnotation? draft;
  final String? fontFamily;
  final int? selectedText;
  _EditPainter(
    this.img,
    this.state,
    this.showFull, {
    this.draft,
    this.fontFamily,
    this.selectedText,
  });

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
    _paintAnnotations(
      canvas,
      img,
      state,
      [...state.annotations, if (draft != null) draft!],
      FilterQuality.medium,
      fontFamily: fontFamily,
      selectedIndex: selectedText,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EditPainter o) =>
      o.img != img ||
      o.state != state ||
      o.showFull != showFull ||
      o.draft != draft ||
      o.fontFamily != fontFamily ||
      o.selectedText != selectedText;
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

  // أدوات الرسم/النص: اختيارات واجهة لا تدخل السجل؛ ما يدخله هو
  // التعليق المكتمل وحده، خطوة واحدة لكل سحبة/نص.
  _DrawTool _tool = _DrawTool.brush;
  int _brushColorIdx = 2; // برتقالي الثعلب
  int _coverColorIdx = 1; // أسود
  int _textColorIdx = 0; // أبيض
  double _brushWidth = 0.012;
  double _coverWidth = 0.035;
  double _textFont = 0.07;
  PhotoAnnotation? _draft;
  Offset? _dragStart;
  int? _selectedText;
  bool _draggingText = false;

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
      setState(() {
        _state = s;
        _selectedText = null;
        _draft = null;
      });
    }
  }

  void _redo() {
    final s = _history.redo();
    if (s != null) {
      Haptics.selectionClick();
      setState(() {
        _state = s;
        _selectedText = null;
        _draft = null;
      });
    }
  }

  // ───── الحفظ ─────
  Future<void> _save() async {
    final img = _img;
    if (img == null || _saving) return;
    final l10n = AppLocalizations.of(context);
    final fontFamily = Theme.of(context).textTheme.bodyLarge?.fontFamily;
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
      // الرسم/النص/التمويه يُدمج في البكسلات قبل الترميز: النسخة
      // المحفوظة مسطّحة بلا طبقات وبلا EXIF، كأي حفظ آخر هنا.
      _paintAnnotations(
        canvas,
        img,
        _state,
        _state.annotations,
        FilterQuality.high,
        fontFamily: fontFamily,
      );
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
                  ? () {
                      _selectedText = null;
                      _draft = null;
                      _commit(PhotoEditState.initial);
                    }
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
        final showDrawUi = _tab == 3 && !_compare;
        final fontFamily = Theme.of(context).textTheme.bodyLarge?.fontFamily;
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
                      painter: _EditPainter(
                        img,
                        state,
                        showFull,
                        draft: showDrawUi ? _draft : null,
                        fontFamily: fontFamily,
                        selectedText: showDrawUi ? _selectedText : null,
                      ),
                    ),
                  ),
                ),
                if (showDrawUi) Positioned.fill(child: _drawOverlay(disp)),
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
          AnimatedSize(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            curve: ThalabMotion.micro,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: ThalabMotion.effective(context, ThalabMotion.navItem),
              switchInCurve: ThalabMotion.enter,
              switchOutCurve: ThalabMotion.exit,
              child: KeyedSubtree(
                key: ValueKey(_tab),
                child: switch (_tab) {
                  0 => _cropTools(),
                  1 => _adjustTools(),
                  3 => _drawTools(),
                  _ => _filterTools(img),
                },
              ),
            ),
          ),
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
              Expanded(
                  child: _tabBtn(3, Icons.brush_rounded, l10n.editorTabDraw)),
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

  // ───── الرسم والنص والتمويه ─────

  int get _toolColorIdx => switch (_tool) {
        _DrawTool.brush => _brushColorIdx,
        _DrawTool.cover => _coverColorIdx,
        _DrawTool.text => _textColorIdx,
        _DrawTool.blur => 0,
      };

  void _setToolColor(int idx) {
    setState(() {
      switch (_tool) {
        case _DrawTool.brush:
          _brushColorIdx = idx;
        case _DrawTool.cover:
          _coverColorIdx = idx;
        case _DrawTool.text:
          _textColorIdx = idx;
          final sel = _selectedText;
          if (sel != null && sel < _state.annotations.length) {
            _commit(
              _state.replaceAnnotation(
                sel,
                _state.annotations[sel].copyWith(
                  colorValue: annotationPalette[idx],
                ),
              ),
            );
          }
        case _DrawTool.blur:
          break;
      }
    });
  }

  /// من نقطة عرض داخل المعاينة (المقصوصة) إلى إحداثيات الإطار المُطبَّعة.
  Offset _toFrameNorm(Offset local, Size disp) => clampNormPoint(
        Offset(
          _state.crop.left + local.dx / disp.width * _state.crop.width,
          _state.crop.top + local.dy / disp.height * _state.crop.height,
        ),
      );

  Widget _drawOverlay(Size disp) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.editorDrawCanvas,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          if (_tool != _DrawTool.text) return;
          final p = _toFrameNorm(d.localPosition, disp);
          final tol = math.max(
            44 / disp.width * _state.crop.width,
            44 / disp.height * _state.crop.height,
          );
          final hit = hitTextAnnotation(_state.annotations, p, tol);
          if (hit != null) {
            Haptics.selectionClick();
            setState(() {
              _selectedText = hit;
              _textFont = _state.annotations[hit].fontSize;
              final ci = annotationPalette.indexOf(
                _state.annotations[hit].colorValue,
              );
              if (ci >= 0) _textColorIdx = ci;
            });
          } else {
            _editTextDialog(at: p);
          }
        },
        onPanStart: (d) {
          final p = _toFrameNorm(d.localPosition, disp);
          switch (_tool) {
            case _DrawTool.brush:
            case _DrawTool.cover:
              setState(() {
                _dragStart = p;
                _draft = PhotoAnnotation.stroke(
                  points: [p],
                  colorValue: annotationPalette[_toolColorIdx],
                  width: _tool == _DrawTool.cover ? _coverWidth : _brushWidth,
                  cover: _tool == _DrawTool.cover,
                );
              });
            case _DrawTool.blur:
              setState(() {
                _dragStart = p;
                _draft = PhotoAnnotation.blur(rect: Rect.fromPoints(p, p));
              });
            case _DrawTool.text:
              final tol = math.max(
                44 / disp.width * _state.crop.width,
                44 / disp.height * _state.crop.height,
              );
              final hit = hitTextAnnotation(_state.annotations, p, tol);
              setState(() {
                _selectedText = hit;
                _draggingText = hit != null;
              });
          }
        },
        onPanUpdate: (d) {
          final p = _toFrameNorm(d.localPosition, disp);
          switch (_tool) {
            case _DrawTool.brush:
            case _DrawTool.cover:
              final draft = _draft;
              if (draft == null) return;
              setState(
                () => _draft = draft.copyWith(points: [...draft.points, p]),
              );
            case _DrawTool.blur:
              final start = _dragStart;
              if (start == null) return;
              setState(
                () => _draft = PhotoAnnotation.blur(
                  rect: Rect.fromLTRB(
                    math.min(start.dx, p.dx),
                    math.min(start.dy, p.dy),
                    math.max(start.dx, p.dx),
                    math.max(start.dy, p.dy),
                  ),
                ),
              );
            case _DrawTool.text:
              final sel = _selectedText;
              if (!_draggingText || sel == null) return;
              _live(
                _state.replaceAnnotation(
                  sel,
                  _state.annotations[sel].copyWith(center: p),
                ),
              );
          }
        },
        onPanEnd: (_) => _finishDrawGesture(),
        onPanCancel: _finishDrawGesture,
        child: const SizedBox.expand(),
      ),
    );
  }

  /// نهاية السحبة خطوة سجل واحدة؛ المسودة غير الصالحة (تمويه ضئيل)
  /// تُرمى بصمت لأنها لمسة لا قصد، والتلميح في اللوحة يشرح الأداة.
  void _finishDrawGesture() {
    switch (_tool) {
      case _DrawTool.brush:
      case _DrawTool.cover:
        final draft = _draft;
        if (draft != null) {
          _commit(
            _state.withAnnotation(
              draft.copyWith(points: simplifyStrokePoints(draft.points)),
            ),
          );
        }
      case _DrawTool.blur:
        final draft = _draft;
        if (draft != null && draft.isValid) {
          _commit(_state.withAnnotation(draft));
        }
      case _DrawTool.text:
        if (_draggingText) _commit();
    }
    setState(() {
      _draft = null;
      _dragStart = null;
      _draggingText = false;
    });
  }

  Future<void> _editTextDialog({int? index, Offset? at}) async {
    final existing = index == null ? null : _state.annotations[index];
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _TextAnnotationDialog(
        initial: existing?.text ?? '',
        isNew: index == null,
      ),
    );
    if (!mounted || result == null || result.trim().isEmpty) return;
    final text = result.trim();
    if (index != null && existing != null) {
      _commit(_state.replaceAnnotation(index, existing.copyWith(text: text)));
      setState(() => _selectedText = index);
    } else {
      final center = at ??
          Offset(
            _state.crop.left + _state.crop.width / 2,
            _state.crop.top + _state.crop.height / 2,
          );
      final newIndex = _state.annotations.length;
      _commit(
        _state.withAnnotation(
          PhotoAnnotation.text(
            text: text,
            center: clampNormPoint(center),
            colorValue: annotationPalette[_textColorIdx],
            fontSize: _textFont,
          ),
        ),
      );
      setState(() => _selectedText = newIndex);
    }
  }

  Widget _drawTools() {
    final l10n = AppLocalizations.of(context);
    final colorNames = [
      l10n.editorColorWhite,
      l10n.editorColorBlack,
      l10n.editorColorOrange,
      l10n.editorColorRed,
      l10n.editorColorYellow,
      l10n.editorColorGreen,
      l10n.editorColorBlue,
      l10n.editorColorPurple,
    ];
    final hint = switch (_tool) {
      _DrawTool.brush => l10n.editorDrawHint,
      _DrawTool.cover => l10n.editorCoverHint,
      _DrawTool.text => l10n.editorTextToolHint,
      _DrawTool.blur => l10n.editorBlurHint,
    };
    final sel = _selectedText;
    final hasSelectedText = sel != null &&
        sel < _state.annotations.length &&
        _state.annotations[sel].kind == PhotoAnnotationKind.text;

    Widget toolBtn(_DrawTool tool, IconData icon, String label) {
      final active = _tool == tool;
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          label: label,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Haptics.selectionClick();
              setState(() {
                _tool = tool;
                _draft = null;
                if (tool != _DrawTool.text) _selectedText = null;
              });
            },
            child: AnimatedContainer(
              duration: ThalabMotion.effective(context, ThalabMotion.press),
              curve: ThalabMotion.micro,
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: BoxDecoration(
                color: active ? ThalabTheme.foxOrange : Colors.white10,
                borderRadius: BorderRadius.circular(14),
              ),
              child: ExcludeSemantics(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 19, color: Colors.white),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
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

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            toolBtn(_DrawTool.brush, Icons.brush_rounded, l10n.editorToolBrush),
            const SizedBox(width: 8),
            toolBtn(
              _DrawTool.cover,
              Icons.visibility_off_rounded,
              l10n.editorToolCover,
            ),
            const SizedBox(width: 8),
            toolBtn(
              _DrawTool.text,
              Icons.text_fields_rounded,
              l10n.editorToolText,
            ),
            const SizedBox(width: 8),
            toolBtn(_DrawTool.blur, Icons.blur_on_rounded, l10n.editorToolBlur),
          ],
        ),
        if (_tool != _DrawTool.blur) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < annotationPalette.length; i++)
                Semantics(
                  button: true,
                  selected: _toolColorIdx == i,
                  label: l10n.editorColorLabel(colorNames[i]),
                  child: GestureDetector(
                    onTap: () {
                      Haptics.selectionClick();
                      _setToolColor(i);
                    },
                    child: AnimatedContainer(
                      duration: ThalabMotion.effective(
                        context,
                        ThalabMotion.press,
                      ),
                      curve: ThalabMotion.micro,
                      width: _toolColorIdx == i ? 34 : 28,
                      height: _toolColorIdx == i ? 34 : 28,
                      decoration: BoxDecoration(
                        color: Color(annotationPalette[i]),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _toolColorIdx == i
                              ? ThalabTheme.foxOrange
                              : Colors.white24,
                          width: _toolColorIdx == i ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          _annotationSizeSlider(l10n),
        ],
        Row(
          children: [
            Expanded(
              child: Text(
                hint,
                style: const TextStyle(color: Colors.white38, fontSize: 10.5),
              ),
            ),
            if (_tool == _DrawTool.text)
              TextButton.icon(
                onPressed: () => _editTextDialog(),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: Text(l10n.editorAddText),
              ),
            if (_tool == _DrawTool.text && hasSelectedText) ...[
              IconButton(
                tooltip: l10n.editorEditText,
                icon: const Icon(Icons.edit_rounded, color: Colors.white70),
                onPressed: () => _editTextDialog(index: sel),
              ),
              IconButton(
                tooltip: l10n.editorDeleteText,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.redAccent,
                ),
                onPressed: () {
                  _commit(_state.removeAnnotation(sel));
                  setState(() => _selectedText = null);
                },
              ),
            ],
            if (_state.annotations.isNotEmpty)
              IconButton(
                tooltip: l10n.editorClearAnnotations,
                icon: const Icon(
                  Icons.layers_clear_rounded,
                  color: Colors.white70,
                ),
                onPressed: () {
                  _commit(_state.withoutAnnotations());
                  setState(() => _selectedText = null);
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _annotationSizeSlider(AppLocalizations l10n) {
    final isText = _tool == _DrawTool.text;
    final value = switch (_tool) {
      _DrawTool.brush => _brushWidth,
      _DrawTool.cover => _coverWidth,
      _DrawTool.text => _textFont,
      _DrawTool.blur => _brushWidth,
    };
    final label = isText ? l10n.editorTextSize : l10n.editorBrushSize;
    final pct = (value * 100).toStringAsFixed(1);
    return Row(
      children: [
        SizedBox(
          width: 72,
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
                value: value,
                min: isText ? annotationMinFont : annotationMinWidth,
                max: isText ? annotationMaxFont : annotationMaxWidth,
                activeColor: ThalabTheme.foxOrange,
                inactiveColor: Colors.white24,
                semanticFormatterCallback: (_) => '$pct%',
                onChanged: (v) {
                  setState(() {
                    switch (_tool) {
                      case _DrawTool.brush:
                        _brushWidth = v;
                      case _DrawTool.cover:
                        _coverWidth = v;
                      case _DrawTool.text:
                        _textFont = v;
                        final sel = _selectedText;
                        if (sel != null && sel < _state.annotations.length) {
                          _state = _state.replaceAnnotation(
                            sel,
                            _state.annotations[sel].copyWith(fontSize: v),
                          );
                        }
                      case _DrawTool.blur:
                        break;
                    }
                  });
                },
                onChangeEnd: (_) {
                  if (isText && _selectedText != null) _commit();
                },
              ),
            ),
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            '\u200E$pct%',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ThalabTheme.foxOrange,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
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
          setState(() {
            _tab = i;
            _draft = null;
            _dragStart = null;
          });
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
              onPressed: () => _commit(_state.flipped()),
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

/// حوار نص التعليق؛ يملك متحكم النص ويحرّره مع إغلاق الحوار نفسه،
/// لا بعد عودة المستقبل مباشرة (حركة الخروج ما تزال تستخدمه).
class _TextAnnotationDialog extends StatefulWidget {
  final String initial;
  final bool isNew;
  const _TextAnnotationDialog({required this.initial, required this.isNew});

  @override
  State<_TextAnnotationDialog> createState() => _TextAnnotationDialogState();
}

class _TextAnnotationDialogState extends State<_TextAnnotationDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      backgroundColor: const Color(0xFF1E1E1E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        l10n.editorTextDialogTitle,
        style:
            const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: 3,
        minLines: 1,
        maxLength: 200,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: l10n.editorTextHint,
          hintStyle: const TextStyle(color: Colors.white38),
        ),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(
            widget.isNew ? l10n.editorAddText : l10n.editorEditText,
            style: TextStyle(
              color: ThalabTheme.foxOrange,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
