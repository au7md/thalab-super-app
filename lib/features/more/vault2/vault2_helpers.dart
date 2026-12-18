import 'dart:typed_data';

// material_ui migration is blocked: google_fonts and flutter_localizations still
// return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/vault2_models.dart';
import '../../../l10n/app_localizations.dart';

/// دوال وعناصر مساعدة لشاشة الخزنة 2 (البند 7: تقسيم الملفات الكبيرة).

String vault2DayLabel(int ms) {
  if (ms <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${d.year}/${d.month.toString().padLeft(2, '0')}/'
      '${d.day.toString().padLeft(2, '0')}';
}

String vault2SizeLabel(int bytes) {
  final l10n = vaultL10n();
  if (bytes < 1024) return l10n.vaultSizeBytes('$bytes');
  if (bytes < 1024 * 1024) {
    return l10n.vaultSizeKb((bytes / 1024).toStringAsFixed(1));
  }
  return l10n.vaultSizeMb((bytes / (1024 * 1024)).toStringAsFixed(1));
}

String vault2DateLabel(int ms) {
  if (ms <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${d.year}/${d.month}/${d.day}';
}

class Vault2PhotoViewer extends StatelessWidget {
  final Vault2Item item;
  final Uint8List bytes;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  const Vault2PhotoViewer({
    super.key,
    required this.item,
    required this.bytes,
    required this.onShare,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          item.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          IconButton(
            tooltip: l10n.vaultShareCopy,
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: onShare,
          ),
          IconButton(
            tooltip: l10n.commonDelete,
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () {
              Navigator.of(context).pop();
              onDelete();
            },
          ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 5,
          child: Image.memory(bytes),
        ),
      ),
    );
  }
}

/// جسم ورقة جيب قابلة للتمرير حتى آخر عنصر: ارتفاع أقصى ٩٢٪ من
/// الشاشة، وحشوة لوحة المفاتيح داخل منطقة التمرير نفسها لا
/// خارجها — فلا يظهر نصف الكلام ولا يقف التمرير قبل زر الحفظ.
/// كل نماذج الإضافة والعرض في الجيب تمر من هنا.
class Vault2SheetBody extends StatelessWidget {
  const Vault2SheetBody({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: media.size.height * 0.92),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          media.viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    );
  }
}
