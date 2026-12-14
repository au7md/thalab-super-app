import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/document_scanner.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import 'scanner_files.dart';

/// صفحة قيد التجهيز: بايتاتها الأصلية وأركانها اليدوية وتدويرها
/// وتحسينها. لا شيء يُكتب على القرص حتى الحفظ النهائي.
class _EditPage {
  final Uint8List bytes;
  ScanQuad quad = ScanQuad.fullFrame;
  int rotateQuarters = 0;
  ScanEnhance enhance = ScanEnhance.document;
  double? aspect; // width/height بعد توجيه العرض
  _EditPage(this.bytes);
}

/// محرر صفحات «ماسح المستندات»: أركان قابلة للسحب (وأزرار
/// تحريك دقيقة لقارئ الشاشة/اللمس الصعب)، تدوير، تحسين، ترتيب
/// صفحات وإضافة/حذف، ثم حفظ PDF بعنوان ووسوم. حدود صادقة في
/// الشاشة نفسها: لا كشف حواف تلقائي ولا OCR.
class ScanEditorScreen extends StatefulWidget {
  final List<Uint8List> initialPages;
  const ScanEditorScreen({super.key, required this.initialPages});

  @override
  State<ScanEditorScreen> createState() => _ScanEditorScreenState();
}

class _ScanEditorScreenState extends State<ScanEditorScreen> {
  final List<_EditPage> _pages = [];
  int _index = 0;
  int _selectedCorner = 0;
  bool _saving = false;
  Uint8List? _preview;

  _EditPage get _page => _pages[_index];

  @override
  void initState() {
    super.initState();
    _pages.addAll(widget.initialPages.map(_EditPage.new));
    _loadAspect(_page);
  }

