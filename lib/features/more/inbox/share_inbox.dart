import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/arabic_text.dart';
import '../utilities/qr_reader_payload.dart';

/// «صندوق الوارد» (Mo3): مشاركة نص/رابط/صورة من أي تطبيق إلى
/// الثعلب (نية SEND/SEND_MULTIPLE في أندرويد)، ثم تنظيمها هنا:
/// عنوان ووسوم ومفضلة وأرشفة، وتوجيه بضغطة (فتح آمن، نسخ،
/// مشاركة، حفظ كدعاء في دفتر دعائي). يجعل الثعلب وجهة يومية.
///
/// صدق وحدود: لا جلب محتوى روابط ولا معاينات شبكية أبدًا —
/// يُحفظ ما شاركه المستخدم حرفيًا فقط، والرابط لا يُفتح إلا
/// بضغطته وبعد تصنيف الأمان القائم في قارئ QR
/// ([classifyQrContent]): المخططات الخطرة (javascript:/data:/
/// file:/intent:/otpauth:…) تُحظر فتحًا كما هناك تمامًا،
/// وكلمة سر الواي فاي لا تُخزَّن أصلًا (تُحجب عند الالتقاط،
/// فلا تدخل مشاركة ولا نسخة احتياطية) — نفس قاعدة سجل QR.
///
/// قرار النسخة الاحتياطية: عناصر «لاحقًا» النصية/الرابطية
/// ([ShareInboxStore.prefsKey] بعناوينها ووسومها ومفضلتها
/// وأرشفتها) تدخل النسخة عمدًا — محتوى اختار المستخدم حفظه
/// صراحة كملاحظاته. الصور الواردة ملفات لا تدخل: يُحفظ اسم
/// الملف الأساسي فقط بلا مسار، فعلى جهاز جديد يظهر العنصر
/// بعنوانه مع إعلان أن صورته غير موجودة على هذا الجهاز.
enum InboxKind { text, link, image }

/// فلتر عرض الصندوق.
enum InboxFilter { all, favorites, archived }

class InboxItem {
  final String id;
  final InboxKind kind;

  /// عنوان يضعه المستخدم أو يُشتق من المحتوى الآمن.
  final String title;

  /// النص كما شاركه المستخدم (بعد حجب الأسرار — انظر أعلى).
  final String body;

  /// رابط/عنوان آمن للفتح بعد تأكيد المستخدم، مبني من التصنيف
  /// المتحقق منه؛ null = لا إجراء فتح آمن لهذا العنصر.
  final String? openUri;

  final List<String> tags;
  final bool favorite;
  final bool archived;
  final int createdAtMs;

  /// اسم ملف الصورة الواردة الأساسي فقط (بلا مسار)، للصور.
  final String? imageFileName;

  /// تنبيهات تصنيف الأمان (أسماء QrReadWarning) للعرض المترجم.
  final List<String> warnings;

  /// حُجب سرّ من المحتوى عند الالتقاط (كلمة سر واي فاي أو
  /// مخطط محظور) — الشاشة تقول ذلك صراحة.
  final bool redacted;

