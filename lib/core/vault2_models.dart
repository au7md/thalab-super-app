import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import 'locale_controller.dart';
import './error_log.dart';

/// «خزنة الثعلب السرية» — إعادة بناء من الصفر بأمر أحمد (2026-12-17):
/// الخزنة القديمة حُذفت نهائيًا (شاشتها وتشفيرها وجزء hub_service_vault)
/// و**بلا أي ترحيل** منها، فلا كود ترحيل ولا legacy هنا ولا في المخزن.
/// البنية مبنية على vault2 السابق بعد تجريده من القديمة: أربعة أدراج
/// فقط — حسابات وملاحظات وملفات (صور وملفات معًا) وكبسولات زمنية.
///
/// نصوص الجيب بلغة الواجهة الحالية (بلا BuildContext: تُستدعى من
/// طبقة البيانات ورسائل الأخطاء).
AppLocalizations vaultL10n() =>
    lookupAppLocalizations(LocaleController.instance.locale.value);

/// رموز وسوم الملاحظات الثابتة في التخزين؛ العرض يترجمها.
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

/// يحوّل وسمًا مخزّنًا (رمزًا أو تسمية عربية/إنجليزية) إلى رمزه الثابت،
/// ويترك أي وسم حر آخر كما هو.
String vaultTagCode(String raw) {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));
  return switch (raw.trim()) {
    vaultTagPersonalCode => vaultTagPersonalCode,
    vaultTagAccountsCode => vaultTagAccountsCode,
    vaultTagStudyCode => vaultTagStudyCode,
    _ when raw.trim() == ar.hubTagPersonal || raw.trim() == en.hubTagPersonal =>
      vaultTagPersonalCode,
    _
        when raw.trim() == ar.vaultTagAccounts ||
            raw.trim() == en.vaultTagAccounts =>
      vaultTagAccountsCode,
    _ when raw.trim() == ar.vaultTagStudy || raw.trim() == en.vaultTagStudy =>
      vaultTagStudyCode,
    _ => raw,
  };
}

/// درج العنصر داخل الجيب. الصور والملفات درج واحد «ملفات» في الواجهة،
/// والنوعان منفصلان هنا لأن الصورة لها مصغّرة وعارض.
enum Vault2Kind { account, note, photo, file, capsule }

/// قواعد الرقم السري (6 أرقام).
class Vault2Pin {
  Vault2Pin._();

  static const int length = 6;

  /// 6 أرقام بالظبط، ولا حروف ولا مسافات.
  static bool isValid(String pin) => RegExp(r'^\d{6}$').hasMatch(pin);

  /// أرقام مكرّرة كلها (000000 / 111111) أسهل تخميناً من غيرها.
  static bool isWeak(String pin) => RegExp(r'^(\d)\1{5}$').hasMatch(pin);

  /// وصف قصير يُعرض تحت حقل الرقم.
  static String ruleHint() => vaultL10n().vaultPinRuleHint;
}

/// عنصر واحد في الجيب.
///
/// الصور والملفات: البايتات المشفّرة في ملف منفصل على الجهاز، والعنصر
/// هنا بيانات وصفية فقط (الاسم، الحجم).
/// الحسابات والملاحظات والكبسولات: المحتوى داخل الفهرس، والفهرس كله
/// مشفّر بمفتاح الجيب — فاسم المستخدم وكلمة السر لا يوجدان نصًا صريحًا
/// في أي مكان على الجهاز.
class Vault2Item {
  final String id;
  final Vault2Kind kind;
  final String name;
  final String mime;
  final int size;
  final int addedAtMs;

  /// نص الملاحظة/الكبسولة، أو ملاحظة اختيارية بجوار الحساب.
  final String text;
  final String tag;
  final bool pinned;

  /// موعد فتح الكبسولة بالمللي ثانية (0 = ليست كبسولة زمن).
  final int openAtMs;

  /// حساب سري: اسم المستخدم وكلمة السر (داخل الفهرس المشفّر فقط).
  final String secretUser;
  final String secretPass;

  /// انتهاء ذاتي اختياري (حساب/ملاحظة): بعد هذا الموعد يُحذف العنصر
  /// عند أول فتح للجيب. 0 = بلا انتهاء.
  final int expiresAtMs;

