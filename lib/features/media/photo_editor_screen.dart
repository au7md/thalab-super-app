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
import '../../core/theme.dart';
import 'media_events.dart';

// ═════════════════════════════════════════════════════════════════════
// محرر الصور: قص حقيقي + تدوير + قلب + سطوع/تباين/تشبع/دفء + فلاتر.
// كل شيء يُرسم من البكسلات الأصلية (نفس الدالة للمعاينة والحفظ) فالمعاينة = النتيجة.
// يرجّع AssetEntity للنسخة المحفوظة (أو null لو لم يُحفظ شيء).
// ═════════════════════════════════════════════════════════════════════

// ───────────── مصفوفات الألوان (4×5) ─────────────
List<double> _identityM() =>
    [1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0];

/// نتيجة = تطبيق b أولًا ثم a
List<double> _mulM(List<double> a, List<double> b) {
  final r = List<double>.filled(20, 0);
  for (var i = 0; i < 4; i++) {
    for (var j = 0; j < 5; j++) {
      double v = 0;
      for (var k = 0; k < 4; k++) {
        v += a[i * 5 + k] * b[k * 5 + j];
      }
      if (j == 4) v += a[i * 5 + 4];
      r[i * 5 + j] = v;
    }
  }
  return r;
}

List<double> _satM(double s) {
  final ir = (1 - s) * 0.2126, ig = (1 - s) * 0.7152, ib = (1 - s) * 0.0722;
  return [
    ir + s,
    ig,
    ib,
    0,
    0,
    ir,
    ig + s,
    ib,
    0,
    0,
    ir,
    ig,
    ib + s,
    0,
    0,
    0,
    0,
    0,
    1,
    0
  ];
}

List<double> _contrastM(double c) {
  final t = 128 * (1 - c);
  return [c, 0, 0, 0, t, 0, c, 0, 0, t, 0, 0, c, 0, t, 0, 0, 0, 1, 0];
}

List<double> _brightM(double b) {
  final o = b * 255;
  return [1, 0, 0, 0, o, 0, 1, 0, 0, o, 0, 0, 1, 0, o, 0, 0, 0, 1, 0];
}

List<double> _warmM(double w) {
  return [
    1 + 0.18 * w,
    0,
    0,
    0,
    0,
    0,
    1 + 0.04 * w,
    0,
    0,
    0,
    0,
    0,
    1 - 0.18 * w,
    0,
    0,
    0,
    0,
    0,
    1,
    0
  ];
}

const List<String> _filterNames = [
  'أصلي',
  'دافئ',
  'بارد',
  'سينمائي',
  'أبيض وأسود',
  'حيوي',
  'قديم',
  'باهت'
];

List<double> _filterMatrix(int idx) {
  switch (idx) {
    case 1:
      return _warmM(0.7);
    case 2:
      return _warmM(-0.7);
    case 3:
      return _mulM(
        _contrastM(1.15),
        _mulM(_satM(0.88), [
          0.97,
          0,
          0.03,
          0,
          -4,
          0,
          1,
          0.02,
          0,
          0,
          0.04,
          0.02,
          1.08,
          0,
          6,
          0,
          0,
          0,
          1,
          0
        ]),
      );
    case 4:
      return _mulM(_contrastM(1.1), _satM(0));
    case 5:
      return _mulM(_contrastM(1.08), _satM(1.45));
    case 6:
      return [
        0.393,
        0.769,
        0.189,
        0,
        0,
        0.349,
        0.686,
        0.168,
        0,
        0,
        0.272,
        0.534,
        0.131,
        0,
        0,
        0,
        0,
        0,
        1,
        0
      ];
    case 7:
      return _mulM(_brightM(0.05), _mulM(_contrastM(0.85), _satM(0.85)));
    default:
      return _identityM();
  }
}

// ───────────── معاملات التعديل + الرسم المشترك ─────────────
class _EditParams {
  final int quarter; // 0..3
  final double angleDeg;
  final bool flip;
  final List<double> matrix;
  const _EditParams(this.quarter, this.angleDeg, this.flip, this.matrix);

