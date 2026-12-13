import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import 'locale_controller.dart';

/// نصوص الخزنة بلغة الواجهة الحالية (بلا BuildContext: تُستدعى من
/// طبقة البيانات ورسائل الأخطاء).
AppLocalizations vaultL10n() =>
    lookupAppLocalizations(LocaleController.instance.locale.value);

/// رموز وسوم الملاحظات الثابتة في التخزين؛ العرض يترجمها، والوسوم
/// العربية القديمة المخزّنة تُطبَّع إليها عند التحرير فقط.
const String vaultTagPersonalCode = 'personal';
const String vaultTagAccountsCode = 'accounts';
const String vaultTagStudyCode = 'study';

String vaultTagLabel(AppLocalizations l10n, String tag) =>
    switch (vaultTagCode(tag)) {
      vaultTagPersonalCode => l10n.hubTagPersonal,
      vaultTagAccountsCode => l10n.vaultTagAccounts,
      vaultTagStudyCode => l10n.vaultTagStudy,
      _ => tag,
    };

/// يحوّل وسمًا مخزّنًا (رمزًا أو تسمية عربية/إنجليزية قديمة) إلى رمزه
/// الثابت، ويترك أي وسم حر آخر كما هو.
String vaultTagCode(String raw) {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));
  return switch (raw.trim()) {
    vaultTagPersonalCode => vaultTagPersonalCode,
    vaultTagAccountsCode => vaultTagAccountsCode,
    vaultTagStudyCode => vaultTagStudyCode,
    _ when raw.trim() == ar.hubTagPersonal || raw.trim() == en.hubTagPersonal =>
      vaultTagPersonalCode,
    _ when raw.trim() == ar.vaultTagAccounts ||
          raw.trim() == en.vaultTagAccounts =>
      vaultTagAccountsCode,
    _ when raw.trim() == ar.vaultTagStudy || raw.trim() == en.vaultTagStudy =>
      vaultTagStudyCode,
    _ => raw,
  };
}

/// نوع عنصر داخل الخزنة الجديدة.
enum Vault2Kind { photo, file, note, capsule }

/// قواعد الرقم السري الجديد (6 أرقام).
class Vault2Pin {
  Vault2Pin._();

  static const int length = 6;

  /// 6 أرقام بالظبط، ولا حروف ولا مسافات.
  static bool isValid(String pin) => RegExp(r'^\d{6}$').hasMatch(pin);

  /// أرقام مكرّرة كلها (000000 / 111111) أسهل تخميناً من غيرها.
  static bool isWeak(String pin) =>
      RegExp(r'^(\d)\1{5}$').hasMatch(pin);

  /// وصف قصير يُعرض تحت حقل الرقم.
  static String ruleHint() => vaultL10n().vaultPinRuleHint;
}

/// مجلد لتنظيم عناصر الخزنة. المجلد الجذري معرّفه نص فارغ.
class Vault2Folder {
  final String id;
  final String name;
  final int createdAtMs;

  const Vault2Folder({
    required this.id,
    required this.name,
    required this.createdAtMs,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'createdAtMs': createdAtMs,
      };

  factory Vault2Folder.fromJson(Map<String, dynamic> j) => Vault2Folder(
        id: '${j['id'] ?? ''}',
        name: '${j['name'] ?? ''}',
        createdAtMs: (j['createdAtMs'] as num?)?.toInt() ?? 0,
      );

  Vault2Folder copyWith({String? name}) => Vault2Folder(
        id: id,
        name: name ?? this.name,
        createdAtMs: createdAtMs,
      );
}

/// عنصر واحد: صورة أو ملف أو ملاحظة.
///
/// الصور والملفات: البايتات المشفّرة في ملف منفصل على الجهاز، والعنصر هنا
/// بيانات وصفية فقط (الاسم، الحجم، المجلد).
/// الملاحظات: النص نفسه داخل الفهرس، والفهرس كله مشفّر بمفتاح الخزنة.
class Vault2Item {
  final String id;
  final Vault2Kind kind;
  final String name;
  final String folderId;
  final String mime;
  final int size;
  final int addedAtMs;
  final String text;
  final String tag;
  final bool pinned;

  /// موعد فتح الكبسولة بالمللي ثانية (0 = ليست كبسولة زمن).
  final int openAtMs;

