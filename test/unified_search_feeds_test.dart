// تغذية بحث رفيق: الآيات، الأذكار، وأقسام رفيق السبعة — لا غير.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/unified_search.dart';
import 'package:thalab_app/features/search/unified_search_feeds.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('ar'));

  group('الأذكار', () {
    test('كل الأذكار بقت مستندات، والمعرّفات فريدة', () {
      final docs = adhkarSearchDocs(l10n: l10n);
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

    test('أبواب مركز الأذكار كلها موجودة بما فيها الأسماء الحسنى', () {
      final docs = adhkarSearchDocs(l10n: l10n);
      final groups = docs.map((d) => d.id.split('#').first).toSet();
      expect(groups, {
        'sabah',
        'masaa',
        'istiqaz',
        'nawm',
        'salah',
        'asma',
        'ruqyah',
        'safar',
        'manzil',
        'taam',
        'hamm',
        'istighfar',
        'qurani',
      });
      expect(docs.where((d) => d.id.startsWith('asma#')).length, 99);
      final index = UnifiedSearchIndex()..addAll(docs);
      expect(
        index
            .search('القدوس', perKind: 10)
            .any((h) => h.doc.id.startsWith('asma#')),
        isTrue,
      );
      expect(
        index
            .search('الأسماء الحسنى', perKind: 200, maxTotal: 1000)
            .where((h) => h.doc.id.startsWith('asma#'))
            .length,
        99,
      );
    });

    test('ذكر معروف بيتلاقى بكلمة من نصه', () {
      final index = UnifiedSearchIndex()..addAll(adhkarSearchDocs(l10n: l10n));
      final hits = index.search('الكريم');
      expect(hits, isNotEmpty);
      expect(hits.first.doc.kind, UnifiedSearchKind.dhikr);
    });

    test('نص الذكر بيتفهرس كاملًا بلا قصّ', () {
      final docs = adhkarSearchDocs(l10n: l10n);
      // فيه أذكار أطول من طول المقتطف المعروض، ونصها الكامل لازم
      // يفضل مفهرسًا حتى تُوجد كلمة في آخره.
      expect(
        docs.any((d) => d.body.length > kUnifiedSnippetLength + 1),
        isTrue,
      );
    });
  });

  group('أقسام رفيق', () {
    test('السبعة الحقيقية فقط، بمعرّفات مسبوقة فريدة وبلا نص فارغ', () {
      final docs = rafiqSectionSearchDocs(l10n);
      expect(docs.map((d) => d.id), [
        '${kRafiqDocPrefix}mushaf',
        '${kRafiqDocPrefix}adhkar',
        '${kRafiqDocPrefix}tasbih',
        '${kRafiqDocPrefix}qibla',
        '${kRafiqDocPrefix}calendar',
        '${kRafiqDocPrefix}ramadan',
        '${kRafiqDocPrefix}recitations',
      ]);
      expect(docs.every((d) => d.kind == UnifiedSearchKind.section), isTrue);
      expect(docs.every((d) => d.title.isNotEmpty), isTrue);
      // لا مقتطف مكرر تحت العنوان: البطاقة عنوان القسم وحده.
      expect(docs.every((d) => d.body.isEmpty), isTrue);
    });

    test('كل قسم بيتلاقى باسمه وبكلماته البديلة', () {
      final docs = rafiqSectionSearchDocs(l10n);
      final index = UnifiedSearchIndex()..addAll(docs);
      for (final doc in docs) {
        expect(
          index.search(doc.title, perKind: 10).first.doc.id,
          doc.id,
          reason: doc.title,
        );
      }
      expect(index.search('القبلة').first.doc.id, '${kRafiqDocPrefix}qibla');
      expect(index.search('ramadan').first.doc.id, '${kRafiqDocPrefix}ramadan');
      // إنجليزي متعدد الكلمات: كل الكلمات معًا في القسم نفسه،
      // وكلمة غائبة تُخرجه بدل نتيجة بكلمة واحدة.
      final enDocs = rafiqSectionSearchDocs(
        lookupAppLocalizations(const Locale('en')),
      );
      final enIndex = UnifiedSearchIndex()..addAll(enDocs);
      expect(
        enIndex.search('quran recitations', perKind: 10).first.doc.id,
        '${kRafiqDocPrefix}recitations',
      );
      expect(
        enIndex.search('recitations quran', perKind: 10).first.doc.id,
        '${kRafiqDocPrefix}recitations',
      );
      expect(enIndex.search('recitations zzzqq', perKind: 10), isEmpty);
      // الإذاعة والصدقة محذوفتان نهائيًا: لا قسم لهما في البحث.
      expect(index.search('صدقة', perKind: 10), isEmpty);
      expect(index.search('إذاعة', perKind: 10), isEmpty);
      expect(enIndex.search('radio', perKind: 10), isEmpty);
      expect(enIndex.search('sadaqah', perKind: 10), isEmpty);
      expect(
        index.search('تلاوات').first.doc.id,
        '${kRafiqDocPrefix}recitations',
      );
      // بحث «رفيق» نفسه يجيب الأقسام السبعة كلها.
      expect(index.search('رفيق', perKind: 10).length, 7);
    });

    test('لا أداة ولا إعداد ولا ملاحظة في تغذية الأقسام', () {
      final index = UnifiedSearchIndex()..addAll(rafiqSectionSearchDocs(l10n));
      for (final query in [
        'الإعدادات',
        'ملاحظات',
        'الخزنة',
        'المزيد',
        'نسخ احتياطي',
        'صدقة جارية',
        'إذاعة القرآن',
      ]) {
        expect(index.search(query, perKind: 10), isEmpty, reason: query);
      }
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

    test('عبارة متعددة: العبارة التامة وحدها لا كلمة منها', () {
      final ayahs = ayahSearch('لا ينهاكم', limit: 3);
      expect(ayahs.total, 1);
      expect(ayahs.hits.single.doc.id, '60:8');
      expect(ayahs.hits.single.score, 100);
    });
  });
}
