// تغذية البحث الشامل: الأذكار، الملاحظات، الأدوات، والآيات.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/unified_search.dart';
import 'package:thalab_app/core/vault2_models.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/search/unified_search_feeds.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

Vault2Item item({
  required String id,
  required Vault2Kind kind,
  required String name,
  String text = '',
  String tag = 'note',
  String secretUser = '',
  String secretPass = '',
}) => Vault2Item(
  id: id,
  kind: kind,
  name: name,
  mime: '',
  size: 0,
  addedAtMs: 0,
  text: text,
  tag: tag,
  pinned: false,
  openAtMs: 0,
  secretUser: secretUser,
  secretPass: secretPass,
);

void main() {
  group('الأذكار', () {
    test('كل الأذكار بقت مستندات، والمعرّفات فريدة', () {
      final docs = adhkarSearchDocs();
      expect(docs.length, greaterThan(100));
      final ids = docs.map((d) => d.id).toSet();
      expect(ids.length, docs.length);
      expect(docs.every((d) => d.kind == UnifiedSearchKind.dhikr), isTrue);
      expect(docs.every((d) => d.title.isNotEmpty), isTrue);
      expect(docs.every((d) => d.body.isNotEmpty), isTrue);
    });

    test('ذكر معروف بيتلاقى بكلمة من نصه', () {
      final index = UnifiedSearchIndex()..addAll(adhkarSearchDocs());
      final hits = index.search('الكريم');
      expect(hits, isNotEmpty);
      expect(hits.first.doc.kind, UnifiedSearchKind.dhikr);
    });

    test('نص الذكر بيتفهرس كاملًا بلا قصّ', () {
      final docs = adhkarSearchDocs();
      // فيه أذكار أطول من سقف مقتطف الملاحظات، ونصها الكامل
      // لازم يفضل مفهرسًا حتى تُوجد كلمة في آخره.
      expect(docs.any((d) => d.body.length > kSearchDocBodyCap + 1), isTrue);
    });

    test('نص الملاحظة الطويل بيتقص عند السقف', () {
      final docs = noteSearchDocs([
        item(
          id: 'n1',
          kind: Vault2Kind.note,
          name: 'طويلة',
          text: 'أ' * (kSearchDocBodyCap + 50),
        ),
      ], nowMs: 0);
      expect(docs.single.body.length, kSearchDocBodyCap + 1);
    });
  });

  group('الملاحظات', () {
    test('الملاحظة بتدخل والكبسولة والحساب لأ', () {
      final docs = noteSearchDocs([
        item(
          id: 'n1',
          kind: Vault2Kind.note,
          name: 'مشتريات',
          text: 'لبن وخبز',
        ),
        item(
          id: 'c1',
          kind: Vault2Kind.capsule,
          name: 'كبسولة',
          text: 'سر مقفول',
        ),
        item(
          id: 'a1',
          kind: Vault2Kind.account,
          name: 'حساب بنك',
          secretUser: 'ahmed',
          secretPass: 'super-secret',
        ),
        item(id: 'p1', kind: Vault2Kind.photo, name: 'صورة'),
      ], nowMs: 1000);
      expect(docs.map((d) => d.id), ['n1']);
      expect(docs.single.kind, UnifiedSearchKind.note);
    });

    test('كلمة السر مش بتظهر في أي مستند', () {
      final docs = noteSearchDocs([
        item(
          id: 'a1',
          kind: Vault2Kind.account,
          name: 'حساب',
          secretPass: 'super-secret',
        ),
      ], nowMs: 0);
      expect(docs, isEmpty);
    });

    test('البحث في الملاحظات بيلاقي بالوسم', () {
      final index = UnifiedSearchIndex()
        ..addAll(
          noteSearchDocs([
            item(
              id: 'n1',
              kind: Vault2Kind.note,
              name: 'قائمة',
              text: 'لبن وخبز',
              tag: 'shopping',
            ),
          ], nowMs: 0),
        );
      expect(index.search('لبن'), isNotEmpty);
    });
  });

  group('الأدوات', () {
    test('كل أداة بقت مستند بعنوانها المترجم', () {
      final l10n = lookupAppLocalizations(const Locale('ar'));
      final docs = toolSearchDocs(l10n, MoreRegistry.all);
      expect(docs.length, MoreRegistry.all.length);
      expect(docs.every((d) => d.kind == UnifiedSearchKind.tool), isTrue);
      expect(docs.every((d) => d.title.isNotEmpty), isTrue);
      final ids = docs.map((d) => d.id).toSet();
      expect(ids.length, docs.length);
    });

    test('البحث باسم الأداة بيلاقيها', () {
      final l10n = lookupAppLocalizations(const Locale('ar'));
      final index = UnifiedSearchIndex()
        ..addAll(toolSearchDocs(l10n, MoreRegistry.all));
      final first = MoreRegistry.all.first;
      final hits = index.search(first.titleFor(l10n));
      expect(hits, isNotEmpty);
      expect(hits.first.doc.id, first.id);
    });
  });

  group('الآيات', () {
    test('بحث الآيات بيرجّع آية بعنوان سورة ورقم', () {
      final hits = ayahSearchHits('الرحمن', limit: 2);
      expect(hits, isNotEmpty);
      expect(hits.length, lessThanOrEqualTo(2));
      final doc = hits.first.doc;
      expect(doc.kind, UnifiedSearchKind.ayah);
      expect(doc.id, contains(':'));
      expect(doc.title, contains('•'));
      expect(doc.body, isNotEmpty);
    });

    test('استعلام فاضي مابيرجّعش آيات', () {
      expect(ayahSearchHits('   '), isEmpty);
    });
  });
}