  Future<void> _loadAspect(_EditPage page) async {
    if (page.aspect != null) return;
    try {
      final codec = await ui.instantiateImageCodec(page.bytes);
      final frame = await codec.getNextFrame();
      page.aspect = frame.image.width / frame.image.height;
      frame.image.dispose();
      codec.dispose();
    } catch (_) {
      page.aspect = 0.75;
    }
    if (mounted) setState(() {});
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addPages({required bool camera}) async {
    final l10n = AppLocalizations.of(context);
    try {
      final added = camera
          ? [await ScannerFiles.capturePage()].whereType<Uint8List>().toList()
          : await ScannerFiles.pickPages();
      if (added.isEmpty || !mounted) return;
      setState(() {
        _pages.addAll(added.map(_EditPage.new));
        _index = _pages.length - added.length;
        _preview = null;
      });
      _loadAspect(_page);
    } on PlatformException catch (e) {
      _snack(e.code == 'no_camera'
          ? l10n.scannerNoCamera
          : l10n.scannerCameraFailed);
    } catch (_) {
      _snack(camera ? l10n.scannerCameraFailed : l10n.scannerPickFailed);
    }
  }

  Future<void> _showPreview() async {
    final page = _page;
    final processed = await compute(
      (args) => processScanPage(
        args.$1,
        quad: args.$2,
        rotateQuarters: args.$3,
        enhance: args.$4,
      ),
      (page.bytes, page.quad, page.rotateQuarters, page.enhance),
    );
    if (!mounted) return;
    if (processed == null) {
      _snack(AppLocalizations.of(context).scannerCornerInvalid);
      return;
    }
    setState(() => _preview = processed);
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (_pages.any((p) => !p.quad.isValid)) {
      _snack(l10n.scannerCornerInvalid);
      return;
    }
    final titleCtl = TextEditingController(text: l10n.scannerDefaultTitle);
    final tagsCtl = TextEditingController();
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
          22,
          20,
          22,
          24 + MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: titleCtl,
              autofocus: true,
              maxLength: 80,
              decoration: InputDecoration(labelText: l10n.scannerTitleHint),
            ),
            TextField(
              controller: tagsCtl,
              maxLength: 160,
              decoration: InputDecoration(labelText: l10n.scannerTagsHint),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.pop(sheetContext, true),
              child: Text(l10n.scannerSaveDocument),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      final processedPages = <Uint8List>[];
      var skipped = 0;
      for (final page in _pages) {
        final processed = await compute(
          (args) => processScanPage(
            args.$1,
            quad: args.$2,
            rotateQuarters: args.$3,
            enhance: args.$4,
          ),
          (page.bytes, page.quad, page.rotateQuarters, page.enhance),
        );
        if (processed == null) {
          skipped++;
        } else {
          processedPages.add(processed);
        }
      }
      if (processedPages.isEmpty) {
        if (mounted) {
          setState(() => _saving = false);
          _snack(l10n.scannerPageUnreadable);
        }
        return;
      }
      final title = titleCtl.text.trim().isEmpty
          ? l10n.scannerDefaultTitle
          : titleCtl.text.trim();
      final pdfBytes = await buildScanPdf(processedPages, title: title);
      final now = DateTime.now().millisecondsSinceEpoch;
      final id = 'scan_$now';
      final fileName = await ScannerFiles.writeDocument(
        id: id,
        title: title,
        pdfBytes: pdfBytes,
        firstPageJpeg: processedPages.first,
        createdAtMs: now,
      );
      await ScannerStore.upsert(ScanDocument(
        id: id,
        title: title,
        tags: parseScanTags(tagsCtl.text),
        pageCount: processedPages.length,
        createdAtMs: now,
        pdfFileName: fileName,
      ));
      if (!mounted) return;
      if (skipped > 0) _snack(l10n.scannerPageUnreadable);
      Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        _snack(l10n.scannerPageUnreadable);
      }
    }
  }

  Future<bool> _confirmDiscard() async {
    if (_pages.isEmpty || _saving) return true;
    final l10n = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(l10n.scannerDiscardConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    return discard == true;
  }

  void _nudgeCorner(double dx, double dy) {
    final page = _page;
    final point = page.quad.points[_selectedCorner];
    setState(() {
      page.quad = page.quad.withPoint(
        _selectedCorner,
        ScanPoint(point.x + dx, point.y + dy),
      );
      _preview = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final page = _page;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmDiscard() && mounted) {
          navigator.pop(false);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.scannerEditorTitle),
          actions: [
            IconButton(
              tooltip: l10n.scannerRotate,
              icon: const Icon(Icons.rotate_right_rounded),
              onPressed: () => setState(() {
                page.rotateQuarters = (page.rotateQuarters + 1) % 4;
                _preview = null;
              }),
            ),
          ],
        ),
        body: _saving
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const ThalabLoading(),
                  const SizedBox(height: 12),
                  Text(l10n.scannerProcessing),
                ],
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  Text(l10n.scannerCornersHint),
                  const SizedBox(height: 12),
                  _cornerEditor(context, page),
                  if (!page.quad.isValid) ...[
                    const SizedBox(height: 8),
                    Text(
                      l10n.scannerCornerInvalid,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  // تحريك دقيق للركن المختار: بديل وصولي عن السحب.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final (icon, dx, dy) in [
                        (Icons.arrow_upward_rounded, 0.0, -0.01),
                        (Icons.arrow_downward_rounded, 0.0, 0.01),
                        (Icons.arrow_back_rounded, -0.01, 0.0),
                        (Icons.arrow_forward_rounded, 0.01, 0.0),
                      ])
                        IconButton(
                          tooltip: l10n.scannerCornerLabel(_selectedCorner + 1),
                          icon: Icon(icon),
                          onPressed: () => _nudgeCorner(dx, dy),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final mode in ScanEnhance.values)
                        ChoiceChip(
                          label: Text(switch (mode) {
                            ScanEnhance.original => l10n.scannerEnhanceOriginal,
                            ScanEnhance.grayscale =>
                              l10n.scannerEnhanceGrayscale,
                            ScanEnhance.document => l10n.scannerEnhanceDocument,
                            ScanEnhance.color => l10n.scannerEnhanceColor,
                          }),
                          selected: page.enhance == mode,
                          onSelected: (_) => setState(() {
                            page.enhance = mode;
                            _preview = null;
                          }),
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.preview_rounded, size: 18),
                        label: Text(
                            l10n.scannerPageLabel(_index + 1, _pages.length)),
                        onPressed: _showPreview,
                      ),
                    ],
                  ),
                  if (_preview != null) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(_preview!, fit: BoxFit.contain),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.scannerPageLabel(_index + 1, _pages.length),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.scannerMoveEarlier,
                        icon: const Icon(Icons.arrow_circle_up_rounded),
                        onPressed: _index == 0
                            ? null
                            : () => setState(() {
                                  final p = _pages.removeAt(_index);
                                  _pages.insert(--_index, p);
                                  _preview = null;
                                }),
                      ),
                      IconButton(
                        tooltip: l10n.scannerMoveLater,
                        icon: const Icon(Icons.arrow_circle_down_rounded),
                        onPressed: _index >= _pages.length - 1
                            ? null
                            : () => setState(() {
                                  final p = _pages.removeAt(_index);
                                  _pages.insert(++_index, p);
                                  _preview = null;
                                }),
                      ),
                      IconButton(
                        tooltip: l10n.scannerRemovePage,
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: _pages.length <= 1
                            ? null
                            : () => setState(() {
                                  _pages.removeAt(_index);
                                  _index = _index.clamp(0, _pages.length - 1);
                                  _preview = null;
                                }),
                      ),
                    ],
                  ),
                  // مصغّرات الصفحات للتنقل بينها.
                  SizedBox(
                    height: 72,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _pages.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, i) => Semantics(
                        button: true,
                        selected: i == _index,
                        label: l10n.scannerPageLabel(i + 1, _pages.length),
                        child: InkWell(
                          onTap: () => setState(() {
                            _index = i;
                            _preview = null;
                            _loadAspect(_page);
                          }),
                          child: Container(
                            width: 56,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: i == _index
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).dividerColor,
                                width: i == _index ? 2.5 : 1,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: Image.memory(
                                _pages[i].bytes,
                                fit: BoxFit.cover,
                                cacheWidth: 112,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _addPages(camera: true),
                        icon: const Icon(Icons.photo_camera_rounded),
                        label: Text(l10n.scannerAddPageCamera),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _addPages(camera: false),
                        icon: const Icon(Icons.photo_library_rounded),
                        label: Text(l10n.scannerAddPagePick),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.picture_as_pdf_rounded),
                    label: Text(l10n.scannerSaveDocument),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _cornerEditor(BuildContext context, _EditPage page) {
    final l10n = AppLocalizations.of(context);
    final aspect = page.aspect ?? 0.75;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        const maxH = 420.0;
        var w = maxW;
        var h = w / aspect;
        if (h > maxH) {
          h = maxH;
          w = h * aspect;
        }
        final rect = Rect.fromLTWH((maxW - w) / 2, 0, w, h);
        Offset toOffset(ScanPoint p) =>
            Offset(rect.left + p.x * rect.width, rect.top + p.y * rect.height);
        final points = page.quad.points.map(toOffset).toList();
        return SizedBox(
          height: h,
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: rect,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(page.bytes, fit: BoxFit.fill),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _QuadPainter(
                    points: points,
                    color: Theme.of(context).colorScheme.primary,
                    valid: page.quad.isValid,
                    errorColor: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
              for (var i = 0; i < 4; i++)
                Positioned(
                  left: points[i].dx - 24,
                  top: points[i].dy - 24,
                  width: 48,
                  height: 48,
                  child: Semantics(
                    button: true,
                    selected: i == _selectedCorner,
                    label: l10n.scannerCornerLabel(i + 1),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _selectedCorner = i),
                      onPanStart: (_) => setState(() => _selectedCorner = i),
                      onPanUpdate: (details) {
                        // حركة نسبية من موضع الركن الحالي: لا تعتمد
                        // على تحويل إحداثيات عالمية قد يزاح مع التمرير.
                        final current = page.quad.points[i];
                        setState(() {
                          page.quad = page.quad.withPoint(
                            i,
                            ScanPoint(
                              current.x + details.delta.dx / rect.width,
                              current.y + details.delta.dy / rect.height,
                            ),
                          );
                          _preview = null;
                        });
                      },
                      child: Center(
                        child: Container(
                          width: i == _selectedCorner ? 26 : 20,
                          height: i == _selectedCorner ? 26 : 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Theme.of(context).colorScheme.primary,
                            border: Border.all(color: Colors.white, width: 2.5),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _QuadPainter extends CustomPainter {
  final List<Offset> points;
  final Color color;
  final Color errorColor;
  final bool valid;
  const _QuadPainter({
    required this.points,
    required this.color,
    required this.errorColor,
    required this.valid,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = valid ? color : errorColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final path = Path()..moveTo(points[0].dx, points[0].dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_QuadPainter old) =>
      old.points != points || old.valid != valid || old.color != color;
}
