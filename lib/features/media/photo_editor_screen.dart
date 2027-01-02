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
import '../../l10n/app_localizations.dart';
import 'media_events.dart';
import 'photo_editor_logic.dart';
import '../../core/design/thalab_design.dart';

part 'photo_editor_painters.dart';
part 'photo_editor_text_dialog.dart';
part 'photo_editor_save.dart';
part 'photo_editor_preview.dart';
part 'photo_editor_draw.dart';
part 'photo_editor_tools.dart';
part 'photo_editor_crop_tools.dart';

// ═════════════════════════════════════════════════════════════════════
// محرر الصور: قص حقيقي + تدوير + قلب + سطوع/تباين/تشبع/دفء + فلاتر
// + رسم ونص حي وتمويه وممحاة تُدمج عند الحفظ + تراجع/إعادة لكل خطوة.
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
  // أصغر تكبير يغطي الإطار بالكامل بعد التدوير الدقيق (بدون زوايا فارغة)
  final cover = fineAngleCoverScale(f, s.angleDeg);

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
  Color selectionColor = ThalabPalette.orange,
}) {
  if (annotations.isEmpty) return;
  final f = s.frameSize(Size(img.width.toDouble(), img.height.toDouble()));
  Offset px(Offset n) => Offset(n.dx * f.width, n.dy * f.height);

  // التعليقات تلتصق بالمحتوى عند التدوير الدقيق: نفس تحويل الصورة
  // (تدوير + تكبير تغطية) حول مركز الإطار.
  c.save();
  c.translate(f.width / 2, f.height / 2);
  c.rotate(s.angleDeg * math.pi / 180.0);
  final cover = fineAngleCoverScale(f, s.angleDeg);
  c.scale(cover, cover);
  c.translate(-f.width / 2, -f.height / 2);

  // طبقة تعليقات مستقلة حتى تمسح الممحاة الرسم/النص فقط ولا تمسّ
  // الصورة. التمويه يُركَّب على الأساس ثم تبدأ طبقة جديدة بعده،
  // فيغطي ما قبله فعلًا ولا يمحو تعليقًا لاحقًا فوقه.
  var layerOpen = false;
  void openLayer() {
    if (layerOpen) return;
    c.saveLayer(Offset.zero & f, Paint());
    layerOpen = true;
  }

  void closeLayer() {
    if (!layerOpen) return;
    c.restore();
    layerOpen = false;
  }

  for (var i = 0; i < annotations.length; i++) {
    final a = annotations[i];
    switch (a.kind) {
      case PhotoAnnotationKind.stroke:
      case PhotoAnnotationKind.eraser:
        openLayer();
        final erasing = a.kind == PhotoAnnotationKind.eraser;
        final paint = Paint()
          ..color = Color(a.colorValue)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, a.width * f.width)
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true
          ..blendMode = erasing ? BlendMode.dstOut : BlendMode.srcOver;
        if (a.points.length == 1) {
          c.drawCircle(
            px(a.points.first),
            paint.strokeWidth / 2,
            Paint()
              ..color = Color(a.colorValue)
              ..blendMode = erasing ? BlendMode.dstOut : BlendMode.srcOver,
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
        closeLayer();
        final rect = Rect.fromLTRB(
          a.rect.left * f.width,
          a.rect.top * f.height,
          a.rect.right * f.width,
          a.rect.bottom * f.height,
        );
        if (rect.width <= 0 || rect.height <= 0) break;
        final sigma = math.max(
          2.0,
          f.width * 0.018 * a.blurStrength.clamp(0.25, 2.0),
        );
        c.save();
        c.clipRect(rect);
        c.saveLayer(
          rect.inflate(sigma * 3),
          Paint()
            ..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        );
        // داخل تحويل التعليقات أصلًا؛ نعكس التحويل قبل رسم الصورة
        // حتى لا تُدوَّر مرتين، فيبقى التمويه من بكسلات المعدّلة.
        c.translate(f.width / 2, f.height / 2);
        c.scale(1 / cover, 1 / cover);
        c.rotate(-s.angleDeg * math.pi / 180.0);
        c.translate(-f.width / 2, -f.height / 2);
        _paintEdit(c, img, s, quality);
        c.restore();
        c.restore();
      case PhotoAnnotationKind.text:
        openLayer();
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
              shadows: a.shadow
                  ? [
                      Shadow(
                        color: Colors.black54,
                        blurRadius: fontPx * 0.12,
                        offset: Offset(0, fontPx * 0.04),
                      ),
                    ]
                  : null,
            ),
          ),
          textDirection: annotationTextIsRtl(a.text)
              ? TextDirection.rtl
              : TextDirection.ltr,
          textAlign: switch (a.align) {
            PhotoTextAlign.center => TextAlign.center,
            PhotoTextAlign.right => TextAlign.right,
            PhotoTextAlign.left => TextAlign.left,
          },
        )..layout(maxWidth: f.width * 0.92);
        final boxSize = Size(
          tp.width + fontPx * 0.56,
          tp.height + fontPx * 0.36,
        );
        c.save();
        c.translate(px(a.center).dx, px(a.center).dy);
        c.rotate(a.rotationDeg * math.pi / 180.0);
        final box = Rect.fromCenter(
          center: Offset.zero,
          width: boxSize.width,
          height: boxSize.height,
        );
        final rrect = RRect.fromRectAndRadius(
          box,
          Radius.circular(fontPx * 0.22),
        );
        if (a.background) {
          c.drawRRect(
            rrect,
            Paint()..color = Colors.black.withValues(alpha: 0.55),
          );
        }
        if (a.border) {
          c.drawRRect(
            rrect,
            Paint()
              ..color = Color(a.colorValue)
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(1.5, fontPx * 0.045),
          );
        }
        tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
        if (i == selectedIndex) {
          c.drawRRect(
            rrect.inflate(fontPx * 0.08),
            Paint()
              ..color = selectionColor
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(1.5, f.width * 0.003),
          );
          // مقبض التكبير/التدوير عند ركن الصندوق السفلي الأيمن.
          final handle = Offset(box.right, box.bottom);
          c.drawCircle(
            handle,
            math.max(10.0, fontPx * 0.24),
            Paint()..color = selectionColor,
          );
          c.drawCircle(
            handle,
            math.max(10.0, fontPx * 0.24),
            Paint()
              ..color = Colors.white
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(1.5, fontPx * 0.04),
          );
        }
        c.restore();
        tp.dispose();
    }
  }
  closeLayer();
  c.restore();
}

