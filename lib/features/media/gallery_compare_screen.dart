import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'gallery_compare.dart';
import '../../core/design/thalab_design.dart';

/// شاشة «قارن وصفِّ» (G2): مقارنة 2–4 صور بتكبير متزامن
/// (متحكم تحويل واحد مشترك فتتحرك كلها بنفس القدر)، وجلسة فرز
/// سريعة صورةً صورة (احتفظ/للسلة/تخطَّ/تراجع). التنفيذ الوحيد
/// الممكن هو النقل لسلة النظام عبر [onTrash] الذي يمرّره المعرض
/// بمساره القائم نفسه — لا حذف نهائي ولا قرار تلقائي هنا.
class GalleryCompareScreen extends StatefulWidget {
  final List<AssetEntity> assets;

  /// نقل أصول للسلة؛ يرجع معرّفات ما نقله النظام فعلًا.
  final Future<List<String>> Function(List<AssetEntity> items)? onTrash;

  /// محمّل صور قابل للحقن للاختبار؛ الافتراضي مصغّرة المعرض.
  final Future<Uint8List?> Function(AssetEntity asset, int size)? imageLoader;

  const GalleryCompareScreen({
    super.key,
    required this.assets,
    this.onTrash,
    this.imageLoader,
  });

  @override
  State<GalleryCompareScreen> createState() => _GalleryCompareScreenState();
}

class _GalleryCompareScreenState extends State<GalleryCompareScreen> {
  late CullSession _session;
  late bool _compareMode;
  bool _syncZoom = true;
  bool _applying = false;

  final TransformationController _sharedZoom = TransformationController();
  final List<TransformationController> _ownZoom = [];

  @override
  void initState() {
    super.initState();
    final assets = widget.assets.take(cullSessionCap).toList();
    _session = CullSession(ids: assets.map((a) => a.id).toList());
    _compareMode = canCompare(assets.length);
    _ownZoom.addAll(
        List.generate(assets.length, (_) => TransformationController()));
  }

  @override
  void dispose() {
    _sharedZoom.dispose();
    for (final controller in _ownZoom) {
      controller.dispose();
    }
    super.dispose();
  }

  List<AssetEntity> get _assets => widget.assets.take(cullSessionCap).toList();

  Future<Uint8List?> _load(AssetEntity asset, int size) =>
      widget.imageLoader?.call(asset, size) ??
      asset.thumbnailDataWithSize(ThumbnailSize.square(size));

  void _decide(CullDecision decision) {
    Haptics.selectionClick();
    setState(() => _session = _session.decide(decision));
  }

