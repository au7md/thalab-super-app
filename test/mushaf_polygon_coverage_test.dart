// بوابة تغطية مضلعات المصحف: حدود صفحات مصدر المضلعات
// (quran.ws v1.1.1 hafs-kfqc، نفس طبعة صور الصفحات) تختلف
// أحيانًا عن حدود `quran.getPageData` بآية أو آيتين عند
// طرف الصفحة. مثال مثبت من المصدر نفسه (2026-12-28):
// صفحة 587 مضلعاتها 82:1-19 و83:1-4 بينما getPageData
// يقول 83:1-6، و588 مضلعاتها 83:5-33 مقابل 7-34،
// و589 مضلعاتها 83:34-36 و84:1-24 مقابل 35-36 و1-25.
// اشتراط التطابق الحرفي كان يرفض المضلعات الحقيقية فلا
// تُحفظ أبدًا، ويُحسب تنزيل الصفحات الثلاث ناقصًا
// («تعذّر تنزيل ٣ صفحات») رغم صورها المنزّلة العاملة
// دون اتصال وعلامات نجاح سورها 82 و83 و84.
// المقبول: إزاحة حدود فقط — نقص عند طرف واحد وزيادة
// ملاصقة عند الطرف المقابل، بلا فجوة داخلية وبتغطية
// غالبة. المرفوض يبقى: فجوة داخلية، اقتطاع كبير،
// ومضلعات صفحة أخرى.

import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/features/rafiq/quran_screen.dart';

List<MushafVersePolygon> _polygons(List<(int, int, int)> ranges) => [
  for (final (surah, from, to) in ranges)
    for (var verse = from; verse <= to; verse++)
      MushafVersePolygon(surah, verse, const [
        [Offset(0, 0), Offset(10, 0), Offset(10, 10), Offset(0, 10)],
      ]),
];

void main() {
  group('مضلعات حقيقية بإزاحة حدود عن getPageData', () {
    test('صفحة 587: تنتهي عند المطففين 4 لا 6', () {
      expect(
        mushafPolygonsCoverPage(_polygons([(82, 1, 19), (83, 1, 4)]), 587),
        isTrue,
      );
    });

    test('صفحة 588: 83:5-33 لا 7-34', () {
      expect(mushafPolygonsCoverPage(_polygons([(83, 5, 33)]), 588), isTrue);
    });

    test('صفحة 589: تبدأ 83:34 وتنتهي 84:24 لا 25', () {
      expect(
        mushafPolygonsCoverPage(_polygons([(83, 34, 36), (84, 1, 24)]), 589),
        isTrue,
      );
    });

    test('صفحة 590: زيادة ملاصقة قبلها وتغطية كاملة', () {
      expect(
        mushafPolygonsCoverPage(_polygons([(84, 25, 25), (85, 1, 22)]), 590),
        isTrue,
      );
    });
  });

  group('ناقص فعلًا يبقى مرفوضًا', () {
    test('فجوة داخلية في صفحة 588', () {
      expect(
        mushafPolygonsCoverPage(_polygons([(83, 5, 20), (83, 22, 33)]), 588),
        isFalse,
      );
    });

    test('اقتطاع نصف صفحة 588', () {
      expect(mushafPolygonsCoverPage(_polygons([(83, 5, 18)]), 588), isFalse);
    });

    test('مضلعات صفحة 588 مقدَّمة لصفحة 587', () {
      expect(mushafPolygonsCoverPage(_polygons([(83, 5, 33)]), 587), isFalse);
    });

    test('فارغ', () {
      expect(mushafPolygonsCoverPage(const [], 588), isFalse);
    });
  });
}