enum _DrawTool { brush, text, blur, eraser }

// ───────────── إطار القص (نسبة الأبعاد بالبكسل الحقيقي) ─────────────

Uint8List _encodeJpgIsolate(Map<String, dynamic> a) {
  final bytes = a['bytes'] as Uint8List;
  final image = imglib.Image.fromBytes(
    width: a['w'] as int,
    height: a['h'] as int,
    bytes: bytes.buffer,
    numChannels: 4,
    order: imglib.ChannelOrder.rgba,
  );
  // encodeJpg يرجّع Uint8List جاهزة؛ fromList كانت نسخة زائدة كاملة.
  return imglib.encodeJpg(image, quality: 92);
}

// ═════════════════════════ الشاشة ═════════════════════════
class ProPhotoEditorScreen extends StatefulWidget {
  final File imageFile;
  const ProPhotoEditorScreen({super.key, required this.imageFile});

  @override
  State<ProPhotoEditorScreen> createState() => _ProPhotoEditorScreenState();
}

class _ProPhotoEditorScreenState extends State<ProPhotoEditorScreen> {
  /// غلاف حول setState عشان أجزاء الملف (extension) تقدر تنادي إعادة البناء.
  void _refresh(VoidCallback fn) => setState(fn);
  static const int _maxSide = photoEditorMaxSide;

  ui.Image? _img;
  Size _originalSize = Size.zero;

