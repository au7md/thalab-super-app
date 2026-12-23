// تغذية البحث الشامل: الأذكار، الملاحظات، الأدوات، والآيات.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/unified_search.dart';
import 'package:thalab_app/core/vault2_models.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/search/unified_search_controller.dart';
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
      // المعرّف مفتاح القسم + الموضع حتى تفتح النتيجة الذكر بعينه.
      expect(docs.first.id, 'sabah#0');
      expect(docs.every((d) => RegExp(r'^[a-z]+#\d+$').hasMatch(d.id)), isTrue);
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

  group('أقسام رفيق والإعدادات والملاحظات السريعة', () {
    test(
      'أقسام رفيق الستة ورفيقي وصدقة جارية والتلاوات بمعرّفات مسبوقة فريدة',
      () {
        final l10n = lookupAppLocalizations(const Locale('ar'));
        final docs = rafiqSectionSearchDocs(l10n);
        expect(docs.length, 9);
        expect(docs.every((d) => d.id.startsWith(kRafiqDocPrefix)), isTrue);
        expect(docs.map((d) => d.id).toSet().length, docs.length);
        final index = UnifiedSearchIndex()..addAll(docs);
        expect(index.search('القبلة').first.doc.id, '${kRafiqDocPrefix}qibla');
        expect(
          index.search('ramadan').first.doc.id,
          '${kRafiqDocPrefix}ramadan',
        );
        expect(index.search('صدقة').first.doc.id, '${kRafiqDocPrefix}sadaqah');
        expect(
          index.search('تلاوات').first.doc.id,
          '${kRafiqDocPrefix}recitations',
        );
      },
    );

    test('الإعدادات من خريطتها بلا تكرار نسخ احتياطي', () {
      final l10n = lookupAppLocalizations(const Locale('ar'));
      final docs = settingsSearchDocs(l10n);
      expect(docs.any((d) => d.id == '${kSettingsDocPrefix}backup'), isFalse);
      final index = UnifiedSearchIndex()..addAll(docs);
      expect(
        index.search('المؤذن').map((h) => h.doc.id),
        contains('${kSettingsDocPrefix}notifications_center'),
      );
      expect(
        index.search('dark').map((h) => h.doc.id),
        contains('${kSettingsDocPrefix}theme_mode'),
      );
    });

    test('خزنة مخفية: إدخالا إعداداتها لا يظهران', () {
      final l10n = lookupAppLocalizations(const Locale('ar'));
      final docs = settingsSearchDocs(l10n, vaultHidden: true);
      expect(
        docs.any(
          (d) =>
              d.id == '${kSettingsDocPrefix}vault_secure' ||
              d.id == '${kSettingsDocPrefix}vault_hidden',
        ),
        isFalse,
      );
    });

    test('ملاحظة سريعة بعنوان أول سطر، والفارغة تسقط', () {
      final l10n = lookupAppLocalizations(const Locale('ar'));
      final docs = quickNoteSearchDocs(l10n, [
        (id: 'q1', text: 'شراء لبن\nمن السوق'),
        (id: 'q2', text: '   '),
      ]);
      expect(docs.length, 1);
      expect(docs.single.id, '${kQuickNoteDocPrefix}q1');
      expect(docs.single.title, 'شراء لبن');
      expect(docs.single.kind, UnifiedSearchKind.note);
      final index = UnifiedSearchIndex()..addAll(docs);
      expect(index.search('السوق'), isNotEmpty);
    });

    test('إجمالي تصنيف فوق ٢٠٠ هو العدد الفعلي لا سقف مقصوص', () {
      final l10n = lookupAppLocalizations(const Locale('ar'));
      final controller = UnifiedSearchController()
        ..ensureLoaded(
          l10n: l10n,
          vaultItems: const [],
          nowMs: 0,
          quickNotes: [
            for (var i = 0; i < 250; i++)
              (id: 'q$i', text: 'ملاحظة مشتركة رقم $i'),
          ],
        );
      final results = controller.search('مشتركة');
      expect(results.totalOf(UnifiedSearchKind.note), 250);
      // حد العرض الافتراضي يبقى صغيرًا رغم صدق الإجمالي.
      expect(
        results.hits.where((h) => h.doc.kind == UnifiedSearchKind.note).length,
        3,
      );
      final expanded = controller.search(
        'مشتركة',
        limits: {UnifiedSearchKind.note: 100000},
      );
      expect(
        expanded.hits.where((h) => h.doc.kind == UnifiedSearchKind.note).length,
        250,
      );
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
