import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/dua_journal.dart';
import '../../../core/fox_mascot.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import 'share_inbox.dart';
import 'share_inbox_intake.dart';

/// شاشة «صندوق الوارد» (Mo3): عناصر وصلت بمشاركة من تطبيقات
/// أخرى (أو أُضيفت يدويًا)، بحث ووسوم ومفضلة وأرشفة، وتوجيه
/// بضغطة: فتح آمن مصنّف، نسخ، مشاركة، حفظ كدعاء. لا جلب محتوى
/// روابط ولا معاينات شبكية — معلن أعلى الشاشة.
class ShareInboxScreen extends StatefulWidget {
  const ShareInboxScreen({super.key});

  @override
  State<ShareInboxScreen> createState() => _ShareInboxScreenState();
}

class _ShareInboxScreenState extends State<ShareInboxScreen> {
  List<InboxItem> _items = [];
  bool _loading = true;
  String _query = '';
  InboxFilter _filter = InboxFilter.all;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await ShareInboxStore.load();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addManual() async {
    final l10n = AppLocalizations.of(context);
    final ctl = TextEditingController();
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
              controller: ctl,
              autofocus: true,
              maxLines: 5,
              decoration: InputDecoration(hintText: l10n.inboxAddHint),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.pop(sheetContext, true),
              child: Text(l10n.commonAdd),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final item = inboxItemFromText(
      ctl.text,
      id: 'inbox_${now}_m',
      createdAtMs: now,
    );
    if (item == null) return;
    final (_, existed) = await ShareInboxStore.add(item);
    await _load();
    if (existed) _snack(l10n.inboxAlreadySaved);
  }

  Future<void> _open(InboxItem item) async {
    final l10n = AppLocalizations.of(context);
    final uri = item.openUri;
    if (uri == null) return;
    // تأكيد صريح يعرض الوجهة قبل الفتح، كقارئ QR تمامًا: رابط
    // وصل بمشاركة لا يُفتح بضغطة عابرة.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: SelectableText(uri),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.inboxOpen),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    // نفس قناة الفتح الآمن في قارئ QR: مخططات مسموحة فقط في
    // الطرف الأصلي، وبعد تأكيد المستخدم الصريح هنا.
    const channel = MethodChannel('com.au7md.thalab_app/audio_studio');
    try {
      final ok =
          await channel.invokeMethod('openUserConfirmedUrl', {'url': uri}) ==
              true;
      if (!ok) _snack(l10n.inboxOpenFailed);
    } catch (_) {
      _snack(l10n.inboxOpenFailed);
    }
  }

  Future<void> _copy(InboxItem item) async {
    final l10n = AppLocalizations.of(context);
    await Clipboard.setData(ClipboardData(text: item.body));
    _snack(l10n.commonCopied);
  }

  Future<void> _share(InboxItem item) async {
    final l10n = AppLocalizations.of(context);
    if (item.kind == InboxKind.image) {
      final file = await ShareInboxIntake.imageFileFor(item);
      if (file == null) {
        _snack(l10n.inboxImageMissing);
        return;
      }
      await Share.shareXFiles([XFile(file.path)], text: item.body);
      return;
    }
    await Share.share(item.body, subject: item.title);
  }

  Future<void> _saveDua(InboxItem item) async {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now().millisecondsSinceEpoch;
    await DuaJournalStore.upsert(DuaEntry(
      id: 'dua_$now',
      text: item.body,
      createdAtMs: now,
    ));
    _snack(l10n.inboxDuaSaved);
  }