  /// سمات الأصل التي تضيع في الحفظ (حركة/شفافية/EXIF)، تُفحص من
  /// الترويسة عند التحميل حتى يُحذَّر منها قبل الحفظ لا بعده.
  PhotoSourceTraits _sourceTraits = const PhotoSourceTraits();
  bool _loadFailed = false;
  bool _saving = false;
  bool _compare = false;
  int _tab = 0;

  // أدوات الرسم/النص: اختيارات واجهة لا تدخل السجل؛ ما يدخله هو
  // التعليق المكتمل وحده، خطوة واحدة لكل سحبة/نص.
  _DrawTool _tool = _DrawTool.brush;
  int _brushColorIdx = 2; // برتقالي الثعلب
  int _textColorIdx = 0; // أبيض
  double _brushWidth = 0.012;
  double _eraserWidth = 0.035;
  double _blurStrength = 1;
  double _textFont = 0.07;
  PhotoAnnotation? _draft;

  /// جامع نقاط مسودة الفرشاة/الممحاة: قائمته النامية هي نفسها
  /// قائمة نقاط المسودة، و[_draftRevision] يزداد مع كل نقطة محفوظة
  /// حتى يعيد الرسّام الرسم رغم ثبات هوية المسودة وقائمتها.
  StrokePointsBuilder? _draftPoints;
  int _draftRevision = 0;
  Offset? _dragStart;
  int? _selectedText;
  bool _draggingText = false;
  bool _scalingText = false;
  Offset _textGrabOffset = Offset.zero;
  double _textScaleStartFont = 0.07;
  double _textScaleStartAngle = 0;
  double _textScaleStartDistance = 1;
  double _textScaleStartRotation = 0;