  /// معرّف الملاحظة في الخزنة القديمة (للاستيراد بلا تكرار).
  final String legacyId;

  const Vault2Item({
    required this.id,
    required this.kind,
    required this.name,
    this.folderId = '',
    this.mime = '',
    this.size = 0,
    required this.addedAtMs,
    this.text = '',
    this.tag = '',
    this.pinned = false,
    this.openAtMs = 0,
    this.legacyId = '',
  });

  bool get isBinary => kind != Vault2Kind.note;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'kind': kind.name,
        'name': name,
        'folderId': folderId,
        'mime': mime,
        'size': size,
        'addedAtMs': addedAtMs,
        'text': text,
        'tag': tag,
        'pinned': pinned,
        'openAtMs': openAtMs,
        if (legacyId.isNotEmpty) 'legacyId': legacyId,
      };

  /// أي نوع غير معروف يُعامَل كملف حتى لا يضيع شيء.
  static Vault2Kind kindFrom(String? raw) {
    switch (raw) {
      case 'photo':
        return Vault2Kind.photo;
      case 'note':
        return Vault2Kind.note;
      case 'capsule':
        return Vault2Kind.capsule;
      default:
        return Vault2Kind.file;
    }
  }

  factory Vault2Item.fromJson(Map<String, dynamic> j) => Vault2Item(
        id: '${j['id'] ?? ''}',
        kind: kindFrom(j['kind'] as String?),
        name: '${j['name'] ?? ''}',
        folderId: '${j['folderId'] ?? ''}',
        mime: '${j['mime'] ?? ''}',
        size: (j['size'] as num?)?.toInt() ?? 0,
        addedAtMs: (j['addedAtMs'] as num?)?.toInt() ?? 0,
        text: '${j['text'] ?? ''}',
        tag: '${j['tag'] ?? ''}',
        pinned: j['pinned'] == true,
        openAtMs: (j['openAtMs'] as num?)?.toInt() ?? 0,
        legacyId: '${j['legacyId'] ?? ''}',
      );

  Vault2Item copyWith({
    String? name,
    String? folderId,
    String? text,
    String? tag,
    bool? pinned,
    int? openAtMs,
  }) =>
      Vault2Item(
        id: id,
        kind: kind,
        name: name ?? this.name,
        folderId: folderId ?? this.folderId,
        mime: mime,
        size: size,
        addedAtMs: addedAtMs,
        text: text ?? this.text,
        tag: tag ?? this.tag,
        pinned: pinned ?? this.pinned,
        openAtMs: openAtMs ?? this.openAtMs,
        legacyId: legacyId,
      );
}

/// الفهرس الكامل للخزنة: مجلدات + عناصر. يُشفَّر كوحدة واحدة.
class Vault2Index {
  final List<Vault2Folder> folders;
  final List<Vault2Item> items;

  const Vault2Index({this.folders = const [], this.items = const []});

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': 1,
        'folders': folders.map((f) => f.toJson()).toList(),
        'items': items.map((i) => i.toJson()).toList(),
      };

  factory Vault2Index.fromJson(Map<String, dynamic> j) {
    final folders = <Vault2Folder>[];
    final rawFolders = j['folders'];
    if (rawFolders is List) {
      for (final f in rawFolders) {
        if (f is Map) {
          final folder = Vault2Folder.fromJson(Map<String, dynamic>.from(f));
          if (folder.id.isNotEmpty) folders.add(folder);
        }
      }
    }
    final items = <Vault2Item>[];
    final rawItems = j['items'];
    if (rawItems is List) {
      for (final i in rawItems) {
        if (i is Map) {
          final item = Vault2Item.fromJson(Map<String, dynamic>.from(i));
          if (item.id.isNotEmpty) items.add(item);
        }
      }
    }
    return Vault2Index(folders: folders, items: items);
  }

  /// قراءة متسامحة: أي نص تالف يُرجع فهرساً فارغاً بدل أن يرمي استثناء.
  static Vault2Index parse(String? plain) {
    if (plain == null || plain.trim().isEmpty) return const Vault2Index();
    try {
      final decoded = jsonDecode(plain);
      if (decoded is Map) {
        return Vault2Index.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // نتجاهل ونرجع فهرساً فارغاً؛ لا حذف لأي ملف هنا.
    }
    return const Vault2Index();
  }

  Vault2Index copyWith({List<Vault2Folder>? folders, List<Vault2Item>? items}) =>
      Vault2Index(
        folders: folders ?? this.folders,
        items: items ?? this.items,
      );
}

