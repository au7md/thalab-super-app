import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'share_inbox.dart';

/// استقبال مشاركات «صندوق الوارد» من الطرف الأصلي
/// (ShareInboxChannel): بدء بارد عبر getInitialShare، والتطبيق
/// مفتوح عبر onShare. الحفظ هنا فورًا حتى لا تضيع مشاركة لو
/// أغلق المستخدم التطبيق قبل فتح شاشة الصندوق؛ الواجهة تُبلَّغ
/// عبر [onReceived] لعرض تنبيه بلا مقاطعة.
class ShareInboxIntake {
  ShareInboxIntake._();

  static const MethodChannel _channel =
      MethodChannel('com.au7md.thalab_app/share_inbox');

  static bool _started = false;

  /// يُستدعى بعد حفظ عناصر جديدة (عددها) لتنبيه الواجهة.
  static void Function(int savedCount)? onReceived;

  static Future<void> start() async {
    if (_started) return;
    _started = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onShare') {
        await _handle(call.arguments);
      }
      return null;
    });
    try {
      final initial = await _channel.invokeMethod<Object?>('getInitialShare');
      if (initial != null) await _handle(initial);
    } on MissingPluginException {
      // منصة بلا قناة مشاركة (اختبارات/سطح مكتب): الصندوق يعمل
      // بالإدخال اليدوي فقط، بلا ادعاء استقبال نظامي.
    } on PlatformException {
      // فشل استقبال أولي لا يكسر بدء التطبيق؛ onShare قد يصل بعده.
    }
  }

  static Future<void> _handle(Object? raw) async {
    if (raw is! Map) return;
    final text = raw['text'] is String ? raw['text'] as String : null;
    final subject = raw['subject'] is String ? raw['subject'] as String : null;
    final imagesRaw = raw['images'];
    final now = DateTime.now().millisecondsSinceEpoch;
    var saved = 0;

    final images = <Map<dynamic, dynamic>>[
      if (imagesRaw is List)
        for (final e in imagesRaw)
          if (e is Map) e,
    ];

    if (images.isEmpty) {
      if (text != null && text.trim().isNotEmpty) {
        final item = inboxItemFromText(
          text,
          subject: subject,
          id: 'inbox_${now}_t',
          createdAtMs: now,
        );
        if (item != null) {
          await ShareInboxStore.add(item);
          saved++;
        }
      }
    } else {
      // صورة/صور مع تعليق اختياري: عنصر لكل صورة، والتعليق
      // يرافق الأولى فقط حتى لا يتكرر النص بلا معنى.
      for (var i = 0; i < images.length; i++) {
        final path = '${images[i]['path'] ?? ''}';
        final name = '${images[i]['name'] ?? ''}';
        if (path.isEmpty || name.isEmpty) continue;
        final movedName = await _moveToInboxImages(path, name);
        if (movedName == null) continue;
        final item = inboxItemFromImage(
          id: 'inbox_${now}_$i',
          createdAtMs: now + i,
          imageFileName: movedName,
          caption: i == 0 ? (text ?? '') : '',
          subject: subject,
        );
        await ShareInboxStore.add(item);
        saved++;
      }
    }
    if (saved > 0) onReceived?.call(saved);
  }

  /// نقل الصورة الواردة لمجلد مستندات التطبيق حتى تعرف الشاشة
  /// مكانها بلا مسارات محفوظة في البيانات الوصفية.
  static Future<String?> _moveToInboxImages(String path, String name) async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/inbox_images');
      if (!await dir.exists()) await dir.create(recursive: true);
      final base = name.split(RegExp(r'[/\\]')).last;
      final dest = File('${dir.path}/$base');
      final src = File(path);
      if (!await src.exists()) return null;
      if (src.path != dest.path) {
        await src.copy(dest.path);
        try {
          await src.delete();
        } catch (_) {}
      }
      return base;
    } catch (_) {
      return null;
    }
  }

  /// ملف صورة عنصر على هذا الجهاز إن وُجد.
  static Future<File?> imageFileFor(InboxItem item) async {
    final name = item.imageFileName;
    if (name == null || name.isEmpty) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final file = File('${docs.path}/inbox_images/$name');
      return await file.exists() ? file : null;
    } catch (_) {
      return null;
    }
  }
}
