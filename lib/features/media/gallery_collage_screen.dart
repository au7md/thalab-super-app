import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../core/haptics.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'gallery_collage.dart';
import 'media_events.dart';

/// شاشة «لوحاتي»: معاينة حية للشبكة والمسافة والزوايا والخلفية،
/// وحفظ صورة جديدة في المعرض بإعادة ترميز بلا EXIF/GPS.
class GalleryCollageScreen extends StatefulWidget {
  final List<AssetEntity> assets;
  const GalleryCollageScreen({super.key, required this.assets});

  @override
  State<GalleryCollageScreen> createState() => _GalleryCollageScreenState();
}

class _GalleryCollageScreenState extends State<GalleryCollageScreen> {
  late CollageLayout _layout;
  double _gap = 0.012;
  double _radius = 0.03;
  int _background = 0xFFF7ED;
  bool _saving = false;

  /// مستقبل مصغّرة كل خلية يُنشأ مرة واحدة: إنشاؤه داخل build
  /// كان يعيد نداء قناة النظام لكل خلية مع كل إطار سحب سلايدر
  /// المسافة/الزوايا (GEN-18).
  late List<Future<Uint8List?>> _thumbFutures;

  List<Future<Uint8List?>> _makeThumbFutures() => [
    for (final asset in widget.assets)
      asset.thumbnailDataWithSize(const ThumbnailSize.square(400)),
  ];

  // خلفيات اللوحة من عائلة الهوية المشمسة (نفس العدد، بلا حذف خيار).
  static const _backgrounds = <int>[
    0xFFF7ED,
    0x211E1A,
    0xF36B21,
    0x78836A,
    0xB83A18,
    0xD59A2A,
  ];

  @override
  void initState() {
    super.initState();
    _layout = collageLayoutsFor(widget.assets.length).first;
    _thumbFutures = _makeThumbFutures();
  }

  @override
  void didUpdateWidget(covariant GalleryCollageScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.assets, widget.assets)) {
      _thumbFutures = _makeThumbFutures();
    }
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      // مصغّرة نظام كبيرة (~1200) لا البايتات الأصلية: HEIC وغيرها
      // يفكّها النظام فلا خلية فارغة، ولا نحمل أصولًا ضخمة للذاكرة
      // من أجل لوحة 1600. الاتجاه مطبّق في مصغّرة النظام أصلًا،
      // وcomposeCollageJpeg يخبز أي EXIF باقٍ احتياطًا.
      final sources = <Uint8List>[];
      for (final asset in widget.assets) {
        sources.add(
          await asset.thumbnailDataWithSize(
                const ThumbnailSize.square(1200),
                quality: 90,
              ) ??
              Uint8List(0),
        );
      }
      if (sources.every((b) => b.isEmpty)) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l10n.collageSaveFailed)));
        }
        return;
      }
      final result = await compute(
        (args) => composeCollageJpeg(
          sources: args.$1,
          layout: args.$2,
          backgroundRgb: args.$3,
          gapFraction: args.$4,
          radiusFraction: args.$5,
        ),
        (sources, _layout, _background, _gap, _radius),
      );
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final saved = await PhotoManager.editor.saveImage(
        result.jpeg,
        filename: 'Thalab_Collage_$stamp.jpg',
        title: 'Thalab_Collage_$stamp.jpg',
        relativePath: 'Pictures/Thalab',
      );
      MediaEvents.savedAsset(saved);
      if (!mounted) return;
      Haptics.selectionClick();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.failed == 0
                ? l10n.collageSaved
                : l10n.collageSavedPartial(result.failed),
          ),
        ),
      );
      Navigator.pop(context, saved);
    } catch (e) {
      debugPrint('collage save: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.collageSaveFailed)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final layouts = collageLayoutsFor(widget.assets.length);
    final cells = collageCells(_layout);
    return Scaffold(
      backgroundColor: ThalabPalette.background(context),
      appBar: AppBar(
        title: Text(
          '${l10n.collageTitle} • ${l10n.collageCount(widget.assets.length)}',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 32),
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(
                color: Color(0xFF000000 | _background),
                borderRadius: BorderRadius.circular(18),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = constraints.maxWidth;
                  final gapPx = size * _gap;
                  return Stack(
                    children: [
                      for (var i = 0; i < cells.length; i++)
                        Positioned(
                          left: cells[i].x * size + gapPx,
                          top: cells[i].y * size + gapPx,
                          width: cells[i].w * size - gapPx * 2,
                          height: cells[i].h * size - gapPx * 2,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(size * _radius),
                            child: FutureBuilder<Uint8List?>(
                              future: _thumbFutures[i],
                              builder: (context, snap) => snap.data == null
                                  ? ColoredBox(
                                      color: ThalabPalette.border(context),
                                    )
                                  : Image.memory(
                                      snap.data!,
                                      fit: BoxFit.cover,
                                      // مصغّرة ٤٠٠px في خلية أصغر غالبًا:
                                      // فكّ بعرض الخلية الفعلي (بلا تجاوز ٤٠٠).
                                      cacheWidth:
                                          ((cells[i].w * size) *
                                                  MediaQuery.devicePixelRatioOf(
                                                    context,
                                                  ))
                                              .ceil()
                                              .clamp(1, 400),
                                    ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            l10n.collageLayout,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final layout in layouts)
                ChoiceChip(
                  label: Text(layout.rows.join(' + ')),
                  selected: _layout.id == layout.id,
                  onSelected: (_) => setState(() => _layout = layout),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            l10n.collageGap,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Slider(
            value: _gap,
            min: 0,
            max: 0.04,
            semanticFormatterCallback: (v) =>
                '${l10n.collageGap} ${(v * 100).toStringAsFixed(1)}%',
            onChanged: (v) => setState(() => _gap = v),
          ),
          Text(
            l10n.collageRadius,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Slider(
            value: _radius,
            min: 0,
            max: 0.08,
            semanticFormatterCallback: (v) =>
                '${l10n.collageRadius} ${(v * 100).toStringAsFixed(1)}%',
            onChanged: (v) => setState(() => _radius = v),
          ),
          Text(
            l10n.collageBackground,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            children: [
              for (final bg in _backgrounds)
                Semantics(
                  button: true,
                  selected: _background == bg,
                  label: '#${bg.toRadixString(16).padLeft(6, '0')}',
                  child: InkWell(
                    onTap: () => setState(() => _background = bg),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Color(0xFF000000 | bg),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _background == bg
                              ? ThalabPalette.accent(context)
                              : thalabMuted(context),
                          width: _background == bg ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
              minimumSize: const Size(0, 52),
            ),
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_rounded),
            label: Text(l10n.collageSave),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.collageHonestyNote,
            style: TextStyle(fontSize: 12, color: thalabMuted(context)),
          ),
        ],
      ),
    );
  }
}
