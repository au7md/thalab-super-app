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
              ..color = GallerySunny.orange
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(1.5, f.width * 0.003),
          );
        }
        tp.dispose();
    }
  }
}

enum _DrawTool { brush, cover, text, blur }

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
  /// غلاف حول setState عشان أجزاء الملف (extension) تقدر تنادي إعادة البناء.
  void _refresh(VoidCallback fn) => setState(fn);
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
        backgroundColor: GallerySunny.night,
        appBar: AppBar(
          backgroundColor: GallerySunny.night,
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
                  if (_saving) return;
                  Haptics.selectionClick();
                  setState(() => _compare = !_compare);
                },
                onLongPressStart: (_) {
                  if (_saving) return;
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
                      color: _compare ? GallerySunny.orange : Colors.white70,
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
                        color: GallerySunny.orange,
                      ),
                    )
                  : Icon(Icons.check_rounded, color: GallerySunny.orange),
              label: Text(
                _saving ? l10n.editorSaving : l10n.editorSave,
                style: TextStyle(
                  color: GallerySunny.orange,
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
                        CircularProgressIndicator(color: GallerySunny.orange),
                  )
                : IgnorePointer(
                    // أثناء الحفظ لا لمس للمعاينة ولا للأدوات: الحالة
                    // التي تُحفظ هي التي يراها المستخدم حتى النهاية.
                    ignoring: _saving,
                    child: Column(
                      children: [
                        Expanded(child: _buildPreview(_img!)),
                        _buildPanel(_img!),
                      ],
                    ),
                  ),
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

  /// من نقطة عرض داخل المعاينة (المقصوصة) إلى إحداثيات الإطار المُطبَّعة.

  /// نهاية السحبة خطوة سجل واحدة؛ المسودة غير الصالحة (تمويه ضئيل)
  /// تُرمى بصمت لأنها لمسة لا قصد، والتلميح في اللوحة يشرح الأداة.
}

/// حوار نص التعليق؛ يملك متحكم النص ويحرّره مع إغلاق الحوار نفسه،
/// لا بعد عودة المستقبل مباشرة (حركة الخروج ما تزال تستخدمه).
