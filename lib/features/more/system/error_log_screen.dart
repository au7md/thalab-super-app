// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/error_log.dart';
import '../../../core/fox_mascot.dart';
import '../../../core/motion.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';

/// شاشة سجل الأخطاء: آخر 50 خطأ على الجهاز، مجمّعة المتكرر منها، مع
/// نسخ/مشاركة/مسح. كل حاجة محلية ومنقّحة — مفيش أي إرسال تلقائي،
/// والمشاركة بتحصل بس بضغطة صريحة من المستخدم.
class ErrorLogScreen extends StatefulWidget {
  const ErrorLogScreen({super.key});

  @override
  State<ErrorLogScreen> createState() => _ErrorLogScreenState();
}

class _ErrorLogScreenState extends State<ErrorLogScreen> {
  List<Map<String, String>> _items = const [];
  List<ErrorLogGroup> _groups = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await ErrorLog.instance.entries();
    if (!mounted) return;
    setState(() {
      _items = items;
      _groups = groupErrorEntries(items);
      _loading = false;
    });
  }

  Future<String> _export(AppLocalizations l10n) => ErrorLog.instance.exportText(
    title: l10n.errorLogExportTitle,
    emptyText: l10n.errorLogExportEmpty,
  );

  Future<void> _share(AppLocalizations l10n) async {
    final text = await _export(l10n);
    await Share.share(text, subject: l10n.errorLogExportTitle);
  }

  Future<void> _copyAll(AppLocalizations l10n) async {
    final text = await _export(l10n);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    thalabToast(context, l10n.errorLogCopied);
  }

  Future<void> _copyEntry(AppLocalizations l10n, ErrorLogGroup group) async {
    final text = StringBuffer()
      ..writeln('[${group.latestTime}] (${group.kind})')
      ..writeln(group.message);
    if (group.stack.isNotEmpty) text.writeln(group.stack);
    await Clipboard.setData(ClipboardData(text: text.toString()));
    if (!mounted) return;
    thalabToast(context, l10n.errorLogCopied);
  }

  Future<void> _clear(AppLocalizations l10n) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.errorLogClearTitle),
        content: Text(l10n.errorLogClearBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.errorLogClearConfirm),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ErrorLog.instance.clear();
    await _load();
    if (!mounted) return;
    thalabToast(context, l10n.errorLogCleared);
  }

  String _kindLabel(AppLocalizations l10n, String kind) => switch (kind) {
    'flutter' => l10n.errorLogKindUi,
    'async' => l10n.errorLogKindAsync,
    _ => l10n.errorLogKindOther,
  };

  String _formatTime(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    final locale = Localizations.localeOf(context).toString();
    return DateFormat.yMMMd(locale).add_Hm().format(parsed.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final muted = thalabMuted(context);
    final hasItems = _items.isNotEmpty;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(l10n.errorLogTitle),
        actions: [
          IconButton(
            tooltip: l10n.errorLogCopyAll,
            onPressed: hasItems ? () => _copyAll(l10n) : null,
            icon: const Icon(Icons.content_copy_rounded),
          ),
          IconButton(
            tooltip: l10n.errorLogShare,
            onPressed: hasItems ? () => _share(l10n) : null,
            icon: const Icon(Icons.ios_share_rounded),
          ),
          IconButton(
            tooltip: l10n.errorLogClear,
            onPressed: hasItems ? () => _clear(l10n) : null,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: _loading
          ? ThalabLoading(label: l10n.errorLogLoading)
          : !hasItems
          ? ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                FoxEmptyState(
                  mood: FoxMood.happy,
                  title: l10n.errorLogEmptyTitle,
                  subtitle: l10n.errorLogEmptyBody,
                ),
                const SizedBox(height: 10),
                _privacyCard(l10n, muted),
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                FadeSlideIn(child: _summaryCard(l10n, muted)),
                const SizedBox(height: 10),
                FadeSlideIn(child: _privacyCard(l10n, muted)),
                const SizedBox(height: 10),
                FadeSlideIn(child: _actionsCard(l10n)),
                const SizedBox(height: 10),
                for (var i = 0; i < _groups.length; i++) ...[
                  FadeSlideIn(
                    delay: ThalabMotion.stagger * (i.clamp(0, 4) + 1),
                    child: _groupCard(l10n, muted, _groups[i]),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
    );
  }

  Widget _privacyCard(AppLocalizations l10n, Color muted) {
    return Card(
      elevation: 0,
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_outline_rounded, size: 20, color: muted),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.errorLogPrivacyNote,
                style: TextStyle(fontSize: 12.5, height: 1.6, color: muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionsCard(AppLocalizations l10n) {
    Widget row(IconData icon, String label, VoidCallback onTap) {
      return Semantics(
        button: true,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Row(
                children: [
                  Icon(icon, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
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

    return Card(
      elevation: 0,
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          children: [
            row(
              Icons.ios_share_rounded,
              l10n.errorLogShare,
              () => _share(l10n),
            ),
            Divider(height: 1, color: Theme.of(context).dividerColor),
            row(
              Icons.content_copy_rounded,
              l10n.errorLogCopyAll,
              () => _copyAll(l10n),
            ),
            Divider(height: 1, color: Theme.of(context).dividerColor),
            row(
              Icons.delete_outline_rounded,
              l10n.errorLogClear,
              () => _clear(l10n),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard(AppLocalizations l10n, Color muted) {
    return Card(
      elevation: 0,
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _chip(
                  Icons.bug_report_rounded,
                  l10n.errorLogTotalCount(_items.length),
                ),
                _chip(
                  Icons.category_rounded,
                  l10n.errorLogDistinctCount(_groups.length),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              l10n.errorLogLatest(_formatTime(_items.first['t'] ?? '')),
              style: TextStyle(fontSize: 12.5, color: muted),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lock_outline_rounded, size: 16, color: muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.errorLogPrivacyNote,
                    style: TextStyle(fontSize: 12, height: 1.5, color: muted),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String label) {
    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: ThalabTheme.foxOrange.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: ThalabTheme.foxOrange),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _groupCard(AppLocalizations l10n, Color muted, ErrorLogGroup group) {
    final subtitle = StringBuffer()
      ..write(_formatTime(group.latestTime))
      ..write(' · ')
      ..write(_kindLabel(l10n, group.kind));
    if (group.count > 1) {
      subtitle
        ..write(' · ')
        ..write(l10n.errorLogRepeatCount(group.count));
    }
    return Card(
      elevation: 0,
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(
          group.message.split('\n').first,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          subtitle.toString(),
          style: TextStyle(fontSize: 11, color: muted),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            group.message,
            style: const TextStyle(fontSize: 12, height: 1.5),
          ),
          if (group.count > 1) ...[
            const SizedBox(height: 8),
            Text(
              l10n.errorLogFirstSeen(_formatTime(group.firstTime)),
              style: TextStyle(fontSize: 11, color: muted),
            ),
          ],
          if (group.stack.isNotEmpty) ...[
            const SizedBox(height: 8),
            SelectableText(
              group.stack,
              style: const TextStyle(
                fontSize: 11,
                height: 1.4,
                fontFamily: 'monospace',
              ),
            ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: () => _copyEntry(l10n, group),
              icon: const Icon(Icons.content_copy_rounded, size: 16),
              label: Text(l10n.errorLogCopyEntry),
            ),
          ),
        ],
      ),
    );
  }
}