  const InboxItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    this.openUri,
    this.tags = const [],
    this.favorite = false,
    this.archived = false,
    required this.createdAtMs,
    this.imageFileName,
    this.warnings = const [],
    this.redacted = false,
  });

  InboxItem copyWith({
    String? title,
    List<String>? tags,
    bool? favorite,
    bool? archived,
  }) =>
      InboxItem(
        id: id,
        kind: kind,
        title: title ?? this.title,
        body: body,
        openUri: openUri,
        tags: tags ?? this.tags,
        favorite: favorite ?? this.favorite,
        archived: archived ?? this.archived,
        createdAtMs: createdAtMs,
        imageFileName: imageFileName,
        warnings: warnings,
        redacted: redacted,
      );

  /// مفتاح منع التكرار: نفس الرابط الآمن أو نفس النص المطبّع
  /// لا يُحفظ مرتين — المشاركة الثانية تُعيد العنصر القائم.
  String get dedupeKey {
    final uri = openUri;
    if (kind == InboxKind.link && uri != null && uri.isNotEmpty) {
      return 'link:${uri.toLowerCase()}';
    }
    if (kind == InboxKind.image) {
      return 'image:${imageFileName ?? ''}:${normalizeArabic(body)}';
    }
    return 'text:${normalizeArabic(body)}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'k': kind.name,
        't': title,
        'b': body,
        if (openUri != null) 'uri': openUri,
        'tags': tags,
        'fav': favorite,
        'arch': archived,
        'at': createdAtMs,
        if (imageFileName != null) 'img': imageFileName,
        if (warnings.isNotEmpty) 'warn': warnings,
        if (redacted) 'redacted': true,
      };

  /// سجل مشوّه يُرفض وحده. اسم صورة بمسار يُجرَّد لأساسيه،
  /// وopenUri بمخطط غير مسموح يُسقَط (نسخة معدّلة يدويًا لا
  /// تزرع رابط فتح خطرًا) — إعادة تصنيف عند القراءة.
  static InboxItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final body = raw['b'];
    if (id is! String || id.isEmpty) return null;
    if (body is! String) return null;
    final kind = switch (raw['k']) {
      'link' => InboxKind.link,
      'image' => InboxKind.image,
      _ => InboxKind.text,
    };
    String? openUri;
    final uriRaw = raw['uri'];
    if (uriRaw is String && uriRaw.isNotEmpty) {
      final classified = classifyQrContent(uriRaw);
      if (classified != null &&
          classified.kind != QrReadKind.blocked &&
          classified.openUri == uriRaw) {
        openUri = uriRaw;
      }
    }
    String? imageFileName;
    final imgRaw = raw['img'];
    if (imgRaw is String && imgRaw.isNotEmpty) {
      final base = imgRaw.split(RegExp(r'[/\\]')).last.trim();
      if (base.isNotEmpty && base != '.' && base != '..') {
        imageFileName = base;
      }
    }
    final tagsRaw = raw['tags'];
    final warnRaw = raw['warn'];
    return InboxItem(
      id: id,
      kind: kind,
      title: raw['t'] is String ? raw['t'] as String : '',
      body: body,
      openUri: openUri,
      tags: tagsRaw is List
          ? tagsRaw.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList()
          : const [],
      favorite: raw['fav'] == true,
      archived: raw['arch'] == true,
      createdAtMs: raw['at'] is num ? (raw['at'] as num).toInt() : 0,
      imageFileName: imageFileName,
      warnings: warnRaw is List ? warnRaw.map((e) => '$e').toList() : const [],
      redacted: raw['redacted'] == true,
    );
  }
}

/// أقصى طول نص وارد نحفظه؛ أطول من ذلك يُقصّ ويُعلن في العنوان
/// ضمنيًا بطول المحتوى — لا ابتلاع صامت لملف نصي ضخم في prefs.
const int inboxMaxBodyChars = 20000;

/// بناء عنصر من نص مشارك (أو ملصوق يدويًا) مع تصنيف الأمان
/// وحجب الأسرار. [subject] عنوان المشاركة إن أرسله التطبيق
/// الآخر. يُرجع null لنص فارغ.
InboxItem? inboxItemFromText(
  String text, {
  String? subject,
  required String id,
  required int createdAtMs,
}) {
  final raw = text.trim();
  if (raw.isEmpty) return null;
  final classified = classifyQrContent(raw);
  final subjectTitle = subject?.trim() ?? '';

  String cap(String s) =>
      s.length <= inboxMaxBodyChars ? s : s.substring(0, inboxMaxBodyChars);

  if (classified == null) {
    return InboxItem(
      id: id,
      kind: InboxKind.text,
      title: subjectTitle.isNotEmpty
          ? subjectTitle
          : raw.split(RegExp(r'\r?\n')).first.trim(),
      body: cap(raw),
      createdAtMs: createdAtMs,
    );
  }

  switch (classified.kind) {
    case QrReadKind.wifi:
      // كلمة السر لا تُخزَّن أبدًا: اسم الشبكة فقط + إعلان الحجب.
      final ssid = classified.ssid ?? '';
      return InboxItem(
        id: id,
        kind: InboxKind.text,
        title: subjectTitle.isNotEmpty ? subjectTitle : ssid,
        body: ssid,
        createdAtMs: createdAtMs,
        warnings: classified.warnings.map((w) => w.name).toList(),
        redacted: (classified.wifiPassword ?? '').isNotEmpty,
      );
    case QrReadKind.blocked:
      // مخطط خطر: لا فتح ولا تخزين للمحتوى الخام (قد يكون سر
      // TOTP) — اسم المخطط فقط، كعنوان آمن في قارئ QR.
      return InboxItem(
        id: id,
        kind: InboxKind.text,
        title: subjectTitle.isNotEmpty ? subjectTitle : classified.safeTitle,
        body: classified.safeTitle,
        createdAtMs: createdAtMs,
        redacted: true,
      );
    case QrReadKind.url:
      return InboxItem(
        id: id,
        kind: InboxKind.link,
        title: subjectTitle.isNotEmpty
            ? subjectTitle
            : (classified.host ?? classified.safeTitle),
        body: cap(raw),
        openUri: classified.openUri,
        createdAtMs: createdAtMs,
        warnings: classified.warnings.map((w) => w.name).toList(),
      );
    case QrReadKind.email:
    case QrReadKind.phone:
    case QrReadKind.sms:
    case QrReadKind.geo:
    case QrReadKind.contact:
    case QrReadKind.text:
      return InboxItem(
        id: id,
        kind: InboxKind.text,
        title: subjectTitle.isNotEmpty ? subjectTitle : classified.safeTitle,
        body: cap(raw),
        openUri: classified.openUri,
        createdAtMs: createdAtMs,
        warnings: classified.warnings.map((w) => w.name).toList(),
      );
  }
}