  /// تحرير نص حي داخل اللوحة (لا حوار منفصل): الحقل والخيارات
  /// ينعكسان على الصورة فورًا، و«تم» خطوة سجل واحدة.
  final TextEditingController _textController = TextEditingController();
  final FocusNode _textFocus = FocusNode();
  bool _textEditing = false;
  bool _textEditDirty = false;
  Offset? _pendingTextCenter;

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
    _textController.dispose();
    _textFocus.dispose();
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
      // فك بسقف ضلع وبكسلات معًا (GAL-07) من نفس المخزن، بلا تمرير
      // البايتات المضغوطة مرة ثانية لمسار فك منفصل. التصغير إن حدث
      // يُعلن عند الحفظ عبر PhotoSavePlan.downscaled.
      final target = editorDecodeTarget(desc.width, desc.height);
      final codec = await desc.instantiateCodec(
        targetWidth: target.downscaled ? target.width : null,
        targetHeight: target.downscaled ? target.height : null,
      );
      // عدد الإطارات الفعلي يكمل فحص الترويسة (GAL-08): متحركة مهما
      // كانت صيغتها (GIF/WebP/APNG/HEIF) تُحذَّر قبل تسطيحها لثابتة.
      final probed = probePhotoSourceTraits(bytes);
      final traits = probed.copyWith(
        isAnimated: probed.isAnimated || codec.frameCount > 1,
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      desc.dispose();
      buf.dispose();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _img = frame.image;
        _originalSize = original;
        _sourceTraits = traits;
      });
    } catch (e) {
      debugPrint('photo editor load: $e');
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  // ───── حالة وسجل ─────
  /// تعديل حي أثناء السحب: يظهر فورًا ولا يدخل السجل إلا عند النهاية،
  /// حتى يكون التراجع خطوة واحدة لكل سحبة لا لكل بكسل.
  void _live(PhotoEditState next) {
    if (_saving) return; // الأدوات مقفلة أثناء الحفظ
    setState(() => _state = next);
  }

  void _commit([PhotoEditState? next]) {
    if (_saving) return;
    final target = next ?? _state;
    _history.commit(target);
    setState(() => _state = _history.current);
  }

  void _undo() {
    if (_saving) return;
    final s = _history.undo();
    if (s != null) {
      Haptics.selectionClick();
      setState(() {
        _state = s;
        _selectedText = null;
        _draft = null;
        _textEditing = false;
        _textEditDirty = false;
        if (_tool == _DrawTool.text) _tool = _DrawTool.brush;
      });
    }
  }

  void _redo() {
    if (_saving) return;
    final s = _history.redo();
    if (s != null) {
      Haptics.selectionClick();
      setState(() {
        _state = s;
        _selectedText = null;
        _draft = null;
        _textEditing = false;
        _textEditDirty = false;
        if (_tool == _DrawTool.text) _tool = _DrawTool.brush;
      });
    }
  }

  // ───── الحفظ ─────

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
        backgroundColor: ThalabPalette.night,
        appBar: AppBar(
          backgroundColor: ThalabPalette.night,
          iconTheme: const IconThemeData(color: Colors.white),
          leading: IconButton(
            tooltip: l10n.commonBack,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _saving
                ? null
                : () {
                    if (_textEditing) {
                      _finishTextEditing();
                    } else {
                      Navigator.maybePop(context);
                    }
                  },
          ),
          title: Text(
            _textEditing ? l10n.editorTextDialogTitle : l10n.editorTitle,
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          actions: [
            // «قارن» عين فقط بلا اسم، مكان تراجع/إعادة القديم أعلى:
            // ضغط مطوّل يعرض الأصل بنفس التأطير والإفلات يرجع.
            // التراجع/الإعادة نزلا مصغّرين في صف الاختصارات تحت العنوان.
            Tooltip(
              message: l10n.editorCompare,
              child: Semantics(
                button: true,
                toggled: _compare,
                label: l10n.editorCompare,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onLongPressStart: _img == null || _saving
                      ? null
                      : (_) {
                          Haptics.selectionClick();
                          setState(() => _compare = true);
                        },
                  onLongPressEnd: (_) => setState(() => _compare = false),
                  onLongPressCancel: () => setState(() => _compare = false),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(
                      _compare
                          ? Icons.visibility_rounded
                          : Icons.visibility_outlined,
                      color: _compare
                          ? ThalabPalette.accent(context)
                          : Colors.white70,
                      size: 23,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: FilledButton.icon(
                onPressed: (_img == null || _saving)
                    ? null
                    : () {
                        if (_textEditing) {
                          _finishTextEditing();
                        } else {
                          _save();
                        }
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.accent(context),
                  // مقدمة لون الثيم الآمنة: الأبيض فوق البرتقالي
                  // 3.23:1 وفوق الزمردي 3.77:1.
                  foregroundColor: ThalabPalette.onAccent(context),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                icon: _saving
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: ThalabPalette.onAccent(context),
                        ),
                      )
                    : const Icon(Icons.check_rounded, size: 18),
                label: Text(
                  _saving
                      ? l10n.editorSaving
                      : _textEditing
                      ? l10n.editorTextDone
                      : l10n.editorSave,
                  style: const TextStyle(fontWeight: FontWeight.w900),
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
                child: CircularProgressIndicator(
                  color: ThalabPalette.accent(context),
                ),
              )
            : IgnorePointer(
                // أثناء الحفظ لا لمس للمعاينة ولا للأدوات: الحالة
                // التي تُحفظ هي التي يراها المستخدم حتى النهاية.
                ignoring: _saving,
                child: Column(
                  children: [
                    _shortcutBar(),
                    Expanded(child: _buildPreview(_img!)),
                    _buildPanel(_img!),
                  ],
                ),
              ),
      ),
    );
  }

  // ───── الرسم والنص والتمويه ─────

  /// من نقطة عرض داخل المعاينة (المقصوصة) إلى إحداثيات الإطار المُطبَّعة.

  /// نهاية السحبة خطوة سجل واحدة؛ المسودة غير الصالحة (تمويه ضئيل)
  /// تُرمى بصمت لأنها لمسة لا قصد، والتلميح في اللوحة يشرح الأداة.
}

/// تحرير النص حي داخل لوحة المحرر؛ لا حوار منفصل.