  Future<void> _editTitleTags(InboxItem item) async {
    final l10n = AppLocalizations.of(context);
    final titleCtl = TextEditingController(text: item.title);
    final tagsCtl = TextEditingController(text: item.tags.join(', '));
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
              decoration: InputDecoration(labelText: l10n.inboxTitleHint),
            ),
            TextField(
              controller: tagsCtl,
              maxLength: 160,
              decoration: InputDecoration(labelText: l10n.inboxTagsHint),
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
    await ShareInboxStore.upsert(item.copyWith(
      title: titleCtl.text.trim().isEmpty ? item.title : titleCtl.text.trim(),
      tags: tagsCtl.text
          .split(RegExp('[,\u060C\n]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty && e.length <= 40)
          .take(12)
          .toList(),
    ));
    await _load();
  }

  Future<void> _delete(InboxItem item) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(l10n.inboxDeleteConfirm),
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
    final file = await ShareInboxIntake.imageFileFor(item);
    if (file != null) {
      try {
        await file.delete();
      } catch (_) {}
    }
    await ShareInboxStore.remove(item.id);
    await _load();
  }

  String _warningText(AppLocalizations l10n, String name) {
    return switch (name) {
      'insecureHttp' => l10n.qrReaderWarnInsecureHttp,
      'ipHost' => l10n.qrReaderWarnIpHost,
      'punycodeHost' => l10n.qrReaderWarnPunycode,
      'urlCredentials' => l10n.qrReaderWarnCredentials,
      'urlShortener' => l10n.qrReaderWarnShortener,
      'wifiOpen' => l10n.qrReaderWarnWifiOpen,
      'wifiWep' => l10n.qrReaderWarnWifiWep,
      'assumedHttps' => l10n.qrReaderWarnAssumedHttps,
      _ => name,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final visible = filterInboxItems(_items, query: _query, filter: _filter);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.inboxTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addManual,
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.inboxAddManual),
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
                        Expanded(child: Text(l10n.inboxHonestNote)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: l10n.inboxSearchHint,
                    prefixIcon: const Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (filter, label) in [
                      (InboxFilter.all, l10n.inboxFilterAll),
                      (InboxFilter.favorites, l10n.inboxFilterFavorites),
                      (InboxFilter.archived, l10n.inboxFilterArchived),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: _filter == filter,
                        onSelected: (_) => setState(() => _filter = filter),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (visible.isEmpty)
                  FoxEmptyState(
                    mood: FoxMood.idle,
                    title: l10n.inboxEmptyTitle,
                    subtitle: l10n.inboxEmptySubtitle,
                  )
                else
                  for (final item in visible) _itemCard(l10n, item),
              ],
            ),
    );
  }

  Widget _itemCard(AppLocalizations l10n, InboxItem item) {
    final kindLabel = switch (item.kind) {
      InboxKind.link => l10n.inboxKindLink,
      InboxKind.text => l10n.inboxKindText,
      InboxKind.image => l10n.inboxKindImage,
    };
    final kindIcon = switch (item.kind) {
      InboxKind.link => Icons.link_rounded,
      InboxKind.text => Icons.notes_rounded,
      InboxKind.image => Icons.image_rounded,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(kindIcon, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.title.isEmpty ? kindLabel : item.title,
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: item.favorite
                      ? l10n.scannerUnfavorite
                      : l10n.scannerFavorite,
                  icon: Icon(item.favorite
                      ? Icons.star_rounded
                      : Icons.star_border_rounded),
                  onPressed: () async {
                    await ShareInboxStore.upsert(
                        item.copyWith(favorite: !item.favorite));
                    await _load();
                  },
                ),
                PopupMenuButton<String>(
                  onSelected: (action) {
                    switch (action) {
                      case 'edit':
                        _editTitleTags(item);
                      case 'dua':
                        _saveDua(item);
                      case 'archive':
                        ShareInboxStore.upsert(
                                item.copyWith(archived: !item.archived))
                            .then((_) => _load());
                      case 'delete':
                        _delete(item);
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'edit',
                      child: ListTile(
                        leading: const Icon(Icons.edit_rounded),
                        title: Text(l10n.inboxEditTitleTags),
                      ),
                    ),
                    if (item.kind != InboxKind.image && item.body.isNotEmpty)
                      PopupMenuItem(
                        value: 'dua',
                        child: ListTile(
                          leading: const Icon(Icons.volunteer_activism_rounded),
                          title: Text(l10n.inboxSaveDua),
                        ),
                      ),
                    PopupMenuItem(
                      value: 'archive',
                      child: ListTile(
                        leading: const Icon(Icons.archive_rounded),
                        title: Text(item.archived
                            ? l10n.inboxUnarchive
                            : l10n.inboxArchive),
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
            if (item.kind == InboxKind.image)
              FutureBuilder<File?>(
                future: ShareInboxIntake.imageFileFor(item),
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const SizedBox(height: 8);
                  }
                  final file = snapshot.data;
                  if (file == null) return Text(l10n.inboxImageMissing);
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.file(
                      file,
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  );
                },
              ),
            if (item.body.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                item.body,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (item.tags.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final tag in item.tags) Chip(label: Text(tag)),
                ],
              ),
            ],
            for (final warning in item.warnings) ...[
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(width: 6),
                  Expanded(child: Text(_warningText(l10n, warning))),
                ],
              ),
            ],
            if (item.redacted) ...[
              const SizedBox(height: 6),
              Text(l10n.inboxRedactedNote),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (item.openUri != null)
                  FilledButton.tonalIcon(
                    onPressed: () => _open(item),
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: Text(l10n.inboxOpen),
                  ),
                if (item.body.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () => _copy(item),
                    icon: const Icon(Icons.copy_rounded),
                    label: Text(l10n.commonCopy),
                  ),
                OutlinedButton.icon(
                  onPressed: () => _share(item),
                  icon: const Icon(Icons.share_rounded),
                  label: Text(l10n.commonShare),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