/// يحوّل ملاحظة من الخزنة القديمة إلى عنصر في الخزنة الجديدة.
///
/// نسخة فقط: لا يُعدّل الأصل ولا يحذفه. يُرجع null لو الملاحظة بلا معرّف.
Vault2Item? itemFromLegacyNote(Map<String, dynamic> note, {int? fallbackMs}) {
  final legacyId = '${note['id'] ?? ''}'.trim();
  if (legacyId.isEmpty) return null;
  final title = '${note['title'] ?? ''}'.trim();
  final body = '${note['body'] ?? ''}';
  if (title.isEmpty && body.trim().isEmpty) return null;
  final tag = '${note['tag'] ?? ''}'.trim();
  return Vault2Item(
    id: 'legacy-$legacyId',
    kind: Vault2Kind.note,
    name: title.isEmpty ? vaultL10n().vaultMigratedNoteTitle : title,
    addedAtMs: fallbackMs ?? DateTime.now().millisecondsSinceEpoch,
    text: body,
    tag: tag,
    pinned: note['pinned'] == true,
    legacyId: legacyId,
  );
}

/// ملاحظات الخزنة القديمة التي لم تُنقل بعد إلى الخزنة الجديدة.
List<Vault2Item> pendingLegacyNotes(
  List<Map<String, dynamic>> legacyNotes,
  List<Vault2Item> current,
) {
  final seen = <String>{
    for (final i in current)
      if (i.legacyId.isNotEmpty) i.legacyId,
  };
  final out = <Vault2Item>[];
  final now = DateTime.now().millisecondsSinceEpoch;
  for (final n in legacyNotes) {
    final item = itemFromLegacyNote(n, fallbackMs: now);
    if (item == null) continue;
    if (seen.contains(item.legacyId)) continue;
    seen.add(item.legacyId);
    out.add(item);
  }
  return out;
}

/// يحوّل كبسولة زمن من الخزنة القديمة إلى عنصر في الخزنة الموحّدة.
///
/// نسخة فقط: لا يُعدّل الأصل ولا يحذفه.
Vault2Item? itemFromLegacyCapsule(Map<String, dynamic> capsule, {int? fallbackMs}) {
  final legacyId = '${capsule['id'] ?? ''}'.trim();
  final title = '${capsule['title'] ?? ''}'.trim();
  final message = '${capsule['message'] ?? ''}';
  if (legacyId.isEmpty) return null;
  if (title.isEmpty && message.trim().isEmpty) return null;
  return Vault2Item(
    id: 'legacy-cap-$legacyId',
    kind: Vault2Kind.capsule,
    name: title.isEmpty ? vaultL10n().hubFutureMessageTitle : title,
    addedAtMs: fallbackMs ?? DateTime.now().millisecondsSinceEpoch,
    text: message,
    openAtMs: (capsule['unlockAtMs'] as num?)?.toInt() ?? 0,
    legacyId: 'cap:$legacyId',
  );
}

/// كل عناصر الخزنة القديمة (ملاحظات + كبسولات) التي لم تُنقل بعد.
///
/// معرّف الملاحظة القديم يُحفظ كما هو (legacyId) حتى لا تتكرر الملاحظات
/// التي نُقلت في نسخة سابقة، والكبسولات تأخذ بادئة cap: لتفريقها عنها.
List<Vault2Item> pendingLegacyItems({
  required List<Map<String, dynamic>> notes,
  required List<Map<String, dynamic>> capsules,
  required List<Vault2Item> current,
}) {
  final seen = <String>{
    for (final i in current)
      if (i.legacyId.isNotEmpty) i.legacyId,
  };
  final now = DateTime.now().millisecondsSinceEpoch;
  final out = <Vault2Item>[];
  for (final n in notes) {
    final item = itemFromLegacyNote(n, fallbackMs: now);
    if (item == null) continue;
    if (seen.contains(item.legacyId)) continue;
    seen.add(item.legacyId);
    out.add(item);
  }
  for (final c in capsules) {
    final item = itemFromLegacyCapsule(c, fallbackMs: now);
    if (item == null) continue;
    if (seen.contains(item.legacyId)) continue;
    seen.add(item.legacyId);
    out.add(item);
  }
  return out;
}
