// نواة البحث الشامل: التطبيع، الترتيب، حدود كل تصنيف، والتظليل.

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/arabic_text.dart';
import 'package:thalab_app/core/unified_search.dart';

UnifiedSearchDoc doc(
  String id,
  UnifiedSearchKind kind,
  String title, {
  String body = '',
  String keywords = '',
}) => UnifiedSearchDoc(
  id: id,
  kind: kind,
  title: title,
  body: body,
  keywords: keywords,
);

void main() {
  group('التطبيع', () {
    test('مطابق لـnormalizeArabic في النص العادي', () {
      for (final s in [
        'أذكار الصباح',
        'رَحْمَة',
        'مُصْطَفَى',
        'مدرسة',
        'مسؤول',
        'قائمة المشتريات',
      ]) {
        expect(unifiedNormalize(s), normalizeArabic(s), reason: s);
      }
    });

    test('ألف الوصل في نص المصحف تُطبَّع', () {
      expect(unifiedNormalize('ٱلرَّحۡمَٰنِ'), 'الرحمن');
      expect(unifiedNormalize('ٱلْحَمْدُ'), 'الحمد');
    });

    test('البحث بلا تشكيل يلاقي النص المشكَّل', () {
      final r = findUnifiedMatch('ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ', 'الرحمن');
      expect(r, isNotNull);
      // المدى يغطي حروف الكلمة بلا التشكيل اللي بعد آخر حرف.
      expect(
        unifiedNormalize('ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ'.substring(r!.start, r.end)),
        'الرحمن',
      );
    });

    test('البحث بالهمزة والتاء المربوطة', () {
      final r = findUnifiedMatch('اللهم ارحمني وعافني', 'ارحمنى');
      expect(r, isNotNull);
      expect('اللهم ارحمني وعافني'.substring(r!.start, r.end), 'ارحمني');
    });

    test('مفيش مطابقة ترجّع null', () {
      expect(findUnifiedMatch('قائمة المشتريات', 'سورة'), isNull);
      expect(findUnifiedMatch('', 'سورة'), isNull);
      expect(findUnifiedMatch('سورة الكهف', ''), isNull);
    });
  });

  group('الترتيب والحدود', () {
    late UnifiedSearchIndex index;

    setUp(() {
      index = UnifiedSearchIndex()
        ..addAll([
          doc(
            '2:143',
            UnifiedSearchKind.ayah,
            'البقرة • آية ١٤٣',
            body: 'إن الله بالناس لرءوف رحيم',
          ),
          doc(
            '7:151',
            UnifiedSearchKind.ayah,
            'الأعراف • آية ١٥١',
            body: 'ورحمة ربنا وسعت كل شيء',
          ),
          doc(
            'd1',
            UnifiedSearchKind.dhikr,
            'ذكر بعد الصلاة',
            body: 'اللهم أنت السلام ومنك السلام',
          ),
          doc(
            'n1',
            UnifiedSearchKind.note,
            'قائمة المشتريات',
            body: 'لازم أزور جدتي وأقرأ لها الفاتحة ورحمة الله عليها',
          ),
          doc(
            't1',
            UnifiedSearchKind.tool,
            'الختمة',
            body: 'متابعة ختمة القرآن',
            keywords: 'رحمة',
          ),
          doc('t2', UnifiedSearchKind.tool, 'رحمة', body: 'أداة اسمها رحمة'),
        ]);
    });

    test('تطابق العنوان الكامل يتقدّم داخل تصنيفه', () {
      final tools = index
          .search('رحمة', perKind: 10)
          .where((h) => h.doc.kind == UnifiedSearchKind.tool)
          .toList();
      expect(tools.map((h) => h.doc.id), ['t2', 't1']);
      expect(tools.first.score, greaterThan(tools.last.score));
    });

    test('النتائج مجمّعة بترتيب التصنيفات', () {
      final hits = index.search('رحمة', perKind: 10);
      final kinds = hits.map((h) => h.doc.kind).toList();
      expect(kinds, [
        UnifiedSearchKind.ayah,
        UnifiedSearchKind.note,
        UnifiedSearchKind.tool,
        UnifiedSearchKind.tool,
      ]);
    });

    test('حد لكل تصنيف بيتحترم', () {
      final hits = index.search('رحمة', perKind: 1);
      expect(hits.where((h) => h.doc.kind == UnifiedSearchKind.tool).length, 1);
      expect(hits.length, 3);
    });

    test('استعلام فاضي مابيرجّعش نتائج', () {
      expect(index.search(''), isEmpty);
      expect(index.search('   '), isEmpty);
      expect(index.search('،،'), isEmpty);
    });

    test('مفيش مطابقة = مفيش نتائج', () {
      expect(index.search('زبرجد'), isEmpty);
    });

    test('الحد الكلي بيتحترم', () {
      final hits = index.search('رحمة', perKind: 10, maxTotal: 2);
      expect(hits.length, 2);
    });
  });

  group('المقتطف والتظليل', () {
    test('المقتطف حوالين المطابقة وموضعها صح', () {
      final long =
          '${'حَدِيثٌ طَوِيلٌ ' * 20}وَرَحْمَةٌ لِلْعَالَمِينَ${' ذيل طويل ' * 20}';
      final index = UnifiedSearchIndex()
        ..add(doc('a', UnifiedSearchKind.dhikr, 'ذكر', body: long));
      final hit = index.search('رحمة').single;
      expect(hit.snippet.contains('رَحْمَةٌ'), isTrue);
      final m = hit.snippetMatch;
      expect(m, isNotNull);
      expect(unifiedNormalize(hit.snippet.substring(m!.start, m.end)), 'رحمه');
      expect(hit.snippet.startsWith('…'), isTrue);
      expect(hit.snippet.endsWith('…'), isTrue);
    });

    test('مطابقة العنوان وحدها مابتظللش النص', () {
      final index = UnifiedSearchIndex()
        ..add(
          doc(
            'a',
            UnifiedSearchKind.tool,
            'الختمة',
            body: 'متابعة الورد اليومي',
          ),
        );
      final hit = index.search('الختمة').single;
      expect(hit.snippetMatch, isNull);
      expect(hit.snippet, 'متابعة الورد اليومي');
    });

    test('مقتطف النص القصير زي ما هو', () {
      final index = UnifiedSearchIndex()
        ..add(doc('a', UnifiedSearchKind.note, 'ملاحظة', body: 'رحمة'));
      final hit = index.search('رحمة').single;
      expect(hit.snippet, 'رحمة');
      expect(hit.snippetMatch, const UnifiedMatchRange(0, 4));
    });
  });
}