  const Vault2Item({
    required this.id,
    required this.kind,
    required this.name,
    this.mime = '',
    this.size = 0,
    required this.addedAtMs,
    this.text = '',
    this.tag = '',
    this.pinned = false,
    this.openAtMs = 0,
    this.secretUser = '',
    this.secretPass = '',
    this.expiresAtMs = 0,
  });

  bool get isBinary => kind == Vault2Kind.photo || kind == Vault2Kind.file;

  bool isExpiredAt(int nowMs) => expiresAtMs > 0 && nowMs >= expiresAtMs;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'kind': kind.name,
    'name': name,
    'mime': mime,
    'size': size,
    'addedAtMs': addedAtMs,
    'text': text,
    'tag': tag,
    'pinned': pinned,
    'openAtMs': openAtMs,
    if (secretUser.isNotEmpty) 'secretUser': secretUser,
    if (secretPass.isNotEmpty) 'secretPass': secretPass,
    if (expiresAtMs > 0) 'expiresAtMs': expiresAtMs,
  };

  /// أي نوع غير معروف يُعامَل كملف حتى لا يضيع شيء.
  static Vault2Kind kindFrom(String? raw) {
    switch (raw) {
      case 'account':
        return Vault2Kind.account;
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
    mime: '${j['mime'] ?? ''}',
    size: (j['size'] as num?)?.toInt() ?? 0,
    addedAtMs: (j['addedAtMs'] as num?)?.toInt() ?? 0,
    text: '${j['text'] ?? ''}',
    tag: '${j['tag'] ?? ''}',
    pinned: j['pinned'] == true,
    openAtMs: (j['openAtMs'] as num?)?.toInt() ?? 0,
    secretUser: '${j['secretUser'] ?? ''}',
    secretPass: '${j['secretPass'] ?? ''}',
    expiresAtMs: (j['expiresAtMs'] as num?)?.toInt() ?? 0,
  );

  Vault2Item copyWith({
    String? id,
    String? name,
    String? text,
    String? tag,
    bool? pinned,
    int? openAtMs,
    String? secretUser,
    String? secretPass,
    int? expiresAtMs,
  }) => Vault2Item(
    id: id ?? this.id,
    kind: kind,
    name: name ?? this.name,
    mime: mime,
    size: size,
    addedAtMs: addedAtMs,
    text: text ?? this.text,
    tag: tag ?? this.tag,
    pinned: pinned ?? this.pinned,
    openAtMs: openAtMs ?? this.openAtMs,
    secretUser: secretUser ?? this.secretUser,
    secretPass: secretPass ?? this.secretPass,
    expiresAtMs: expiresAtMs ?? this.expiresAtMs,
  );
}

/// الفهرس الكامل للجيب: عناصره الأربعة الأدراج. يُشفَّر كوحدة واحدة.
/// (مجلدات vault2 السابقة أُلغيت مع الأدراج الأربعة؛ فهرس قديم يحملها
/// تُقرأ عناصره وتُتجاهل مجلداته، فلا يضيع محتوى.)
class Vault2Index {
  final List<Vault2Item> items;

  const Vault2Index({this.items = const []});

  Map<String, dynamic> toJson() => <String, dynamic>{
    'version': 2,
    'items': items.map((i) => i.toJson()).toList(),
  };

  factory Vault2Index.fromJson(Map<String, dynamic> j) {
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
    return Vault2Index(items: items);
  }

  /// قراءة متسامحة: أي نص تالف يُرجع فهرساً فارغاً بدل أن يرمي استثناء.
  static Vault2Index parse(String? plain) {
    if (plain == null || plain.trim().isEmpty) return const Vault2Index();
    try {
      final decoded = jsonDecode(plain);
      if (decoded is Map) {
        return Vault2Index.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (e) {
      ErrorLog.instance.record(
        'vault: index JSON unreadable',
        StackTrace.current,
        kind: 'vault',
        where: 'vault:index-decode',
        errorType: '${e.runtimeType}',
      );
      // نتجاهل ونرجع فهرساً فارغاً؛ لا حذف لأي ملف هنا.
    }
    return const Vault2Index();
  }
}