  Future<void> _applyTrash() async {
    final l10n = AppLocalizations.of(context);
    final trashIds = _session.trashIds.toSet();
    final items = _assets.where((a) => trashIds.contains(a.id)).toList();
    if (items.isEmpty || _applying) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.galleryCompareApplyTrash(items.length)),
        content: Text(l10n.galleryCompareApplyConfirm(items.length)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: GallerySunny.orange,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.galleryCompareTrash),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _applying = true);
    try {
      final trashed = await widget.onTrash?.call(items) ?? <String>[];
      if (!mounted) return;
      // ما فشل نقله يبقى محددًا في المعرض لإعادة المحاولة، لا يُرفع
      // تحديده مع المراجَع الناجح.
      final failed = trashIds.difference(trashed.toSet());
      Navigator.pop(
        context,
        CullReturn(
          reviewedIds:
              _session.reviewedIds.where((id) => !failed.contains(id)).toList(),
          trashedIds: trashed,
        ),
      );
    } catch (e) {
      debugPrint('compare apply trash: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.galleryTrashedNone)));
      }
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final assets = _assets;
    return PopScope<CullReturn>(
      // الرجوع بلا تنفيذ يرجّع المراجَع فقط، فيبقى غير المراجَع
      // (ما فوق سقف الجلسة أو ما لم يصل إليه الفرز) محددًا في المعرض.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _applying) return;
        Navigator.pop(
          context,
          CullReturn(reviewedIds: _session.reviewedIds),
        );
      },
      child: Scaffold(
        backgroundColor: GallerySunny.background(context),
        appBar: AppBar(
          title: Text(
              '${l10n.galleryCompareTitle} • ${l10n.galleryCompareProgress(_session.decidedCount, assets.length)}'),
        ),
        body: Column(
          children: [
            if (canCompare(assets.length))
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
                child: SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: true,
                      icon: const Icon(Icons.compare_rounded),
                      label: Text(l10n.galleryCompareModeCompare),
                    ),
                    ButtonSegment(
                      value: false,
                      icon: const Icon(Icons.swipe_rounded),
                      label: Text(l10n.galleryCompareModeCull),
                    ),
                  ],
                  selected: {_compareMode},
                  onSelectionChanged: (selection) =>
                      setState(() => _compareMode = selection.first),
                ),
              ),
            if (_compareMode && canCompare(assets.length))
              SwitchListTile(
                title: Text(l10n.galleryCompareSyncZoom),
                subtitle: Text(l10n.galleryCompareSyncZoomSub),
                value: _syncZoom,
                onChanged: (value) => setState(() {
                  _syncZoom = value;
                  _sharedZoom.value = Matrix4.identity();
                  for (final controller in _ownZoom) {
                    controller.value = Matrix4.identity();
                  }
                }),
              ),
            Expanded(
              child: _compareMode && canCompare(assets.length)
                  ? _compareGrid(l10n, assets)
                  : _cullView(l10n, assets),
            ),
            _summaryBar(l10n),
          ],
        ),
      ),
    );
  }

  Widget _image(AssetEntity asset, int size, String semanticsLabel) {
    return Semantics(
      image: true,
      label: semanticsLabel,
      child: FutureBuilder<Uint8List?>(
        future: _load(asset, size),
        builder: (context, snap) => snap.data == null
            ? ColoredBox(
                // رمادي فاتح ثابت كان يُخفي الأيقونة الفاتحة داكنًا.
                color: GallerySunny.border(context),
                child: Center(
                    child: Icon(Icons.image_outlined,
                        color: thalabMuted(context))),
              )
            : Image.memory(snap.data!, fit: BoxFit.contain),
      ),
    );
  }

  Widget _decisionBadge(AppLocalizations l10n, CullDecision? decision) {
    if (decision == null) return const SizedBox.shrink();
    final keep = decision == CullDecision.keep;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: keep ? GallerySunny.sageDeep : GallerySunny.ember,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        keep ? l10n.galleryCompareKeptBadge : l10n.galleryCompareTrashBadge,
        style: const TextStyle(
            color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget _compareGrid(AppLocalizations l10n, List<AssetEntity> assets) {
    final cells = compareCells(assets.length);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          return Stack(
            children: [
              for (var i = 0; i < assets.length; i++)
                Positioned(
                  left: cells[i].x * width + 4,
                  top: cells[i].y * height + 4,
                  width: cells[i].w * width - 8,
                  height: cells[i].h * height - 8,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(
                          color: GallerySunny.night,
                          child: InteractiveViewer(
                            transformationController:
                                _syncZoom ? _sharedZoom : _ownZoom[i],
                            minScale: 1,
                            maxScale: 6,
                            child: _image(
                              assets[i],
                              900,
                              l10n.galleryComparePhotoSemantics(
                                  i + 1, assets.length),
                            ),
                          ),
                        ),
                        PositionedDirectional(
                          top: 8,
                          start: 8,
                          child: _decisionBadge(
                              l10n, _session.decisions[assets[i].id]),
                        ),
                        PositionedDirectional(
                          bottom: 8,
                          start: 8,
                          end: 8,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _cellButton(
                                label: l10n.galleryCompareKeepSemantics(i + 1),
                                icon: Icons.check_circle_rounded,
                                color: GallerySunny.sageDeep,
                                selected: _session.decisions[assets[i].id] ==
                                    CullDecision.keep,
                                onTap: () => setState(() => _session =
                                    _session.decideId(
                                        assets[i].id,
                                        _session.decisions[assets[i].id] ==
                                                CullDecision.keep
                                            ? null
                                            : CullDecision.keep)),
                              ),
                              const SizedBox(width: 12),
                              _cellButton(
                                label: l10n.galleryCompareTrashSemantics(i + 1),
                                icon: Icons.delete_outline_rounded,
                                color: GallerySunny.ember,
                                selected: _session.decisions[assets[i].id] ==
                                    CullDecision.trash,
                                onTap: () => setState(() => _session =
                                    _session.decideId(
                                        assets[i].id,
                                        _session.decisions[assets[i].id] ==
                                                CullDecision.trash
                                            ? null
                                            : CullDecision.trash)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _cellButton({
    required String label,
    required IconData icon,
    required Color color,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? color : Colors.black.withValues(alpha: 0.55),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Icon(icon, color: Colors.white, size: 26),
          ),
        ),
      ),
    );
  }

  Widget _cullView(AppLocalizations l10n, List<AssetEntity> assets) {
    if (_session.isDone) {
      return FoxEmptyState(
        mood: FoxMood.happy,
        title: l10n.galleryCompareDoneTitle,
        subtitle: l10n.galleryCompareDoneSub,
        action: OutlinedButton.icon(
          onPressed: _session.index == 0
              ? null
              : () => setState(() => _session = _session.undo()),
          icon: const Icon(Icons.undo_rounded),
          label: Text(l10n.galleryCompareUndo),
        ),
      );
    }
    final index = _session.index;
    final asset = assets[index];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
          child: Row(
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  value: assets.isEmpty ? 0 : index / assets.length,
                  color: GallerySunny.orange,
                  backgroundColor: GallerySunny.orange.withValues(alpha: 0.15),
                ),
              ),
              const SizedBox(width: 12),
              Text(l10n.galleryCompareProgress(index + 1, assets.length)),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: ColoredBox(
                color: GallerySunny.night,
                child: InteractiveViewer(
                  key: ValueKey(asset.id),
                  minScale: 1,
                  maxScale: 6,
                  child: _image(
                    asset,
                    1200,
                    l10n.galleryComparePhotoSemantics(index + 1, assets.length),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: GallerySunny.sageDeep,
                  minimumSize: const Size(0, 52),
                ),
                onPressed: () => _decide(CullDecision.keep),
                icon: const Icon(Icons.check_rounded),
                label: Text(l10n.galleryCompareKeep),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: GallerySunny.ember,
                  minimumSize: const Size(0, 52),
                ),
                onPressed: () => _decide(CullDecision.trash),
                icon: const Icon(Icons.delete_outline_rounded),
                label: Text(l10n.galleryCompareTrash),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: () => setState(() => _session = _session.skip()),
                child: Text(l10n.galleryCompareSkip),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: _session.index == 0
                    ? null
                    : () => setState(() => _session = _session.undo()),
                icon: const Icon(Icons.undo_rounded),
                label: Text(l10n.galleryCompareUndo),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _summaryBar(AppLocalizations l10n) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.galleryCompareSummary(
                        _session.keepCount, _session.trashCount),
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                if (_session.trashCount > 0)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: GallerySunny.orange,
                      foregroundColor: GallerySunny.ink,
                      minimumSize: const Size(0, 52),
                    ),
                    onPressed: _applying ? null : _applyTrash,
                    icon: _applying
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.delete_outline_rounded),
                    label: Text(
                        l10n.galleryCompareApplyTrash(_session.trashCount)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.galleryCompareHonestyNote,
              style: TextStyle(
                  fontSize: 12, color: thalabMuted(context), height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}