  Size frameSize(ui.Image img) => quarter.isOdd
      ? Size(img.height.toDouble(), img.width.toDouble())
      : Size(img.width.toDouble(), img.height.toDouble());
}

/// يرسم الصورة المعدّلة كاملة داخل إطار بحجم frameSize (بوحدات بكسل الصورة).
void _paintEdit(Canvas c, ui.Image img, _EditParams p, FilterQuality quality) {
  final f = p.frameSize(img);
  final th = p.angleDeg * math.pi / 180.0;
  final ar = math.max(f.width / f.height, f.height / f.width);
  // أصغر تكبير يغطي الإطار بالكامل بعد التدوير الدقيق (بدون زوايا فارغة)
  final cover = math.cos(th.abs()) + math.sin(th.abs()) * ar;

  final paint = Paint()
    ..filterQuality = quality
    ..isAntiAlias = true
    ..colorFilter = ColorFilter.matrix(p.matrix);

  c.save();
  c.clipRect(Offset.zero & f);
  c.translate(f.width / 2, f.height / 2);
  c.rotate(th);
  c.scale(p.flip ? -cover : cover, cover);
  c.rotate(p.quarter * math.pi / 2);
  c.translate(-img.width / 2, -img.height / 2);
  c.drawImage(img, Offset.zero, paint);
  c.restore();
}

class _EditPainter extends CustomPainter {
  final ui.Image img;
  final _EditParams params;
  final Rect cropNorm;
  final bool showFull;
  _EditPainter(this.img, this.params, this.cropNorm, this.showFull);

  @override
  void paint(Canvas canvas, Size size) {
    final f = params.frameSize(img);
    final crop = showFull
        ? Offset.zero & f
        : Rect.fromLTRB(cropNorm.left * f.width, cropNorm.top * f.height,
            cropNorm.right * f.width, cropNorm.bottom * f.height);
    final scale = size.width / crop.width;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    canvas.translate(-crop.left, -crop.top);
    _paintEdit(canvas, img, params, FilterQuality.medium);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EditPainter o) =>
      o.img != img ||
      o.params.quarter != params.quarter ||
      o.params.angleDeg != params.angleDeg ||
      o.params.flip != params.flip ||
      !listEquals(o.params.matrix, params.matrix) ||
      o.cropNorm != cropNorm ||
      o.showFull != showFull;
}

class _FilterThumbPainter extends CustomPainter {
  final ui.Image img;
  final int filterIdx;
  _FilterThumbPainter(this.img, this.filterIdx);

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(img.width, img.height).toDouble();
    final src = Rect.fromCenter(
        center: Offset(img.width / 2, img.height / 2),
        width: side,
        height: side);
    canvas.drawImageRect(
      img,
      src,
      Offset.zero & size,
      Paint()
        ..filterQuality = FilterQuality.low
        ..colorFilter = ColorFilter.matrix(_filterMatrix(filterIdx)),
    );
  }

  @override
  bool shouldRepaint(covariant _FilterThumbPainter o) =>
      o.img != img || o.filterIdx != filterIdx;
}

// ───────────── إطار القص (نسبة الأبعاد بالبكسل الحقيقي) ─────────────
Rect _resizeRect(Rect r, int hx, int hy, Offset d, Size b, double? ratio) {
  const minS = 48.0;
  double l = r.left, t = r.top, rt = r.right, bt = r.bottom;
  if (hx == -1) l = (l + d.dx).clamp(0.0, math.max(0.0, rt - minS)).toDouble();
  if (hx == 1) {
    rt = (rt + d.dx).clamp(math.min(b.width, l + minS), b.width).toDouble();
  }
  if (hy == -1) t = (t + d.dy).clamp(0.0, math.max(0.0, bt - minS)).toDouble();
  if (hy == 1) {
    bt = (bt + d.dy).clamp(math.min(b.height, t + minS), b.height).toDouble();
  }
  if (ratio != null) {
    double w = rt - l, h = bt - t;
    if (hy == 0) {
      h = w / ratio;
      final cy = (r.top + r.bottom) / 2;
      t = cy - h / 2;
      bt = cy + h / 2;
    } else if (hx == 0) {
      w = h * ratio;
      final cx = (r.left + r.right) / 2;
      l = cx - w / 2;
      rt = cx + w / 2;
    } else {
      h = w / ratio;
      if (hy == -1) {
        t = bt - h;
      } else {
        bt = t + h;
      }
    }
    if (l < -0.5 || t < -0.5 || rt > b.width + 0.5 || bt > b.height + 0.5) {
      return r;
    }
    if ((rt - l) < minS || (bt - t) < minS) return r;
  }
  return Rect.fromLTRB(l, t, rt, bt);
}