/// بناء عنصر صورة واردة: الملف نُسخ لمجلد التطبيق من الطرف
/// الأصلي، وهنا الاسم الأساسي والتعليق فقط.
InboxItem inboxItemFromImage({
  required String id,
  required int createdAtMs,
  required String imageFileName,
  String caption = '',
  String? subject,
}) {
  final base = imageFileName.split(RegExp(r'[/\\]')).last.trim();
  final subjectTitle = subject?.trim() ?? '';
  return InboxItem(
    id: id,
    kind: InboxKind.image,
    title: subjectTitle.isNotEmpty ? subjectTitle : base,
    body: caption.trim(),
    createdAtMs: createdAtMs,
    imageFileName: base.isEmpty ? null : base,
  );
}

/// بحث/فلترة الصندوق: عنوان ونص ووسوم بتطبيع عربي؛ غير
/// المؤرشف أولًا، فالمفضلة، فالأحدث — ترتيب ثابت.
List<InboxItem> filterInboxItems(
  List<InboxItem> items, {
  String query = '',
  InboxFilter filter = InboxFilter.all,
}) {
  final out = items.where((item) {
    switch (filter) {
      case InboxFilter.all:
        if (item.archived) return false;
      case InboxFilter.favorites:
        if (!item.favorite || item.archived) return false;
      case InboxFilter.archived:
        if (!item.archived) return false;
    }
    if (query.trim().isEmpty) return true;
    return arabicContains(item.title, query) ||
        arabicContains(item.body, query) ||
        item.tags.any((t) => arabicContains(t, query));
  }).toList();
  out.sort((a, b) {
    if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
    return b.createdAtMs.compareTo(a.createdAtMs);
  });
  return out;
}

class ShareInboxStore {
  ShareInboxStore._();

  /// تدخل النسخة الاحتياطية عمدًا (عناصر نصية/رابطية بلا ملفات
  /// وبلا أسرار محجوبة أصلًا — انظر أعلى الملف)، ومختبَر في
  /// backup_prefs_test.
  static const String prefsKey = 'share_inbox_v1';

  static List<InboxItem> decode(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return [];
    }
    if (decoded is! List) return [];
    return decoded.map(InboxItem.fromJson).whereType<InboxItem>().toList();
  }

  static String encode(List<InboxItem> items) =>
      jsonEncode(items.map((i) => i.toJson()).toList());

  static Future<List<InboxItem>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(prefsKey));
  }

  static Future<void> save(List<InboxItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    if (items.isEmpty) {
      await prefs.remove(prefsKey);
    } else {
      await prefs.setString(prefsKey, encode(items));
    }
  }

  /// إضافة مع منع تكرار: يُرجع (العنصر المحفوظ، هل كان موجودًا).
  static Future<(InboxItem, bool)> add(InboxItem item) async {
    final items = await load();
    for (final existing in items) {
      if (existing.dedupeKey == item.dedupeKey) {
        // إعادة مشاركة مؤرشف تُخرجه من الأرشيف: المستخدم عاد
        // إليه قصدًا، فلا يبقى مدفونًا بصمت.
        if (existing.archived) {
          final revived = existing.copyWith(archived: false);
          await upsert(revived);
          return (revived, true);
        }
        return (existing, true);
      }
    }
    items.insert(0, item);
    await save(items);
    return (item, false);
  }

  static Future<List<InboxItem>> upsert(InboxItem item) async {
    final items = await load();
    final index = items.indexWhere((i) => i.id == item.id);
    if (index >= 0) {
      items[index] = item;
    } else {
      items.insert(0, item);
    }
    await save(items);
    return items;
  }

  static Future<List<InboxItem>> remove(String id) async {
    final items = await load()
      ..removeWhere((i) => i.id == id);
    await save(items);
    return items;
  }
}
