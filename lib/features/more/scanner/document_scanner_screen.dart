import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/app_routes.dart';
import '../../../core/document_scanner.dart';
import '../../../core/fox_mascot.dart';
import '../../../core/pdf_export.dart';
import '../../../core/ui_kit.dart';
import '../../../core/vault2_store.dart';
import '../../../l10n/app_localizations.dart';
import 'scan_editor_screen.dart';
import 'scanner_files.dart';

/// شاشة «ماسح المستندات» (Mo2): مستندات محفوظة PDF على الجهاز،
/// بحث بالعنوان/الوسم، مفضلة، مشاركة، نسخة للتنزيلات، وحفظ
/// مشفّر في الخزنة إن كانت مفتوحة. حدود المرحلة معلنة أعلى
/// الشاشة: قص يدوي وتحسين تباين، بلا OCR ولا كشف حواف تلقائي.
class DocumentScannerScreen extends StatefulWidget {
  const DocumentScannerScreen({super.key});

  @override
  State<DocumentScannerScreen> createState() => _DocumentScannerScreenState();
}

class _DocumentScannerScreenState extends State<DocumentScannerScreen> {
  List<ScanDocument> _docs = [];
  bool _loading = true;
  bool _favoritesOnly = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final docs = await ScannerStore.load();
    if (!mounted) return;
    setState(() {
      _docs = docs;
      _loading = false;
    });
  }

  void _snack(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), action: action),
    );
  }

  Future<void> _newDocument({required bool camera}) async {
    final l10n = AppLocalizations.of(context);
    try {
      final pages = camera
          ? [await ScannerFiles.capturePage()].whereType<Uint8List>().toList()
          : await ScannerFiles.pickPages();
      if (pages.isEmpty || !mounted) return;
      final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => ScanEditorScreen(initialPages: pages),
        ),
      );
      if (saved == true) {
        await _load();
        _snack(l10n.scannerSaved);
      }
    } on PlatformException catch (e) {
      _snack(e.code == 'no_camera'
          ? l10n.scannerNoCamera
          : l10n.scannerCameraFailed);
    } catch (_) {
      _snack(camera ? l10n.scannerCameraFailed : l10n.scannerPickFailed);
    }
  }

  Future<void> _newDocumentSheet() async {
    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: Text(l10n.scannerCamera),
              onTap: () {
                Navigator.pop(sheetContext);
                _newDocument(camera: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: Text(l10n.scannerPickImages),
              onTap: () {
                Navigator.pop(sheetContext);
                _newDocument(camera: false);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<File?> _requireFile(ScanDocument doc) async {
    final l10n = AppLocalizations.of(context);
    final file = await ScannerFiles.pdfFileFor(doc);
    if (file == null) {
      _snack(l10n.scannerFileMissing);
    }
    return file;
  }

  Future<void> _share(ScanDocument doc) async {
    final file = await _requireFile(doc);
    if (file == null) return;
    await Share.shareXFiles([XFile(file.path)], text: doc.title);
  }

  Future<void> _saveDownloads(ScanDocument doc) async {
    final l10n = AppLocalizations.of(context);
    final file = await _requireFile(doc);
    if (file == null) return;
    final saved =
        await savePdfToDevice(doc.pdfFileName, await file.readAsBytes());
    _snack(saved.inDownloads
        ? l10n.scannerDownloadsSaved
        : l10n.scannerDownloadsSavedApp);
  }

  Future<void> _saveVault(ScanDocument doc) async {
    final l10n = AppLocalizations.of(context);
    if (!Vault2Store.instance.unlocked) {
      _snack(
        l10n.scannerVaultLocked,
        action: SnackBarAction(
          label: l10n.moreToolVaultTitle,
          onPressed: () => AppRoutes.push(context, AppRoute.vault2),
        ),
      );
      return;
    }
    final file = await _requireFile(doc);
    if (file == null) return;
    try {
      await Vault2Store.instance.importBytes(
        bytes: await file.readAsBytes(),
        name: doc.pdfFileName,
        mime: 'application/pdf',
      );
      _snack(l10n.scannerVaultSaved);
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _editTitleTags(ScanDocument doc) async {
    final l10n = AppLocalizations.of(context);
    final titleCtl = TextEditingController(text: doc.title);
    final tagsCtl = TextEditingController(text: doc.tags.join(', '));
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
              child: Text(l10n.commonSave),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    final title = titleCtl.text.trim();
    await ScannerStore.upsert(doc.copyWith(
      title: title.isEmpty ? doc.title : title,
      tags: parseScanTags(tagsCtl.text),
    ));
    await _load();
  }

  Future<void> _delete(ScanDocument doc) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(l10n.scannerDeleteConfirm(doc.title)),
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
    if (confirmed != true) return;
    await ScannerFiles.deleteDocumentFiles(doc);
    await ScannerStore.remove(doc.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final visible = filterScanDocuments(
      _docs,
      query: _query,
      favoritesOnly: _favoritesOnly,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.scannerTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newDocumentSheet,
        icon: const Icon(Icons.document_scanner_rounded),
        label: Text(l10n.scannerNew),
      ),
      body: _loading
          ? const ThalabLoading()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline_rounded),
                        const SizedBox(width: 10),
                        Expanded(child: Text(l10n.scannerHonestNote)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: l10n.scannerSearchHint,
                    prefixIcon: const Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilterChip(
                    avatar: const Icon(Icons.star_rounded, size: 18),
                    label: Text(l10n.scannerFavoritesOnly),
                    selected: _favoritesOnly,
                    onSelected: (v) => setState(() => _favoritesOnly = v),
                  ),
                ),
                const SizedBox(height: 12),
                if (visible.isEmpty)
                  FoxEmptyState(
                    mood: FoxMood.camera,
                    title: l10n.scannerEmptyTitle,
                    subtitle: l10n.scannerEmptySubtitle,
                  )
                else
                  for (final doc in visible) _docCard(l10n, doc),
              ],
            ),
    );
  }

  Widget _docCard(AppLocalizations l10n, ScanDocument doc) {
    return Card(
      child: ListTile(
        leading: FutureBuilder<File?>(
          future: ScannerFiles.thumbFileFor(doc),
          builder: (context, snapshot) {
            final thumb = snapshot.data;
            if (thumb == null) {
              return const Icon(Icons.picture_as_pdf_rounded, size: 36);
            }
            return ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child:
                  Image.file(thumb, width: 44, height: 56, fit: BoxFit.cover),
            );
          },
        ),
        title: Text(doc.title),
        subtitle: Text([
          l10n.scannerPagesCount(doc.pageCount),
          if (doc.tags.isNotEmpty) doc.tags.join(' • '),
        ].join('\n')),
        isThreeLine: doc.tags.isNotEmpty,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip:
                  doc.favorite ? l10n.scannerUnfavorite : l10n.scannerFavorite,
              icon: Icon(
                doc.favorite ? Icons.star_rounded : Icons.star_border_rounded,
              ),
              onPressed: () async {
                await ScannerStore.upsert(
                    doc.copyWith(favorite: !doc.favorite));
                await _load();
              },
            ),
            PopupMenuButton<String>(
              onSelected: (action) {
                switch (action) {
                  case 'share':
                    _share(doc);
                  case 'downloads':
                    _saveDownloads(doc);
                  case 'vault':
                    _saveVault(doc);
                  case 'edit':
                    _editTitleTags(doc);
                  case 'delete':
                    _delete(doc);
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'share',
                  child: ListTile(
                    leading: const Icon(Icons.share_rounded),
                    title: Text(l10n.scannerSharePdf),
                  ),
                ),
                PopupMenuItem(
                  value: 'downloads',
                  child: ListTile(
                    leading: const Icon(Icons.download_rounded),
                    title: Text(l10n.scannerSaveDownloads),
                  ),
                ),
                PopupMenuItem(
                  value: 'vault',
                  child: ListTile(
                    leading: const Icon(Icons.enhanced_encryption_rounded),
                    title: Text(l10n.scannerSaveVault),
                  ),
                ),
                PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    leading: const Icon(Icons.edit_rounded),
                    title: Text(l10n.scannerEditTitleTags),
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading: const Icon(Icons.delete_outline_rounded),
                    title: Text(l10n.commonDelete),
                  ),
                ),
              ],
            ),
          ],
        ),
        onTap: () => _share(doc),
      ),
    );
  }
}
