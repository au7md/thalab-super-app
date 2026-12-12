// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/error_log.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';

/// شاشة سجل الأخطاء: آخر 50 خطأ حصلوا على الجهاز، مع تصديرهم أو مسحهم.
/// كل حاجة محلية — مفيش أي إرسال تلقائي لأي مكان.
class ErrorLogScreen extends StatefulWidget {
  const ErrorLogScreen({super.key});

  @override
  State<ErrorLogScreen> createState() => _ErrorLogScreenState();
}

class _ErrorLogScreenState extends State<ErrorLogScreen> {
  List<Map<String, String>> _items = const [];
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
      _loading = false;
    });
  }

  Future<void> _share() async {
    final text = await ErrorLog.instance.exportText();
    await Share.share(text, subject: 'سجل أخطاء الثعلب');
  }

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مسح السجل؟'),
        content: const Text('هيتشال كل الأخطاء المسجلة على الجهاز. مفيش رجوع.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('امسح')),
        ],
      ),
    );
    if (ok != true) return;
    await ErrorLog.instance.clear();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final muted = thalabMuted(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('سجل الأخطاء'),
        actions: [
          IconButton(
            tooltip: 'مشاركة السجل',
            onPressed: _items.isEmpty ? null : _share,
            icon: const Icon(Icons.ios_share_rounded),
          ),
          IconButton(
            tooltip: 'مسح السجل',
            onPressed: _items.isEmpty ? null : _clear,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified_rounded,
                            size: 56, color: ThalabTheme.foxOrange),
                        const SizedBox(height: 14),
                        Text(
                          'مفيش أخطاء مسجلة',
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: muted),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'لو حصل خطأ في التطبيق هيظهر هنا تلقائيًا.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final e = _items[i];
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
                          e['m'] ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${e['t'] ?? ''} · ${e['k'] ?? ''}',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                        childrenPadding:
                            const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SelectableText(
                            e['s'] ?? '',
                            style: const TextStyle(
                                fontSize: 11,
                                height: 1.4,
                                fontFamily: 'monospace'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