class _CropOverlay extends StatelessWidget {
  final Size size;
  final Rect norm;
  final double? ratio;
  final ValueChanged<Rect> onChanged;

  const _CropOverlay({
    required this.size,
    required this.norm,
    required this.ratio,
    required this.onChanged,
  });

  Rect get _px => Rect.fromLTRB(norm.left * size.width, norm.top * size.height,
      norm.right * size.width, norm.bottom * size.height);

  Rect _toNorm(Rect r) => Rect.fromLTRB(r.left / size.width,
      r.top / size.height, r.right / size.width, r.bottom / size.height);

  @override
  Widget build(BuildContext context) {
    final rect = _px;
    Widget handle(int hx, int hy) {
      final x = hx == -1 ? rect.left : (hx == 1 ? rect.right : rect.center.dx);
      final y = hy == -1 ? rect.top : (hy == 1 ? rect.bottom : rect.center.dy);
      return Positioned(
        left: x - 22,
        top: y - 22,
        width: 44,
        height: 44,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanUpdate: (d) => onChanged(
              _toNorm(_resizeRect(rect, hx, hy, d.delta, size, ratio))),
          child: Center(
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: ThalabTheme.foxOrange, width: 2.5),
                boxShadow: const [
                  BoxShadow(color: Colors.black54, blurRadius: 4)
                ],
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
            child: CustomPaint(size: size, painter: _CropMaskPainter(rect))),
        Positioned.fromRect(
          rect: rect,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (d) {
              final nl = (rect.left + d.delta.dx)
                  .clamp(0.0, size.width - rect.width)
                  .toDouble();
              final nt = (rect.top + d.delta.dy)
                  .clamp(0.0, size.height - rect.height)
                  .toDouble();
              onChanged(
                  _toNorm(Rect.fromLTWH(nl, nt, rect.width, rect.height)));
            },
            child: const SizedBox.expand(),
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
    final mask = Path.combine(PathOperation.difference,
        Path()..addRect(Offset.zero & size), Path()..addRect(crop));
    canvas.drawPath(
        mask, Paint()..color = Colors.black.withValues(alpha: 0.62));
    canvas.drawRect(
        crop,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8);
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
  bool _loadFailed = false;
  bool _saving = false;
  bool _compare = false;
  int _tab = 0;

  int _quarter = 0;
  double _angle = 0;
  bool _flip = false;
  Rect _crop = const Rect.fromLTWH(0, 0, 1, 1);
  int _aspectIdx = 0;

  double _brightness = 0; // -0.4..0.4
  double _contrast = 1; // 0.6..1.5
  double _saturation = 1; // 0..1.8
  double _warmth = 0; // -1..1
  int _filterIdx = 0;

  static const List<String> _aspectLabels = [
    'حر',
    'أصلي',
    '1:1',
    '4:3',
    '3:4',
    '16:9',
    '9:16'
  ];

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
    try {
      final bytes = await widget.imageFile.readAsBytes();
      final buf = await ui.ImmutableBuffer.fromUint8List(bytes);
      final desc = await ui.ImageDescriptor.encoded(buf);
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
      setState(() => _img = frame.image);
    } catch (e) {
      debugPrint('photo editor load: $e');
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  // ───── حالة ─────
  List<double> get _matrix {
    var m = _brightM(_brightness);
    m = _mulM(_contrastM(_contrast), m);
    m = _mulM(_satM(_saturation), m);
    m = _mulM(_warmM(_warmth), m);
    m = _mulM(_filterMatrix(_filterIdx), m);
    return m;
  }

  _EditParams get _params => _EditParams(_quarter, _angle, _flip, _matrix);

  bool get _cropIsFull =>
      _crop.left <= 0.001 &&
      _crop.top <= 0.001 &&
      _crop.right >= 0.999 &&
      _crop.bottom >= 0.999;

  bool get _dirty =>
      _quarter != 0 ||
      _angle.abs() > 0.01 ||
      _flip ||
      !_cropIsFull ||
      _brightness != 0 ||
      _contrast != 1 ||
      _saturation != 1 ||
      _warmth != 0 ||
      _filterIdx != 0;

  double? _ratio() {
    final img = _img;
    if (img == null) return null;
    final f = _params.frameSize(img);
    switch (_aspectIdx) {
      case 1:
        return f.width / f.height;
      case 2:
        return 1.0;
      case 3:
        return 4 / 3;
      case 4:
        return 3 / 4;
      case 5:
        return 16 / 9;
      case 6:
        return 9 / 16;
      default:
        return null;
    }
  }

  void _applyAspect(int idx) {
    final img = _img;
    if (img == null) return;
    setState(() {
      _aspectIdx = idx;
      final r = _ratio();
      if (r == null) {
        _crop = const Rect.fromLTWH(0, 0, 1, 1);
        return;
      }
      final f = _params.frameSize(img);
      final fa = f.width / f.height;
      double nw, nh;
      if (r > fa) {
        nw = 1;
        nh = fa / r;
      } else {
        nh = 1;
        nw = r / fa;
      }
      _crop = Rect.fromCenter(
          center: const Offset(0.5, 0.5), width: nw, height: nh);
    });
  }

  void _rotateQuarter(int dir) {
    Haptics.selectionClick();
    setState(() {
      _quarter = (_quarter + dir) % 4;
      if (_quarter < 0) _quarter += 4;
      _crop = const Rect.fromLTWH(0, 0, 1, 1);
    });
    if (_aspectIdx != 0) _applyAspect(_aspectIdx);
  }

  void _resetAll() {
    setState(() {
      _quarter = 0;
      _angle = 0;
      _flip = false;
      _crop = const Rect.fromLTWH(0, 0, 1, 1);
      _aspectIdx = 0;
      _brightness = 0;
      _contrast = 1;
      _saturation = 1;
      _warmth = 0;
      _filterIdx = 0;
    });
  }

  // ───── الحفظ ─────
  Future<void> _save() async {
    final img = _img;
    if (img == null || _saving) return;
    setState(() => _saving = true);
    try {
      final p = _params;
      final f = p.frameSize(img);
      final crop = Rect.fromLTRB(
        (_crop.left * f.width).roundToDouble(),
        (_crop.top * f.height).roundToDouble(),
        (_crop.right * f.width).roundToDouble(),
        (_crop.bottom * f.height).roundToDouble(),
      );
      final cw = math.max(1, crop.width.round());
      final ch = math.max(1, crop.height.round());

      final recorder = ui.PictureRecorder();
      final canvas =
          Canvas(recorder, Rect.fromLTWH(0, 0, cw.toDouble(), ch.toDouble()));
      canvas.translate(-crop.left, -crop.top);
      _paintEdit(canvas, img, p, FilterQuality.high);
      final pic = recorder.endRecording();
      final out = await pic.toImage(cw, ch);
      pic.dispose();

      final isPng = widget.imageFile.path.toLowerCase().endsWith('.png');
      Uint8List encoded;
      String ext;
      if (isPng) {
        final bd = await out.toByteData(format: ui.ImageByteFormat.png);
        encoded = bd!.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
        ext = 'png';
      } else {
        final bd =
            await out.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
        final raw = bd!.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
        encoded =
            await compute(_encodeJpgIsolate, {'bytes': raw, 'w': cw, 'h': ch});
        ext = 'jpg';
      }
      out.dispose();

      final stamp = DateTime.now().millisecondsSinceEpoch;
      final saved = await PhotoManager.editor.saveImage(
        encoded,
        filename: 'Thalab_Edit_$stamp.$ext',
        title: 'Thalab_Edit_$stamp.$ext',
        relativePath: 'Pictures/Thalab',
      );
      MediaEvents.savedAsset(saved);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('تم حفظ الصورة المعدّلة كنسخة جديدة في ألبوم Thalab ✓')),
      );
      Navigator.pop<AssetEntity?>(context, saved);
    } catch (e) {
      debugPrint('photo editor save: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('تعذّر حفظ الصورة: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('تجاهل التعديلات؟',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
        content: const Text('لديك تعديلات غير محفوظة وستضيع لو خرجت الآن.',
            style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('متابعة التعديل')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تجاهل',
                style: TextStyle(
                    color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    return ok == true;
  }

  // ───── الواجهة ─────
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF101010),
        appBar: AppBar(
          backgroundColor: const Color(0xFF101010),
          iconTheme: const IconThemeData(color: Colors.white),
          title: const Text('استوديو تحرير الصورة',
              style: TextStyle(color: Colors.white, fontSize: 16)),
          actions: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPressStart: (_) {
                Haptics.selectionClick();
                setState(() => _compare = true);
              },
              onLongPressEnd: (_) => setState(() => _compare = false),
              onLongPressCancel: () => setState(() => _compare = false),
              child: Tooltip(
                message: 'اضغط مطولاً لمقارنة الأصل',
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
            IconButton(
              tooltip: 'إعادة ضبط',
              icon: const Icon(Icons.restore_rounded, color: Colors.white70),
              onPressed: _dirty ? _resetAll : null,
            ),
            TextButton.icon(
              onPressed: (_img == null || _saving) ? null : _save,
              icon: _saving
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: ThalabTheme.foxOrange))
                  : Icon(Icons.check_rounded, color: ThalabTheme.foxOrange),
              label: Text(
                _saving ? 'جاري الحفظ...' : 'حفظ',
                style: TextStyle(
                    color: ThalabTheme.foxOrange,
                    fontWeight: FontWeight.bold,
                    fontSize: 15),
              ),
            ),
          ],
        ),
        body: _loadFailed
            ? const Center(
                child: Text('تعذّر فتح الصورة للتحرير',
                    style: TextStyle(color: Colors.white70)))
            : _img == null
                ? Center(
                    child:
                        CircularProgressIndicator(color: ThalabTheme.foxOrange))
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
        final params =
            _compare ? _EditParams(0, 0, false, _identityM()) : _params;
        final f = params.frameSize(img);

        // في تبويب القص نعرض الإطار كاملًا؛ في غيره نعرض النتيجة المقصوصة
        final showFull = showCropUi || _compare;
        final cropSize =
            showFull ? f : Size(_crop.width * f.width, _crop.height * f.height);
        final aspect = cropSize.width / cropSize.height;
        var w = math.min(aw, ah * aspect);
        var h = w / aspect;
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
                        painter: _EditPainter(img, params, _crop, showFull)),
                  ),
                ),
                if (showCropUi)
                  Positioned.fill(
                    child: _CropOverlay(
                      size: disp,
                      norm: _crop,
                      ratio: _ratio(),
                      onChanged: (r) => setState(() => _crop = r),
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
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, 14 + MediaQuery.of(context).padding.bottom),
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
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _tabBtn(0, Icons.crop_rotate_rounded, 'قص وتدوير'),
              _tabBtn(1, Icons.tune_rounded, 'الإضاءة'),
              _tabBtn(2, Icons.filter_vintage_rounded, 'فلاتر'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tabBtn(int i, IconData icon, String label) {
    final sel = _tab == i;
    final c = sel ? Colors.white : Colors.white60;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        Haptics.selectionClick();
        setState(() => _tab = i);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: sel
              ? LinearGradient(
                  colors: [ThalabTheme.foxOrange, ThalabTheme.foxOrangeLight])
              : null,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: c, size: 22),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(
                    color: c, fontSize: 11.5, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  Widget _cropTools() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'تدوير لليسار',
              icon: const Icon(Icons.rotate_left_rounded, color: Colors.white),
              onPressed: () => _rotateQuarter(-1),
            ),
            IconButton(
              tooltip: 'قلب أفقي',
              icon: Icon(Icons.flip_rounded,
                  color: _flip ? ThalabTheme.foxOrange : Colors.white),
              onPressed: () => setState(() => _flip = !_flip),
            ),
            GestureDetector(
              onTap: () => setState(() => _angle = 0),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(14)),
                child: Text(
                  '\u200E${_angle.round()}°',
                  style: TextStyle(
                      color: ThalabTheme.foxOrange,
                      fontWeight: FontWeight.bold,
                      fontSize: 13),
                ),
              ),
            ),
            IconButton(
              tooltip: 'تدوير لليمين',
              icon: const Icon(Icons.rotate_right_rounded, color: Colors.white),
              onPressed: () => _rotateQuarter(1),
            ),
          ],
        ),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Slider(
            value: _angle,
            min: -45,
            max: 45,
            activeColor: ThalabTheme.foxOrange,
            inactiveColor: Colors.white24,
            onChanged: (v) => setState(() => _angle = (v.abs() < 1.0) ? 0 : v),
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _aspectLabels.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final active = _aspectIdx == i;
              return ChoiceChip(
                label: Text(
                  _aspectLabels[i],
                  style: TextStyle(
                      color: active ? Colors.white : Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.bold),
                ),
                selected: active,
                selectedColor: ThalabTheme.foxOrange,
                backgroundColor: const Color(0xFF282828),
                showCheckmark: false,
                onSelected: (_) => _applyAspect(i),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _adjustTools() {
    Widget row(String label, double v, double min, double max, double neutral,
        ValueChanged<double> on) {
      final pct = (((v - neutral) / (max - min)) * 200).round();
      return Row(
        children: [
          SizedBox(
              width: 62,
              child: Text(label,
                  style: const TextStyle(color: Colors.white70, fontSize: 12))),
          Expanded(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Slider(
                value: v,
                min: min,
                max: max,
                activeColor: ThalabTheme.foxOrange,
                inactiveColor: Colors.white24,
                onChanged: on,
              ),
            ),
          ),
          GestureDetector(
            onTap: () => on(neutral),
            child: SizedBox(
              width: 38,
              child: Text('\u200E${pct > 0 ? '+' : ''}$pct',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: pct == 0 ? Colors.white38 : ThalabTheme.foxOrange,
                      fontSize: 12,
                      fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row('السطوع', _brightness, -0.4, 0.4, 0,
            (v) => setState(() => _brightness = v)),
        row('التباين', _contrast, 0.6, 1.5, 1,
            (v) => setState(() => _contrast = v)),
        row('التشبع', _saturation, 0, 1.8, 1,
            (v) => setState(() => _saturation = v)),
        row('الدفء', _warmth, -1, 1, 0, (v) => setState(() => _warmth = v)),
      ],
    );
  }

  Widget _filterTools(ui.Image img) {
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _filterNames.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final active = _filterIdx == i;
          return GestureDetector(
            onTap: () {
              Haptics.selectionClick();
              setState(() => _filterIdx = i);
            },
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 66,
                  height: 66,
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color:
                            active ? ThalabTheme.foxOrange : Colors.transparent,
                        width: 2),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: CustomPaint(painter: _FilterThumbPainter(img, i)),
                  ),
                ),
                const SizedBox(height: 5),
                Text(_filterNames[i],
                    style: TextStyle(
                        color: active ? ThalabTheme.foxOrange : Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          );
        },
      ),
    );
  }
}
