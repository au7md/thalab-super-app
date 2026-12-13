import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import 'arabic_text.dart';
import 'vault2_models.dart';

/// بحث داخل الخزنة المفتوحة فقط.
///
/// قواعد الأمان:
/// - لا يُستدعى إلا والخزنة مفتوحة (الفهرس مفكوك في الذاكرة أصلاً)،
///   ولا يكتب ولا يسجّل أي شيء: مطابقة في الذاكرة فقط.
/// - الكبسولة التي لم يحن موعد فتحها تُبحث بعنوانها فقط، أبداً
///   بمحتواها؛ وإلا صار البحث نفسه وسيلة لقراءة الرسالة قبل ميعادها
///   (مطابقة/لا مطابقة) أو لتسريب مقتطف منها.
/// - الكبسولة المفتوحة والملاحظة تُبحثان بالعنوان والمحتوى والوسم،
///   والصور والملفات بالاسم، واسم المجلد يُبحث لأي عنصر داخله.

/// هل الكبسولة جاهزة للقراءة الآن؟ (موعد صفر = بلا قفل زمني)
bool vaultCapsuleIsOpen(Vault2Item item, int nowMs) =>
    item.openAtMs <= 0 || nowMs >= item.openAtMs;

/// النصوص المسموح البحث فيها لعنصر واحد.
List<String> vaultSearchFields(
  Vault2Item item, {
  required int nowMs,
  String folderName = '',
}) {
  final fields = <String>[item.name, folderName];
  switch (item.kind) {
    case Vault2Kind.note:
      // الوسم يُبحث برمزه وبتسميتيه العربية والإنجليزية معًا، فالبحث
      // يعمل باللغتين مهما كانت لغة الواجهة أو صيغة الوسم المخزّنة.
      fields.addAll([
        item.text,
        item.tag,
        vaultTagLabel(lookupAppLocalizations(const Locale('ar')), item.tag),
        vaultTagLabel(lookupAppLocalizations(const Locale('en')), item.tag),
      ]);
    case Vault2Kind.capsule:
      if (vaultCapsuleIsOpen(item, nowMs)) fields.add(item.text);
    case Vault2Kind.photo:
    case Vault2Kind.file:
      break;
  }
  return fields;
}

/// مطابقة متعددة الكلمات: كل كلمة في الاستعلام لازم توجد في أي حقل،
/// بالتطبيع العربي الموحّد (بلا تشكيل/همزات).
bool vaultItemMatches(
  Vault2Item item,
  String query, {
  required int nowMs,
  String folderName = '',
}) {
  final tokens = normalizeArabic(query)
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  if (tokens.isEmpty) return true;
  final haystacks =
      vaultSearchFields(item, nowMs: nowMs, folderName: folderName)
          .map(normalizeArabic)
          .toList();
  return tokens.every((t) => haystacks.any((h) => h.contains(t)));
}

/// كل العناصر المطابقة، المثبّت أولاً ثم الأحدث.
/// استعلام فارغ يُرجع قائمة فارغة (البحث غير مفعّل).
List<Vault2Item> searchVaultItems(
  List<Vault2Item> items,
  String query, {
  required int nowMs,
  Map<String, String> folderNames = const {},
}) {
  if (normalizeArabic(query).isEmpty) return const [];
  final out = items
      .where((i) => vaultItemMatches(
            i,
            query,
            nowMs: nowMs,
            folderName: folderNames[i.folderId] ?? '',
          ))
      .toList();
  out.sort((a, b) {
    if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
    return b.addedAtMs.compareTo(a.addedAtMs);
  });
  return out;
}

/// ترتيب عرض الكبسولات: الجاهزة للفتح أولاً (الأقدم موعداً أولاً)،
/// ثم القادمة بأقرب موعد فتح، حتى لا تضيع كبسولة حان وقتها في الأسفل.
List<Vault2Item> sortCapsulesForDisplay(List<Vault2Item> caps, int nowMs) {
  final out = List<Vault2Item>.of(caps);
  out.sort((a, b) {
    final aOpen = vaultCapsuleIsOpen(a, nowMs);
    final bOpen = vaultCapsuleIsOpen(b, nowMs);
    if (aOpen != bOpen) return aOpen ? -1 : 1;
    if (aOpen) {
      final byOpen = a.openAtMs.compareTo(b.openAtMs);
      if (byOpen != 0) return byOpen;
      return b.addedAtMs.compareTo(a.addedAtMs);
    }
    return a.openAtMs.compareTo(b.openAtMs);
  });
  return out;
}

/// الأيام المتبقية حتى فتح الكبسولة (تقريب لأعلى، 0 = مفتوحة/اليوم).
int vaultCapsuleDaysLeft(Vault2Item item, int nowMs) {
  if (vaultCapsuleIsOpen(item, nowMs)) return 0;
  const dayMs = 24 * 60 * 60 * 1000;
  return ((item.openAtMs - nowMs) + dayMs - 1) ~/ dayMs;
}
